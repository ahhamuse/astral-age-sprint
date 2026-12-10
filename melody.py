#!/usr/bin/env python3
"""Original gentle pentatonic pluck melody for Astral Age (stdlib only).

Slow plucked line (sine/triangle partials, exponential decay + echo) that
follows the pad's four chords: Cmaj9 -> Am9 -> Fmaj9 -> Gsus. One note every
1.85 s, quiet enough to sit under the pads. No samples, no downloads.
Usage: python3 melody.py [out.wav]   (default: /tmp/melody.wav)
"""
import math
import struct
import sys
import wave

SR = 48000
DUR = 61.0

# (name, Hz) pentatonic notes per chord window, 8 notes each.
NOTES = [
    # Cmaj9  (0 - 15.25 s)
    ("E4", 329.63), ("G4", 392.00), ("A4", 440.00), ("C5", 523.25),
    ("A4", 440.00), ("G4", 392.00), ("E4", 329.63), ("D4", 293.66),
    # Am9  (15.25 - 30.5 s)
    ("A4", 440.00), ("C5", 523.25), ("E5", 659.25), ("D5", 587.33),
    ("C5", 523.25), ("A4", 440.00), ("G4", 392.00), ("E4", 329.63),
    # Fmaj9  (30.5 - 45.75 s)
    ("F4", 349.23), ("A4", 440.00), ("C5", 523.25), ("F5", 698.46),
    ("E5", 659.25), ("C5", 523.25), ("A4", 440.00), ("G4", 392.00),
    # Gsus  (45.75 - 61 s)
    ("G4", 392.00), ("A4", 440.00), ("D5", 587.33), ("G5", 783.99),
    ("D5", 587.33), ("A4", 440.00), ("G4", 392.00), ("E4", 329.63),
]

START = 1.0      # first note at 1 s (after the opening fade-in)
SPACING = 1.85   # seconds between notes
PEAK = 0.20      # melody track peak (sits under the pads)
TAU = 0.50       # pluck decay time constant (s)
NOTE_LEN = 2.6   # rendered window per note incl. echo tail (s)
ECHO = ((0.30, 0.30), (0.60, 0.12))  # (delay s, gain) echo taps


def pluck(freq, n):
    """One plucked note: 3 partials, exp decay, soft attack."""
    out = [0.0] * n
    w1 = 2.0 * math.pi * freq
    w2 = 2.0 * w1
    w3 = 3.0 * w1
    for i in range(n):
        t = i / SR
        env = math.exp(-t / TAU) * min(1.0, t / 0.008)
        out[i] = env * (math.sin(w1 * t) + 0.4 * math.sin(w2 * t)
                        + 0.18 * math.sin(w3 * t))
    return out


def main():
    out_path = sys.argv[1] if len(sys.argv) > 1 else "/tmp/melody.wav"
    total = int(DUR * SR)
    mix = [0.0] * total
    for k, (_name, freq) in enumerate(NOTES):
        t0 = START + k * SPACING
        start = int(t0 * SR)
        note = pluck(freq, int(NOTE_LEN * SR))
        # dry + echo taps
        for delay, gain in ((0.0, 1.0),) + ECHO:
            off = start + int(delay * SR)
            for i, v in enumerate(note):
                j = off + i
                if j < total:
                    mix[j] += gain * v
    # gentle global fade in/out so nothing pops
    for i in range(total):
        t = i / SR
        f = 1.0
        if t < 2.0:
            f = t / 2.0
        elif t > DUR - 3.0:
            f = max(0.0, (DUR - t) / 3.0)
        mix[i] *= f
    # scale so the track peaks at PEAK
    peak = max(abs(v) for v in mix) or 1.0
    scale = PEAK / peak
    frames = b"".join(
        struct.pack("<h", max(-32767, min(32767, int(v * scale * 32767))))
        for v in mix)
    with wave.open(out_path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(frames)
    print(f"wrote {out_path}: {len(NOTES)} notes, peak {PEAK:.2f}, {DUR:.0f}s")


if __name__ == "__main__":
    main()
