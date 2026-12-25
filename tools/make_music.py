"""Composes and renders the lo-fi soundtrack.  python3 tools/make_music.py game/music

Two original 32-bar tunes, each played at five tempos. The game hops between tempos on a bar line,
so the music can speed up without rising in pitch. Faster versions also have busier drums.
Everything wraps around the end, so the loops have no seam. Needs numpy, scipy and ffmpeg.
"""
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt, sosfiltfilt

RATE = 32000
TEMPOS = (74, 80, 86, 92, 98)
BARS = 32

# Chords: bass note, then the notes of the electric piano.
CHORDS = {
    "Ab": (44, (60, 63, 67, 70)), "Gm": (43, (58, 62, 65, 70)), "Fm": (41, (56, 60, 63, 67)), "Bb": (46, (56, 60, 62, 67)),
    "Eb": (39, (58, 62, 65, 67)), "Cm": (36, (58, 62, 63, 67)),
    "Dm": (38, (53, 57, 60, 64)), "BbM": (46, (50, 57, 60, 65)), "Gm9": (43, (53, 57, 58, 62)), "A7": (45, (55, 58, 61, 64)),
    "C9": (36, (52, 58, 62, 64)), "Am": (45, (55, 60, 64, 67)), "F": (41, (52, 57, 60, 64)),
}
# Melodies: bar -> [(sixteenth, note, length in sixteenths)]
DAY_A = {0: [(4, 75, 2), (6, 77, 2), (8, 79, 5)], 1: [(2, 77, 2), (4, 74, 3), (8, 70, 6)], 2: [(6, 72, 2), (8, 75, 4), (13, 72, 3)], 3: [(2, 74, 8)],
         4: [(4, 79, 2), (6, 82, 2), (8, 79, 4), (13, 77, 2)], 5: [(0, 75, 6), (8, 74, 2), (10, 72, 5)], 6: [(4, 68, 2), (6, 72, 2), (8, 75, 3), (12, 79, 4)], 7: [(2, 77, 9)]}
DAY_B = {0: [(0, 84, 5), (6, 82, 2), (8, 79, 6)], 1: [(4, 82, 3), (8, 77, 6)], 2: [(0, 79, 4), (6, 75, 2), (8, 74, 6)], 3: [(6, 72, 2), (8, 68, 6)],
         4: [(0, 70, 3), (4, 74, 3), (8, 77, 6)], 5: [(2, 79, 2), (4, 75, 3), (8, 72, 6)], 6: [(0, 74, 3), (4, 77, 3), (8, 80, 3), (12, 79, 4)], 7: [(0, 74, 10)]}
NIGHT_A = {0: [(2, 81, 3), (6, 79, 2), (8, 76, 6)], 1: [(4, 77, 2), (6, 74, 6)], 2: [(2, 70, 2), (4, 74, 2), (8, 77, 5), (14, 76, 2)], 3: [(0, 73, 9)],
           4: [(2, 81, 3), (6, 84, 2), (8, 81, 6)], 5: [(4, 79, 2), (6, 77, 5), (12, 74, 3)], 6: [(2, 82, 3), (6, 81, 2), (8, 77, 6)], 7: [(2, 76, 3), (6, 73, 7)]}
NIGHT_B = {0: [(0, 77, 6), (8, 81, 6)], 1: [(0, 79, 6), (8, 76, 6)], 2: [(4, 72, 3), (8, 79, 6)], 3: [(0, 77, 3), (4, 76, 3), (8, 74, 6)],
           4: [(0, 82, 6), (8, 81, 3), (12, 77, 3)], 5: [(0, 79, 3), (4, 76, 9)], 6: [(2, 81, 3), (6, 79, 2), (8, 76, 6)], 7: [(0, 73, 3), (4, 76, 3), (8, 79, 6)]}
TUNES = {
    "day": (["Ab", "Gm", "Fm", "Bb", "Eb", "Cm", "Fm", "Bb"], ["Ab", "Gm", "Cm", "Fm", "Gm", "Ab", "Bb", "Bb"], DAY_A, DAY_B),
    "night": (["Dm", "BbM", "Gm9", "A7"] * 2, ["BbM", "C9", "Am", "Dm", "Gm9", "C9", "F", "A7"], NIGHT_A, NIGHT_B),
}


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def passed(x, kind, *edges):
    return sosfilt(butter(2, edges if len(edges) > 1 else edges[0], kind, fs=RATE, output="sos"), x)


def fade(n, attack, release):
    t = np.arange(n) / RATE
    return np.minimum(t / attack, 1) * np.clip((n / RATE - t) / release, 0, 1)


def piano(note, seconds, force):
    """Electric piano: a soft tone whose bell-like edge fades quickly."""
    n = int((seconds + 0.35) * RATE)
    t = np.arange(n) / RATE
    f = hz(note)
    edge = (0.5 + 0.9 * force) * np.exp(-t * 3.2)
    x = np.sin(2 * np.pi * f * t + edge * np.sin(2 * np.pi * f * 1.001 * t))
    x += 0.10 * force * np.sin(2 * np.pi * f * 7.0 * t) * np.exp(-t * 16)
    x += 0.4 * np.sin(2 * np.pi * f * 1.004 * t + 0.4 * edge)
    return x * np.exp(-t * (0.7 + (note - 50) * 0.02)) * fade(n, 0.006, 0.32) * force


def lead(note, seconds, force):
    """A mellow, breathy whistle with a late vibrato."""
    n = int((seconds + 0.25) * RATE)
    t = np.arange(n) / RATE
    f = hz(note)
    sway = 0.10 * np.clip(t - 0.2, 0, 0.4) * np.sin(2 * np.pi * 5.0 * t)
    x = np.sin(2 * np.pi * f * t + sway * 6) + 0.16 * np.sin(4 * np.pi * f * t + sway * 12) + 0.05 * np.sin(6 * np.pi * f * t)
    return x * np.exp(-t * 1.1) * fade(n, 0.03, 0.24) * force


def bass(note, seconds, force):
    n = int((seconds + 0.06) * RATE)
    t = np.arange(n) / RATE
    f = hz(note)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) * np.exp(-t * 5) + 0.12 * np.sin(6 * np.pi * f * t) * np.exp(-t * 9)
    return np.tanh(1.2 * x) * np.exp(-t * 1.2) * fade(n, 0.008, 0.06) * force


def drums(rng):
    t = np.arange(int(0.4 * RATE)) / RATE
    noise = rng.normal(0, 1, len(t))
    kick = np.sin(2 * np.pi * (48 * t + 70 * (1 - np.exp(-t * 32)) / 32)) * np.exp(-t * 11) * np.minimum(t / 0.002, 1)
    snare = 0.55 * passed(noise, "bandpass", 900, 4200) * np.exp(-t * 19) + 0.5 * np.sin(2 * np.pi * 185 * t) * np.exp(-t * 26)
    hat = passed(noise, "highpass", 6500) * np.exp(-t * 62)
    shaker = passed(noise, "bandpass", 4200, 8000) * np.exp(-(((t - 0.03) / 0.02) ** 2))
    return {"kick": np.tanh(1.5 * kick), "snare": snare, "hat": hat, "shaker": shaker}


def render(job):
    name, bpm, folder = job
    level = TEMPOS.index(bpm)
    rng = np.random.default_rng(17 if name == "day" else 23)
    step = 60 / bpm / 4
    total = int(round(BARS * 16 * step * RATE))
    tracks = {k: np.zeros((2, total)) for k in ("keys", "lead", "bass", "drums")}

    def put(track, x, at, gain=1.0, pan=0.0):
        i = (int(round(at * RATE)) + np.arange(len(x))) % total
        np.add.at(tracks[track][0], i, x * gain * np.sqrt((1 - pan) / 2))
        np.add.at(tracks[track][1], i, x * gain * np.sqrt((1 + pan) / 2))

    def when(bar, s):
        # Every second sixteenth comes late: that's the swing.
        return (bar * 16 + s + (0.24 if s % 2 else 0.0)) * step

    kit = drums(rng)
    part_a, part_b, tune_a, tune_b = TUNES[name]
    kicks = []
    for bar in range(BARS):
        section, spot = divmod(bar, 8)
        root, voicing = CHORDS[(part_b if section == 2 else part_a)[spot]]
        # Chords: one long, one short push, rolled slightly like a hand would.
        for s, long, force in ((0, 9, 0.8), (10, 4, 0.5)) if bar % 2 == 0 else ((0, 6, 0.75), (7, 8, 0.55)):
            for k, note in enumerate(voicing):
                put("keys", piano(note, long * step, force * rng.uniform(0.85, 1.0)), when(bar, s) + 0.011 * k + rng.uniform(0, 0.006), 0.20, -0.3 + 0.2 * k)
        line = [(0, root, 6), (7, root, 2), (10, root + 7 if root < 42 else root - 5, 4)]
        if level >= 2:
            line.append((14, root + 12 if root < 40 else root, 2))
        for s, note, long in line:
            put("bass", bass(note, long * step * 0.92, 0.9 if s == 0 else 0.7), when(bar, s), 0.42)
        # The opening leaves room before the melody comes in.
        melody = {0: {} if spot < 4 else tune_a, 1: tune_a, 2: tune_b, 3: tune_a}[section].get(spot, [])
        for s, note, long in melody:
            lift = 0
            put("lead", lead(note + lift, long * step, rng.uniform(0.8, 1.0)), when(bar, s) + rng.uniform(0.0, 0.012), 0.12, 0.15)
            if section == 3:
                put("lead", piano(note - 12, long * step, 0.6), when(bar, s), 0.10, -0.25)
        beat = [0, 10] if bar % 2 == 0 else [0, 7, 10]
        if level >= 3:
            beat.append(14 if bar % 2 else 3)
        for s in beat:
            kicks.append(when(bar, s))
            put("drums", kit["kick"], when(bar, s), 0.62 if s == 0 else 0.5)
        for s in (4, 12) + ((15,) if spot == 7 else ()):
            put("drums", kit["snare"], when(bar, s) + 0.008, 0.34 if s != 15 else 0.18, 0.05)
        for s in range(0, 16, 1 if level >= 2 else 2):
            put("drums", kit["hat"], when(bar, s), (0.085 if s % 4 == 2 else 0.055 if s % 2 == 0 else 0.03) * rng.uniform(0.8, 1.1), 0.25)
        if level >= 1:
            for s in range(0, 16, 2 if level < 4 else 1):
                put("drums", kit["shaker"], when(bar, s), 0.035, -0.4)
    t = np.arange(total) / RATE
    # The kick nudges everything else down for a moment.
    duck = np.ones(total)
    for k in kicks:
        i = (int(k * RATE) + np.arange(int(0.24 * RATE))) % total
        duck[i] = np.minimum(duck[i], 1 - 0.32 * np.exp(-np.arange(len(i)) / RATE / 0.07))
    sway = 0.12 * np.sin(2 * np.pi * np.round(1.6 * total / RATE) * np.arange(total) / total)
    tracks["keys"] = tracks["keys"] * np.stack([1 + sway, 1 - sway])
    # A dab of room on the melody, wrapped around the loop.
    for gap, gain in ((3 * step, 0.28), (6 * step, 0.13)):
        tracks["lead"] = tracks["lead"] + gain * np.roll(tracks["lead"][::-1], int(gap * RATE), axis=1)
    mix = (tracks["keys"] + tracks["lead"]) * duck + tracks["bass"] * (0.4 + 0.6 * duck) + tracks["drums"]
    # Worn tape: a slow wobble in pitch, saturation and dull highs.
    turn = 2 * np.pi * np.arange(total) / total
    wobble = 16 * np.sin(turn * np.round(0.55 * total / RATE)) + 1.6 * np.sin(turn * np.round(5.5 * total / RATE))
    at = np.arange(total) + wobble
    mix = np.stack([np.interp(at, np.arange(total), side, period=total) for side in mix])
    mix = np.tanh(1.35 * mix / np.percentile(np.abs(mix), 99.7)) * 0.7
    pad = RATE // 2
    soft = butter(2, 7200, "lowpass", fs=RATE, output="sos")
    low = butter(2, 32, "highpass", fs=RATE, output="sos")
    mix = np.concatenate([mix[:, -pad:], mix, mix[:, :pad]], axis=1)
    mix = sosfiltfilt(low, sosfiltfilt(soft, mix, axis=1), axis=1)[:, pad:-pad]
    # Dust on the record.
    pops = np.zeros(total)
    spots = rng.integers(0, total, int(total / RATE * 5))
    pops[spots] = rng.normal(0, 1, len(spots)) * rng.uniform(0.2, 1, len(spots)) ** 3
    dust = passed(pops, "bandpass", 900, 5000) * 0.10 + passed(rng.normal(0, 1, total), "bandpass", 400, 3500) * 0.0016
    mix = mix + dust
    mix *= 0.105 / np.sqrt(np.mean(mix ** 2))
    peak = np.abs(mix).max()
    mix = np.where(np.abs(mix) > 0.6, np.sign(mix) * (0.6 + 0.35 * np.tanh((np.abs(mix) - 0.6) / 0.35)), mix)
    raw = (mix.T * 32767).astype("<i2").tobytes()
    path = Path(folder) / f"lofi_{name}_{bpm}.ogg"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "1", str(path)], input=raw, check=True)
    return f"{path.name}: {total / RATE:.2f} s, peak {peak:.2f}, {path.stat().st_size // 1024} KB"


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(5) as pool:
        for line in pool.map(render, [(name, bpm, str(out)) for name in TUNES for bpm in TEMPOS]):
            print(line)
