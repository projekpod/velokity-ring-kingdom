"""Generate the ring sounds: metal-pipe scrape for turning rings.

Usage: python3 tools/gen_ring_audio.py [out_dir]   (default: audio/)

Writes 44.1 kHz mono 16-bit WAV files:
  ring_turn.wav    one tap step: scrape that follows the turn, ends in a detent clunk
  ring_tick.wav    one detent click, played for every step while dragging
  ring_scrape.wav  seamless loop of the scrape texture, volume/pitch follow drag speed

Physical model: stick-slip friction grains (noise bursts at irregular
intervals) excite a bank of inharmonic resonators tuned like a short metal
pipe (free-bar mode ratios), plus a little broadband hiss. Deterministic
(fixed seed). Needs numpy and scipy; not used by CI.
"""
import sys
import wave
from pathlib import Path

import numpy as np
from scipy import signal

RATE = 44100
PEAK_DB = -1.0
RNG = np.random.default_rng(20261128)
PIPE_F0 = 430.0
MODES = [1.0, 2.76, 5.40, 8.93, 13.34]          # free-bar mode ratios
MODE_GAIN = [1.0, 0.8, 0.55, 0.32, 0.18]
MODE_Q = [70, 90, 110, 120, 130]


def resonate(x, f0=PIPE_F0, q_scale=1.0):
    out = np.zeros_like(x)
    for ratio, gain, q in zip(MODES, MODE_GAIN, MODE_Q):
        f = f0 * ratio
        if f >= RATE * 0.45:
            continue
        b, a = signal.iirpeak(f, q * q_scale, fs=RATE)
        out += gain * signal.lfilter(b, a, x)
    return out


def friction(seconds, grain_rate=95.0):
    """Stick-slip grains: short noise bursts at jittered intervals."""
    n = int(seconds * RATE)
    x = np.zeros(n)
    t = 0.0
    while t < seconds:
        start = int(t * RATE)
        length = int(RATE * RNG.uniform(0.0015, 0.004))
        burst = RNG.standard_normal(length) * np.hanning(length) * RNG.uniform(0.4, 1.0)
        end = min(n, start + length)
        x[start:end] += burst[: end - start]
        t += RNG.exponential(1.0 / grain_rate) + 0.002
    hiss = RNG.standard_normal(n) * 0.06
    b, a = signal.butter(2, [1500, 6000], btype="bandpass", fs=RATE)
    return x, signal.lfilter(b, a, hiss)


def scrape(seconds, grain_rate=95.0):
    grains, hiss = friction(seconds, grain_rate)
    body = resonate(grains)
    body = body / (np.abs(body).max() + 1e-9)
    hiss = hiss / (np.abs(hiss).max() + 1e-9)
    b, a = signal.butter(2, [160, 7500], btype="bandpass", fs=RATE)
    mix = signal.lfilter(b, a, body + hiss * 0.18)
    # gentle saturation: lowers crest factor so the scrape reads as loud as the UI cues
    mix = mix / (np.abs(mix).max() + 1e-9)
    return np.tanh(mix * 2.0)


def clunk(seconds=0.16, weight=1.0):
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    impulse = np.zeros(n)
    impulse[0] = 1.0
    impulse[1:40] += RNG.standard_normal(39) * np.linspace(0.6, 0, 39)
    tink = resonate(impulse, f0=PIPE_F0 * 1.12, q_scale=0.6) * np.exp(-t * 38)
    thunk = np.sin(2 * np.pi * 250 * t) * np.exp(-t * 50) * 0.55 * weight
    return tink / (np.abs(tink).max() + 1e-9) + thunk  # 250 Hz: still audible on phone speakers


def norm(x, peak_db):
    return x / (np.abs(x).max() + 1e-9) * 10 ** (peak_db / 20)


def fade(x, attack, release):
    env = np.ones_like(x)
    a, r = int(attack * RATE), int(release * RATE)
    env[:a] = np.linspace(0, 1, a) ** 1.5
    env[-r:] = np.linspace(1, 0, r) ** 1.2
    return x * env


def save(path, x):
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "audio")
    out.mkdir(parents=True, exist_ok=True)

    # Tap: 0.30 s scrape that swells then eases (matches the ring spring), then clunk.
    body = scrape(0.30, grain_rate=110)
    env = np.sin(np.linspace(0, np.pi, body.size)) ** 0.8
    turn = np.zeros(int(0.46 * RATE))
    turn[: body.size] += norm(body * env, -4)
    c = norm(clunk(), -2.5)
    at = int(0.27 * RATE)
    turn[at:at + c.size] += c[: turn.size - at]
    save(out / "ring_turn.wav", norm(fade(turn, 0.008, 0.04), PEAK_DB))

    # Drag detent: lighter click.
    save(out / "ring_tick.wav", norm(fade(clunk(0.11, weight=0.6), 0.001, 0.03), PEAK_DB))

    # Loop: 1.2 s texture, seamless by crossfading the tail into the head.
    total, xf = 1.2, 0.15
    n, k = int(total * RATE), int(xf * RATE)
    raw = scrape((n + k + 1) / RATE, grain_rate=100)
    loop = raw[:n].copy()
    ramp = np.linspace(0, 1, k)
    loop[:k] = raw[n:n + k] * (1 - ramp) + raw[:k] * ramp
    save(out / "ring_scrape.wav", norm(loop, PEAK_DB))
    for name in ("ring_turn", "ring_tick", "ring_scrape"):
        print(f"wrote {out / (name + '.wav')}")


if __name__ == "__main__":
    main()
