"""Write deterministic King Velokity cues with a -1 dBFS sample peak."""

from array import array
from math import exp, sin, tau
from pathlib import Path
from random import Random
import sys
import wave

RATE = 44100
PEAK_LIMIT = 10 ** (-1 / 20)


def add_note(samples, start, duration, frequency, gain=1.0):
    offset = round(start * RATE)
    for index in range(min(round(duration * RATE), len(samples) - offset)):
        t = index / RATE
        envelope = min(t / 0.012, 1.0) * exp(-t / (duration * 0.38)) * min((duration - t) / 0.043, 1.0)
        tone = (sin(tau * frequency * t) + 0.29 * sin(tau * frequency * 2 * t)
                + 0.13 * sin(tau * frequency * 3.02 * t))
        samples[offset + index] += gain * envelope * tone


def phrase(length, notes):
    samples = [0.0] * round(length * RATE)
    for start, duration, hertz, gain in notes:
        add_note(samples, start, duration, hertz, gain)
    return samples


def pop():
    rng = Random(505)
    samples = phrase(0.19, [(0, 0.16, 410, 0.63), (0.014, 0.13, 940, 0.27)])
    for index in range(round(0.055 * RATE)):
        t = index / RATE
        samples[index] += rng.uniform(-1, 1) * exp(-70 * t) * min(t / 0.004, 1.0) * 0.7
    return samples


def mrrp():
    samples = []
    phase = 0.0
    length = 0.23
    for index in range(round(length * RATE)):
        t = index / RATE
        part = t / length
        phase += tau * (173 + 112 * sin(part * 2.4) + 8 * sin(tau * 29 * t)) / RATE
        voice = sin(phase) + 0.44 * sin(2 * phase) + 0.24 * sin(3 * phase) + 0.15 * sin(5 * phase)
        envelope = min(1.0, t / 0.022, (length - t) / 0.055)
        samples.append(voice * envelope * (0.55 + 0.20 * sin(tau * 31 * t)))
    return samples


def write_cue(path, samples):
    peak = max(map(abs, samples))
    gain = PEAK_LIMIT / peak
    pcm = array("h", (round(sample * gain * 32767) for sample in samples))
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(path), "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


def main():
    audio = Path(__file__).resolve().parents[1] / "audio"
    output = Path(sys.argv[1]) if len(sys.argv) > 1 else audio
    output.mkdir(parents=True, exist_ok=True)
    cues = {
        "ring_pop": pop(),
        "ring_combo": phrase(0.25, [(0, 0.16, 523.25, 0.8), (0.07, 0.18, 783.99, 1)]),
        "level_loss": phrase(0.53, [(0, 0.25, 329.63, 1), (0.17, 0.34, 246.94, 0.92)]),
        "king_mrrp": mrrp(),
    }
    melodies = (
        (392.00, 523.25),
        (392.00, 493.88, 587.33),
        (440.00, 554.37, 659.25, 880.00),
        (523.25, 659.25, 783.99, 1046.50, 1318.51),
    )
    for tier, melody in enumerate(melodies, 1):
        notes = [(step * 0.105, 0.35, pitch, 0.72 + 0.07 * step) for step, pitch in enumerate(melody)]
        if tier >= 3:
            notes.append((0.25, 0.57, melody[0] * 0.5, 0.39))
        cues[f"win_{tier}"] = phrase(notes[-1][0] + 0.62, notes)
    for name, cue in cues.items():
        write_cue(output / f"{name}.wav", cue)


if __name__ == "__main__":
    main()
