# The rare native crash, and the slow cloth step

Two pieces of one branch (2 Jan 2027). Numbers were taken on a machine of four cores shared with other work.

**What this does not do: a hard blow is still felt as a hitch.** The cloth is no longer the reason, but a whole hard blow stops the game for
11 to 23 ms at the median and about 45 ms for an ice stab in the trunk (nearly three frames). See the last part; the work on that is
branch `game/blow-cost-2027-01-02`.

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

What it costs: a host without a screen stands still a little longer for each file, one a step while the two bow or while a man hangs in a
throw. Longest single reads, over three runs: `ac_court_e01` 157 to 227 ms, `ac_court_e03` 128 to 178 ms, `lib_hall_e01` 97 to 148 ms. With the
thread the longest was 89 and 130 ms, as the pieces were always made on the main thread. Ordan has no such host today; its guests would wait
those moments with it.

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
1 us, 5.3 ms, 11.7 ms. An independent second measurement with 60 voices: worst 6.8 ms of 169,000 frames on a free core, 12.0 ms of 55,000 on
a busy one; the median 0 both times. Not measured in a drawn game on a player's machine with a real sound driver.

### The loop

    GODOT=... tools/loop_threads.sh [times] [--old] [--only files|halls|mixer]

(`tests/loop_threads.gd`; `--old` works without the mends.) For the full gate: `tools/loop_threads.sh 3`.

`files` calls the game's own reader, `PartySmash._read_in`, over all 260 files of pieces. (Until the review it read them by a line of its
own, and so stayed green with the mend taken out.) It also fails on the engine's own words for two threads in one table, "Initializing
already initialized RID" and "Parameter "m" is null", for a run may live through them. `test_party_smash.test_what_killed_the_process_stays_mended`
asks the same of every ordinary gate in a moment: the file is in at the first asking and no thread was asked for it; the mixer is waited for.

| part | before the mend | after |
|---|---|---|
| files (the game's reader, 10 s each) | failed 4 of 4: died 3, the fourth lived with 1917 of the two lines | 5 of 5 whole, none of the lines, 600 to 980 files a run |
| mixer (250 voices, one busy core, freed memory overwritten, 25 s each) | died 2 of 5, and 2 of 6 in a second count | 16 of 16 whole, and 6 of 6 |
| halls (30 s each, about 40 halls a run) | 3 of 3 whole: **not provoked** | 7 of 7 whole |

So the two faults are each shown and mended by themselves. The crash in the suite's own setting (halls one after another) is too rare to be
brought about in a few runs; that it was A is concluded from the code and from what the suite does, not seen. Nor is it known which of
the two hung `test_pairs_lens_parade` once. With 60 voices on a free core the mixer's fault did not show either (4 of 4 whole).

### Read and found safe

The save's writer (works on its own copy, waited for), the trial ending's ink plate (pure, waited for on leaving), the sound bank's
thread (not headless, behind mutexes), the C++ core (no threads), Jolt's jobs (inside the engine's step). Two are not in use and
would want a look before they are: `match.gd`'s control on worker threads (`control_threads`, off), and the frame meter's census
thread (unsafe if its node were freed while it runs; the node is never made in Ordan). The noise textures (`arena.gd`, `atmosphere.gd`,
`floor_layer.gd`): the engine works out only the picture's bytes on its thread; the texture is made by a deferred call on the main one, and
the task is waited for when the texture goes (read in 4.7.2's `noise_texture_2d.cpp` and `_3d.cpp`, not tried in a loop).

## 2. The cloth step

A blow's cloth took 3040 us at the median; it takes about 830 us, and every cell of cloth is as it was.

`tests/cloth_speed.gd` gives the two wizards 50 blows and 8 sweeps and hashes the cloth's cells after each, and as they settle (66 hashes):

| | before | after | after, without the C++ core |
|---|---|---|---|
| a blow's cloth, median | 3040 us | 821 to 834 us | 1714 us |
| nine in ten under | 6303 us | 1913 to 2502 us | 3777 us |
| the ring round the wounds, all | 118 ms | 27 ms | |
| all hashes in one | 2320210814 | 2320210814 | 2320210814 |

The third column is a machine the core was not built for: a guest there and a host here still have the same cloth, bit for bit.

What it does less of:

- **The ring round a wound** looked through the buckets once for each voxel gone. Now the voxels are taken in clumps
  (`ClothLayout.near_any`): the cells round a clump are picked out once by the core's `points_near`, each voxel is measured against those
  few, and a cell found is not looked at again. The core measures a hair differently, so it is asked a hair wider and every cell it
  finds is measured again here with the old test. That is why nothing changes.
- **The frayed rim** goes the same way; **the soaked inside** skips what is soaked already.
- **A cut's search** passes over whole buckets that the plane stays clear of, and **a sweep's** walks only inside the cloth's own box.
- **The hat's cut** passes over the buckets under the cut.
- The lists a first blow used to stop for are made beforehand (`ClothLayout.ready_lists`, with the surfaces in `_prewarm`).

The budget numbers are as they were. `test_cloth_budget` was red (3100 to 3600 us) and is green: median 911 us with the machine
stretched x1.03. It is green **with its slack** (`cloth.budget_slack`, 4 x 300 us): the 300 us themselves are not reached. That wants the
ring written in the C++ core, which cannot be built here.

Pictures before and after (`tests/clothes.gd`: slit, sleeve, hem, ice, hat, deep, 640 x 640): no pixel differs in any of the six.

### Most of a blow's hitch is elsewhere

The same 44 blows take about 6 to 46 ms each, whole. The cloth is now about a tenth of it. Timed statement by statement over all of them
(537 ms): the block of `Fighter.apply_hit` that takes the voxels out, makes the falling piece and looks for what came loose
(`if not remove.is_empty():`) 367 ms, 68 %; `HitChips._take` 52 ms; the cloth 41 ms; the search for what an edge takes 18 ms. Which
part of that block it is was not measured here.

A second measurement of 42 hard blows (J 60 to 120, three runs each of old and new in turn), whole blow, median: forearm cut 12.3 ms, shin
cut 16.4, trunk cut 18.0, thigh struck blunt 22.8, trunk stabbed with ice 44.6 (worst 47.6, of which 1.1 ms was cloth). The cloth of those blows:
5.5 to 6.5 ms before, 1.3 to 1.5 ms after. So this branch takes 4 to 5 ms off a hard blow and does **not** take its hitch away.
