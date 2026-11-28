"""Render TLT's five map BGM remixes from the original TD WAVs and scores."""

import argparse
import hashlib
import json
from pathlib import Path
import runpy
import wave

import numpy as np
from scipy.signal import butter, resample_poly, sosfiltfilt


ROOT = Path(__file__).resolve().parents[1]
MAP_AUDIO = ROOT / "assets/audio/td-map-themes-v2"
SR = 44_100
TASK = "TLT-061/062/063/064/084-MUSIC-20261128"
BOSS_ASSET_ID = 120016858360297
TD_SOURCES = {
    "throne-under-siege.wav": "1f23cc64d2585c3f79bdcd3f6a699ac46fcd9077601fc0e28d85babb7c2bffd4",
    "generate-boss-bgm.py": "6ae3fddb20c1abb51c1a3d11e8da561a62ae387f7a996d6f7c9b23366f9a02f8",
    "map-themes-v2/scores.json": "2cf430e545893ea54becc00b730fcf21153d28c62bfb12dd593b48dc5ee8ffa4",
    "map-chapters-v1/generate-map-bgm.py": "9525e756dfeecf479fc1f30d28dbbbf4e8b8c7f75c793cb38c104158026ef268",
}

# Percussion and bow accents in quarter-note beats, in each map's own meter.
ARRANGEMENTS = {
    "forest": {
        "file": "deepwood-siege-mix.wav", "roll": (0, .5, 1.25, 1.5, 2, 2.75),
        "drums": (0, 1.5, 2.5), "lead": "oboe", "pulse": "spiccato", "cutoffs": (125, 1850),
        "levels": (.067, .036, .060, .032), "arc": (.63, .95, .77, 1.13, 1.06, .82),
    },
    "snow": {
        "file": "frozen-vale-siege-mix.wav", "roll": (0, .75, 1.5, 2, 3.25),
        "drums": (0, 2.75), "lead": "strings", "pulse": "spiccato", "cutoffs": (105, 2250),
        "levels": (.070, .039, .059, .030), "arc": (.57, .84, 1.08, .91),
    },
    "volcano": {
        "file": "ember-caldera-siege-mix.wav", "roll": (0, .5, .75, 1.5, 2, 2.5, 3, 3.75),
        "drums": (0, 1.5, 3), "lead": "horn", "pulse": "spiccato", "cutoffs": (155, 1850),
        "levels": (.059, .040, .067, .047), "arc": (.73, 1.00, .84, 1.17, 1.04),
    },
    "cemetery": {
        "file": "haunted-graveyard-siege-mix.wav", "roll": (0, .75, 1, 2, 2.5),
        "drums": (0, 2), "lead": "oboe", "pulse": "pizzicato", "cutoffs": (105, 1540),
        "levels": (.063, .042, .064, .030), "arc": (.61, .86, 1.12, .79),
    },
    "gloamwood": {
        "file": "gloamwood-siege-mix.wav", "roll": (0, .5, 1, 1.75, 2, 2.5, 3.25),
        "drums": (0, 1, 2, 3), "lead": "pizzicato", "pulse": "spiccato", "cutoffs": (120, 2050),
        "levels": (.065, .039, .065, .035), "arc": (.65, .92, .76, 1.14, .88),
    },
}


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_hash(path, expected):
    if sha256(path) != expected:
        raise ValueError(f"Unexpected source hash: {path}")


def read_wav(path):
    with wave.open(str(path), "rb") as wav:
        if (wav.getframerate(), wav.getnchannels(), wav.getsampwidth()) != (SR, 2, 2):
            raise ValueError(f"Expected stereo 44.1 kHz 16-bit PCM: {path}")
        return np.frombuffer(wav.readframes(wav.getnframes()), dtype="<i2").reshape(-1, 2)


def boss_material(td, *, include_pitched=False):
    boss_wav = td / "throne-under-siege.wav"
    boss_source = td / "generate-boss-bgm.py"
    samples = {("drum", 30, 16): "downbeat", ("drum", 37, 17): "answer",
               ("drum", 35, 31.5): "fill", ("snare", 38, 17): "snare"}
    if include_pitched:
        samples.update({("strings", 62, 16): "bow", ("horn", 38, 16): "low_horn",
                        ("horn", 62, 16.25): "high_horn"})
    captured = {}
    motif = []

    def capture(note, beat, instrument, event):
        key = instrument, note, beat
        if key in samples:
            captured[samples[key]] = (beat, event)
        if instrument == "horn" and 16 < beat < 20 and beat % 1 == .25:
            motif.append(note)

    # Re-render the pinned boss master in memory, with taps on the dry events.
    # The file-writing tail is excluded so the TD originals are read-only.
    source, marker, _ = boss_source.read_text().partition("\noutput=Path(")
    if not marker:
        raise ValueError("Boss source no longer has the pinned render boundary")
    source = source.replace("    start = round(beat", "    capture(note, beat, instrument, event)\n    start = round(beat")
    source = source.replace("mix *= .78/np.max(np.abs(mix))", "master_gain = .78/np.max(np.abs(mix))\nmix *= master_gain")
    render = {"capture": capture}
    exec(compile(source, str(boss_source), "exec"), render)
    original = read_wav(boss_wav)
    error = int(np.max(np.abs(original.astype(np.int32) - render["encoded"].astype(np.int32))))
    if error > 2 or len(captured) != len(samples) or len(motif) != 4:
        raise ValueError(f"Boss reconstruction mismatch: {error} PCM steps")

    isolated = {}
    scale = render["master_gain"]
    for name, (beat, dry_event) in captured.items():
        start = round(beat * render["BEAT"] * SR)
        section = slice(start, start + len(dry_event))
        # Undo mastering on the original PCM and subtract the score-reconstructed
        # accompaniment. This retains the original recording's isolated event.
        original_section = np.arctanh(original[section] / (32767 * scale)) / 1.1
        modeled_section = np.arctanh(render["mix"][section] / scale) / 1.1
        hit = original_section - (modeled_section - dry_event)
        hit *= np.minimum(np.arange(len(hit), 0, -1) / (.025 * SR), 1)[:, None]
        isolated[name] = hit / np.max(np.abs(hit))

    return isolated, tuple(note - motif[0] for note in motif), error


def put(layer, at, signal):
    at %= len(layer)
    first = min(len(signal), len(layer) - at)
    layer[at:at + first] += signal[:first]
    layer[:len(signal) - first] += signal[first:]


def band_limit(audio, cutoffs):
    # Circular padding keeps the filter state continuous at the WAV loop.
    pad = 2_048
    filt = butter(2, cutoffs, "bandpass", fs=SR, output="sos")
    wrapped = np.concatenate((audio[-pad:], audio, audio[:pad]))
    return sosfiltfilt(filt, wrapped, axis=0)[pad:-pad]


def rms(audio):
    return float(np.sqrt(np.mean(audio ** 2)))


def db(amplitude):
    return round(float(20 * np.log10(max(amplitude, 1e-12))), 2)


def with_room(audio, reflections):
    result = audio.copy()
    for seconds, gain in reflections:
        result += np.roll(audio[:, ::-1], round(seconds * SR), axis=0) * gain
    return result


def arrange(track, score, config, synth, percussion, motif):
    source = MAP_AUDIO / track["file"]
    check_hash(source, track["sha256"])
    native = read_wav(source).astype(np.float64) / 32768
    beat_frames = 60 * SR / score["bpm"]
    beats_per_bar = score["beats"]
    if len(native) != round(score["bars"] * beats_per_bar * beat_frames):
        raise ValueError(f"Source audio and score have different lengths: {source}")
    source_layer = band_limit(native, config["cutoffs"])
    lead, tension, drums = (np.zeros_like(source_layer) for _ in range(3))

    def play(layer, beat, note, length, gain, voice, pan=0):
        signal = synth(note, length, voice) * gain
        stereo = np.sqrt(np.array([1 - pan, 1 + pan]) / 2)
        put(layer, round(beat * beat_frames), signal[:, None] * stereo)

    def strike(beat, kind, gain):
        at = round(beat * beat_frames)
        put(drums, at, percussion[kind] * gain)

    # Double the map's recorded theme with lower voices at the original onsets.
    for event in score["events"]:
        if event["role"] not in {"melody-A", "melody-B"}:
            continue
        note = event["note"]
        if note >= 65:
            note -= 12
        play(lead, event["beat"], note, event["beats"], event["gain"], config["lead"], -.15)

    for i, bar in enumerate(score["bar_plan"]):
        beat = bar["beat"]
        chord = bar["chord"]
        root = chord[0] if chord[0] <= 43 else chord[0] - 12
        arc = config["arc"][i // 8]
        end = i % 4 == 3
        crest = arc >= 1.08
        play(tension, beat, root, beats_per_bar - .10, .091 * arc, "strings", -.14)
        play(tension, beat, root + 7, beats_per_bar - .24, .048 * arc, "horn", .24)
        if i % 8 >= 2 or crest:
            for j, offset in enumerate(config["roll"]):
                pitch = (root + 12, root + 7, chord[2], root + 7)[j % 4]
                accent = 1 if offset in config["drums"] else .68
                play(tension, beat + offset, pitch, .18, .088 * arc * accent,
                     config["pulse"], -.32 if j % 2 == 0 else .32)
        for j, offset in enumerate(config["drums"]):
            if not j or i % 4 or crest:
                strike(beat + offset, "answer" if j else "downbeat", arc * (.49 if j else 1))

        # Bring in the boss's four-note horn contour as a low answer at cadences.
        # Starting on the current map chord keeps the underlying theme in tune.
        if end and (i % 8 == 7 or crest):
            spacing = .375 if beats_per_bar == 3 else .5
            start = beat + beats_per_bar - 4 * spacing
            for j, interval in enumerate(motif):
                play(tension, start + j * spacing, root + 12 + interval, spacing * .78,
                     .078 * arc, "horn", .18)
            strike(beat + beats_per_bar - .5, "fill", .41 * arc)
        if crest and i % 2:
            strike(beat + beats_per_bar - .75, "snare", .28 * arc)

    lead = with_room(lead, ((.043, .10), (.137, .12), (.312, .09), (.571, .05)))
    tension = with_room(tension, ((.061, .15), (.163, .10), (.297, .08), (.509, .04)))
    drums = with_room(drums, ((.053, .10), (.193, .07), (.327, .04)))
    layers = [layer * (target / rms(layer)) for layer, target in zip(
        (source_layer, lead, tension, drums), config["levels"], strict=True)]
    # Leave peak headroom while preserving the quieter and more intense phrases.
    mix = np.tanh(np.sum(layers, axis=0) / .77) * .77
    mix -= mix.mean(axis=0)
    encoded = np.rint(mix * 32767).astype("<i2")
    return encoded, layers, native


def verify(encoded, layers, native):
    pcm = encoded.astype(np.float64) / 32768
    peak = float(np.max(np.abs(pcm)))
    true_peak = float(np.max(np.abs(resample_poly(np.vstack((pcm[-64:], pcm, pcm[:64])), 4, 1))))
    step = float(np.max(np.abs(pcm[0] - pcm[-1])))
    nearby = np.diff(np.vstack((pcm[-4_410:], pcm[:4_410])), axis=0)
    local_step = float(np.quantile(np.abs(nearby), .995))
    if not .20 < peak < .80 or not true_peak < .85 or not .07 < rms(pcm) < .15:
        raise ValueError("Render is unexpectedly quiet, loud or clipped")
    if step >= max(.002, local_step) or step >= .02:
        raise ValueError(f"Unusually large sample discontinuity at loop: {step}")
    if any(rms(layer) < .024 for layer in layers):
        raise ValueError("A required mix layer is missing or too quiet")

    def low_ratio(audio):
        low = band_limit(audio, (35, 180))
        return db(rms(low) / rms(audio))

    old_low, new_low = low_ratio(native), low_ratio(pcm)
    if new_low - old_low < 2:
        raise ValueError("Low end failed the intended change from the map source")
    return {
        "frames": len(pcm), "peak_dbfs": db(peak), "true_peak_dbtp": db(true_peak),
        "rms_dbfs": db(rms(pcm)), "source_rms_dbfs": db(rms(native)),
        "low_band_change_db": round(new_low - old_low, 2),
        "loop_step_dbfs": db(step), "nearby_sample_step_p995_dbfs": db(local_step),
        "clipped_samples": int(np.count_nonzero(np.abs(pcm) >= 32767 / 32768)),
        "layer_rms_dbfs": dict(zip(("original_map_pcm", "map_melody_double", "tension_score", "original_boss_percussion"),
                                   (db(rms(layer)) for layer in layers), strict=True)),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--td-audio", type=Path, default=ROOT.parent / "throne-defense/assets/audio")
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    if args.output_dir.exists() and any(args.output_dir.iterdir()):
        parser.error("--output-dir must be new or empty")
    for path, expected in TD_SOURCES.items():
        check_hash(args.td_audio / path, expected)
    map_manifest = json.loads((MAP_AUDIO / "manifest.json").read_text())
    scores = json.loads((args.td_audio / "map-themes-v2/scores.json").read_text())["tracks"]
    synth = runpy.run_path(str(args.td_audio / "map-chapters-v1/generate-map-bgm.py"))["synth"]
    percussion, motif, reconstruction_error = boss_material(args.td_audio)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    result = {"task": TASK, "format": "44.1 kHz stereo 16-bit PCM WAV",
              "boss_source": {"title": "Throne Under Siege", "asset_id": BOSS_ASSET_ID,
                              "max_reconstruction_error_pcm_steps": reconstruction_error},
              "td_source_sha256": TD_SOURCES, "tracks": []}
    for track in map_manifest["tracks"]:
        theme = track["td_theme"]
        score, config = scores[theme], ARRANGEMENTS[theme]
        synth.cache_clear()
        synth.__wrapped__.__globals__["BEAT"] = 60 / score["bpm"]
        encoded, layers, native = arrange(track, score, config, synth, percussion, motif)
        metrics = verify(encoded, layers, native)
        output = args.output_dir / config["file"]
        with wave.open(str(output), "wb") as wav:
            wav.setparams((2, 2, SR, len(encoded), "NONE", "not compressed"))
            wav.writeframes(encoded.tobytes())
        if not np.array_equal(read_wav(output), encoded):
            raise ValueError(f"WAV readback mismatch: {output}")
        result["tracks"].append({"map": score["map"], "title": f"{track['title']} (Siege Mix)",
                                 "source_map_asset_id": track["asset_id"], "source_map_file": track["file"],
                                 "source_map_sha256": track["sha256"], "file": output.name,
                                 "sha256": sha256(output), "seconds": len(encoded) / SR,
                                 "bpm": score["bpm"], "meter": score["meter"], **metrics})
        print(f"{score['map']}: {len(encoded) / SR:.2f}s, {metrics['true_peak_dbtp']:.2f} dBTP, "
              f"{metrics['rms_dbfs']:.2f} dBFS RMS, +{metrics['low_band_change_db']:.2f} dB low-band share")
    (args.output_dir / "manifest.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
