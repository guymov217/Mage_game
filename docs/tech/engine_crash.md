# The rare native crash

(2 Jan 2027.) Numbers were taken on a machine of four cores shared with other work.

## 1. The crash: two causes

Seen: `signal 11`, "corrupted size" or a hang, now and then, in suites that go through the halls one after another
(`test_pairs_lane_spinner.test_in_every_hall`), once at the start of `test_duel_full_replay`, and once as "The caller thread can't
call propagate_notification() on /root". That last line is no cause of its own: Godot's crash handler tells the tree of a crash,
and says so when the crash happened on another thread than the main one.

### A. Files with meshes read on a thread, without a screen

`PartySmash.read_ahead` asked for a piece's `*_chunks.glb` by `ResourceLoader.load_threaded_request` while a hall was being built.
Without a screen the engine's stand-in renderer keeps its tables of meshes, multimeshes, materials, shaders and textures **without a
lock** (`RID_Owner<...>` in `servers/rendering/dummy`); the two real renderers' tables have one. The worker and the main thread wrote
into one table at once, the heap broke, and the process died a while later somewhere else. Headless only: tests, gates, bots and a
host without a screen.

Mend: `PartySmash.threaded()`: without a screen the file is read on the main thread (there is no picture to hold up). Drawn games read
as before.

### B. The sound's thread copies freed memory (everywhere, the player's game too)

When a playing voice's loudness or place changes, `AudioServer` gives it a new block of bus details and frees the old one a frame
later. `_mix_step`, on the driver's thread, first loads the pointer and then copies the block, with nothing that says it is being
read. Cut into between the two for longer than a frame (a busy machine, short frames) it copies freed memory. Every 3D voice changes
its block every physics frame, so the chance is small each time and taken very often. Two older wild crashes
(the creature suite, `test_ordan_knockback`) have the same stack, address for address, as the one the loop makes.

Mend: `Sfx.settle_mixer()`, once every frame (in a pause too): `AudioServer.lock()` and `unlock()`. Every driver holds this lock for
as long as it mixes, so once it has been held no mixing begun before the change is still going on, and the freeing a frame later is
safe. Cost a frame (`--part mixer --time`): with 60 voices median 0 us, one frame in a hundred 1 us, worst 6.0 ms in 137,000
frames (the main thread then waits for a mixing that was itself held up). In the loop's own hard case, 250 voices on one busy core:
1 us, 5.3 ms, 11.7 ms. Not measured in a drawn game on a player's machine with a real sound driver.

### The loop

    GODOT=... tools/loop_threads.sh [times] [--old]

(`tests/loop_threads.gd`; `--old` works without the mends.) For the full gate: `tools/loop_threads.sh 3`.

| part | before the mend | after |
|---|---|---|
| files (10 s each) | died 4 of 5 | 15 of 15 whole |
| mixer (250 voices, one busy core, freed memory overwritten, 25 s each) | died 2 of 5 | 15 of 15 whole |
| halls (30 s each, about 40 halls a run) | 3 of 3 whole: **not provoked** | 6 of 6 whole |

So the two faults are each shown and mended by themselves. The crash in the suite's own setting (halls one after another) is too rare to be
brought about in a few runs; that it was A is concluded from the code and from what the suite does, not seen. Nor is it known which of
the two hung `test_pairs_lens_parade` once. With 60 voices on a free core the mixer's fault did not show either (4 of 4 whole).

### Read and found safe

The save's writer (works on its own copy, waited for), the trial ending's ink plate (pure, waited for on leaving), the sound bank's
thread (not headless, behind mutexes), the C++ core (no threads), Jolt's jobs (inside the engine's step). Two are not in use and
would want a look before they are: `match.gd`'s control on worker threads (`control_threads`, off), and the frame meter's census
thread (unsafe if its node were freed while it runs; the node is never made in Ordan).
