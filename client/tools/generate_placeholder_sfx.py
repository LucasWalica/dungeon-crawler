#!/usr/bin/env python3
"""Genera efectos de sonido placeholder (WAV 16-bit mono) para el prototipo.
Los sonidos se sintetizan con matemáticas simples (senos + noise)."""

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 44100
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "sfx")


def render(freq_t, duration, gain=0.5, noise=0.0):
    """Genera samples según una función de frecuencia por tiempo."""
    n = int(SAMPLE_RATE * duration)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = freq_t(t)
        phase += 2 * math.pi * f / SAMPLE_RATE
        s = math.sin(phase)
        s = s * (1 - noise) + random.uniform(-1, 1) * noise
        env = min(1.0, t / 0.01, (duration - t) / 0.05)
        samples.append(max(-1.0, min(1.0, s * env * gain)))
    return samples


def write_wav(name, samples):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SAMPLE_RATE)
        data = b"".join(struct.pack("<h", int(s * 32767)) for s in samples)
        w.writeframes(data)
    print(f"  generado {path}")


def sweep(f0, f1, dur, gain=0.5, noise=0.0):
    return render(lambda t: f0 + (f1 - f0) * (t / dur), dur, gain, noise)


def main():
    print("Generando SFX placeholder...")
    random.seed(1)
    write_wav("attack_swing.wav", sweep(900, 200, 0.12, 0.35, 0.2))
    write_wav("hit_enemy.wav", sweep(150, 60, 0.09, 0.6, 0.4))
    write_wav("hit_player.wav", sweep(120, 50, 0.14, 0.6, 0.4))
    write_wav("dash.wav", sweep(300, 900, 0.16, 0.3, 0.15))
    write_wav("enemy_death.wav", sweep(400, 70, 0.3, 0.45, 0.35))
    coin = render(lambda t: 880 if t < 0.06 else 1320, 0.18, 0.4) + [0.0] * 2000
    write_wav("loot.wav", coin)
    heart = []
    for f in [523.25, 659.25, 783.99]:
        heart += render(lambda t, ff=f: ff, 0.09, 0.35)
    write_wav("heart.wav", heart)
    print("Listo.")


if __name__ == "__main__":
    main()