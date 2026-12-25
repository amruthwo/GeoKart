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
    engine("v8", rpm, even(8), v8_banks, [(85, 45, 1.6), (190, 80, 1.0), (430, 160, 0.5), (1100, 500, 0.16)], 300 + rpm * 0.07, 0.05, seed)
    engine("four", rpm, even(4), [(0.0, 1.0)] * 4, [(130, 60, 0.9), (340, 120, 0.7), (820, 260, 0.25)], 380 + rpm * 0.08, 0.04, seed)

# Electric: motor and gear whine that rides over a low hum.
n = RATE * 2
t = np.arange(n) / RATE
hum = np.random.default_rng(5).normal(0, 1, n)
hum = np.fft.irfft(np.fft.rfft(hum) * resonances(np.fft.rfftfreq(n, 1 / RATE), [(180, 90, 1), (900, 500, 0.2)]), n)
whine = sum(a * np.sin(2 * np.pi * h * t + 0.6 * np.sin(2 * np.pi * 7 * t)) for h, a in ((120, 0.6), (240, 0.5), (480, 0.2), (960, 0.07)))
save("electric_2200", whine + 0.25 * hum / hum.std())

# Tires: a soft rubbery brush, with only a hint of squeal.
rng = np.random.default_rng(9)
f = np.fft.rfftfreq(n, 1 / RATE)
squeal = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n)) * resonances(f, [(420, 160, 1.0), (640, 60, 0.35), (900, 500, 0.2)]) / (1 + (f / 1600) ** 2), n)
save("skid", squeal, 0.5)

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

# Coin: two notes on a soft music box.
def bell(p, u, fall):
    return (np.sin(2 * np.pi * p * u) + 0.22 * np.sin(2 * np.pi * 3.0 * p * u) * np.exp(-u * 14)) * np.exp(-u * fall) * np.clip(u / 0.004, 0, 1) * (u > 0)


n = int(RATE * 0.55)
t = np.arange(n) / RATE
save("coin", (bell(784.0, t, 11) + bell(1174.7, t - 0.075, 9)) * np.minimum((0.55 - t) / 0.05, 1), 0.4)

# Hit: a low thump with a rattle.
n = int(RATE * 0.5)
t = np.arange(n) / RATE
thump = np.sin(2 * np.pi * (55 * t + 60 * (1 - np.exp(-t * 18)) / 18)) * np.exp(-t * 11)
f = np.fft.rfftfreq(n, 1 / RATE)
crash = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n)) * resonances(f, [(420, 120, 1), (1300, 260, 0.6), (2900, 500, 0.3)]), n)
save("hit", thump + 0.35 * crash / crash.std() * np.exp(-t * 14) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 23 * t))), 0.8)

# Horn: a round, friendly toot.
n = int(RATE * 0.6)
t = np.arange(n) / RATE
horn = sum(np.sin(2 * np.pi * p * t) + 0.4 * np.sin(4 * np.pi * p * t) + 0.15 * np.sin(6 * np.pi * p * t) for p in (311.1, 392.0))
save("honk", horn * np.minimum(t / 0.02, 1) * np.minimum((0.6 - t) / 0.16, 1), 0.5)

# Pop: a cork with a burst of air.
n = int(RATE * 0.3)
t = np.arange(n) / RATE
cork = np.sin(2 * np.pi * (240 * t + 900 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 26)
save("pop", cork + 0.5 * rng.normal(0, 1, n) * np.exp(-t * 55), 0.7)

# Item box: a quick rising run on the same music box.
n = int(RATE * 0.6)
t = np.arange(n) / RATE
save("box", sum(bell(p, t - 0.06 * k, 12) for k, p in enumerate((523.3, 622.3, 784.0, 932.3))) * np.minimum((0.6 - t) / 0.05, 1), 0.38)

# Alert: two woody knocks when something is coming from behind.
n = int(RATE * 0.34)
t = np.arange(n) / RATE
save("alert", (bell(466.2, t, 20) + bell(698.5, t - 0.13, 18)) * np.minimum((0.34 - t) / 0.04, 1), 0.45)

# Rain: thousands of tiny drops over a soft wash.
rng = np.random.default_rng(12)
n = RATE * 5
f = np.fft.rfftfreq(n, 1 / RATE)
wash = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n)) * resonances(f, [(900, 700, 1.0), (4500, 3500, 0.5)]) * (f / (f + 300)), n)
drops = np.zeros(n)
for at in rng.integers(0, n, 2600):
    drops[at] += rng.exponential(1.0)
drops = np.fft.irfft(np.fft.rfft(drops) * resonances(f, [(2600, 300, 1.0), (5200, 600, 0.7)]), n)
save("rain", wash / wash.std() + 0.7 * drops / drops.std(), 0.5)
