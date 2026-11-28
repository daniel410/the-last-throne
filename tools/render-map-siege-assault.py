"""Rebuild the five TLT maps as boss-driven loops using both original recordings."""

import argparse
from functools import lru_cache
import json
from pathlib import Path
import runpy
import subprocess
import wave

import imageio_ffmpeg
import numpy as np
from scipy.signal import resample_poly


# Share the exact, hash-checked source decoder and loop mixing primitives with v1.
audio = runpy.run_path(str(Path(__file__).with_name("render-map-siege-mixes.py")))
ROOT, MAP_AUDIO, SR = (audio[name] for name in ("ROOT", "MAP_AUDIO", "SR"))
band_limit, db, read_wav, rms, with_room = (
    audio[name] for name in ("band_limit", "db", "read_wav", "rms", "with_room")
)
TASK = "TLT-061/062/063/064/084-MUSIC-20261128-V2"

# Drum accents are in quarter-note beats. Harmony and orchestration differ by map.
SCORES = {
    "forest": dict(file="deepwood", tempo=132, bars=48, tonic=38,
                   roots=(0, 1, -5, -1, 0, -4, 3, -5),
                   drums=(0, .75, 1.5, 2.5), motif_bars=(8, 26, 36), source_bars=(0, 16, 24)),
    "snow": dict(file="frozen-vale", tempo=128, bars=36, tonic=35,
                 roots=(0, -4, 1, -5, 0, 3, -4, -1),
                 drums=(0, 1, 2.5, 3.5), motif_bars=(8, 20, 28), source_bars=(0, 8, 16)),
    "volcano": dict(file="ember-caldera", tempo=148, bars=40, tonic=36,
                    roots=(0, -4, -1, 1, 0, 6, -5, -1),
                    drums=(0, .75, 1.5, 2.25, 3, 3.5), motif_bars=(8, 20, 32), source_bars=(0, 20, 28)),
    "cemetery": dict(file="haunted-graveyard", tempo=126, bars=44, tonic=40,
                     roots=(0, -1, -4, 1, 0, -5, -2, -1),
                     drums=(0, 1, 1.75, 2.5), motif_bars=(8, 24, 36), source_bars=(0, 8, 16)),
    "gloamwood": dict(file="gloamwood", tempo=138, bars=40, tonic=42,
                      roots=(0, 1, -2, 0, -4, 1, 6, -1),
                      drums=(0, .75, 1, 2, 2.75, 3.25), motif_bars=(8, 20, 32), source_bars=(0, 16, 24)),
}


def map_phrase(pcm, first, count, tempo_ratio):
    """Keep the recorded map phrase in key while adapting it to the new tempo."""
    fragment = pcm[first:first + round(count * tempo_ratio)]
    if tempo_ratio == 1:
        phrase = fragment.astype(np.float64) / 32768
    else:
        command = [imageio_ffmpeg.get_ffmpeg_exe(), "-hide_banner", "-loglevel", "error",
                   "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "pipe:0",
                   "-af", f"atempo={tempo_ratio:.12f}", "-f", "f32le", "pipe:1"]
        raw = subprocess.run(command, input=fragment.tobytes(), check=True, stdout=subprocess.PIPE).stdout
        phrase = np.frombuffer(raw, dtype="<f4").reshape(-1, 2).astype(np.float64)
    phrase = phrase[:count]
    phrase = band_limit(phrase, (175, 3100))
    frames = np.arange(len(phrase))
    envelope = np.minimum(frames / (.020 * SR), 1) * np.minimum((len(phrase) - frames) / (.14 * SR), 1)
    phrase *= envelope[:, None]
    return phrase * (.142 / rms(phrase))


def sample_player(samples, beat_frames):
    source_notes = {"bow": 62, "low_horn": 38, "high_horn": 62}

    @lru_cache(maxsize=768)
    def pitched(voice, note, beats):
        sample = samples[voice]
        rate = 2 ** ((note - source_notes[voice]) / 12)
        frames = min(round(beats * beat_frames), int(len(sample) / rate))
        source = np.arange(len(sample))
        read_at = np.arange(frames) * rate
        shifted = np.column_stack([np.interp(read_at, source, channel) for channel in sample.T])
        fade = min(frames // 3, round((.028 if voice == "bow" else .096) * SR))
        shifted[-fade:] *= np.linspace(1, 0, fade)[:, None]
        return shifted

    def play(layer, beat, voice, gain, pan=0, note=None, beats=None):
        sample = samples[voice] if note is None else pitched(voice, note, beats)
        stereo = np.sqrt(np.array([1 - pan, 1 + pan]))
        audio["put"](layer, round(beat * beat_frames), sample * stereo * gain)

    return play


def render(pcm, original, config, samples, motif):
    tempo, bars, meter = config["tempo"], config["bars"], original["beats"]
    beat_frames = SR * 60 / tempo
    original_beat_frames = SR * 60 / original["bpm"]
    frames = round(bars * meter * beat_frames)
    bow, brass, drums, map_audio = (np.zeros((frames, 2)) for _ in range(4))
    play = sample_player(samples, beat_frames)
    originals = {}
    for target, source in zip(config["motif_bars"], config["source_bars"], strict=True):
        start = round(target * meter * beat_frames)
        count = round((target + 2) * meter * beat_frames) - start
        phrase = map_phrase(pcm, round(source * meter * original_beat_frames), count, tempo / original["bpm"])
        audio["put"](map_audio, start, phrase)
        originals[target], originals[target + 1] = source, source + 1

    counts = {"bow_sixteenth_notes": 0, "boss_drum_and_snare_hits": 0}
    for bar in range(bars):
        beat = bar * meter
        phrase_bar = bar % 8
        root = config["tonic"] + config["roots"][phrase_bar]
        quote = bar in originals
        if quote:
            root = original["bar_plan"][originals[bar]]["chord"][0]
        # Brief mid-loop drop still keeps a sixteenth-note pulse in each beat.
        drop = bars // 2 <= bar < bars // 2 + 4 and not quote
        intensity = .78 if drop else (1.02 if bar < 8 else 1.13 if bar >= bars - 8 else 1)
        third = 3 if phrase_bar not in (3, 7) else 1
        pattern = (12, 7, 12 + third, 7, 12, 7, 18 if phrase_bar in (3, 7) else 12 + third, 7)
        for j in range(round(meter * 4)):
            if drop and j % 2:
                continue
            pitch = root + pattern[j % len(pattern)]
            if not quote and (j % 4 in (0, 2) or bar >= bars - 8):
                pitch += 12
            # Keep the attacks bright enough to carry the pulse on phone speakers.
            accent = 1 if j % 4 == 0 else .7
            level = intensity * accent * (.60 if quote else 1)
            play(bow, beat + j / 4, "bow", level, -.46 if j % 2 == 0 else .42, pitch, .29)
            counts["bow_sixteenth_notes"] += 1

        for offset in (0, meter / 2):
            play(brass, beat + offset, "low_horn", intensity * (.55 if quote else 1),
                 -.14, root, meter / 2 + .1)
            if not quote:
                play(brass, beat + offset, "low_horn", .44 * intensity, .35, root + 7, meter / 2 - .12)
        if not quote and not drop:
            spacing = meter / 4
            for j, interval in enumerate(motif):
                pitch = root + 24 + interval
                gain = .82 if phrase_bar in (0, 3, 4, 7) else .58
                play(brass, beat + spacing * (j + .16), "high_horn", gain * intensity,
                     .15 if j % 2 == 0 else -.10, pitch, spacing * .88)

        for j, offset in enumerate(config["drums"]):
            if (drop or quote) and j % 2:
                continue
            kind = "downbeat" if j == 0 or offset in (1.5, 2) else "answer"
            play(drums, beat + offset, kind, intensity * (1.05 if j == 0 else .57), -.12 if j % 2 == 0 else .18)
            counts["boss_drum_and_snare_hits"] += 1
        if not drop and not quote:
            for offset in (1.0, meter - .67):
                play(drums, beat + offset, "snare", .53 * intensity, .18)
                counts["boss_drum_and_snare_hits"] += 1
        if phrase_bar in (3, 7) and not quote:
            for offset in (.75, .5, .25):
                play(drums, beat + meter - offset, "fill", .46 * intensity, .22)
                counts["boss_drum_and_snare_hits"] += 1

    bow = with_room(band_limit(bow, (115, 4600)), ((.038, .12), (.101, .09), (.204, .07)))
    brass = with_room(band_limit(brass, (55, 3700)), ((.056, .14), (.149, .08), (.303, .07)))
    # Parallel drum bands retain impact and make the strike audible on small speakers.
    drums = band_limit(drums, (34, 6900)) + .54 * band_limit(drums, (330, 2700))
    drums = with_room(drums, ((.042, .10), (.131, .08), (.216, .04)))
    boss = sum(layer * (target / rms(layer)) for layer, target in zip(
        (bow, brass, drums), (.107, .106, .082), strict=True))
    map_audio *= min(1, rms(boss) / (3.4 * rms(map_audio)))
    summed = boss + map_audio
    master = np.tanh(summed / .81) * .81
    master -= master.mean(axis=0)
    pcm_out = np.rint(master * 32767).astype("<i2")
    opening = round(8 * SR)
    if np.any(map_audio[:opening]):
        raise ValueError("The opening must establish the boss sound before a map phrase")
    true_peak = np.max(np.abs(resample_poly(np.vstack((master[-64:], master, master[:64])), 4, 1)))
    seam = np.max(np.abs(master[0] - master[-1]))
    nearby = np.diff(np.vstack((master[-4410:], master[:4410])), axis=0)
    if not .13 < rms(master) < .24 or true_peak >= .89 or seam > max(.0015, np.quantile(np.abs(nearby), .995)):
        raise ValueError(f"Mix out of range: RMS={db(rms(master))}, peak={db(true_peak)}, seam={db(seam)}")
    if db(rms(boss) / rms(map_audio)) < 10:
        raise ValueError("The boss recording and arrangement must dominate the full loop")

    metrics = {
        "frames": frames, "seconds": frames / SR, "tempo": tempo, "meter": original["meter"],
        "rms_dbfs": db(rms(master)), "opening_8s_rms_dbfs": db(rms(master[:opening])),
        "true_peak_dbtp": db(true_peak), "loop_step_dbfs": db(seam),
        "clipped_samples": int(np.count_nonzero(np.abs(pcm_out.astype(np.int32)) == 32767)),
        "boss_to_map_rms_db": db(rms(boss) / rms(map_audio)),
        "original_map_phrase_bars": len(originals), **counts,
    }
    return pcm_out, metrics


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--td-audio", type=Path, default=ROOT.parent / "throne-defense/assets/audio")
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    if args.output_dir.exists() and any(args.output_dir.iterdir()):
        parser.error("--output-dir must be new or empty")
    paths = ("throne-under-siege.wav", "generate-boss-bgm.py", "map-themes-v2/scores.json")
    pins = {path: audio["TD_SOURCES"][path] for path in paths}
    for path, expected in pins.items():
        audio["check_hash"](args.td_audio / path, expected)
    sources = json.loads((MAP_AUDIO / "manifest.json").read_text())["tracks"]
    original_scores = json.loads((args.td_audio / paths[-1]).read_text())["tracks"]
    samples, motif, error = audio["boss_material"](args.td_audio, include_pitched=True)
    args.output_dir.mkdir(parents=True, exist_ok=True)
    manifest = {"task": TASK, "format": "44.1 kHz stereo 16-bit PCM WAV", "boss_asset_id": audio["BOSS_ASSET_ID"],
                "boss_master_reconstruction_error_pcm_steps": error, "td_source_sha256": pins, "tracks": []}
    for source in sources:
        key = source["td_theme"]
        wav = MAP_AUDIO / source["file"]
        audio["check_hash"](wav, source["sha256"])
        cfg, score = SCORES[key], original_scores[key]
        encoded, metrics = render(read_wav(wav), score, cfg, samples, motif)
        path = args.output_dir / f"{cfg['file']}-siege-assault.wav"
        with wave.open(str(path), "wb") as stream:
            stream.setparams((2, 2, SR, len(encoded), "NONE", "not compressed"))
            stream.writeframes(encoded.tobytes())
        if not np.array_equal(read_wav(path), encoded):
            raise ValueError(f"WAV readback mismatch: {path}")
        manifest["tracks"].append({"map": score["map"], "title": f"{source['title']} (Siege Assault)",
                                   "file": path.name, "sha256": audio["sha256"](path),
                                   "map_source_file": wav.name, "map_source_sha256": source["sha256"],
                                   "map_source_asset_id": source["asset_id"], **metrics})
        print(f"{score['map']}: {metrics['seconds']:.2f}s, {metrics['rms_dbfs']:.2f} dBFS RMS, "
              f"{metrics['true_peak_dbtp']:.2f} dBTP, boss/map {metrics['boss_to_map_rms_db']:.2f} dB")
    (args.output_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
