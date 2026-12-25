"""Composes and renders the upbeat radio stations.  python3 tools/make_radio.py game/music [station...]

Like make_music.py: original 32-bar tunes at five tempos each, looping without a seam.
TURBO is electro funk, PIXEL is chiptune and SURF is guitar rock. Needs numpy, scipy and ffmpeg.
"""
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, sosfiltfilt

from make_music import BARS, RATE, fade, hz, passed

TEMPOS = {"turbo": (112, 118, 124, 130, 136), "pixel": (126, 134, 142, 150, 158), "surf": (140, 148, 156, 164, 172)}

# Sections are 8 bars: chords as (bass note, stab notes), then melodies as bar: [(sixteenth, note, length)].
Em, G, A, C, D, Bm = (40, (59, 62, 64, 67)), (43, (59, 62, 67, 71)), (45, (57, 61, 64, 67)), (36, (60, 64, 67, 71)), (38, (57, 62, 66, 69)), (47, (59, 62, 66, 69))
Am, F, Dm, E7 = (45, (57, 60, 64, 67)), (41, (57, 60, 65, 69)), (38, (57, 62, 65, 69)), (40, (56, 59, 62, 64))
CC, GG, AA, FF = (36, (60, 64, 67, 72)), (43, (59, 62, 67, 71)), (45, (57, 60, 64, 69)), (41, (57, 60, 65, 69))
TUNES = {
    ("turbo", "day"): ([Em, Em, G, A, Em, Em, C, D], [C, D, Em, G, C, D, Bm, Bm],
        {0: [(0, 76, 2), (3, 79, 2), (6, 76, 1), (8, 74, 2), (11, 76, 3)], 1: [(4, 71, 2), (6, 74, 2), (8, 76, 4)], 2: [(0, 79, 2), (3, 83, 2), (6, 79, 1), (8, 78, 2), (11, 74, 3)], 3: [(4, 73, 2), (6, 76, 2), (8, 81, 5)],
         4: [(0, 76, 2), (3, 79, 2), (6, 76, 1), (8, 74, 2), (11, 76, 3)], 5: [(4, 71, 2), (6, 74, 2), (8, 76, 4)], 6: [(0, 84, 3), (4, 83, 2), (6, 79, 2), (8, 76, 4)], 7: [(0, 78, 3), (4, 81, 3), (8, 86, 6)]},
        {0: [(0, 79, 6), (8, 76, 4), (12, 79, 4)], 1: [(0, 81, 6), (8, 78, 6)], 2: [(0, 83, 6), (8, 79, 4), (12, 83, 3)], 3: [(0, 86, 8)], 4: [(0, 84, 6), (8, 83, 3), (12, 79, 3)], 5: [(0, 81, 6), (8, 86, 6)], 6: [(0, 83, 3), (4, 81, 3), (8, 78, 3), (12, 74, 3)], 7: [(0, 71, 3), (4, 74, 3), (8, 78, 6)]}),
    ("turbo", "night"): ([Am, Am, F, G, Am, Am, Dm, E7], [F, G, Am, Am, F, G, E7, E7],
        {0: [(2, 81, 2), (6, 79, 2), (8, 76, 3), (12, 74, 2)], 1: [(0, 72, 2), (3, 74, 2), (6, 76, 5)], 2: [(2, 77, 2), (6, 76, 2), (8, 72, 3), (12, 69, 2)], 3: [(0, 71, 2), (3, 74, 2), (6, 79, 6)],
         4: [(2, 81, 2), (6, 84, 2), (8, 81, 3), (12, 79, 2)], 5: [(0, 76, 2), (3, 79, 2), (6, 81, 6)], 6: [(0, 77, 3), (4, 81, 3), (8, 86, 5)], 7: [(0, 83, 3), (4, 80, 3), (8, 76, 6)]},
        {0: [(0, 84, 8), (10, 81, 4)], 1: [(0, 83, 8), (10, 79, 4)], 2: [(0, 81, 6), (8, 84, 3), (12, 88, 3)], 3: [(0, 88, 8)], 4: [(0, 89, 6), (8, 88, 3), (12, 84, 3)], 5: [(0, 86, 6), (8, 83, 6)], 6: [(0, 80, 3), (4, 83, 3), (8, 86, 3), (12, 83, 3)], 7: [(0, 88, 10)]}),
    ("pixel", "day"): ([CC, GG, AA, FF, CC, GG, FF, GG], [FF, GG, CC, AA, FF, GG, CC, GG],
        {0: [(0, 76, 2), (2, 79, 2), (4, 84, 4), (8, 83, 2), (10, 84, 2), (12, 79, 4)], 1: [(0, 74, 2), (2, 79, 2), (4, 83, 4), (8, 81, 2), (10, 79, 6)], 2: [(0, 72, 2), (2, 76, 2), (4, 81, 4), (8, 79, 2), (10, 81, 2), (12, 76, 4)], 3: [(0, 77, 4), (4, 76, 4), (8, 72, 6)],
         4: [(0, 76, 2), (2, 79, 2), (4, 84, 4), (8, 86, 2), (10, 88, 6)], 5: [(0, 86, 4), (4, 83, 4), (8, 79, 6)], 6: [(0, 81, 3), (3, 84, 3), (6, 89, 2), (8, 88, 4), (12, 84, 4)], 7: [(0, 86, 4), (4, 83, 2), (6, 86, 8)]},
        {0: [(0, 81, 6), (6, 84, 2), (8, 89, 8)], 1: [(0, 88, 4), (4, 86, 4), (8, 83, 6)], 2: [(0, 84, 6), (6, 79, 2), (8, 76, 6)], 3: [(0, 81, 4), (4, 84, 4), (8, 88, 6)], 4: [(0, 89, 6), (6, 88, 2), (8, 84, 8)], 5: [(0, 86, 4), (4, 83, 4), (8, 79, 4), (12, 83, 4)], 6: [(0, 84, 12)], 7: [(0, 79, 2), (2, 81, 2), (4, 83, 2), (6, 86, 2), (8, 91, 6)]}),
    ("pixel", "night"): ([AA, FF, CC, GG, AA, FF, Dm, E7], [FF, GG, AA, AA, FF, GG, E7, E7],
        {0: [(0, 81, 3), (3, 84, 3), (6, 88, 6), (12, 86, 2), (14, 84, 2)], 1: [(0, 81, 6), (8, 77, 2), (10, 81, 2), (12, 84, 4)], 2: [(0, 79, 3), (3, 84, 3), (6, 88, 6), (12, 86, 4)], 3: [(0, 83, 8), (8, 79, 6)],
         4: [(0, 81, 3), (3, 84, 3), (6, 88, 6), (12, 91, 4)], 5: [(0, 89, 6), (8, 84, 6)], 6: [(0, 86, 3), (3, 84, 3), (6, 81, 2), (8, 77, 6)], 7: [(0, 80, 4), (4, 83, 4), (8, 88, 7)]},
        {0: [(0, 84, 4), (4, 81, 4), (8, 84, 4), (12, 89, 4)], 1: [(0, 86, 4), (4, 83, 4), (8, 86, 4), (12, 91, 4)], 2: [(0, 88, 12)], 3: [(0, 84, 2), (2, 83, 2), (4, 81, 2), (6, 76, 8)], 4: [(0, 84, 4), (4, 81, 4), (8, 89, 7)], 5: [(0, 91, 6), (8, 86, 6)], 6: [(0, 88, 3), (3, 86, 3), (6, 83, 2), (8, 80, 6)], 7: [(0, 76, 2), (2, 80, 2), (4, 83, 2), (6, 86, 2), (8, 88, 7)]}),
    ("surf", "day"): ([(45, (57, 61, 64, 69))] * 2 + [(38, (57, 62, 66, 69)), (45, (57, 61, 64, 69)), (45, (57, 61, 64, 69)), (42, (57, 61, 66, 69)), (38, (57, 62, 66, 69)), (40, (56, 59, 64, 68))],
        [(38, (57, 62, 66, 69)), (38, (57, 62, 66, 69)), (45, (57, 61, 64, 69)), (45, (57, 61, 64, 69)), (47, (54, 59, 62, 66)), (47, (54, 59, 62, 66)), (40, (56, 59, 64, 68)), (40, (56, 59, 64, 68))],
        {0: [(0, 69, 2), (2, 73, 2), (4, 76, 4), (8, 78, 2), (10, 76, 4)], 1: [(0, 73, 2), (2, 76, 2), (4, 81, 8)], 2: [(0, 78, 2), (2, 81, 2), (4, 86, 4), (8, 85, 2), (10, 81, 4)], 3: [(0, 78, 2), (2, 76, 10)],
         4: [(0, 69, 2), (2, 73, 2), (4, 76, 4), (8, 78, 2), (10, 81, 4)], 5: [(0, 85, 4), (4, 81, 4), (8, 78, 6)], 6: [(0, 74, 2), (2, 78, 2), (4, 81, 4), (8, 78, 4), (12, 74, 4)], 7: [(0, 76, 2), (2, 80, 2), (4, 83, 2), (6, 80, 2), (8, 76, 6)]},
        {0: [(0, 78, 6), (6, 81, 2), (8, 86, 8)], 1: [(0, 85, 4), (4, 83, 4), (8, 81, 6)], 2: [(0, 76, 6), (6, 81, 2), (8, 85, 8)], 3: [(0, 83, 4), (4, 81, 4), (8, 76, 6)], 4: [(0, 74, 4), (4, 78, 4), (8, 83, 8)], 5: [(0, 81, 4), (4, 78, 10)], 6: [(0, 80, 2), (2, 83, 2), (4, 88, 10)], 7: [(0, 86, 2), (2, 83, 2), (4, 80, 2), (6, 76, 2), (8, 71, 4), (12, 68, 4)]}),
    ("surf", "night"): ([Em, Em, (41, (57, 60, 65, 69)), Em, Em, Em, (45, (57, 60, 64, 69)), (47, (54, 59, 63, 66))], [(45, (57, 60, 64, 69))] * 2 + [Em, Em, (36, (60, 64, 67, 72)), (38, (57, 62, 66, 69)), (47, (54, 59, 63, 66)), (47, (54, 59, 63, 66))],
        {0: [(0, 64, 2), (2, 65, 2), (4, 68, 4), (8, 69, 2), (10, 68, 4)], 1: [(0, 71, 6), (8, 69, 2), (10, 68, 2), (12, 65, 4)], 2: [(0, 65, 2), (2, 69, 2), (4, 72, 6), (12, 71, 4)], 3: [(0, 69, 2), (2, 68, 2), (4, 65, 2), (6, 64, 8)],
         4: [(0, 76, 2), (2, 77, 2), (4, 80, 4), (8, 81, 2), (10, 80, 4)], 5: [(0, 83, 6), (8, 81, 2), (10, 80, 2), (12, 77, 4)], 6: [(0, 76, 4), (4, 72, 4), (8, 69, 6)], 7: [(0, 71, 2), (2, 75, 2), (4, 78, 10)]},
        {0: [(0, 81, 6), (6, 79, 2), (8, 76, 6)], 1: [(0, 72, 4), (4, 76, 4), (8, 81, 6)], 2: [(0, 79, 6), (6, 78, 2), (8, 76, 6)], 3: [(0, 71, 4), (4, 76, 10)], 4: [(0, 79, 4), (4, 76, 4), (8, 84, 6)], 5: [(0, 81, 4), (4, 78, 4), (8, 86, 6)], 6: [(0, 83, 3), (3, 81, 3), (6, 78, 2), (8, 75, 6)], 7: [(0, 71, 2), (2, 75, 2), (4, 78, 2), (6, 81, 2), (8, 83, 6)]}),
}
# In E phrygian dominant, the surf night chords borrow a major third.
Em_dom = (40, (59, 62, 64, 68))


def wave(f, t, shape, bright=1.0):
    """Saws and pulses added up from harmonics, so nothing squeals."""
    x = np.zeros(len(t))
    for k in range(1, max(2, int(min(9000, 1200 + 9000 * bright) / f))):
        if shape == "saw":
            gain = 1 / k
        else:
            gain = np.sin(np.pi * k * shape) / k * 1.3
        x += gain * np.sin(2 * np.pi * f * k * t)
    return x * 0.6


def slap(note, seconds, force):
    n = int((seconds + 0.05) * RATE)
    t = np.arange(n) / RATE
    x = wave(hz(note), t, "saw", 0.25) + 0.8 * np.sin(2 * np.pi * hz(note) * t)
    x += wave(hz(note), t, "saw", 0.8) * np.exp(-t * 26) * 0.7
    return np.tanh(1.3 * x) * np.exp(-t * 3.0) * fade(n, 0.003, 0.04) * force


def stab(notes, seconds, force):
    n = int((seconds + 0.08) * RATE)
    t = np.arange(n) / RATE
    x = sum(wave(hz(k) * d, t, "saw", 0.5) for k in notes for d in (0.997, 1.003))
    return x * np.exp(-t * 7) * fade(n, 0.004, 0.07) * force / len(notes)


def brass(note, seconds, force):
    n = int((seconds + 0.12) * RATE)
    t = np.arange(n) / RATE
    bend = 1 - 0.03 * np.exp(-t * 40)
    at = np.cumsum(bend * (1 + 0.004 * np.sin(2 * np.pi * 5.6 * t) * np.clip(t * 4 - 0.6, 0, 1))) / RATE
    x = wave(hz(note), at, "saw", 0.55) + 0.7 * wave(hz(note) * 1.004, at, "saw", 0.3)
    return x * (0.7 + 0.3 * np.exp(-t * 9)) * fade(n, 0.012, 0.1) * force * 0.7


def chip(note, seconds, force, duty=0.25):
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    at = t + 0.0009 * np.sin(2 * np.pi * 6 * t) / (hz(note) / 440) * np.clip(t * 5 - 0.8, 0, 1) * 0.3
    return wave(hz(note), at, duty, 0.8) * (0.55 + 0.45 * np.exp(-t * 8)) * fade(n, 0.002, 0.02) * force


def triangle(note, seconds, force):
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    x = sum((-1) ** k * np.sin(2 * np.pi * hz(note) * (2 * k + 1) * t) / (2 * k + 1) ** 2 for k in range(6))
    return x * fade(n, 0.003, 0.02) * force


def twang(note, seconds, force, rng, mute=False):
    """A plucked string, with a spring-reverb shimmer added later."""
    n = int((seconds + (0.05 if mute else 0.5)) * RATE)
    period = RATE / hz(note)
    size = int(period)
    part = period - size
    burst = np.zeros(n)
    pluck = rng.uniform(-1, 1, size)
    burst[:size] = pluck - np.roll(pluck, max(size // 6, 1))
    keep = 0.93 if mute else 0.994
    a = np.zeros(size + 3)
    a[0] = 1
    a[size:size + 3] = -keep * np.array([(1 - part) * 0.55, 0.45 + 0.1 * part, 0.45 * part]) / 1.0
    a[size:size + 3] *= 1 / max(sum(-a[size:size + 3]) / keep, 1e-6)
    x = lfilter([1], a, burst)
    return np.tanh(1.6 * x / (np.abs(x).max() + 1e-9)) * fade(n, 0.002, 0.05 if mute else 0.35) * force


def drums(station, rng):
    t = np.arange(int(0.5 * RATE)) / RATE
    noise = rng.normal(0, 1, len(t))
    kick = np.sin(2 * np.pi * (50 * t + 130 * (1 - np.exp(-t * 38)) / 38)) * np.exp(-t * 9) * np.minimum(t / 0.001, 1)
    snare = 0.6 * passed(noise, "bandpass", 1200, 8000) * np.exp(-t * 15) + 0.6 * np.sin(2 * np.pi * 200 * t) * np.exp(-t * 24)
    clap = passed(noise, "bandpass", 900, 5000) * (np.exp(-t * 16) * 0.6 + sum(np.exp(-np.abs(t - d) * 260) for d in (0.0, 0.011, 0.022)))
    hat = passed(noise, "highpass", 7000) * np.exp(-t * 70)
    ride = passed(noise, "highpass", 6000) * np.exp(-t * 11)
    crash = passed(noise, "highpass", 3500) * np.exp(-t * 5)
    tom = lambda f: np.sin(2 * np.pi * (f * t + f * 0.5 * (1 - np.exp(-t * 20)) / 20)) * np.exp(-t * 9)
    if station == "pixel":
        held = np.repeat(noise[::5], 5)[:len(t)]
        kick = np.sign(np.sin(2 * np.pi * (45 * t + 190 * (1 - np.exp(-t * 30)) / 30))) * np.exp(-t * 14) * 0.6
        kick = passed(kick, "lowpass", 2500)
        snare, hat = held * np.exp(-t * 18) * 0.6, held * np.exp(-t * 80) * 0.7
    if station == "surf":
        snare = snare + 0.3 * passed(noise, "bandpass", 1500, 6000) * np.exp(-t * 9)
    return {"kick": np.tanh(1.7 * kick), "snare": snare, "clap": clap, "hat": hat, "ride": ride, "crash": crash, "hi": tom(170), "lo": tom(110)}


def render(job):
    station, look, bpm, folder = job
    level = TEMPOS[station].index(bpm)
    rng = np.random.default_rng(sum(map(ord, station + look)))
    step = 60 / bpm / 4
    total = int(round(BARS * 16 * step * RATE))
    tracks = {k: np.zeros((2, total)) for k in ("keys", "lead", "bass", "drums")}
    swing = 0.1 if station == "turbo" else 0.0

    def put(track, x, at, gain=1.0, pan=0.0):
        i = (int(round(at * RATE)) + np.arange(len(x))) % total
        np.add.at(tracks[track][0], i, x * gain * np.sqrt((1 - pan) / 2))
        np.add.at(tracks[track][1], i, x * gain * np.sqrt((1 + pan) / 2))

    def when(bar, s):
        return (bar * 16 + s + (swing if s % 2 else 0.0)) * step

    kit = drums(station, rng)
    part_a, part_b, tune_a, tune_b = TUNES[(station, look)]
    kicks = []
    for bar in range(BARS):
        section, spot = divmod(bar, 8)
        chords = part_b if section == 2 else part_a
        root, notes = chords[spot]
        if station == "surf" and look == "night" and root == 40:
            root, notes = Em_dom
        melody = {0: {} if spot < 4 else tune_a, 1: tune_a, 2: tune_b, 3: tune_a}[section].get(spot, [])
        fill = spot == 7

        if station == "turbo":
            for s, up, long in ((0, 0, 2), (3, 0, 1), (4, 12, 1), (6, 0, 2), (8, 0, 1), (10, 12, 1), (11, 10, 1), (13, 7, 1), (14, 12, 2)) if bar % 2 == 0 else ((0, 0, 2), (2, 12, 1), (5, 0, 1), (6, 12, 1), (8, 0, 2), (11, 0, 1), (12, 12, 1), (14, 10, 1), (15, 12, 1)):
                put("bass", slap(root + up - (12 if root > 43 else 0), long * step * 0.85, 1.0 if s == 0 else 0.8), when(bar, s), 0.40)
            for s, long in ((2, 1), (6, 2), (10, 1), (13, 1)) if section != 2 else ((0, 6), (6, 6), (12, 4)):
                put("keys", stab(notes, long * step, rng.uniform(0.85, 1.0)), when(bar, s), 0.62, -0.25)
            for s, note, long in melody:
                put("lead", brass(note, long * step, 0.9), when(bar, s), 0.26, 0.12)
                if section == 3:
                    put("lead", brass(note - 12, long * step, 0.7), when(bar, s), 0.18, -0.2)
            for s in (0, 4, 8, 12):
                kicks.append(when(bar, s))
                put("drums", kit["kick"], when(bar, s), 0.62)
            for s in (4, 12):
                put("drums", kit["clap"], when(bar, s), 0.26)
                put("drums", kit["snare"], when(bar, s), 0.22)
            for s in range(0, 16, 2 if level < 2 else 1):
                put("drums", kit["ride"] if s % 4 == 2 else kit["hat"], when(bar, s), 0.10 if s % 4 == 2 else 0.07, 0.25)
        elif station == "pixel":
            for s in range(0, 16, 2):
                put("bass", triangle(root + (12 if s % 4 == 2 else 0), 1.7 * step, 0.9), when(bar, s), 0.52)
            for s in range(16):
                put("keys", chip(notes[(s * (3 if section == 2 else 1)) % 4] + (12 if s % 8 > 3 else 0), 0.9 * step, 0.8, 0.125), when(bar, s), 0.11, -0.4 if s % 2 else 0.4)
            for s, note, long in melody:
                put("lead", chip(note, long * step * 0.95, 1.0), when(bar, s), 0.24, 0.05)
                put("lead", chip(note, long * step * 0.95, 0.5), when(bar, s) + 3 * step, 0.11, -0.4)
                if section == 3:
                    third = max((k + o for k in notes for o in (0, 12) if k + o < note), default=note - 12)
                    put("lead", chip(third, long * step * 0.95, 0.7, 0.5), when(bar, s), 0.13, -0.15)
            for s in (0, 6, 8) if bar % 2 == 0 else (0, 3, 8, 10):
                kicks.append(when(bar, s))
                put("drums", kit["kick"], when(bar, s), 0.6)
            for s in (4, 12) + ((13, 14, 15) if fill else ()):
                put("drums", kit["snare"], when(bar, s), 0.34 if s % 4 == 0 else 0.24)
            for s in range(0, 16, 2 if level < 3 else 1):
                put("drums", kit["hat"], when(bar, s), 0.12 if s % 4 == 2 else 0.07, 0.2)
        else:
            for s in range(0, 16, 2):
                put("bass", slap(root + (7 if s in (6, 14) else 0), 1.8 * step, 0.9), when(bar, s), 0.36)
            # Chugging, damped rhythm guitar under a ringing lead.
            for s in range(0, 16, 2 if section != 2 else 4):
                for k, note in enumerate(notes[:3]):
                    put("keys", twang(note, (1.5 if section != 2 else 3.5) * step, 0.8, rng, section != 2), when(bar, s) + 0.004 * k, 0.15 if s % 4 else 0.11, -0.45)
            for s, note, long in melody:
                if section == 3 and long >= 4:
                    for j in range(long):   # tremolo picking
                        put("lead", twang(note, 1.2 * step, 0.9, rng, True), when(bar, s + j), 0.36, 0.2)
                put("lead", twang(note, long * step, 1.0, rng), when(bar, s), 0.36, 0.2)
            for s in (0, 8, 10) if bar % 2 == 0 else (0, 6, 8):
                kicks.append(when(bar, s))
                put("drums", kit["kick"], when(bar, s), 0.6)
            for s in (4, 6, 12) if not fill else (4, 6):
                put("drums", kit["snare"], when(bar, s), 0.42 if s != 6 else 0.28)
            if fill:
                for j, s in enumerate(range(8, 16)):
                    put("drums", kit["snare" if j < 3 else "hi" if j < 6 else "lo"], when(bar, s), 0.4, -0.3 + 0.1 * j)
            for s in range(0, 16, 2):
                put("drums", kit["ride"] if section >= 2 or level >= 3 else kit["hat"], when(bar, s), 0.10 if s % 4 == 0 else 0.07, 0.3)
        if spot == 0:
            put("drums", kit["crash"], when(bar, 0), 0.20, -0.2)

    pump = {"turbo": 0.5, "pixel": 0.12, "surf": 0.08}[station]
    duck = np.ones(total)
    for k in kicks:
        i = (int(k * RATE) + np.arange(int(0.22 * RATE))) % total
        duck[i] = np.minimum(duck[i], 1 - pump * np.exp(-np.arange(len(i)) / RATE / 0.07))
    echoes = {"turbo": ((3 * step, 0.24), (6 * step, 0.10)), "pixel": (), "surf": ((0.037, 0.4), (0.071, 0.32), (0.113, 0.26), (0.171, 0.2), (0.257, 0.14))}[station]
    wet = tracks["lead"].copy()
    for gap, gain in echoes:
        wet += gain * np.roll(tracks["lead"][::-1], int(gap * RATE), axis=1)
    mix = (tracks["keys"] + wet) * duck + tracks["bass"] * (0.35 + 0.65 * duck) + tracks["drums"]
    # Phone speakers play little below 200 Hz, so most of the weight goes where they can.
    low = sosfiltfilt(butter(1, 240, "lowpass", fs=RATE, output="sos"), np.concatenate([mix[:, -RATE:], mix, mix[:, :RATE]], axis=1), axis=1)[:, RATE:-RATE]
    mix = mix - 0.68 * low
    mix = np.tanh(1.3 * mix / np.percentile(np.abs(mix), 99.7)) * 0.7
    pad = RATE // 2
    mix = np.concatenate([mix[:, -pad:], mix, mix[:, :pad]], axis=1)
    mix = sosfiltfilt(butter(2, 34, "highpass", fs=RATE, output="sos"), sosfiltfilt(butter(1, 12000, "lowpass", fs=RATE, output="sos"), mix, axis=1), axis=1)[:, pad:-pad]
    mix *= 0.125 / np.sqrt(np.mean(mix ** 2))
    peak = np.abs(mix).max()
    mix = np.where(np.abs(mix) > 0.6, np.sign(mix) * (0.6 + 0.35 * np.tanh((np.abs(mix) - 0.6) / 0.35)), mix)
    share = np.abs(np.fft.rfft(mix.mean(axis=0))) ** 2
    f = np.fft.rfftfreq(total, 1 / RATE)
    bands = [share[(f >= a) & (f < b)].sum() / share.sum() for a, b in ((0, 200), (200, 1000), (1000, 4000), (4000, 16000))]
    path = Path(folder) / f"{station}_{look}_{bpm}.ogg"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "1", str(path)], input=(mix.T * 32767).astype("<i2").tobytes(), check=True)
    return f"{path.name}: {total / RATE:.2f} s, peak {peak:.2f}, {path.stat().st_size // 1024} KB, low/mid/high/air " + "/".join(f"{b:.2f}" for b in bands)


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    chosen = sys.argv[2:] or list(TEMPOS)
    with ProcessPoolExecutor(5) as pool:
        for line in pool.map(render, [(s, look, bpm, str(out)) for s in chosen for look in ("day", "night") for bpm in TEMPOS[s]]):
            print(line, flush=True)
