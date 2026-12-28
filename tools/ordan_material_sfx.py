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
    fast = mid = low = breath = mist = 0.0
    phase = 0.0
    for i in range(int(RATE * duration)):
        t = i / RATE
        u = t / duration
        noise = rng.uniform(-1.0, 1.0)
        fast += 0.61 * (noise - fast)
        mid += 0.23 * (noise - mid)
        low += 0.04 * (noise - low)
        # These sounds play up to twice as fast for rain and stone whistles.
        # Roll off the dry broadband noise before any cue changes its pitch.
        breath += 0.34 * (fast - breath)
        mist += 0.28 * (breath - mist)
        if stem == "steam_hiss":
            # A brief splash vents into a softer, darkening puff. Retain the
            # irregular spit pattern but keep it in the same band as the plume.
            body = 0.56 * (breath - mist) + 0.78 * (mist - low)
            spit = (breath - mist) * max(0.0, math.sin(73 * t + math.sin(81 * t))) ** 6
            value = body + 0.25 * spit * math.exp(-8 * t)
            envelope = min(1, 95 * t) * (1 - u) ** 2.3 * (1.0 + 0.07 * math.sin(32 * t))
        else:
            # Edge sweeping past the listener, a brief metal transient and two decaying modes.
            phase += math.tau * (630 + 1250 * math.exp(-12 * t)) / RATE
            edge = (math.sin(phase) + 0.36 * math.sin(phase * 2.01)) * 0.18
            tick = (breath - low + 0.13 * math.sin(math.tau * 3023 * t)) * math.exp(-78 * t)
            value = tick + 0.47 * (mist - low) + edge * math.exp(-6 * t)
            envelope = min(1, 420 * t) * (1 - u) ** 2
        data.append(value * envelope)
    # Keep headroom even when Steam Burst adds gain. The long, dense
    # plume needs a lower peak than the short blade transient.
    peak = 6300 if stem == "steam_hiss" else 11200
    gain = peak / max(map(abs, data))
    with wave.open(str(ROOT / (stem + ".wav")), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes(b"".join(struct.pack("<h", int(x * gain)) for x in data))


if __name__ == "__main__":
    render("steam_hiss", 0.66, 162)
    render("blade_air", 0.36, 127)
