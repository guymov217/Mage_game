#!/usr/bin/env python3
"""The old cactus's voice (world.cactus_*): this game's own wood, flesh and cloth, layered and slowed, a bass drum (VCSL, CC0) and
filtered air. No voices, nothing tuned.
    tools/build_cactus_sounds.py <VCSL folder>
"""
import sys
from pathlib import Path
import numpy as np
import build_boiler_sounds as b
from build_boiler_sounds import lay, own, air, env, glide, write, load


def main():
    drum = b.LIB / "Membranophones/Struck Membranophones"
    drum = next(p for p in sorted(drum.rglob("*.wav")) if "bass" in p.name.lower() and "roll" not in p.name.lower() and ("ff" in p.name or "_f" in p.name))
    thud = load(drum)
    R = np.random.default_rng(3)
    tick = [own(f"chunk_wood_s_{i}", 0.62) for i in (1, 2, 3)]
    # He sticks: a slap, and a hundred little points going in.
    write("world_cactus_stick_1", lay(0.8, (own("body_flesh_hit_1", 1.25), 0, 1.0, 0.16), (thud, 0, 0.7, 0.10), (own("world_robe_sudden_1"), 0, 0.5, 0.2),
        *[(tick[i % 3], 0.008 + 0.16 * R.random() ** 1.6, 0.16 + 0.2 * R.random(), 0.03) for i in range(30)]), -1.5)
    # They lean: green wood that stretches, its little cracks further and further apart, and then not a sound.
    n = 0.98
    groan = own("chunk_groan_wood_500", 1.5); groan = np.concatenate([groan, groan[::-1], groan])
    marks = 0.02 + 0.86 * (np.exp(np.linspace(0, 1.9, 15)) - 1) / (np.exp(1.9) - 1)
    write("world_cactus_creak_1", glide(groan, n, lambda u: 1.25 - 0.75 * u) * env(n, (0, .25), (.12, .9), (.5, .7), (.8, .12), (.9, 0), (n, 0)) + 0.35 * glide(np.tile(own("world_column_groan_1", 0.8), 2), n, lambda u: 1.1 - 0.5 * u) * env(n, (0, 0), (.15, .7), (.6, .4), (.86, 0), (n, 0))
        + lay(n, *[(own(f"chunk_wood_m_{1 + i % 2}", 1.1), t, 0.28 + 0.2 * R.random(), 0.05) for i, t in enumerate(marks)]), -3.0)
    # It lets go: one great swish with the crack of a rod in it.
    n = 0.75
    write("world_cactus_spring_1", air(n, 250, 2600) * env(n, (0, 0), (.07, 1), (.16, .35), (.30, .12), (.42, .5), (.50, .12), (n, 0)) + lay(n, (own("world_wood_hit_1", 1.3), 0.035, 0.9, 0.12), (thud, 0.03, 0.8, 0.12), (own("world_robe_sudden_1", 0.8), 0.02, 0.5, 0.15)), -1.0)
    # It breaks: celery, a great deal of it.
    write("world_cactus_snap_1", lay(0.9, (own("body_bone_crack_1", 1.35), 0, 1.0, 0.2), (own("chunk_burst_wood_120_1", 1.1), 0.0, 0.8, 0.25), (own("chunk_wood_l_1", 1.25), 0.03, 0.7, 0.14), (own("chunk_wood_l_2", 1.4), 0.085, 0.6, 0.14),
        (own("body_flesh_hit_2", 1.3), 0.02, 0.8, 0.22), (own("chunk_wood_m_1", 1.2), 0.15, 0.4, 0.1), (own("chunk_wood_m_2", 1.3), 0.23, 0.25, 0.1)), -0.8)
    # Down: half a hundredweight of wet rounds, one after the other.
    write("world_cactus_land_1", lay(1.7, (thud, 0, 1.3, 0.28), (load(drum, 1.5), 0.02, 0.9, 0.3), (own("body_flesh_hit_1", 1.9), 0, 1.1, 0.35), (own("body_flesh_hit_2", 1.7), 0.07, 0.9, 0.3), (own("chunk_burst_wood_400_1", 1.35), 0.0, 0.5, 0.3),
        (own("body_flesh_hit_1", 1.5), 0.26, 0.6, 0.2), (thud, 0.27, 0.4, 0.12), (own("body_flesh_hit_2", 1.4), 0.47, 0.4, 0.2), (own("chunk_wood_l_1", 1.5), 0.5, 0.25, 0.1), (thud, 1.05, 0.3, 0.1), (own("body_flesh_hit_2", 1.6), 1.05, 0.28, 0.15)), -0.5, 1.8)
    write("world_cactus_plop_1", lay(0.7, (own("body_flesh_hit_2", 1.8), 0, 1.0, 0.22), (thud, 0, 0.7, 0.13), (own("chunk_wood_m_1", 1.4), 0.02, 0.3, 0.08), (own("body_flesh_hit_1", 1.3), 0.2, 0.25, 0.1)), -2.5)
    # Four hundred matches.
    n = 1.5
    fire = own("world_wood_burn_loop")[:int(n * b.SR)]
    write("world_cactus_burn_1", air(n, 900, 7000) * env(n, (0, .2), (.12, .9), (.9, .8), (1.3, .1), (n, 0)) + 0.8 * fire * env(n, (0, .5), (.3, 1), (1.0, 1), (n, 0)) + lay(n, *[(tick[i % 3], 0.95 * R.random(), 0.3 * R.random(), 0.02) for i in range(40)]), -2.5)


if __name__ == "__main__":
    b.LIB = Path(sys.argv[1]); main()
