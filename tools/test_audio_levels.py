from array import array
from math import log10
from pathlib import Path
import sys
import unittest
import wave


AUDIO = Path(__file__).resolve().parents[1] / "audio"


def levels(path):
    with wave.open(str(path), "rb") as stream:
        if stream.getsampwidth() != 2:
            raise ValueError(f"{path.name} is not 16-bit PCM")
        samples = array("h", stream.readframes(stream.getnframes()))
    if sys.byteorder != "little":
        samples.byteswap()
    full_scale = 32768
    peak = 20 * log10(max(map(abs, samples)) / full_scale)
    rms = 10 * log10(sum(sample * sample for sample in samples) / len(samples) / full_scale ** 2)
    return peak, rms


class AudioLevelsTest(unittest.TestCase):
    def test_sound_effects_peak_at_minus_one_dbfs(self):
        effects = sorted(path for path in AUDIO.glob("*.wav") if not path.name.startswith("music_"))
        self.assertEqual(len(effects), 13)
        for path in effects:
            with self.subTest(cue=path.name):
                self.assertAlmostEqual(levels(path)[0], -1.0, delta=0.01)

    def test_music_peak_and_rms(self):
        for theme in ("level", "menu"):
            with self.subTest(theme=theme):
                peak, rms = levels(AUDIO / f"music_{theme}.wav")
                self.assertAlmostEqual(peak, -6.0, delta=0.01)
                self.assertAlmostEqual(rms, -23.0, delta=1.0)
