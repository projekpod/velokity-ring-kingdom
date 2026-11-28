#!/usr/bin/env python3
"""Render Velokity's two deterministic, seamless music loops."""
from array import array
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random
import sys
import wave

RATE = 24000
PEAK = 10 ** (-6 / 20)  # music sits ~10 dB under the effects (RMS ~-23 dBFS)
BARS = 24
CHORDS = (
    (50, 54, 57, 62), (45, 52, 57, 61), (47, 54, 59, 62), (43, 50, 55, 59),
    (52, 55, 59, 64), (42, 50, 54, 57), (43, 50, 55, 62), (45, 52, 57, 61),
)


def frequency(note):
    return 440 * 2 ** ((note - 69) / 12)


def pluck(mix, start, note, velocity, length, rng):
    """Karplus–Strong string with a quiet, unpitched pick transient."""
    delay = max(2, round(RATE / frequency(note) - 0.5))
    string = [rng.uniform(-1, 1) for _ in range(delay)]
    dc = sum(string) / delay
    string = [sample - dc for sample in string]
    frames = round(RATE * length)
    total = len(mix)
    for i in range(frames):
        current = i % delay
        sample = string[current]
        string[current] = 0.496 * (sample + string[(current + 1) % delay])
        attack = min(1.0, i / 90)
        release = min(1.0, (frames - i) / (0.35 * RATE))
        mix[(start + i) % total] += sample * velocity * attack * release


def pad(mix, start, length, chord, volume, beat):
    """Layer soft harmonics with complementary envelopes between bars."""
    overlap = beat
    total = len(mix)
    voices = [(tau * frequency(note) / RATE, level)
              for note, level in zip(chord[:3], (0.47, 0.28, 0.25))]
    for i in range(-overlap, length + overlap):
        gain = 1.0
        if i < overlap:
            gain = 0.5 - 0.5 * cos(pi * (i + overlap) / (2 * overlap))
        elif i > length - overlap:
            gain = 0.5 - 0.5 * cos(pi * (length + overlap - i) / (2 * overlap))
        tone = sum(level * (sin(i * step) + 0.11 * sin(i * step * 2 + 0.33))
                   for step, level in voices)
        mix[(start + i) % total] += tone * gain * volume


def render(path, bpm, quiet):
    rng = Random(77 if quiet else 26)
    beat = RATE * 60 // bpm
    bar = beat * 4
    mix = array("f", [0.0]) * (bar * BARS)
    for index in range(BARS):
        chord = CHORDS[index % len(CHORDS)]
        start = index * bar
        pad(mix, start, bar, chord, 0.065 if quiet else 0.085, beat)
        if quiet:
            notes = [(0, chord[0], 0.17), (2.5, chord[2], 0.12)]
            if index % 4 == 2:
                notes.append((3.25, chord[3], 0.07))
        else:
            notes = [(0, chord[0], 0.33), (0.5, chord[1], 0.18),
                     (1, chord[2], 0.22), (1.5, chord[3], 0.25),
                     (2.5, chord[2], 0.20), (3, chord[1], 0.17)]
            if index % 4 in (1, 3):
                notes.append((3.5, chord[3] + 12, 0.13))
        for offset, note, velocity in notes:
            pluck(mix, start + round(offset * beat), note, velocity, 2.65 if quiet else 2.25, rng)
    gain = PEAK * 32767 / max(map(abs, mix))
    pcm = array("h", (round(sample * gain) for sample in mix))
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(path), "wb") as output:
        output.setparams((1, 2, RATE, len(pcm), "NONE", "not compressed"))
        output.writeframes(pcm.tobytes())


if __name__ == "__main__":
    folder = Path(__file__).resolve().parents[1] / "audio"
    render(folder / "music_menu.wav", 90, False)
    render(folder / "music_level.wav", 80, True)
