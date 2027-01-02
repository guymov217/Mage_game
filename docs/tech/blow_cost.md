# What a wounding blow costs

2 Jan 2027, branch `game/blow-cost-2027-01-02`. Numbers from a machine of four cores shared with other work (load 13 to 16 while it was
measured): a blow's own time is given, not the clock's (see "How it is measured"), and even so a quiet machine is faster.

**What stands: a wounding blow costs some 40 to 50 % less than it did and leaves exactly the same wound. What does not: the aim was 4 ms at the median and 12 at
the worst, and neither is reached.** The median wound is 5.9 ms, the worst (a blast that takes 600 voxels out of a trunk) 31 ms, which is still
felt as a hitch of two frames. These are runs without a screen; with one (a software renderer here) it is more: 9.2 ms and 40, from 14.7 and 78.

| 81 wounding blows, this thread's own time | before | after |
|---|---|---|
| median | 10.4 ms | 5.9 ms |
| nine in ten under | 30.6 ms | 12.4 ms |
| worst | 60.5 ms | 30.8 ms |
| longer than 12 ms | 30 | 9 |
| longer than a frame (16 ms) | 18 | 6 |

By the clock on the wall the same blows: median 12.4 to 6.9 ms, worst 88.7 to 37.0. Each blow is the least of three runs, old and new in turn.

| the longest after the change | voxels | before | after |
|---|---|---|---|
| blast at the trunk (two wizards) | 604, 551 | 60.5, 55.8 ms | 30.8, 25.8 ms |
| blast that takes a shin off | 654, 655 | 34.9, 32.1 | 21.3, 19.3 |
| hard stone that takes a thigh off | 464 | 29.2, 30.6 | 16.5, 16.4 |
| cut across the belly, the guts out | 140, 121 | 41.6, 35.9 | 13.7, 12.4 |
| hard stone at the trunk | 261 | 33.5, 34.0 | 12.6, 11.9 |

One great blow is no quicker: a cut that takes a head off (11.6 and 11.8 ms; the other wizard's 8.4 and 7.7). Nor are blows that take nothing (0.5 to 1.8 ms).

## The same wound

`tests/blow_speed.gd` gives two wizards 118 seeded blows (every kind and place, 81 of them wounding, limbs, heads and a trunk's guts among
them) and hashes after each: every voxel, its colour and shade, the colliders, the wounds' drawing, health, blood, bones, organs, cloth,
every piece that fell (weight, size, place, speed, its cells), the blow's own report and where the shared random row stands. Then twelve more as the bodies
settle: 130 in all.

| all 130 hashes in one | before | after |
|---|---|---|
| without a screen | 3106626799 | 3106626799 |
| drawn | 3186142167 | 3186142167 |
| without the C++ core (`--plain`) | 2049717910 | 2049717910 |
| nothing worked out ahead (`--cold`) | | 3106626799 |

The three rows differ among themselves, before as after: without a screen the cells of a wound are not placed as they are when drawn, and the core rounds a hair
differently. Each row is to be compared only with itself.

## Where the time went

Timed function by function without a screen (118 blows, 1195 ms):

| | before | what was done |
|---|---|---|
| `FineBody._fill`, the flesh drawn behind a wound so that he is never hollow | 499 ms, 42 % | each place looked at once a blow, rows as bits; "may this voxel be drawn" answered ahead. Now about 60 ms |
| `VoxelPart.remove_voxels`, all in it | 682 ms | about 300 |
| what came loose: flaps, neck, belly, a limb's width | 155 ms | the search starts from the voxels gone, not from the whole part; a part's layers counted once. The neck alone 36 to 2 ms, the belly 53 to 20 |
| the order a wound over 640 voxels is taken in | 4 ms of one blast | each voxel's distance measured once, not at each comparison |
| a limb cut off: the cloth that hung on it | 5 ms of one blow | its cells known ahead, put away in one go |
| `HitChips` (marks round the hole, colour of the pieces) | 95 ms | byte arrays for dictionaries; the same work |

**Worked out ahead** (`scripts/fighter/blow_ahead.gd`): what a blow will ask of a man's look (which voxels may be drawn behind a wound, which
cloth hangs loose) is answered from the moment he is dressed, at most 0.4 ms a frame, once for each build and size. It takes some 480 frames
for the two of a duel. A blow that comes before its part is done works the rest out itself, as it did, with the same answer.
Without it (`--cold`, one run): median 6.7 ms, worst 50.3.


Tried and taken out: laying a part's collider once a blow instead of after each piece that leaves it (up to 12 times at a blast, some 4 ms).
The wounds stayed the same, but loose pieces and in the end the bodies lay a hair differently two steps later, as the physics engine was told in another order.
So a replay would no longer have been the same.

## What is left

No one thing stands out any more: a blast at a trunk is twelve pieces of work of 1 to 5 ms (the flesh behind the wound, the marks, twelve colliders,
fifteen falling pieces with their colours, the ring in the cloth). Three ways on, none taken here:

- **The C++ core.** `_fill`, `HitChips._mark` and `finish`, the cells of a falling piece and `ClothLayout.near_any` are plain loops over packed arrays. The
  core cannot be built on this machine.
- **The flesh behind a wound a frame later.** About a fifth of a blast. For one frame one would see into him, and he may never be hollow: not done.
- **Fewer pieces at a blast.** That changes what is seen.

## How it is measured

    godot --headless --fixed-fps 120 --path . -- --probe blow_speed [--plain] [--cold]

`--plain`: without the C++ core. `--cold`: nothing worked out ahead. Each line has the clock (`us`) and the thread's own time (`own`, from
`/proc/thread-self/schedstat`: a busy machine takes the core away in the middle of a blow). To compare two versions, run them in turn and take the least of each blow.

Not measured: a player's own machine, a quiet machine, a guest's side of a blow over the net, creatures' blows (their suites are green, their cost was not timed).

**Drawn**, one run of each, own time, 81 wounds: median 14.7 to 9.2 ms, nine in ten under 39.1 to 27.8, worst 78.3 to 40.0, over 16 ms 39 to 20. By the
clock two blows of each version stood 0.6 to 0.9 s, nearly all of it waiting and not this thread's work. They were not looked into; the renderer here is software.
**Without the core**, one run of each: median 19.9 to 14.0, worst 112.8 to 83.3.

## Suites

On the last version of the code, green: `test_ordan_voxel_loss` 14, `test_ordan_sever_any` 12, `test_duel_full_replay` 6, `test_duel_match` 9, all the other cloth suites
(budget, determinism, fire, flaps, hat, ice, layout, light_hits, loose_cutoff, never_hollow, pieces, readability, wet, wound_framed),
`test_ordan_spell_never_hollow`, `test_inner_flesh`, `test_wounded`, `test_destructible`, `test_ordan_knockback` 19, `test_flaps`, `test_organs` 24, `test_fractures` 18, `test_crash_wounds` 13, `test_stone` 23,
`test_growing_wizard` 15, `test_pairs_growth_rings`, `test_pairs_hollow_cover`, `test_pairs_cloth_beast`, `test_creature_framework`,
`test_creature_reactions`, and the 537 pure tests.

**Red: `test_cloth_no_damage_change`, 1 of 2** ("ice cut, forearm: removed the same, within a hair (28 / 17)"). It fails in the version before this work
too, with the same two numbers. Not mended here.
