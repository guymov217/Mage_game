"""Soften the instantaneous onsets of the 60 individual Ordan debris knocks.

Run after restoring the raw bank (introduced in 0282414b). Already treated
samples are kept byte-for-byte. The independent L1 burst mix is untouched.
"""
from pathlib import Path
import itertools
import math
import struct
import wave

ROOT = Path(__file__).resolve().parents[1] / "art" / "audio" / "sfx"
MATERIALS = ("stone", "marble", "wood", "ice", "ward")
MAX_STEP = 10320  # just below -10 dBFS between adjacent samples
MAX_FADE = 132    # 3 ms at 44.1 kHz


def paths(root):
    for mat, size, take in itertools.product(MATERIALS, "sml", range(1, 5)):
        yield root / f"chunk_{mat}_{size}_{take}.wav"


def largest_step(pcm):
    return max(abs(a - b) for a, b in zip(pcm, pcm[1:]))


def soften(pcm):
    if pcm[0] == 0 and largest_step(pcm) <= MAX_STEP:
        return pcm
    # Preserve the knock. Pick the shortest smooth onset that removes the
    # step from silence and the few sharp edges immediately after the cut.
    for n in range(28, MAX_FADE + 1, 4):
        attack = tuple(round(pcm[i] * math.sin(math.pi * i / (2 * n)) ** 2) for i in range(n))
        if largest_step(attack + pcm[n:MAX_FADE + 1]) <= MAX_STEP:
            fixed = attack + pcm[n:]
            if largest_step(fixed) > MAX_STEP:
                break
            return fixed
    raise ValueError("Impulse outside onset window. Check the raw grain.")


def main():
    ready = []
    for p in paths(ROOT):
        with wave.open(str(p), "rb") as src:
            fmt = src.getparams()
            data = src.readframes(fmt.nframes)
        if (fmt.nchannels, fmt.sampwidth, fmt.framerate, fmt.comptype) != (1, 2, 44100, "NONE"):
            raise ValueError(f"Unexpected WAV format in {p}")
        pcm = struct.unpack(f"<{fmt.nframes}h", data)
        output = soften(pcm)
        if output != pcm:
            ready.append((p, fmt, struct.pack(f"<{len(output)}h", *output)))
    for p, fmt, data in ready:
        with wave.open(str(p), "wb") as out:
            out.setparams(fmt)
            out.writeframes(data)
    print(f"{len(ready)} debris knocks updated")


if __name__ == "__main__":
    main()
