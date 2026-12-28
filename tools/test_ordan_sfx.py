"""Run with python -B tools/test_ordan_sfx.py. No engine, network or playback."""
import math
import struct
import tempfile
import unittest
import wave
from pathlib import Path
from unittest import mock

import declick_grains as grains
import ordan_material_sfx as fx


def read_pcm(path, rate):
    with wave.open(str(path), "rb") as stream:
        if (stream.getnchannels(), stream.getsampwidth(), stream.getframerate()) != (1, 2, rate):
            raise ValueError(path)
        return struct.unpack(f"<{stream.getnframes()}h", stream.readframes(stream.getnframes()))


def loudest_40_ms(pcm):
    width = round(fx.RATE * 0.04)
    power = sum(sample ** 2 for sample in pcm[:width])
    peak = power
    for i in range(width, len(pcm)):
        power += pcm[i] ** 2 - pcm[i - width] ** 2
        peak = max(peak, power)
    return math.sqrt(peak / width) / 32768


class CueTest(unittest.TestCase):
    def test_material_cues(self):
        recipes = [("steam_hiss", 0.66, 162, 6300), ("blade_air", 0.36, 127, 11200)]
        with tempfile.TemporaryDirectory() as scratch:
            for name, length, seed, ceiling in recipes:
                with self.subTest(name=name):
                    path = fx.ROOT / (name + ".wav")
                    samples = read_pcm(path, fx.RATE)
                    self.assertEqual(len(samples), round(fx.RATE * length))
                    self.assertEqual((samples[0], samples[-1]), (0, 0))
                    self.assertLessEqual(max(map(abs, samples)), ceiling)
                    self.assertLess(grains.largest_step(samples), 5000)
                    self.assertTrue(0.035 < loudest_40_ms(samples) < 0.10)
                    with mock.patch.object(fx, "ROOT", Path(scratch)):
                        fx.render(name, length, seed)
                        rebuilt = read_pcm(fx.ROOT / path.name, fx.RATE)
                    self.assertEqual(len(samples), len(rebuilt))
                    self.assertLessEqual(max(abs(x - y) for x, y in zip(samples, rebuilt)), 1)

    def test_grain_edges(self):
        files = list(grains.paths(grains.ROOT))
        self.assertEqual(len(set(files)), 60)
        for path in files:
            with self.subTest(path=path.name):
                samples = read_pcm(path, 44100)
                self.assertEqual((samples[0], samples[-1]), (0, 0))
                self.assertGreater(max(map(abs, samples)), 128)
                self.assertLessEqual(grains.largest_step(samples), 10320)
                self.assertEqual(grains.soften(samples), samples)

    def test_repair_preserves_tail(self):
        abrupt = (26028, -26028) + (2100,) * 200 + (0,)
        fixed = grains.soften(abrupt)
        self.assertEqual(fixed[0], 0)
        self.assertEqual(fixed[132:], abrupt[132:])
        self.assertEqual(grains.soften(fixed), fixed)


if __name__ == "__main__":
    unittest.main()
