"""Synthesizes engine, tire and boost sounds.  python3 tools/make_sounds.py game/sounds

Engines are built the way real ones make noise: one exhaust pulse per cylinder firing, small
differences between cylinders, separate exhaust banks, then pipe and body resonances.
Everything is filtered circularly, so the loops have no seam.
"""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 32000
out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)


def save(name, x, level=0.8):
    x = np.tanh(1.3 * x / np.abs(x).max())
    data = (x / np.abs(x).max() * level * 32767).astype("<i2")
    with wave.open(str(out / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def resonances(f, peaks):
    h = np.zeros_like(f)
    for center, width, gain in peaks:
        h += gain / np.sqrt(1 + ((f - center) / width) ** 2)
    return h


def engine(name, rpm, firing, banks, peaks, cutoff, rough, rng):
    """firing: cylinder fire times as a fraction of one cycle (two crank turns)."""
    cycle = 120.0 / rpm
    cycles = max(int(round(1.6 / cycle)), 4)
    n = int(round(cycles * cycle * RATE))
    f = np.fft.rfftfreq(n, 1 / RATE)
    gain = 1 + rng.normal(0, 0.10, len(firing))
    spectrum = np.zeros(len(f), complex)
    envelope = np.zeros(n)
    t = np.arange(n) / RATE
    for c in range(cycles):
        for k, at in enumerate(firing):
            when = (c + at) * cycle + rng.normal(0, 0.012) * cycle / len(firing)
            amp = gain[k] * (1 + rng.normal(0, 0.07))
            delay, tone = banks[k]
            spectrum += amp * np.exp(-2j * np.pi * f * (when + delay)) * (1 / (1 + (f / (cutoff * tone)) ** 2))
            since = (t - when) % (n / RATE)
            envelope += amp * np.exp(-since / (cycle / len(firing) * 0.45))
    body = np.fft.irfft(spectrum * (0.25 + resonances(f, peaks)) * (f / (f + 25)), n)
    hiss = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n) * envelope) * resonances(f, [(700, 500, 1), (2200, 1400, 0.45)]), n)
    mix = body / body.std() + rough * hiss / hiss.std()
    save(f"{name}_{rpm}", mix)


def even(n):
    return [k / n for k in range(n)]


# Cross-plane V8: evenly spaced overall but uneven on each bank, which gives the burble.
V8_LEFT = {0, 3, 5, 6}
v8_banks = [(0.0, 1.0) if k in V8_LEFT else (0.0031, 0.72) for k in range(8)]
for rpm in (800, 2200, 4600):
    seed = np.random.default_rng(rpm)
    engine("v8", rpm, even(8), v8_banks, [(85, 45, 1.6), (190, 80, 1.0), (430, 160, 0.5), (1100, 500, 0.16)], 420 + rpm * 0.13, 0.16, seed)
    engine("four", rpm, even(4), [(0.0, 1.0)] * 4, [(130, 60, 0.9), (340, 120, 1.0), (820, 260, 0.6), (1900, 700, 0.25)], 700 + rpm * 0.2, 0.12, seed)

# Electric: motor and gear whine that rides over a low hum.
n = RATE * 2
t = np.arange(n) / RATE
hum = np.random.default_rng(5).normal(0, 1, n)
hum = np.fft.irfft(np.fft.rfft(hum) * resonances(np.fft.rfftfreq(n, 1 / RATE), [(180, 90, 1), (900, 500, 0.2)]), n)
whine = sum(a * np.sin(2 * np.pi * h * t + 0.6 * np.sin(2 * np.pi * 7 * t)) for h, a in ((240, 0.5), (480, 0.35), (960, 0.4), (1440, 0.18), (2160, 0.1)))
save("electric_2200", whine + 0.25 * hum / hum.std())

# Tire squeal: narrow wavering tones plus scrubbing noise.
rng = np.random.default_rng(9)
f = np.fft.rfftfreq(n, 1 / RATE)
squeal = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n)) * resonances(f, [(870, 14, 1.0), (1120, 20, 0.7), (1740, 40, 0.35), (500, 350, 0.05)]), n)
save("skid", squeal, 0.6)

# Boost: a rush of air that rises and falls.
n = int(RATE * 1.1)
t = np.arange(n) / RATE
noise = rng.normal(0, 1, n)
f = np.fft.rfftfreq(n, 1 / RATE)
sweep = np.zeros(n)
for k in range(12):
    c = 350 * 1.24 ** k
    part = np.fft.irfft(np.fft.rfft(noise) * resonances(f, [(c, c * 0.18, 1)]) ** 2, n)
    sweep += part / part.std() * np.exp(-(((t - 0.05 - 0.028 * k) / 0.16) ** 2)) * 0.9 ** k
save("boost", sweep * np.exp(-2.2 * t) * np.minimum(t / 0.02, 1) * np.minimum((1.1 - t) / 0.2, 1), 0.75)

# Coin: two quick bell notes.
n = int(RATE * 0.55)
t = np.arange(n) / RATE
ring = np.zeros(n)
for start, pitch in ((0.0, 1318.5), (0.07, 1975.5)):
    u = np.clip(t - start, 0, None)
    for h, a in ((1, 1.0), (2.0, 0.35), (3.01, 0.18), (5.4, 0.08)):
        ring += a * np.sin(2 * np.pi * pitch * h * u) * np.exp(-u * (7 + 5 * h)) * (t >= start)
save("coin", ring * np.minimum((0.55 - t) / 0.05, 1), 0.5)

# Hit: a low thump with a rattle.
n = int(RATE * 0.5)
t = np.arange(n) / RATE
thump = np.sin(2 * np.pi * (55 * t + 60 * (1 - np.exp(-t * 18)) / 18)) * np.exp(-t * 11)
f = np.fft.rfftfreq(n, 1 / RATE)
crash = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n)) * resonances(f, [(420, 120, 1), (1300, 260, 0.6), (2900, 500, 0.3)]), n)
save("hit", thump + 0.35 * crash / crash.std() * np.exp(-t * 14) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 23 * t))), 0.8)

# Horn: the classic two-note car honk, held with a little growl.
n = int(RATE * 0.75)
t = np.arange(n) / RATE
horn = sum(np.tanh(2.5 * np.sin(2 * np.pi * p * t + 0.25 * np.sin(2 * np.pi * 31 * t))) for p in (349.2, 440.0))
save("honk", horn * np.minimum(t / 0.012, 1) * np.minimum((0.75 - t) / 0.12, 1), 0.6)

# Pop: a cork with a burst of air.
n = int(RATE * 0.3)
t = np.arange(n) / RATE
cork = np.sin(2 * np.pi * (240 * t + 900 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 26)
save("pop", cork + 0.5 * rng.normal(0, 1, n) * np.exp(-t * 55), 0.7)

# Item box: a quick rising sparkle.
n = int(RATE * 0.6)
t = np.arange(n) / RATE
spark = np.zeros(n)
for k, p in enumerate((784, 988, 1175, 1568)):
    u = np.clip(t - 0.055 * k, 0, None)
    spark += np.sin(2 * np.pi * p * u) * np.exp(-u * 11) * (u > 0)
save("box", spark * np.minimum((0.6 - t) / 0.05, 1), 0.45)

# Alert: two quick rising beeps when something is coming from behind.
n = int(RATE * 0.26)
t = np.arange(n) / RATE
beep = np.zeros(n)
for start, p in ((0.0, 880), (0.12, 1245)):
    u = t - start
    beep += np.tanh(2 * np.sin(2 * np.pi * p * u)) * (u > 0) * (u < 0.1) * np.clip(np.minimum(u, 0.1 - u) / 0.008, 0, 1)
save("alert", beep, 0.4)
