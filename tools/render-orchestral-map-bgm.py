"""Render newly written TLT scores with isolated CC0 orchestral instrument notes."""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
import hashlib
import json
from math import gcd
from pathlib import Path
import runpy
import subprocess
from urllib.parse import quote
import warnings
import wave

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, resample_poly, sosfiltfilt


SR = 44100
TOOLS = Path(__file__).resolve().parent
TASK = "TLT-061/062/063/064/084-ORCHESTRA-20261128"

# Family, stage position, balance, release seconds, one-shot length if unpitched.
INSTRUMENTS = {
    "bass": ("strings", .28, .72, .18, None),
    "cello_bow": ("strings", .45, .59, .18, None),
    "cello_short": ("strings", .36, .93, .075, None),
    "low_tremolo": ("strings", .29, .53, .16, None),
    "viola": ("strings", .09, .55, .17, None),
    "viola_pizz": ("strings", .04, 1, .095, None),
    "violin": ("strings", -.48, .76, .17, None),
    "violin_short": ("strings", -.35, .83, .08, None),
    "high_tremolo": ("strings", -.54, .51, .19, None),
    "bassoon": ("woodwind", .19, .78, .108, None),
    "oboe": ("woodwind", -.24, .63, .11, None),
    "tuba": ("brass", .32, .89, .17, None),
    "trombone": ("brass", .37, .92, .08, None),
    "horn": ("brass", -.29, 1.07, .14, None),
    "trumpet": ("brass", -.05, .82, .078, None),
    "organ": ("keys", 0, .92, .23, None),
    "war_drum": ("percussion", -.29, 1, .11, 1.15),
    "bass_drum": ("percussion", .13, 1.18, .15, 1.42),
    "timpani": ("percussion", .27, .92, .13, 1.28),
    "snare": ("percussion", -.15, .76, .065, .39),
    "anvil": ("percussion", .39, .52, .08, .50),
    "wood": ("percussion", .28, .70, .06, .30),
    "gong": ("percussion", .03, .64, .25, 3.10),
    "bell": ("percussion", -.26, 1.0, .25, 4.15),
    "cymbals": ("percussion", -.32, .83, .25, 3.15),
}

# Low cuts and mix-bus targets. Each family retains its phrasing and velocity arc.
BUS = {"strings": (43, 7300, .079), "woodwind": (103, 6900, .045), "brass": (40, 7790, .079),
       "percussion": (32, 9200, .074), "keys": (47, 6650, .045)}


def rms(samples):
    return float(np.sqrt(np.mean(samples * samples)))


def db(level):
    return round(float(20 * np.log10(max(level, 1e-12))), 2)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify_blob(data, expected, name):
    header = f"blob {len(data)}\0".encode()
    if hashlib.sha1(header + data).hexdigest() != expected:
        raise ValueError(f"Sample hash mismatch: {name}")


def read_clip(path):
    with warnings.catch_warnings():
        warnings.filterwarnings("ignore", message=r"Chunk \(non-data\) not understood.*", category=wavfile.WavFileWarning)
        sample_rate, raw = wavfile.read(path)
    clip = raw.astype(np.float32)
    if np.issubdtype(raw.dtype, np.signedinteger):
        clip /= 2 ** (8 * raw.dtype.itemsize - 1)
    if clip.ndim == 1:
        clip = np.column_stack((clip, clip))
    else:
        clip = clip[:, :2]
    if sample_rate != SR:
        divisor = gcd(sample_rate, SR)
        clip = resample_poly(clip, SR // divisor, sample_rate // divisor, axis=0)
    envelope = np.max(np.abs(clip), axis=1)
    onset = int(np.argmax(envelope > envelope.max() * .021))
    clip = clip[max(0, onset - round(.008 * SR)):onset + 7 * SR]
    # Preserve the recording's attack and expression while setting a common voice gain.
    full_scale = max(float(np.quantile(np.abs(clip[:SR]), .993)), .0001)
    return clip / full_scale


def load_bank(config, voices, directory, fetch):
    base = f"https://raw.githubusercontent.com/sgossner/VSCO-2-CE/{config['commit']}/"
    directory.mkdir(parents=True, exist_ok=True)

    def load(sample):
        name = sample["path"]
        path = directory / (sample["git_blob"] + ".wav")
        if path.exists():
            data = path.read_bytes()
        elif fetch:
            data = subprocess.check_output(["curl", "-fsSL", "--retry", "2", "--max-time", "35", base + quote(name)])
            verify_blob(data, sample["git_blob"], name)
            path.write_bytes(data)
        else:
            raise FileNotFoundError(f"Missing {name}. Use --fetch-missing for the pinned CC0 recordings.")
        verify_blob(data, sample["git_blob"], name)
        return sample["midi"], read_clip(path)

    all_samples = [(voice, item) for voice in sorted(voices) for item in config["instruments"][voice]]
    bank = {voice: [] for voice in voices}
    with ThreadPoolExecutor(max_workers=7) as pool:
        loaded = pool.map(load, (item for _, item in all_samples))
        for (voice, _), sample in zip(all_samples, loaded, strict=True):
            bank[voice].append(sample)
    return bank


def stage_sample_player(bank, seconds_per_beat):
    @lru_cache(maxsize=512)
    def note(voice, pitch, length, take):
        sample_options = bank[voice]
        if pitch is None:
            source = sample_options[take % len(sample_options)][1]
            factor = 1 + (-.018, .005, .019)[take % 3]
        else:
            distance = min(abs(root - pitch) for root, _ in sample_options)
            nearby = [(root, clip) for root, clip in sample_options if abs(root - pitch) == distance]
            root, source = nearby[take % len(nearby)]
            factor = 2 ** ((pitch - root + (-.032, 0, .021)[take % 3]) / 12)

        _, pan, balance, release, one_shot = INSTRUMENTS[voice]
        duration = one_shot if pitch is None else length * seconds_per_beat + release
        frames = min(round(duration * SR), int(len(source) / factor))
        positions = np.arange(frames, dtype=np.float64) * factor
        idx = positions.astype(np.int64)
        blend = (positions - idx).astype(np.float32)[:, None]
        sample = source[idx] * (1 - blend) + source[np.minimum(idx + 1, len(source) - 1)] * blend
        fade = min(frames // 2, round(release * SR))
        sample[:220] *= np.linspace(0, 1, 220, dtype=np.float32)[:, None]
        sample[-fade:] *= np.linspace(1, 0, fade, dtype=np.float32)[:, None] ** 1.6
        spatial = np.sqrt(np.array([1 - pan, 1 + pan], dtype=np.float32))
        return sample * spatial * balance

    return note


def add_loop(layer, first, clip, gain):
    at = first % len(layer)
    leading = min(len(clip), len(layer) - at)
    layer[at:at + leading] += clip[:leading] * gain
    layer[:len(clip) - leading] += clip[leading:] * gain


def room_and_filter(track, bus):
    low, high, target = BUS[bus]
    pad = 4096
    wrapped = np.concatenate((track[-pad:], track, track[:pad]))
    filters = butter(2, (low, high), "bandpass", fs=SR, output="sos")
    dry = sosfiltfilt(filters, wrapped, axis=0)[pad:-pad].astype(np.float32)
    room = dry.copy()
    reflections = ((.036, .146), (.075, .114), (.124, .104), (.193, .080), (.277, .067),
                   (.379, .055), (.531, .043), (.685, .033), (.839, .024), (1.013, .016), (1.249, .012))
    for index, (seconds, weight) in enumerate(reflections):
        flip = dry if index % 2 else dry[:, ::-1]
        room += np.roll(flip, round(seconds * SR), axis=0) * weight
    return room * (target / rms(room))


def busiest_ensemble(score):
    """Sweep the score for the strongest multi-family ensemble in one instant."""
    changes = []
    for event in score.notes:
        changes.extend(((event.beat, True, event.instrument), (event.beat + event.length, False, event.instrument)))
    active = Counter()
    best_voices = set()
    for _, enters, voice in sorted(changes):
        if enters:
            active[voice] += 1
        else:
            active[voice] -= 1
        sounding = {part for part, count in active.items() if count > 0}
        families = {INSTRUMENTS[instrument][0] for instrument in sounding}
        if {"strings", "woodwind", "brass", "percussion"} <= families and len(sounding) > len(best_voices):
            best_voices = sounding
    if len(best_voices) < 12:
        raise ValueError(f"{score.title} has no full ensemble")
    return sorted(best_voices)


def render(score, bank, seed):
    seconds_per_beat = 60 / score.bpm
    frames = round(score.bars * score.beats * seconds_per_beat * SR)
    families = {INSTRUMENTS[part.instrument][0] for part in score.notes}
    buses = {family: np.zeros((frames, 2), dtype=np.float32) for family in sorted(families)}
    player = stage_sample_player(bank, seconds_per_beat)
    random = np.random.default_rng(seed)
    for i, event in enumerate(score.notes):
        family = INSTRUMENTS[event.instrument][0]
        jitter = random.uniform(-.009, .009) if event.beat else 0
        start = round((event.beat * seconds_per_beat + jitter) * SR)
        clip = player(event.instrument, event.pitch, event.length, i % 6)
        add_loop(buses[family], start, clip, event.velocity * random.uniform(.93, 1.07))
    mix = np.zeros((frames, 2), dtype=np.float32)
    for family, bus in buses.items():
        mix += room_and_filter(bus, family)
    mix = np.tanh(mix / .81) * .81
    mix -= np.mean(mix, axis=0)
    return np.rint(mix * 32767).astype("<i2")


def verify(samples):
    signal = samples.astype(np.float32) / 32768
    oversampled = resample_poly(np.vstack((signal[-64:], signal, signal[:64])), 4, 1, axis=0)
    true_peak = float(np.max(np.abs(oversampled)))
    if true_peak >= .9 or not .11 < rms(signal) < .24 or np.any(np.abs(signal) >= 32767 / 32768):
        raise ValueError(f"Out-of-range master: peak {db(true_peak)}, RMS {db(rms(signal))}")
    seam = float(np.max(np.abs(signal[0] - signal[-1])))
    neighborhood = np.diff(np.vstack((signal[-4410:], signal[:4410])), axis=0)
    if seam > max(.0015, float(np.quantile(np.abs(neighborhood), .995))):
        raise ValueError(f"Out-of-range loop seam: {db(seam)} dBFS")
    return {"frames": len(samples), "seconds": len(samples) / SR, "true_peak_dbtp": db(true_peak),
            "rms_dbfs": db(rms(signal)), "loop_step_dbfs": db(seam), "clipped_samples": 0}


def main():
    arguments = argparse.ArgumentParser(description=__doc__)
    arguments.add_argument("--sample-cache", type=Path, required=True)
    arguments.add_argument("--fetch-missing", action="store_true")
    arguments.add_argument("--output-dir", type=Path, required=True)
    args = arguments.parse_args()
    if args.output_dir.exists() and any(args.output_dir.iterdir()):
        arguments.error("--output-dir must be new or empty")
    score_source = TOOLS / "map-bgm-scores.py"
    orchestra_source = TOOLS / "map-bgm-orchestra.json"
    config = json.loads(orchestra_source.read_text())
    composers = runpy.run_path(str(score_source))["COMPOSERS"]
    scores = [compose() for compose in composers]
    voices = {note.instrument for score in scores for note in score.notes}
    bank = load_bank(config, voices, args.sample_cache, args.fetch_missing)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    result = {
        "task": TASK, "format": "44.1 kHz stereo 16-bit PCM WAV",
        "score_sha256": sha256(score_source), "instrument_manifest_sha256": sha256(orchestra_source),
        "instrument_recordings": {key: config[key] for key in ("repository", "commit", "license")}, "tracks": [],
    }
    for i, score in enumerate(scores):
        ensemble = busiest_ensemble(score)
        encoded = render(score, bank, 2417 + i)
        metrics = verify(encoded)
        out = args.output_dir / f"{score.file}-orchestra.wav"
        with wave.open(str(out), "wb") as stream:
            stream.setparams((2, 2, SR, len(encoded), "NONE", "not compressed"))
            stream.writeframes(encoded.tobytes())
        with wave.open(str(out), "rb") as stream:
            if stream.readframes(stream.getnframes()) != encoded.tobytes():
                raise ValueError(f"WAV readback mismatch: {out}")
        data = {"map": score.region, "title": score.title, "file": out.name, "sha256": sha256(out),
                "bpm_quarter_note": score.bpm, "meter": score.meter, "bars": score.bars,
                "sections": [{"bar": bar + 1, "name": name} for bar, name in score.sections],
                "score_events": len(score.notes), "peak_ensemble_parts": ensemble,
                "instrument_parts": sorted({note.instrument for note in score.notes}), **metrics}
        result["tracks"].append(data)
        print(f"{score.title}: {metrics['seconds']:.2f}s, {len(ensemble)} simultaneous parts, "
              f"{metrics['true_peak_dbtp']:.2f} dBTP, {metrics['rms_dbfs']:.2f} dBFS RMS")
    (args.output_dir / "manifest.json").write_text(json.dumps(result, indent=2) + "\n")


if __name__ == "__main__":
    main()
