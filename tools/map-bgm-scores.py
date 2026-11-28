"""New orchestral scores for the five The Last Throne campaign maps."""

from dataclasses import dataclass, field


@dataclass(frozen=True)
class Note:
    instrument: str
    beat: float
    pitch: int | None
    length: float
    velocity: float


@dataclass
class Score:
    region: str
    title: str
    file: str
    bpm: int
    meter: str
    beats: float
    bars: int
    sections: tuple[tuple[int, str], ...]
    notes: list[Note] = field(default_factory=list)

    def n(self, bar, offset, voice, pitch, length, velocity):
        if not (0 <= bar < self.bars and 0 <= offset < self.beats and length > 0 and velocity > 0):
            raise ValueError((self.title, bar, offset, voice, length, velocity))
        self.notes.append(Note(voice, bar * self.beats + offset, pitch, length, velocity))

    def line(self, bar, voice, pattern, intensity=1, shift=0):
        for index, (beat, pitch, gate) in enumerate(pattern):
            self.n(bar, beat, voice, pitch + shift, gate, intensity * (1 if index == 0 else .82))

    def drums(self, bar, pattern, intensity=1):
        for where, voice, velocity in pattern:
            self.n(bar, where, voice, None, 1, intensity * velocity)


# Each voicing is bass, tenor, inner strings, outer strings. Notes are MIDI.
def strings(score, bar, chord, length, power, upper="violin", offset=0):
    voices = ("bass", "cello_bow", "viola", upper)
    for voice, note, weight in zip(voices, chord, (.88, .84, .69, .58), strict=True):
        score.n(bar, offset, voice, note, length, power * weight)


def tutti(score, bar, chord, accent, length, power):
    """Put a full orchestra accent under a written phrase."""
    _, tenor, alto, soprano = chord
    for voice, pitch, weight in (
        ("tuba", tenor - 12, .69), ("trombone", tenor, .92), ("horn", alto, .75),
        ("trumpet", soprano, .62), ("oboe", alto + 12, .53), ("bassoon", tenor, .48),
        ("cello_short", tenor, .79), ("violin_short", soprano + 12, .76),
    ):
        score.n(bar, accent, voice, pitch, length, weight * power)


def deepwood():
    cue = Score("Deepwood", "The Hunt Wakes", "deepwood", 168, "12/8", 6, 28,
                ((0, "Scent"), (4, "Pursuit"), (12, "Canopy closes"), (16, "Break the line"), (24, "Turn")))
    chase = ((41, 53, 56, 60), (42, 54, 57, 61), (39, 51, 55, 58), (41, 53, 56, 60),
             (37, 53, 56, 61), (40, 52, 55, 61), (42, 54, 57, 63), (36, 52, 55, 58))
    opening = (
        ((0, 60, .56), (1, 58, .34), (1.5, 56, .83), (3, 54, .94), (4.5, 57, .42), (5.25, 55, .49)),
        ((0, 53, 1.22), (1.5, 56, .75), (3, 61, .90), (4.5, 60, .45), (5.25, 56, .46)),
        ((.5, 58, .67), (2, 62, .40), (2.75, 63, .72), (4, 57, .60), (5.25, 54, .46)),
        ((0, 56, .83), (1.5, 52, .54), (3, 55, .82), (4.5, 58, .42), (5.25, 53, .53)),
    )
    surge = (
        ((0, 53, .9), (1.5, 60, .46), (2.5, 65, .36), (3, 63, .84), (4.5, 59, .64), (5.5, 61, .35)),
        ((0, 66, .53), (1, 63, .26), (1.5, 57, .77), (3.5, 61, .57), (4.5, 56, 1.20)),
        ((0, 58, .48), (1.5, 58, .48), (3, 64, .72), (4.5, 62, .29), (5.25, 59, .60)),
        ((0, 55, .76), (1.5, 56, .61), (3, 60, .63), (4, 54, .33), (5, 53, .74)),
    )
    for bar in range(cue.bars):
        chord = chase[bar % len(chase)]
        shadow = 12 <= bar < 16
        full = 4 <= bar < 12 or 16 <= bar < 24
        power = .67 if shadow else 1.12 if bar in range(20, 24) else .96
        strings(cue, bar, chord, 5.45, power * (.72 if full else .88), "high_tremolo" if shadow else "violin")
        footfalls = (0, .5, 1, 1.5, 2.5, 3, 3.5, 4.5, 5, 5.5) if not shadow else (0, 1.5, 3, 4.5)
        for index, beat in enumerate(footfalls):
            cue.n(bar, beat, "cello_short", chord[1] + (0, 0, 7, 3, 1)[index % 5], .31, power * (.95 if beat % 1.5 == 0 else .56))
        if not shadow:
            phrase = (opening if bar < 16 else surge)[bar % 4]
            cue.line(bar, "bassoon" if bar < 16 else "horn", phrase, power * .92)
            if full:
                cue.line(bar, "oboe", phrase[2:], power * .59, 12)
                for beat, pitch in ((.75, chord[3]), (2.25, chord[2] + 12), (3.75, chord[3] + 12), (5.25, chord[2] + 12)):
                    cue.n(bar, beat, "violin_short", pitch, .32, power * .74)
        cue.drums(bar, ((0, "war_drum", .95), (1, "wood", .55), (2.5, "wood", .53), (3, "bass_drum", .70),
                        (4.5, "war_drum", .63), (5.5, "wood", .44)) if not shadow else ((0, "war_drum", .75), (4.5, "wood", .49)), power)
        if full or bar == 0:
            tutti(cue, bar, chord, 0, .61, power * (.86 if bar == 0 else 1))
        if full and bar % 2:
            tutti(cue, bar, chord, 4.5, .55, power * .88)
        if bar in (4, 16, 20, 24):
            cue.drums(bar, ((0, "cymbals", .74), (2.75, "snare", .65), (5.5, "snare", .75)), power)
    return cue


def gloamwood():
    cue = Score("Gloamwood", "A Net of Knives", "gloamwood", 148, "7/8", 3.5, 44,
                ((0, "Stalk"), (8, "The trap"), (20, "Stillness"), (28, "Unravel"), (40, "Recoil")))
    bass_line = (40, 41, 38, 40, 46, 43, 39, 41, 40, 45, 42)
    shard = (
        ((.5, 66, .21), (1, 64, .25), (1.75, 61, .32), (2.5, 65, .33), (3, 60, .26)),
        ((0, 68, .31), (.75, 65, .30), (1.25, 60, .22), (2.25, 62, .32), (3.25, 66, .18)),
        ((.25, 64, .20), (.75, 59, .33), (1.5, 63, .25), (2.25, 67, .31), (3, 58, .32)),
        ((0, 65, .27), (.75, 63, .20), (1.25, 59, .32), (2, 61, .40), (2.75, 64, .42)),
    )
    for bar in range(cue.bars):
        root = bass_line[bar % len(bass_line)]
        chord = (root, root + 12, root + (15 if bar % 2 else 13), root + (18 if bar % 4 < 2 else 19))
        empty = 20 <= bar < 28
        full = 8 <= bar < 20 or 28 <= bar < 40
        power = .68 if empty else 1.1 if bar >= 32 and full else .94
        strings(cue, bar, chord, 3.22, power * .76, "high_tremolo")
        hits = (0, .5, .75, 1.5, 2, 2.5, 3.25) if not empty else (0, 1.5, 2.5)
        for i, at in enumerate(hits):
            note = (chord[1], chord[1] + 6, chord[2], chord[3], chord[1] + 1)[i % 5]
            cue.n(bar, at, "viola_pizz", note, .22, (.94 if i % 3 == 0 else .66) * power)
            if full and i % 2 == 0:
                cue.n(bar, at + .02, "cello_short", note - 12, .22, power * .75)
        if not empty:
            phrase = shard[(bar + (1 if bar >= 28 else 0)) % 4]
            cue.line(bar, "violin_short" if full else "viola_pizz", phrase, power)
            cue.line(bar, "oboe" if full else "bassoon", phrase[1::2], power * .65, -12)
        cue.drums(bar, ((0, "bass_drum", .83), (1, "wood", .48), (2, "war_drum", .80), (2.75, "anvil", .45)) if not empty
                  else ((0, "wood", .63), (2, "war_drum", .53)), power)
        if full:
            tutti(cue, bar, chord, 2 if bar % 2 else 0, .39, power * .82)
            cue.drums(bar, ((1.25, "snare", .54), (3.25, "snare", .58)), power)
        elif bar == 0:
            tutti(cue, bar, chord, 0, .48, power * .77)
        if bar in (8, 28, 36, 40):
            cue.drums(bar, ((0, "gong", .70), (2, "cymbals", .56)), power)
    return cue


def frozen_vale():
    cue = Score("Frozen Vale", "Whiteout Warning", "frozen-vale", 126, "4/4", 4, 36,
                ((0, "Warning"), (8, "Whiteout"), (16, "The ice waits"), (24, "Collapse"), (32, "Last signal")))
    ice = ((39, 51, 54, 63), (35, 47, 54, 62), (40, 52, 55, 59), (36, 48, 54, 63),
           (37, 49, 53, 61), (39, 51, 58, 66), (38, 50, 53, 59), (34, 50, 53, 62))
    horn = (
        ((0, 58, 1.12), (1.5, 63, .77), (2.5, 62, .61), (3.5, 54, .31)),
        ((0, 57, 1.55), (2, 54, .58), (3, 59, .79)),
        ((.5, 62, .60), (1.5, 66, .63), (2.25, 65, .44), (3, 58, .85)),
        ((0, 56, .91), (1.25, 61, .64), (2.5, 60, .67), (3.5, 55, .31)),
    )
    for bar in range(cue.bars):
        chord = ice[bar % len(ice)]
        quiet = 16 <= bar < 24
        full = 8 <= bar < 16 or 24 <= bar < 32
        power = .62 if quiet else 1.19 if 24 <= bar < 32 else .94
        strings(cue, bar, chord, 3.78, power, "high_tremolo")
        cue.n(bar, .5, "low_tremolo", chord[1] + 12, 3.11, .77 * power)
        cue.n(bar, 0, "tuba", chord[0] - (12 if chord[0] > 36 else 0), 1.47 if full else 2.88, .84 * power)
        strikes = (0, .5, 1.25, 2, 2.5, 3, 3.5) if full else (0, 1.5, 2.75)
        for index, beat in enumerate(strikes):
            cue.n(bar, beat, "cello_short", chord[index % 3] + (12 if index % 3 == 0 else 0), .27, power * (.91 if index in (0, 3) else .66))
        phrase = horn[(bar + (2 if bar >= 24 else 0)) % 4]
        cue.line(bar, "horn" if not quiet else "oboe", phrase, 1.12 * power)
        if full:
            cue.line(bar, "violin", phrase, power * .68, 12)
            cue.line(bar, "bassoon", phrase[1:], power * .63, -12)
            tutti(cue, bar, chord, 0, .85, power)
            if bar % 2:
                tutti(cue, bar, chord, 2.5, .64, power * .86)
        elif bar == 0:
            tutti(cue, bar, chord, 0, 1.1, .83)
        cue.drums(bar, ((0, "timpani", .92), (1.75, "war_drum", .66), (2.5, "bass_drum", .87), (3.5, "snare", .48)) if full
                  else ((0, "timpani", .78), (2.75, "bass_drum", .62)), power)
        if bar in (8, 24, 28, 32):
            cue.drums(bar, ((0, "gong", .72), (0, "cymbals", .70)), power)
    return cue


def ember_caldera():
    cue = Score("Ember Caldera", "Furnace Gate", "ember-caldera", 156, "4/4", 4, 40,
                ((0, "Ignition"), (8, "Hammer line"), (16, "Forge drive"), (24, "Pressure lock"), (32, "Gatefall")))
    forge = ((36, 48, 55, 60), (37, 49, 53, 61), (43, 55, 58, 62), (35, 47, 53, 59),
             (36, 48, 51, 60), (39, 51, 57, 63), (42, 54, 57, 61), (35, 50, 53, 59))
    call = (
        ((0, 55, .52), (.75, 55, .26), (1.25, 61, .40), (2, 58, .62), (3.25, 52, .35)),
        ((0, 53, .51), (1, 61, .39), (1.75, 59, .30), (2.5, 57, .65), (3.5, 54, .31)),
        ((0, 58, .53), (.75, 60, .34), (1.5, 65, .35), (2.25, 62, .62), (3.25, 55, .51)),
        ((0, 57, .36), (.5, 61, .36), (1.25, 55, .42), (2.5, 53, .42), (3.5, 47, .32)),
    )
    for bar in range(cue.bars):
        chord = forge[bar % len(forge)]
        bridge = 24 <= bar < 32
        full = 8 <= bar < 24 or bar >= 32
        power = .72 if bridge else 1.17 if bar >= 32 else 1.01
        strings(cue, bar, chord, 3.45, power * .75, "high_tremolo" if bridge else "violin")
        steps = (0, .25, .75, 1, 1.5, 1.75, 2.25, 2.5, 3, 3.25, 3.75) if not bridge else (0, .75, 2, 2.75)
        for i, beat in enumerate(steps):
            pitch = chord[1] + (0, 0, 6, 0, 7, 3, 0, 12)[i % 8]
            cue.n(bar, beat, "cello_short", pitch, .22, power * (1 if i % 3 == 0 else .63))
            if full and i % 2 == 0:
                cue.n(bar, beat + .015, "violin_short", pitch + (24 if bar >= 32 else 12), .19, .77 * power)
        phrase = call[(bar + (1 if 16 <= bar < 24 else 0)) % 4]
        cue.line(bar, "tuba" if bridge else "trombone", phrase, power, -12 if bridge else 0)
        if full:
            cue.line(bar, "trumpet", phrase[2:], .78 * power, 12)
            cue.line(bar, "bassoon", ((.5, chord[1], .4), (1.5, chord[2], .42), (3, chord[3] - 12, .55)), .65 * power)
            tutti(cue, bar, chord, 0, .49, power)
            tutti(cue, bar, chord, 2.75 if bar % 2 else 2, .43, power * .81)
        elif bar in (0, 2):
            tutti(cue, bar, chord, 0, .56, .97 if bar == 0 else .80)
        cue.drums(bar, ((0, "war_drum", .94), (.75, "anvil", .57), (1.5, "snare", .69), (2, "bass_drum", .91),
                        (2.75, "anvil", .66), (3.25, "war_drum", .6), (3.75, "snare", .63)) if not bridge
                  else ((0, "bass_drum", .84), (1.5, "anvil", .76), (3, "timpani", .64)), power)
        if bar in (8, 16, 23, 32, 36):
            cue.drums(bar, ((0, "cymbals", .80), (3.5, "gong", .61)), power)
    return cue


def graveyard():
    cue = Score("Haunted Graveyard", "The Bell Calls Below", "haunted-graveyard", 126, "3/4", 3, 44,
                ((0, "Bell tower"), (8, "Procession"), (20, "Crypt"), (28, "The dead advance"), (40, "Buried light")))
    graves = ((33, 45, 52, 60), (34, 46, 53, 61), (31, 43, 49, 58), (36, 48, 51, 57),
              (38, 50, 53, 62), (35, 47, 50, 58), (33, 45, 52, 60), (40, 52, 56, 62))
    march = (
        ((0, 57, .85), (1.25, 54, .41), (2, 52, .74)),
        ((0, 53, .53), (.75, 58, .37), (1.5, 55, .58), (2.5, 51, .35)),
        ((0, 52, .72), (1, 48, .49), (1.75, 49, .33), (2.25, 55, .64)),
        ((.25, 56, .82), (1.5, 50, .53), (2.25, 57, .53)),
    )
    for bar in range(cue.bars):
        chord = graves[bar % len(graves)]
        hollow = 20 <= bar < 28
        full = 8 <= bar < 20 or 28 <= bar < 40
        power = .63 if hollow else 1.10 if bar >= 28 and full else .94
        strings(cue, bar, chord, 2.69, power * .86, "high_tremolo")
        cue.n(bar, 0, "organ", chord[0], 2.68, .91 * power)
        cue.n(bar, 0, "organ", chord[2], 2.68, .55 * power)
        hits = (0, .5, 1.5, 2.25, 2.75) if not hollow else (0, 1.75)
        for index, at in enumerate(hits):
            pitch = chord[1] + (0, 7, 3, 0, 1)[index % 5]
            cue.n(bar, at, "cello_short" if full else "viola_pizz", pitch, .24, power * (.83 if index == 0 else .65))
        phrase = march[(bar + (2 if bar >= 28 else 0)) % 4]
        cue.line(bar, "organ" if not full else "horn", phrase, power)
        cue.line(bar, "oboe" if full else "bassoon", phrase[1:], power * .58, 12 if full else 0)
        if full:
            tutti(cue, bar, chord, 0, .74, power)
            cue.line(bar, "violin", phrase, .78 * power, 12)
            if bar % 2 == 0:
                tutti(cue, bar, chord, 2.25, .49, .85 * power)
        elif bar == 0:
            tutti(cue, bar, chord, 0, .87, .77)
        cue.drums(bar, ((0, "war_drum", .86), (1.25, "snare", .56), (2, "timpani", .61)) if not hollow
                  else ((0, "bass_drum", .77),), power)
        if bar in (0, 8, 16, 20, 28, 32, 36, 40):
            cue.drums(bar, ((0, "bell", .89),), power)
        if bar in (8, 28, 36):
            cue.drums(bar, ((0, "cymbals", .67),), power)
    return cue


COMPOSERS = (deepwood, gloamwood, frozen_vale, ember_caldera, graveyard)
