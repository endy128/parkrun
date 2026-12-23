#!/usr/bin/env python3
"""Makes the game's retro sound effects in assets/ (needs numpy).

    python3 tools/generate_sounds.py
"""
import wave
from pathlib import Path

import numpy as np

ASSETS = Path(__file__).resolve().parent.parent / "assets"
RATE = 22050


def save(name, sound, volume):
    sound = np.round(sound / np.abs(sound).max() * 24) / 24  # crunchy, like an old console
    sound[-200:] *= np.linspace(1, 0, 200)  # no click at the end
    with wave.open(str(ASSETS / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((sound * volume * 32767).astype("<i2").tobytes())


def explosion():
    t = np.arange(int(RATE * 1.5)) / RATE
    noise = np.random.default_rng(3).uniform(-1, 1, t.size)
    rumble, level = np.zeros(t.size), 0.0
    for i, smoothing in enumerate(0.03 + 0.55 * np.exp(-t * 7)):  # gets duller as it dies away
        level += (noise[i] - level) * smoothing
        rumble[i] = level / np.sqrt(smoothing)
    thump = np.sin(2 * np.pi * (38 * t + 11 * (1 - np.exp(-t * 9))))
    save("explosion.wav", np.tanh(rumble * 1.6 * np.exp(-t * 2.8) + thump * 1.3 * np.exp(-t * 5)), 0.85)


def bone():
    notes = [(659, 0.06), (880, 0.06), (1319, 0.2)]
    parts = []
    for pitch, seconds in notes:
        t = np.arange(int(RATE * seconds)) / RATE
        parts.append(np.sign(np.sin(2 * np.pi * pitch * t)) * np.exp(-t * 9))
    save("bone.wav", np.concatenate(parts), 0.3)


if __name__ == "__main__":
    explosion()
    bone()
