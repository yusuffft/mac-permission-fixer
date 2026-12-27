#!/usr/bin/env python3
"""Creates the app's sound effects in Resources/Sounds. Only needed if you want to change them.
Needs numpy and scipy. Everything is generated here, so there are no licences to track."""
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

RATE = 44100
OUT = Path(__file__).parent / "Sounds"
rng = np.random.default_rng(3)


def time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds, low, high):
    band = butter(2, [low, high], "band", fs=RATE, output="sos")
    return sosfilt(band, rng.standard_normal(int(seconds * RATE)))


def tone(t, hz, decay):
    return np.sin(2 * np.pi * hz * t) * np.exp(-t * decay)


def switch(hz):
    t = time(0.12)
    return noise(0.12, 1800, 7000) * np.exp(-t * 190) * 1.1 + tone(t, hz, 60) * 0.6 + tone(t, 150, 45) * 0.6


def stamp():
    t = time(0.4)
    body = np.tanh(2 * (tone(t, 98, 13) + 0.7 * tone(t, 104, 13) + 0.35 * tone(t, 147, 13)))
    return body * 0.7 + noise(0.4, 400, 1600) * np.exp(-t * 60) * 0.4


def tick(hz):
    t = time(0.16)
    return tone(t, hz, 42) + 0.3 * tone(t, hz * 2.76, 80)


def sweep():
    seconds, bands = 0.7, 24
    t = time(seconds)
    out = np.zeros_like(t)
    position = t / seconds * bands
    for i in range(bands):
        centre = 300 * 20 ** ((i + 0.5) / bands)
        out += noise(seconds, centre * 0.6, centre * 1.6) * np.clip(1 - np.abs(position - i - 0.5), 0, 1)
    return out * np.sin(np.pi * t / seconds) ** 1.5


def success():
    t = time(1.8)
    out = np.zeros_like(t)
    for i, hz in enumerate((523.25, 659.25, 783.99, 1046.5)):  # C major, one note after another
        start = int(i * 0.075 * RATE)
        s = t[: len(t) - start]
        out[start:] += (tone(s, hz, 3.4) + 0.35 * tone(s, hz * 2.76, 9) + 0.2 * tone(s, hz * 2, 4)) * np.minimum(1, s * 400)
    return out


SOUNDS = {
    "switch-on": (switch(520), 0.5),
    "switch-off": (switch(330), 0.45),
    "press": (switch(420), 0.3),
    "stamp": (stamp(), 0.55),
    "tick": (tick(784), 0.22),
    "sweep": (sweep(), 0.16),
    "success": (success(), 0.4),
}

OUT.mkdir(exist_ok=True)
for name, (samples, level) in SOUNDS.items():
    fade = np.minimum(1, np.arange(len(samples))[::-1] / (0.02 * RATE))  # no click at the end
    samples = samples / np.abs(samples).max() * level * fade
    wavfile.write(OUT / f"{name}.wav", RATE, (samples * 32767).astype(np.int16))
    print(f"{name}.wav  {len(samples) / RATE:.2f} s")
