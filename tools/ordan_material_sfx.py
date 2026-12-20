"""Build the two original Ordan material cues at 48 kHz using filtered noise and damped partials."""
from pathlib import Path
import math
import random
import struct
import wave

RATE = 48000
ROOT = Path(__file__).resolve().parents[1] / "art" / "audio" / "sfx"


def render(stem, duration, seed):
    rng = random.Random(seed)
    data = []
    fast = mid = low = 0.0
    phase = 0.0
    for i in range(int(RATE * duration)):
        t = i / RATE
        u = t / duration
        noise = rng.uniform(-1.0, 1.0)
        fast += 0.61 * (noise - fast)
        mid += 0.23 * (noise - mid)
        low += 0.04 * (noise - low)
        if stem == "steam_hiss":
            # Surface quench, a sharp spit followed by escaping vapour.
            body = 0.65 * (fast - mid) + 0.36 * (mid - low)
            spit = (noise - mid) * max(0.0, math.sin(73 * t + math.sin(81 * t))) ** 6
            value = body + 0.20 * spit * math.exp(-8 * t)
            envelope = min(1, 140 * t) * (1 - u) ** 1.7 * (1.0 + 0.07 * math.sin(32 * t))
        else:
            # Edge sweeping past the listener, a brief metal transient and two decaying modes.
            phase += math.tau * (630 + 1250 * math.exp(-12 * t)) / RATE
            edge = (math.sin(phase) + 0.36 * math.sin(phase * 2.01)) * 0.18
            tick = (fast - low + 0.3 * math.sin(math.tau * 4703 * t)) * math.exp(-78 * t)
            value = tick + 0.52 * (mid - low) + edge * math.exp(-6 * t)
            envelope = min(1, 420 * t) * (1 - u) ** 2
        data.append(value * envelope)
    gain = 21600 / max(map(abs, data))
    with wave.open(str(ROOT / (stem + ".wav")), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes(b"".join(struct.pack("<h", int(x * gain)) for x in data))


if __name__ == "__main__":
    render("steam_hiss", 0.66, 162)
    render("blade_air", 0.36, 127)
