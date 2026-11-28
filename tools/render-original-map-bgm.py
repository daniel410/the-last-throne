"""Compose and render five original The Last Throne map cues from written scores."""

import argparse
from functools import lru_cache
import json
from pathlib import Path
import runpy
import wave

import numpy as np
from scipy.signal import resample_poly


audio = runpy.run_path(str(Path(__file__).with_name("render-map-siege-mixes.py")))
ROOT, MAP_AUDIO, SR = (audio[name] for name in ("ROOT", "MAP_AUDIO", "SR"))
band_limit, db, read_wav, rms, with_room = (
    audio[name] for name in ("band_limit", "db", "read_wav", "rms", "with_room")
)
TASK = "TLT-061/062/063/064/084-ORIGINAL-MUSIC-20261128"

# Each section has eight bars. Four-bar melodies get a variation on repeat.
# Notes are (quarter-beat onset, semitones above tonic, quarter-beat gate).
SCORES = {
    "forest": {
        "title": "Hounds Below the Roots", "file": "deepwood", "tempo": 144, "meter": "6/8", "beats": 3,
        "tonic": 37, "lead": "reed", "reply": "bow", "pulse": "spiccato", "grain": (1.32, .36, 510, 4200),
        "form": ("hunt", "call", "crossing", "break", "chase", "return"),
        "arc": (.99, 1.04, .91, .70, 1.17, 1.02), "drum_voice": (66, .16, (230, 377, 654), 950),
        "harmony_a": ((0, "m9"), (0, "m"), (1, "maj7"), (0, "m"), (3, "m"), (-2, "m9"), (1, "sus"), (-1, "dim")),
        "harmony_b": ((-5, "m"), (3, "maj7"), (1, "maj7"), (0, "m9"), (-3, "maj7"), (-2, "sus"), (1, "m"), (-1, "dim")),
        "theme_a": (((0, 24, .38), (.75, 31, .26), (1.5, 29, .58), (2.5, 25, .38)),
                    ((.5, 24, .28), (1, 27, .56), (2, 22, .70)),
                    ((0, 25, .46), (1, 32, .31), (1.75, 28, .29), (2.5, 25, .38)),
                    ((.25, 24, .8), (1.5, 19, .33), (2.25, 23, .44))),
        "theme_b": (((.25, 19, .61), (1.25, 26, .30), (2, 24, .79)),
                    ((0, 27, .48), (.75, 30, .28), (1.5, 34, .36), (2.25, 31, .54)),
                    ((0, 32, 1.04), (1.5, 28, .36), (2.25, 25, .49)),
                    ((.25, 27, .28), (.75, 31, .23), (1.25, 26, .42), (2, 24, .78))),
        "rhythm": ((0, 0), (.5, 2), (.75, 1), (1.5, 0), (1.75, 3), (2.25, 2), (2.75, 1)),
        "drums": ((0, "downbeat", 1), (.75, "answer", .58), (1.5, "answer", .78), (2.5, "fill", .43)),
        "mix": (.063, .047, .066, .057, .063, .015),
    },
    "gloamwood": {
        "title": "The Web Draws Tight", "file": "gloamwood", "tempo": 146, "meter": "5/4", "beats": 5,
        "tonic": 40, "lead": "pluck", "reply": "bell", "pulse": "spiccato", "grain": (5.75, .28, 980, 6450),
        "form": ("prowl", "trap", "break", "chase"),
        "arc": (.92, 1.08, .69, 1.19), "drum_voice": (76, .10, (311, 785, 1403), 2650),
        "harmony_a": ((0, "b5"), (1, "m"), (0, "m"), (6, "dim"), (-2, "m9"), (1, "maj7"), (3, "m"), (6, "dim")),
        "harmony_b": ((0, "sus"), (-1, "dim"), (3, "m9"), (1, "m"), (6, "b5"), (5, "m"), (-2, "m"), (1, "dim")),
        "theme_a": (((.5, 30, .24), (1.25, 24, .21), (2.5, 25, .44), (3.25, 34, .25), (4.5, 31, .30)),
                    ((.25, 28, .25), (1.5, 31, .30), (2, 25, .48), (3.75, 24, .20), (4.25, 18, .47)),
                    ((0, 24, .21), (.75, 27, .34), (1.75, 30, .22), (3.5, 25, .18), (4.25, 19, .40)),
                    ((.25, 34, .32), (1, 33, .32), (2.5, 30, .47), (3.25, 28, .27), (4.5, 25, .36))),
        "theme_b": (((.25, 19, .36), (1.25, 24, .24), (2.25, 31, .47), (3.75, 29, .26), (4.5, 30, .36)),
                    ((.75, 26, .28), (1.75, 23, .52), (3, 29, .25), (4, 35, .43)),
                    ((0, 30, .26), (.5, 31, .28), (1.5, 34, .66), (3, 25, .36), (4.5, 27, .29)),
                    ((.5, 25, .48), (2, 28, .30), (3.25, 30, .33), (4.25, 24, .56))),
        "rhythm": ((0, 0), (.75, 2), (1.5, 1), (2.75, 3), (3, 0), (3.5, 2), (4.5, 1), (4.75, 3)),
        "drums": ((0, "downbeat", .92), (1.5, "answer", .59), (3, "fill", .86), (4.25, "snare", .56)),
        "mix": (.068, .042, .065, .058, .061, .020),
    },
    "snow": {
        "title": "The Ice Gives Way", "file": "frozen-vale", "tempo": 116, "meter": "4/4", "beats": 4,
        "tonic": 39, "lead": "horn", "reply": "bow", "pulse": "tremolo", "grain": (9.10, .47, 660, 5050),
        "form": ("fracture", "warning", "break", "collapse"),
        "arc": (.89, 1.03, .67, 1.26), "drum_voice": (48, .24, (381, 883, 1901), 3170),
        "harmony_a": ((0, "m9"), (-3, "maj7"), (4, "m"), (-1, "dim"), (0, "m"), (-5, "m9"), (-3, "maj7"), (-1, "dim")),
        "harmony_b": ((0, "m"), (1, "sus"), (-3, "maj7"), (-1, "dim"), (-5, "m9"), (4, "m"), (1, "b5"), (-1, "dim")),
        "theme_a": (((0, 19, 1.20), (1.5, 26, .45), (2.25, 25, .42), (3, 21, .81)),
                    ((.25, 20, 1.38), (2, 17, .58), (3.25, 24, .55)),
                    ((0, 28, .75), (1.5, 23, .63), (2.75, 27, 1.01)),
                    ((.25, 29, 1.34), (1.75, 26, .52), (2.5, 23, 1.25))),
        "theme_b": (((0, 24, .49), (.75, 27, .66), (2, 34, .97), (3.25, 31, .50)),
                    ((0, 32, 1.42), (1.75, 29, .56), (2.75, 25, .99)),
                    ((.25, 28, .52), (1, 26, .41), (2, 24, .65), (3, 33, .66)),
                    ((.5, 30, 1.28), (2.25, 26, .49), (3, 22, .75))),
        "rhythm": ((0, 0), (.5, 1), (1, 2), (1.75, 1), (2, 0), (2.5, 3), (3.25, 2), (3.75, 1)),
        "drums": ((0, "downbeat", 1), (1.75, "answer", .54), (2.5, "downbeat", .67), (3.5, "snare", .40)),
        "mix": (.071, .061, .064, .061, .059, .016),
    },
    "volcano": {
        "title": "Below the Red Fault", "file": "ember-caldera", "tempo": 152, "meter": "4/4", "beats": 4,
        "tonic": 43, "lead": "brass", "reply": "reed", "pulse": "spiccato", "grain": (4.25, .30, 370, 3900),
        "form": ("forge", "pressure", "surge", "break", "eruption"),
        "arc": (1.08, 1.02, 1.15, .78, 1.23), "drum_voice": (58, .19, (167, 283, 571), 1280),
        "harmony_a": ((0, "m"), (4, "dim"), (1, "major"), (6, "b5"), (0, "m9"), (-4, "major"), (1, "major"), (-1, "dim")),
        "harmony_b": ((-5, "m"), (6, "b5"), (1, "major"), (0, "m9"), (-2, "m"), (-4, "maj7"), (4, "dim"), (-1, "dim")),
        "theme_a": (((0, 19, .38), (.75, 18, .29), (1.25, 16, .54), (2.5, 24, .41), (3.5, 25, .25)),
                    ((.25, 25, .39), (1.25, 22, .18), (1.75, 19, .25), (2.5, 16, .89)),
                    ((0, 29, .35), (.75, 25, .25), (1.75, 20, .50), (2.75, 28, .40), (3.5, 26, .30)),
                    ((.25, 24, .27), (.75, 19, .29), (1.5, 22, .56), (2.75, 18, .95))),
        "theme_b": (((0, 26, .52), (1, 31, .34), (1.75, 35, .56), (2.75, 30, .41), (3.5, 32, .24)),
                    ((0, 31, .50), (1.5, 30, .42), (2.25, 34, .58), (3.25, 27, .52)),
                    ((.25, 25, .49), (1.25, 29, .34), (2, 32, .31), (2.75, 28, .70)),
                    ((0, 31, .41), (.75, 27, .34), (2, 24, .57), (3.25, 19, .66))),
        "rhythm": ((0, 0), (.25, 1), (.75, 2), (1.25, 0), (1.5, 3), (2, 0), (2.75, 2), (3.25, 1), (3.5, 3), (3.75, 2)),
        "drums": ((0, "downbeat", 1), (.75, "answer", .65), (1.5, "snare", .60), (2, "downbeat", .8), (2.75, "answer", .72), (3.5, "fill", .59)),
        "mix": (.071, .047, .068, .062, .072, .017),
    },
    "cemetery": {
        "title": "March of the Unburied", "file": "haunted-graveyard", "tempo": 120, "meter": "3/4", "beats": 3,
        "tonic": 45, "lead": "organ", "reply": "bell", "pulse": "pluck", "grain": (6.90, .52, 430, 4800),
        "form": ("procession", "toll", "pursuit", "break", "rising"),
        "arc": (.97, .89, 1.08, .70, 1.16), "drum_voice": (52, .21, (143, 318, 702), 730),
        "harmony_a": ((0, "m"), (-2, "dim"), (-5, "m9"), (4, "dim"), (0, "m9"), (1, "major"), (-3, "m"), (-1, "dim")),
        "harmony_b": ((-3, "m"), (4, "dim"), (1, "maj7"), (-5, "m"), (-2, "dim"), (0, "m9"), (1, "major"), (-1, "dim")),
        "theme_a": (((0, 21, 1.13), (1.5, 20, .34), (2.25, 17, .58)),
                    ((0, 16, .52), (.75, 22, .50), (1.75, 19, .33), (2.5, 15, .31)),
                    ((0, 14, .82), (1.25, 21, .47), (2.25, 20, .61)),
                    ((.25, 16, .65), (1.5, 13, .29), (2, 20, .83))),
        "theme_b": (((0, 24, .47), (.75, 27, .38), (1.75, 23, .99)),
                    ((0, 22, .67), (1.25, 25, .34), (2, 28, .81)),
                    ((0, 29, .32), (.5, 25, .35), (1.5, 20, .63), (2.5, 21, .32)),
                    ((.25, 24, .81), (1.5, 19, .46), (2.25, 16, .59))),
        "rhythm": ((0, 0), (.5, 1), (1.25, 3), (1.75, 2), (2, 0), (2.5, 1)),
        "drums": ((0, "downbeat", 1), (1.25, "snare", .53), (2, "answer", .64), (2.75, "fill", .37)),
        "mix": (.066, .054, .055, .066, .060, .019),
    },
}

CHORDS = {"m": (0, 3, 7, 12), "m9": (0, 3, 7, 14), "major": (0, 4, 7, 12),
          "maj7": (0, 4, 7, 11), "b5": (0, 3, 6, 10), "dim": (0, 3, 6, 9), "sus": (0, 2, 7, 12)}


def dissolve_source(pcm, grain, seed):
    """Make a single inharmonic grain from each map recording's spectral texture."""
    start, seconds, low, high = grain
    first = round(start * SR)
    frames = round(seconds * SR)
    window = np.sin(np.pi * np.arange(frames) / frames) ** 2
    snippet = pcm[first:first + frames].astype(np.float64) / 32768
    bins = np.abs(np.fft.rfft(snippet * window[:, None], axis=0))
    # Average adjacent bins and scatter phase to dissolve the pitch and phrasing.
    bins = np.column_stack([np.convolve(channel, np.ones(19) / 19, mode="same") for channel in bins.T])
    phases = np.random.default_rng(seed).uniform(0, 2 * np.pi, bins.shape)
    noise = np.fft.irfft(bins ** .62 * np.exp(1j * phases), n=frames, axis=0)
    noise = band_limit(np.tile(noise, (3, 1)), (low, high))[frames:2 * frames]
    return noise / np.max(np.abs(noise)) * window[:, None]


def instrument_player(quarter_frames):
    @lru_cache(maxsize=640)
    def tone(voice, pitch, beats):
        sustain = beats * quarter_frames / SR
        attack, release = {"reed": (.028, .078), "bow": (.075, .12), "spiccato": (.009, .046),
                           "horn": (.053, .139), "brass": (.018, .076), "pluck": (.004, .17),
                           "bell": (.003, .28), "organ": (.024, .113), "tremolo": (.02, .071),
                           "bass": (.018, .09)}[voice]
        time = np.arange(round((sustain + release) * SR)) / SR
        frequency = 440 * 2 ** ((pitch - 69) / 12)
        radians = 2 * np.pi * frequency * time
        drift = .17 * np.sin(2 * np.pi * (4.8 + pitch % 5 * .13) * time) * (1 - np.exp(-time / .19))
        phase = radians + drift
        env = np.minimum(time / attack, 1) * np.clip((sustain + release - time) / release, 0, 1) ** 1.6
        if voice in ("bow", "spiccato", "tremolo"):
            bright = 1.74 if voice == "bow" else 1.52
            wav = sum((np.sin(phase * h + h * .32) + .42 * np.sin(radians * h * 1.003 + h * .74)) / h ** bright
                      for h in range(1, 9))
            if voice == "spiccato":
                env *= .50 + .50 * np.exp(-time / .053)
            if voice == "tremolo":
                env *= .61 + .39 * np.cos(2 * np.pi * 13.8 * time)
        elif voice in ("horn", "brass", "reed"):
            weights = {"horn": (1, .36, .26, .10, .077, .044), "brass": (1, .46, .34, .26, .18, .10),
                       "reed": (1, .21, .49, .07, .22, .04)}[voice]
            wav = sum(weight * np.sin(phase * h + h * .43) for h, weight in enumerate(weights, 1))
            env *= .72 + .28 * (1 - np.exp(-time / .09))
        elif voice in ("pluck", "bell"):
            ratios = (1, 2, 3, 4, 5) if voice == "pluck" else (1, 2.006, 2.767, 4.071, 5.348)
            decay = .14 if voice == "pluck" else .43
            wav = sum(np.sin(radians * partial + i * .62) * np.exp(-time / (decay / (1 + .32 * i))) / (i + 1) ** 1.25
                      for i, partial in enumerate(ratios))
        elif voice == "organ":
            wav = sum(weight * np.sin(radians * partial + .39 * partial)
                      for weight, partial in ((1, 1), (.24, 2), (.30, 3), (.18, 4), (.115, 6), (.10, 8)))
            wav += .21 * np.sin(radians * 2 * 1.004)
        else:
            wav = np.sin(radians) + .30 * np.sin(radians * 2 + .43) + .09 * np.sin(radians * 3 + .44)
        return (env * wav).astype(np.float32)

    def note(layer, beat, voice, pitch, gate, velocity, pan=0):
        signal = tone(voice, pitch, gate)
        stereo = np.sqrt(np.array([1 - pan, 1 + pan]) / 2)
        audio["put"](layer, round(beat * quarter_frames), signal[:, None] * stereo * velocity)

    return note


def design_drums(profile, seed):
    """Give each map its own tuned metal or wood percussion in addition to the source hits."""
    frequency, decay, resonances, noise_center = profile
    time = np.arange(round(.62 * SR)) / SR
    rng = np.random.default_rng(seed)
    attack = np.minimum(time / .003, 1)
    release = np.minimum((time[-1] - time) / .060, 1)
    voices = {}
    for label, (ratio, weight, rattle) in zip(
        ("downbeat", "answer", "fill", "snare"),
        ((1, 1, .23), (1.29, .66, .39), (1.55, .54, .52), (1.82, .13, .91)), strict=True,
    ):
        body_phase = 2 * np.pi * frequency * ratio * time + 3.8 * (1 - np.exp(-time / .027))
        body = weight * np.sin(body_phase) * np.exp(-time / decay)
        metal = sum(np.sin(2 * np.pi * partial * ratio * time) * np.exp(-time / (.095 / (i + 1))) / (i + 1)
                    for i, partial in enumerate(resonances))
        noise = rng.standard_normal((len(time), 2))
        noise = band_limit(noise, (noise_center * .52, noise_center * 1.9))
        noise *= (.35 * rattle * np.exp(-time / .034))[:, None]
        hit = (body + .26 * metal)[:, None] + noise
        hit *= (attack * release)[:, None]
        voices[label] = hit / np.max(np.abs(hit))
    return voices


def render(score, native, percussion, seed):
    meter = score["beats"]
    quarter_frames = 60 * SR / score["tempo"]
    frames = round(8 * len(score["form"]) * meter * quarter_frames)
    lead, bed, pulse, bass, drums, texture = (np.zeros((frames, 2), dtype=np.float32) for _ in score["mix"])
    note = instrument_player(quarter_frames)
    grain = dissolve_source(native, score["grain"], seed)
    new_drums = design_drums(score["drum_voice"], seed + 800)
    entries = []
    lead_notes = new_hits = boss_hits = grains = 0

    def drum(beat, voice, gain, step, source_gain=0):
        start_frame = round(beat * quarter_frames)
        pan = np.sqrt(np.array([1.13, .87]) if step % 2 == 0 else np.array([.85, 1.15]))
        audio["put"](drums, start_frame, new_drums[voice] * gain * pan)
        if source_gain:
            audio["put"](drums, start_frame, percussion[voice] * gain * source_gain * pan[::-1])
        return int(bool(source_gain))

    for section, section_name in enumerate(score["form"]):
        bridge = section_name == "break"
        reprise = section == len(score["form"]) - 1
        use_b = section in (2, 3) or reprise
        harmony = score["harmony_b" if use_b else "harmony_a"]
        theme = score["theme_b" if use_b else "theme_a"]
        entries.append({"section": section_name, "first_bar": 1 + section * 8})
        for bar, (degree, quality) in enumerate(harmony):
            start = (section * 8 + bar) * meter
            root = score["tonic"] + degree
            chord = CHORDS[quality]
            dynamic = score["arc"][section] * (1.0 + .025 * (bar % 4))
            bass_note = root - 12 if root >= 45 else root
            note(bass, start, "bass", bass_note, meter * (.74 if bridge else .39), dynamic)
            note(bass, start + meter * .5, "bass", bass_note + (7 if bar in (2, 5) else 0), meter * .32, .74 * dynamic)
            if bar in (3, 7):
                note(bass, start + meter - .38, "bass", bass_note + (1 if quality == "dim" else 7), .21, .45 * dynamic)
            for lane, chord_degree in enumerate(chord[1:]):
                instrument = "organ" if score["lead"] == "organ" and lane == 1 else "bow"
                note(bed, start + .08 * lane, instrument, root + chord_degree + (12 if lane == 2 else 0),
                     meter - .24, dynamic * (.57 if lane == 2 else 1), (-.44, .45, .22)[lane])

            for step, (offset, chord_index) in enumerate(score["rhythm"]):
                if bridge and step % 2:
                    continue
                pitch = root + 12 + chord[chord_index]
                if reprise and step % 4 == 2:
                    pitch += 12
                accent = 1.15 if step in (0, 3) else .68
                note(pulse, start + offset, score["pulse"], pitch, .28 if score["pulse"] == "tremolo" else .15,
                     dynamic * accent, -.39 if step % 2 == 0 else .40)

            phrase = theme[bar % 4]
            for step, (onset, interval, gate) in enumerate(phrase):
                if bridge and step % 2:
                    continue
                pitch = score["tonic"] + interval
                if bar >= 4 and step == len(phrase) - 1:
                    pitch += (2, -2, 3, -1)[bar % 4]
                note(lead, start + onset, score["lead"], pitch, gate, dynamic * (1 if step == 0 else .82), -.10)
                if (section or bar >= 4) and (step == 0 or reprise and step == len(phrase) - 1):
                    note(bed, start + onset + .035, score["reply"], pitch - (12 if score["reply"] == "bow" else 0),
                         gate * .8, .38 * dynamic, .37)
                lead_notes += 1

            for step, (offset, sample, strength) in enumerate(score["drums"]):
                if bridge and step in (1, 3, 5):
                    continue
                if bar % 4 == 3 and step == len(score["drums"]) - 1:
                    sample = "snare"
                source_gain = .62 if step == 0 else .39 if bar % 4 == 3 and sample == "snare" else 0
                boss_hits += drum(start + offset, sample, strength * dynamic, step, source_gain)
                new_hits += 1
            if bar in (3, 7) and not bridge:
                for step, offset in enumerate((.53, .28)):
                    boss_hits += drum(start + meter - offset, "fill", .49 * dynamic, step, .33)
                    new_hits += 1
            if bar % 2 == 0 or bar == 7:
                onset = start + (meter - .81 if bar == 7 else .33 + (bar % 4) * .17)
                audio["put"](texture, round(onset * quarter_frames), grain * (.81 + .18 * dynamic))
                grains += 1

    lead = with_room(lead, ((.043, .12), (.116, .09), (.287, .08), (.451, .045)))
    bed = with_room(band_limit(bed, (150, 4350)), ((.073, .14), (.179, .10), (.327, .09)))
    pulse = with_room(band_limit(pulse, (145, 5100)), ((.038, .12), (.078, .09), (.163, .06)))
    drums = band_limit(drums, (34, 7200)) + .46 * band_limit(drums, (290, 2600))
    drums = with_room(drums, ((.053, .12), (.124, .09), (.237, .06)))
    layers = (lead, bed, pulse, bass, drums, texture)
    mix = sum(layer * (target / rms(layer)) for layer, target in zip(layers, score["mix"], strict=True))
    mix = np.tanh(mix / .80) * .80
    mix -= mix.mean(axis=0)
    encoded = np.rint(mix * 32767).astype("<i2")
    return encoded, entries, {"new_lead_notes": lead_notes, "new_percussion_hits": new_hits,
                              "boss_percussion_hits": boss_hits, "map_texture_grains": grains}


def verify(encoded):
    mix = encoded.astype(np.float64) / 32768
    loop_window = np.vstack((mix[-4410:], mix[:4410]))
    peak = float(np.max(np.abs(resample_poly(np.vstack((mix[-64:], mix, mix[:64])), 4, 1))))
    seam = float(np.max(np.abs(mix[0] - mix[-1])))
    clipped = int(np.count_nonzero(np.abs(encoded.astype(np.int32)) >= 32767))
    if clipped or peak >= .90 or not .09 < rms(mix) < .205:
        raise ValueError(f"Render level out of range: {db(rms(mix))} dBFS, {db(peak)} dBTP")
    if seam > max(.0015, float(np.quantile(np.abs(np.diff(loop_window, axis=0)), .995))):
        raise ValueError(f"Loop discontinuity out of range: {db(seam)} dBFS")
    return {"frames": len(mix), "seconds": len(mix) / SR, "true_peak_dbtp": db(peak),
            "rms_dbfs": db(rms(mix)), "loop_step_dbfs": db(seam), "clipped_samples": clipped}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--td-audio", type=Path, default=ROOT.parent / "throne-defense/assets/audio")
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    if args.output_dir.exists() and any(args.output_dir.iterdir()):
        parser.error("--output-dir must be new or empty")
    pins = {file: audio["TD_SOURCES"][file] for file in ("throne-under-siege.wav", "generate-boss-bgm.py")}
    for file, digest in pins.items():
        audio["check_hash"](args.td_audio / file, digest)
    percussion, _, error = audio["boss_material"](args.td_audio)
    sources = json.loads((MAP_AUDIO / "manifest.json").read_text())["tracks"]
    args.output_dir.mkdir(parents=True, exist_ok=True)
    manifest = {"task": TASK, "format": "44.1 kHz stereo 16-bit PCM WAV", "boss_asset_id": audio["BOSS_ASSET_ID"],
                "td_source_sha256": pins, "boss_master_reconstruction_error_pcm_steps": error, "tracks": []}
    for seed, source in enumerate(sources, 261):
        config = SCORES[source["td_theme"]]
        original = MAP_AUDIO / source["file"]
        audio["check_hash"](original, source["sha256"])
        encoded, form, events = render(config, read_wav(original), percussion, seed)
        metrics = verify(encoded)
        path = args.output_dir / f"{config['file']}-original-bgm.wav"
        with wave.open(str(path), "wb") as stream:
            stream.setparams((2, 2, SR, len(encoded), "NONE", "not compressed"))
            stream.writeframes(encoded.tobytes())
        if not np.array_equal(read_wav(path), encoded):
            raise ValueError(f"WAV readback mismatch: {path}")
        manifest["tracks"].append({"map": source["epic"], "title": config["title"], "file": path.name,
                                   "sha256": audio["sha256"](path), "map_source_asset_id": source["asset_id"],
                                   "map_source_sha256": source["sha256"], "map_texture_slice_seconds": config["grain"][:2],
                                   "tempo": config["tempo"], "meter": config["meter"], "form": form, **events, **metrics})
        print(f"{config['title']}: {metrics['seconds']:.2f}s, {metrics['true_peak_dbtp']:.2f} dBTP, "
              f"{metrics['rms_dbfs']:.2f} dBFS RMS, {events['new_lead_notes']} lead notes")
    (args.output_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    main()
