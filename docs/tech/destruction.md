# Everything breaks: the destruction system (technical spec)

Status: system and test room BUILT on `maps/everything-breaks` (from `phase3/foundations`, a5921a1). The courtyard and
library conversions (sections 18-19) are DONE on `maps/alive` in a first pass (below, "18-19 as built"); the network
sync (section 12) is not done yet.

What was built (and where it differs from this spec):
- scripts/destruction/: StructureGraph (pure logic), Structure (creak, queue, wake/burst budgets, events log),
  Masonry (asset -> Breakables), MasonryDraw (one MultiMesh per model, 122 draw batches for 1371 blocks), FallingBlock,
  Debris (live budget, CAP sink, heap merge), StructureHits (sphere query, ward cut, the HitQueue Breakable lane),
  AcademyWard (+ shaders/academy_ward.gdshader), FloorLayer, ChunkSound (pre-mixed bursts from the sfx-voxel bank,
  tools/gen_chunk_bursts.py), DustFx, Riders. Breakable, FallingShaft and HitQueue got the additive changes of 3.2.
- The test room is scripts/ordan/destruction_room.gd (DestructionRoom; ORDAN_MAP=destruction_room), not under
  scripts/ordan/maps/ (owned by the map workflows while this was built). Its asset: tools/gen_masonry_art.py ->
  art/voxel/dr_room_blocks.json + dr_room_hulls.json (collision hulls precomputed: the room builds in ~0.7 s headless
  instead of ~50 s of hulling voxel meshes at load).
- Collision hull order: a masonry model's pieces are taken in name order (piece numbers match the `n` neighbour lists).
  The older props (ac_*) keep their old order (StringName's sort, not by name), on which the courtyard's column falls
  were tuned: their neighbour lists do not match their piece numbers (open, see section 21).
- The ward's east/west planes stand 1.8 m behind the outer walls' faces (spec 2.4 m): the room's footprint.
- Glass and earth have no grain sets of their own in the sfx-voxel bank yet: glass uses ice's, earth stone's.
- Tests: tests/destruction/ (logic suites: support graph, the asset's layout, the data) and tests/test_ds_room.gd (the
  physics gate: breach -> arch, column -> lintel, balustrade/statue/fountain, crater over bedrock and gallery through,
  the ward, a sleeping room's cost, everything at once within the budgets, determinism). The probe:
  `scripts/main.gd -- --probe destruction_room` (DR_SCENE=perf|overview|breach|all|after|ward).
Source of truth: docs/DESIGN.md "החלטות על פיזיקה והרס" and "כללי בניית מפות ל-PvP" (Guy's order, main 6ab56e3), and
CLAUDE.md "EVERYTHING IN A MAP BREAKS". This document says HOW; where it and DESIGN.md disagree, DESIGN.md wins and this
document is fixed.

The order in one line: no static, unbreakable dressing or structure in a map. Props and furniture are Breakables; walls,
columns, arches, stairs, balustrades, statues and fountains are built of masonry blocks (each its own Breakable, chunked
by material); what loses its support falls (a support graph ACROSS Breakables); outer walls break onto more structure;
the arena bound is the academy's ward (seen, never an invisible wall); the floor's top layer craters over unbreakable
bedrock, and only marked layers (ice, a wooden bridge, a wooden gallery floor) break through; everything sleeps until it
is hit; the 220-piece cap holds; only gameplay-sized pieces go over the network.

Contents

1. Measured costs (the probe) and what they decide
2. What exists and what is built on it
3. Architecture and files
4. Materials and block sizes
5. Structure assets: how a wall, column, arch, stair, balustrade, statue and fountain are described as blocks
6. The cross-Breakable support graph
7. Waking, falling and breaking (the wake budget and the live-piece budget)
8. The floor: top layer, craters, bedrock, through-layers
9. The academy ward (the arena bound)
10. Behind the wall
11. Performance budgets (sleeping, wake, CAP 220, merge, LOD, drawing)
12. Network
13. Effects (picture and sound)
14. Spell hits on structure
15. Tuning keys
16. Tests
17. The destruction test room
18. Conversion plan: the Duel Courtyard (base and dressing)
19. Conversion plan: the Great Library
20. Build order
21. Risks and open questions

---

## 1. Measured costs (the probe) and what they decide

Probe: `tools/destruction_probe.gd` (launcher) + `tools/destruction_probe_run.gd` (kept in the repo; the usage is in
their headers). Headless, `--fixed-fps 120` (one frame = one physics step, nothing drawn), the real headless courtyard
(`Courtyard.build(true)`) with its two fine-look duellists standing, plus N sleeping masonry blocks of 0.5-1.0 m, each a
real `Breakable` (a StaticBody3D with one box, no visual), laid as a map lays them: the perimeter wall's 8 courses first,
then 1 m floor tiles, then further rings of wall behind. A tick's cost is the wall time between two physics frames (the
physics step + every script's `_physics_process` + the headless frame). 600 measured ticks after 120 warm-up ticks.

**Caveat (read before using any absolute number):** the machine was heavily loaded while measuring (load average 17-27
on 4 cores; other workflows were rendering and running gates). The same N=0 baseline measured 2.4, 3.3 and 5.2 ms mean
in three runs, and every p99 here (7-15 ms even for the empty courtyard) is the machine's noise, not the scene's. Read
the numbers as RELATIVE (the same run's baseline vs the scenario) and as orders of magnitude. The budgets below carry a
safety factor for that, and the gate test (section 16) measures its budget against a baseline taken in the same process.
Re-run the probe on a quiet machine before the numbers are quoted to Guy as final.

### 1.1 Sleeping blocks (scene=idle)

| N sleeping Breakables | tick mean ms (run 1 / run 2) | p50 ms | static memory | objects | build (create N) |
| --- | --- | --- | --- | --- | --- |
| 0 (the courtyard + 2 wizards) | 2.65 / 3.28 | 2.35 / 1.69 | 0.4 MB | +28 | - |
| 200 | 2.42 / 2.97 | 2.31 / 2.38 | 2.2 MB | +628 | 6-8 ms |
| 800 | 2.80 / 3.22 | 1.36 / 3.00 | 7.7 MB | +2428 | 32-43 ms |
| 2000 | 3.32 / 2.60 | 1.22 / 2.01 | 18.8 MB | +6028 | 99-113 ms (164 with the wall) |

Decision: **sleeping masonry costs the solver nothing measurable** up to 2000 blocks (the differences are inside the
noise; Jolt does not pair static bodies with static bodies, and nothing active is near most of them). It costs memory,
about **9.4 KB and 3 objects per block** (the Breakable node, its CollisionShape3D, its BoxShape3D), and build time,
about **0.05 ms per block** headless. A map may hold up to 3000 sleeping Breakables (28 MB, about 160 ms to build).

### 1.2 A wall of 60 blocks waking (scene=wall, N=800 sleeping around it)

| What wakes | wake script ms | first frame ms | mean ms, first 60 ticks (0.5 s) | mean ms, last 120 ticks | tick mean ms (600) | pieces at most |
| --- | --- | --- | --- | --- | --- | --- |
| 60 blocks fall as 60 WHOLE boxes (wake=blocks) | 3.4 / 5.4 | 14 / 15 | 3.6 / 4.2 | 3.0 / 2.3 | 3.4 / 3.1 | 60 bodies |
| the same with N=2000 around | 8.5 / 10.1 | 18 / 33 | 3.4 / 8.8 | 2.5 / 4.9 | 3.7 / 6.5 | 60 bodies |
| 60 Breakables burst into their chunks at once (8 convex each, 480 asked, CAP 220) | 132 / 186 | 219 / 223 | 26.6 / 12.2 | 5.3 / 3.2 | 8.5 / 5.7 | 220 |
| the same, at most 4 Breakables a tick | 5.3 | 13 | 36.4 | 3.7 | 12.0 | 220 |
| the same, 1 a tick | 6.2 | 15 | 35.3 | 3.9 | 12.5 | 220 |
| 4 a tick AND at most 48 pieces moving (older ones fixed) | 5.1 | 24 | 8.8 | 2.6 | 3.8 | 220 |
| 4 a tick AND at most 24 pieces moving | 14.7 | 30 | 7.9 | 2.4 | 3.4 | 220 |

What this decides:

- **Whole blocks are cheap to wake and to fall** (about 0.06-0.17 ms of script per block, and 60 falling boxes add
  about 1 ms a tick on this machine). Falling masonry falls as WHOLE BLOCKS (one box body each) and breaks into its
  chunks only where it lands hard (section 7).
- **Bursting into chunks is the expensive event**: about **2.2-3.1 ms of script per Breakable** headless (132-186 ms
  for 60), almost all of it `VoxelArt.make(model + "_chunks")` instancing the chunk scene and building the nodes. A
  burst must not instance a scene: chunk templates are read ONCE per model at build (meshes, shapes, centres, litres,
  neighbours) and a burst builds bodies from that cache (target 0.3 ms per burst, to be measured at build). Until then,
  **at most 2 bursts a tick**.
- **Many moving convex pieces are the real cost**: 220 live convex pieces cost 25-35 ms a tick in the first half
  second (3-4x the 8.33 ms step). Spreading the wake over ticks alone does not help (36 ms); **capping the pieces that
  MOVE at once does** (48 moving: 8.8 ms mean over the first half second, back to 2.6 ms after; 24 moving: 7.9 ms).
  Hence the **live-piece budget: at most 32 moving rubble bodies** (between the measured 24 and 48, with the noise
  margin), the oldest moving ones fixed where they are when it is exceeded; CAP 220 stays the cap of pieces LYING
  (fixed bodies cost nothing).
- Small chips are never bodies: they are Fx particles (`Fx.burst("debris")`), as they already are.

### 1.3 The support graph alone (scene=graph, pure GDScript)

Blocks in running-bond courses, 6 side by side knocked out of the bottom course (15 blocks above lose all support):

| blocks | full flood from the ground (µs) | local search from the removed blocks' dependants (µs) |
| --- | --- | --- |
| 800 | 234 | 1214 (one noisy sample) |
| 1920 | 650 / 2119 / 1096 / 5075 / 981 | 21-103 |
| 7936 | 5711 / 12547 | 24-84 |

Decision: **never flood the whole graph at runtime**. The local search (walk up from what was removed; each dependant
asks for a path down through blocks still alive, memoised) costs well under 0.1 ms per event, whatever the map's size.
A full flood (0.2-12 ms) is used only by the build-time validator and the tests.

---

## 2. What exists and what is built on it

| Piece (branch phase3/foundations) | What it does today | What this system does with it |
| --- | --- | --- |
| `Breakable` (scripts/game/breakable.gd) | A StaticBody3D prop with hp by material (`KINDS`), one whole shape; struck, it chips; the first blow swaps the model for its pre-made chunks (`<model>_chunks.glb`, node names `cNN_lLL_gG_nA-B-C`: litres, on the ground, neighbours); in-prop support (`_let_fall`); `collapse`, `burn_away`, `away`, `told` (guest), CAP 220 (`pieces`, oldest freed), `solid_rubble` (bodies even headless), `topples` | KEPT as the unit of hit points and chunks. Every masonry block, floor tile, plank and prop IS a Breakable. Extended (section 3.2): a cached chunk template per model, a block's chunks taken from a structure asset, a `structure` link and `node` index, `fall_whole()`, a `carrying` state |
| `FallingShaft` (scripts/game/falling_shaft.gd) | A column that goes over whole on its stump, splits into 2-4 long pieces where it lands, one capped blow on a wizard under it through HitQueue | KEPT for columns. Generalised to a STACK of Breakables (the drums above a broken drum go over as one shaft): `FallingShaft.fell_stack(blocks, at, dir, J)` |
| `HitQueue` (scripts/spells/hit_queue.gd) | At most `spell.hit_queue_per_tick` blows per wizard per step, merged, nearest first | A falling block's crush goes through it exactly as FallingShaft's does. A second lane for blows on Breakables (section 14) |
| `SpellHits` (scripts/spells/spell_hits.gd) | HitEvent -> Wrecksmith hit on a wizard's part; `area()` falloff `(1 - d/r)^1.5` | The same falloff is used on structure (`StructureHits.area`, section 14) |
| `Matter` (scripts/spells/matter.gd) | Element state on parts and on props keyed by `Breakable.pid`; floor cells declared for P3-4 | Masonry blocks and tiles are props with pids: heat, wet, char apply to them as to any prop. Wood (gallery boards, joists, doors, shelves) burns through `burn_away` -> support graph |
| Spell wall segments (`sp_wall_stone`, `sp_wall_ice` + chunks) | Breakables a Wall spell lays | Join the graph as `transient` structure (they rest on floor tiles; a crater under them drops them) |
| `Breakable.LAYER_RUBBLE` (32), `SpellLayers.LAYER_SPELL` (64) | The rubble's layer; spells' Area3D layer | `LAYER_WARD` = 128 is added (section 9), in `SpellLayers` (not a contract file) |
| Wrecksmith `Match` "mapb"/"mapb_all" (match.gd:542) | Host tells guests every blow on a map prop and which are gone | The model for Ordan's break messages (section 12); the NetMsg contract change goes through Claude |
| `tools/gen_map_art.py` `export_chunks` / `fracture`, `tools/gen_ordan_art.py` | Voxel sculpts -> glb, chunk export with labels | `tools/gen_masonry_art.py` (new) uses the same kit to make block families and to SLICE a sculpted wall into blocks (section 5) |

Wrecksmith-derived physics we rely on and must not break: Jolt at 120 Hz, `Breakable.Piece` (a RigidBody that fixes
itself after 1 s at rest or 7 s at most), `continuous_cd` on pieces, the solid-rubble rule (pieces collide with wizards,
weapons and the dead), Combat's `Breakable.note` for weapon contacts, and the fighter's ground ray (the feet ride the
ground found by a ray, so a crater edge is a step the locomotion must take: section 21).

Nothing here touches the wizard's body: bodies stay never hollow (Wrecksmith's inside is untouched).

---

## 3. Architecture and files

### 3.1 New files

```
scripts/destruction/structure.gd        class_name Structure (Node, one per map)   the graph, the wake queue, the budgets, events
scripts/destruction/structure_asset.gd  class_name StructureAsset (RefCounted)     reads art/voxel/<name>_blocks.json + glb; caches templates
scripts/destruction/masonry.gd          class_name Masonry (RefCounted, static)    places a structure asset: Breakables, draw cells, graph nodes
scripts/destruction/falling_block.gd    class_name FallingBlock (RigidBody3D)      one block falling whole; breaks where it lands; crush via HitQueue
scripts/destruction/floor_layer.gd      class_name FloorLayer (Node3D)             bedrock + top-layer tiles + crater logic + through-layers
scripts/destruction/academy_ward.gd     class_name AcademyWard (Node3D)            the arena bound: collision, skin Area, shimmer state
scripts/destruction/debris.gd           class_name Debris (Node, static helpers)   CAP 220, live-piece budget, merge into heaps, LOD
scripts/destruction/structure_hits.gd   class_name StructureHits (RefCounted)      area hits on Breakables (spells), floor craters
scripts/destruction/riders.gd           class_name Riders (RefCounted, static)     visuals and lights attached to a block (torches, candles, ivy)
shaders/academy_ward.gdshader                                                     the ward's lattice, proximity and ripples
tools/gen_masonry_art.py                                                          block families, sliced walls, chunks, the asset json
tools/destruction_probe.gd, tools/destruction_probe_run.gd                        the budget probe (this commit)
scripts/ordan/maps/destruction_room.gd  class_name DestructionRoom (Node3D)       the test room (section 17)
tests/ds_room_probe.gd                                                            drawn probe of the room (stills, movies)
tests/test_ds_*.gd (gate), tests/destruction/*.gd (logic suites)                  section 16
data/masonry.json                                                                 block families and material rules (section 4)
```

`scripts/ordan/courtyard.gd`, `scripts/ordan/maps/*`, `docs/maps/*` and the courtyard/library models in the art tools
are NOT edited by this work: two map workflows own them. The conversion (sections 18 and 19) is a later task.

### 3.2 Changes to existing files (small, additive)

- `scripts/game/breakable.gd`:
  - `KINDS` gains `slate`, `glass`, `iron`, `plaster`, `earth`, `bronze` (section 4) and each kind a `chunk_sound`
    material name for the grain bank (section 13).
  - `static var _tpl := {}`: per model, the chunk template read once (`warm`): for each chunk its mesh, convex shape,
    centre, litres, ground flag, neighbours. `_assemble()` builds from it (MeshInstance3D only when drawn; headless: no
    mesh at all) instead of `VoxelArt.make(model + "_chunks")`. Same node names and order, so pieces, seeds and tests are
    unchanged.
  - `var structure: Structure = null`, `var node := -1` (its index in the graph), `var carrying := true` (false once it
    no longer holds anything up: broken, burnt through, or below `masonry.carry_frac` of its litres).
  - `func fall_whole(cause: int) -> FallingBlock` (the block leaves as one body), and a `structure` notification in
    `_chip`, `collapse`, `burn_away` and `away` (one call: `structure.lost(node, cause)` when `carrying` turns false).
  - The CAP code moves into `Debris.count(p)` (the same behaviour plus the live-piece budget), and FallingShaft's
    `_count` calls it too.
- `scripts/game/falling_shaft.gd`: `fell_stack(blocks: Array, at, dir, J)`: the same physics with the shaft made of
  several Breakables' whole shapes (the drums), and the stump the drums below the cut.
- `scripts/spells/hit_queue.gd`: a Breakable lane (`push_prop`, drained up to `structure.hits_per_tick` a step).
- `scripts/spells/spell_layers.gd`: `const LAYER_WARD := 128`.
- `data/tuning.json`: the `masonry.*`, `structure.*`, `floor.*`, `ward.*`, `debris.*` keys (section 15).

### 3.3 The objects at runtime

```
Map (Courtyard / GreatLibrary / DestructionRoom)
 +- Structure            (one; owns the graph and the queues; process_physics_priority 12, after Matter)
 +- FloorLayer           (bedrock body + tiles: Breakables registered in Structure)
 +- AcademyWard          (static body + skin Area3D + the shimmer mesh)
 +- <structure instances> (Masonry.place: Breakables, one per block, + draw cells)
 +- <props>              (Breakables as today, registered in Structure with what they rest on)
 +- Debris holder        (pieces, falling blocks, heaps)
```

---

## 4. Materials and block sizes

Hit points per kind stay in `Breakable.KINDS` (N s of blow, `hp -= J^2 x DAMAGE_K`). A block's hit points scale with
its volume against a reference block, so a big ashlar is harder than a small one and a thin baluster goes fast:
`hp = KINDS[kind].hp x clamp(volume / masonry.hp_ref_m3, masonry.hp_scale_min, masonry.hp_scale_max) x hp_mul`.
`masonry.hp_ref_m3` = 0.19 (a 0.75 x 0.5 x 0.5 ashlar). Cover keeps its rule "falls in two strong hits"
(`cover.strong_hit_J`) by `hp_mul` where it is cover (columns, low walls, the library's cases), tested per map.

| Kind | hp (N s) | density | Used for | Block size (length x height x depth, m) | Chunks per block | Breaks into |
| --- | --- | --- | --- | --- | --- | --- |
| stone (ashlar, limestone) | 420 | 2.5 | walls, piers, parapets, stairs, plinths, basins | 0.5-1.0 (in 0.125 steps) x 0.5 x the wall's depth (0.5 / 0.6 / 0.8; two wythes above 0.8) | 4-6 | angular lumps; fresh faces lighter |
| stone, big (behind-structure, high wall zone) | 420 | 2.5 | walls above 4.5 m, the structure behind the outer wall | 1.0 x 1.0 x depth | 6-8 | as above |
| marble | 300 | 2.7 | column drums, capitals, lintels, statues, fountain bowls, floor inlays | drums 0.5-0.75 tall at the column's radius; lintels up to 3.2 long x 0.5 x 0.5 | 4-6 (drums: 3-4 wedges) | clean conchoidal wedges |
| slate | 260 | 2.8 | floor bands, rondels, coping, roof slates (beyond the ward: drawing) | tiles 1.0 x 0.15 x 1.0; coping 1.0 x 0.12 | 3-4 | thin flat plates |
| wood | 140 | 0.6 | gallery boards and joists, doors, shelves, furniture, balustrade rails, bridges | boards 1.0-2.0 x 0.05 x 0.25 grouped as panels 1.0 x 0.5; joists 0.15 x 0.25 x span | 3-5 (along the grain) | long splinters along the grain |
| ice | 240 | 0.92 | the frozen lake's sheet (through-layer), ice spell walls | sheet panels 1.0 x 0.25 x 1.0 | 4-6 | shards |
| glass | 40 | 2.5 | window panes (leaded) | one pane per window light (0.4-1.4 m) | cosmetic only (all chips) | shatters to Fx shards; the lead came stays as a rider |
| iron | 900 | 7.8 | gates, grates, brackets, chandelier chains, rails | gate leaves, grate tiles 1.0 x 0.05 x 0.3; chain links 0.3 | 2-3 | bent bars (chunks), never cosmetic dust |
| plaster | 60 | 1.4 | vault panels between ribs, inner faces of the behind-structure | panels 1.0-1.5 x 0.08 x 1.0-1.5 | 4-6 | flakes + a lot of dust |
| earth (rammed earth, soil bank) | 180 | 1.8 | the bank behind outer walls where there are no rooms | 1.0 x 1.0 x 1.0 | 3-4 | clods + dust; its pieces crumble (never lie as cover longer than 4 s: they sink into a mound decal) |
| bronze | 700 | 8.5 | statue fittings, fountain spouts | small | 2 | rings when hit (sound), chunks |
| clay, straw | (as now) | | urns, pots, bales | as the prop | as the prop | as now |

Rules: a block is never smaller than 0.25 m in its least dimension (except boards, panes and grates, which are grouped
into panels); a structure's blocks are 0.5-1.0 m in the reach zone (y < 4.5 m) so a blow takes out a readable piece,
and 1.0 m above it and behind the wall (fewer blocks where nobody stands). Chunk counts are kept low on purpose (the
cost is per moving piece, section 1.2): the visual richness of a break comes from Fx chips and dust, not from bodies.

`data/masonry.json` holds the block families (`ashlar`, `ashlar_big`, `drum`, `capital`, `base`, `lintel`, `voussoir`,
`keystone`, `springer`, `step`, `fill`, `baluster`, `rail`, `newel`, `coping`, `plinth`, `statue_part`, `basin_seg`,
`bowl`, `tile`, `board_panel`, `joist`, `corbel`, `pane`, `grate`, `chain`, `earth`), per family: allowed kinds, the
size buckets, chunk count k, `need` default (section 6), whether it is gameplay-sized by default, and its sound class.

---

## 5. Structure assets: describing structure as blocks

### 5.1 One asset, three files, made by a tool

A **structure asset** is everything one piece of architecture needs, written by `tools/gen_masonry_art.py`:

```
art/voxel/<name>_blocks.glb    one node per block: "b0042" (the block's whole mesh, in the asset's frame) with children
                               "b0042_c03_l31_g0_n1-2" (its chunks, the existing name grammar, frames of the asset)
art/voxel/<name>_cells.glb     the intact blocks merged per DRAW CELL (about 2 x 2 m of wall or 4 x 4 m of floor): "cell07"
art/voxel/<name>_blocks.json   the blocks' data (below); deterministic (seeded), versioned ("v": 1)
```

```json
{"v": 1, "name": "dr_wall_load", "voxel": 0.05, "cells": [{"id": 7, "blocks": [40, 41, 42, 55]}],
 "blocks": [
  {"id": 42, "family": "voussoir", "kind": "stone", "aabb": [x0,y0,z0, x1,y1,z1], "shape": "box" | "convex",
   "litres": 96, "cell": 7, "rests_on": [38, 41], "need": "all" | 1 | 2, "group": 3, "hangs_from": [],
   "grounded": false, "through": false, "gameplay": true, "hp_mul": 1.0, "riders": ["torch_a"], "seed": 1234}
 ]}
```

`Masonry.place(holder, asset_name, xform, opts) -> Array[Breakable]` makes one Breakable per block (its collision: a box
from `aabb`, or the convex hull cached once per asset when `shape` is `convex`, e.g. voussoirs and drums), registers each
in `Structure` with its links (ids offset into the map's graph), and adds the draw cells (drawn only). Block pids are
the map's build order (as today), so every peer and every run numbers them alike.

### 5.2 Two ways to make an asset

1. **Generated** from a masonry description (the test room, the structure behind outer walls, simple walls):
   `wall(length, height, depth, kind, bond="running", course_h=0.5, len_range=(0.5, 1.0), openings=[...], seed)`,
   `column(height, r, drum_h, base, capital, kind)`, `arch(span, rise, thickness, depth, voussoirs, kind)`,
   `lintel(span, ...)`, `stair(rise, run, steps, width, fill="masonry")`, `balustrade(length, height, baluster_step,
   rail)`, `plinth(...)`, `statue(sculpt_fn, cuts=[y...])`, `fountain(basin_r, segments, pedestal, bowl)`,
   `floor(width, depth, tile, pattern)`, `gallery(span, depth, joists, boards, corbels)`, `corridor(...)`.
   Openings: `{"kind": "window"|"door"|"arch", "x0", "x1", "y0", "y1"}`; a window gets a lintel (or a flat arch) and a
   sill block; an arch opening gets springers, voussoirs (odd count, 7-11) and a keystone; blocks above an opening are
   cut to the course grid so the bond stays running.
2. **Sliced** from an existing sculpt (the courtyard's and the library's art, section 18-19): the tool runs the model's
   own sculpt function (e.g. `gen_env_art.env_wall_side`), then assigns every voxel to a block by a CUT PLAN: course
   lines (horizontal, every 0.5 m or along the sculpt's own joint rows when it has them), vertical joints staggered per
   course, and per-feature overrides (an arch's voussoirs as radial wedges about its centre, a window's lintel, a statue's
   cuts at y levels). Each block's voxels are exported as its whole mesh and fractured into its chunks
   (`gen_map_art.fracture` on the block's own mask, `k` from the family). The art the art director approved stays the
   art: we only cut it. The slicer also writes the joints into the merged cell meshes (they already have the joints in
   the sculpt; nothing changes visually until a block moves).

Both paths compute the support links OFFLINE from the voxels (section 6.2) and write them into the json; `Structure`
only reads them, then the build-time validator checks them (section 6.6).

### 5.3 What each element is, as blocks

| Element | Blocks | Links (section 6) | How it goes |
| --- | --- | --- | --- |
| Wall | courses of ashlar, running bond; coping on top; openings as above | each block rests on the 1-2 blocks it overlaps below (`need 1`); bottom course grounded on bedrock | knocked-out blocks leave a stepped breach; what lost both supports falls whole, block by block |
| Window | sill block, lintel (`need all` on its two bearing blocks), glass panes (riders of the opening's blocks as Breakable "glass" with no support role) | panes hang from the jambs | a pane shatters at the first blow or when its jamb moves |
| Arch | 2 springers (rest on the jambs), voussoirs + keystone in ONE `group` | the group stands while all its members and both springers are alive (AND); blocks over the arch rest on voussoirs | lose any voussoir or a springer: after `structure.creak_s` the whole ring falls; what rested on it falls unless it also rests elsewhere |
| Column | base, drums, capital (marble) stacked | each rests on the one below (`need 1`) | a broken drum: everything above it is ONE FallingShaft (`fell_stack`), splitting into its drums where it lands |
| Two columns and a lintel | the lintel rests on both capitals (`need all`) | | one column goes: the lintel falls whole after the creak; a frieze on the lintel falls with it |
| Stair (solid) | step blocks on fill blocks (fill: big ashlar), the top landing on piers | a step rests on the fill below it and on the step below (`need 1`) | a broken step leaves a gap; steps above it stay (they rest on fill); breaking the fill drops what is on it |
| Balustrade | a plinth course, balusters (one block each, slender: `hp_scale_min`), rail segments of 1.0 m | a rail segment rests on the balusters under it (`need 2` of them; with fewer it tips and falls) | balusters snap one by one; a rail falls when it has fewer than two |
| Statue on a plinth | plinth (base, die, cap); statue cut into 2-4 parts at y levels (feet/robe, torso, head and arms) | each part rests on the one below; the feet part on the plinth cap | a broken die: the statue falls WHOLE (FallingShaft over its parts, as a column) and breaks into its parts where it lands |
| Fountain | basin ring of 8 segments (grounded), a pedestal (drums), an upper bowl (2 halves on the pedestal) | | a broken basin segment: the water does not vanish (section 5.4) |
| Gallery floor (wood) | joists spanning from corbels in a wall to a beam or pier, board panels on the joists; through-layer | a panel rests on its 2 joists (`need 1`: it sags and holds on one); a joist rests on both ends (`need all`) | burnt or broken joists drop their panels into the space below |
| Prop (bench, shelf, table, urn) | the existing Breakable, unchanged | rests on the tiles or boards under its footprint (found at build by a downward shape query, `need 1`) | when the tiles under it crater it drops (a FallingBlock of its whole shape, then its own chunks) |
| Hanging thing (chandelier, lantern, banner rod) | its Breakable + a chain Breakable ("iron", low hp) | `hangs_from` the block or joist it is fixed to (via the chain) | the chain broken or its anchor gone: it falls whole |
| Rider (torch, candles, ivy, a painted panel, a fire bucket, a downpipe, books on a sill) | NOT a Breakable: visuals (and lights) parented to a block | moves with its block; a light rider fades out over 0.3 s when its block falls or bursts | goes with its block, so nothing ever floats |

### 5.4 The fountain's water

DESIGN requires a water source in every map. When the basin breaks, the water stays a source: the water Area3D (group
`water_source`) is replaced by a shallow pool at floor level (the floor's crater or the flagstones around, radius
`masonry.pool_r_m`), still in the group, its surface drawn by the existing water shader, with `Matter` wet cells under
it. Fire always has an answer, and the pool is a hazard both players see (it wets robes).

---

## 6. The cross-Breakable support graph

### 6.1 Data

`Structure` holds, per node (block, tile, prop, or hanging thing), indexed by node id (assigned in build order, the same
on every peer):

```
rests_on: Array[PackedInt32Array]   what holds it up
carries:  Array[PackedInt32Array]   the reverse
need:     PackedInt32Array          1, 2, or NEED_ALL (-1)
group:    PackedInt32Array          -1, or its arch/ring group (AND over the group)
grounded: PackedByteArray           rests on bedrock (or on something outside the graph that never falls)
alive:    PackedByteArray           still carrying (Breakable.carrying)
state:    PackedByteArray           SLEEP, CREAK (waiting to fall), QUEUED, FALLING, LYING, GONE
```

Memory: about 60 bytes a node (measured objects are the Breakables; the graph itself is packed arrays).

### 6.2 How links are found (offline, in the tool)

For two blocks A (upper) and B (lower): A rests on B when A's bottom voxels lie directly on B's top voxels over at least
`masonry.rest_min_frac` (0.15) of A's footprint, or at least 2 voxel columns for slender blocks. Links between assets
(a statue's feet on a plinth placed separately, a gallery's joist ends on a wall's corbels, a prop on a tile) are found at
build by `Structure.link_across()`: for every node with an unlinked bottom, a shape query 2 cm below its footprint
against the map's Breakables; deterministic order (by node id), the overlaps measured by AABB intersection.
`hangs_from` links are declared (the tool and the map script name them; never guessed).

### 6.3 Semantics

A node is HELD when it is grounded, or when (rests_on alive and held) count >= need (`NEED_ALL`: every one), or when it
hangs from a held node; and, if it has a group, every member of the group is held by these rules with the group's
internal links ignored (an arch ring holds as a whole on its two springers). A node not held falls.

Masonry in running bond with `need 1` corbels: a breach leaves a stepped triangle above it, as real walls do. Blocks
are not held sideways by mortar (there is none in this model) except through explicit groups; this is the readable rule:
"what has nothing under it falls".

### 6.4 When something is lost: the local search (measured, section 1.3)

`Structure.lost(node, cause)`: the node stops carrying. For each node it carried, push it onto a frontier. Pop in a fixed
order (by graph distance from the cause, then id); for each, `held_now(n)` = a memoised depth-first search DOWN through
`rests_on` (and `hangs_from`, and the group rule) for a grounded node, using only alive nodes. Not held: mark CREAK,
push its `carries` onto the frontier. The memo lives for the one event (cleared after). Costs measured: 21-103 µs for a
15-block fall in a 1920-block map; it does not grow with the map.

Several losses in one step are processed in the order they were reported (Breakable pid order inside one blow), so the
same blows give the same falls on every peer.

### 6.5 Creak, queue, budget, determinism

- A node marked CREAK waits `structure.creak_s` (0.25 s; arches and lintels `structure.creak_arch_s` 0.5 s) before it
  may fall: the anticipation beat (dust trickles from its joints, a groan; section 13). During the wait it still holds
  what it holds (it is still a static body), so the cascade reads top-down from the break, never all at once.
- After the creak it is QUEUED. Each physics step `Structure` wakes at most `structure.wake_per_tick` (6) queued nodes,
  in queue order (creak end time, then graph distance, then id). Waking = `fall_whole()` (section 7), a few µs of script
  and one box body each (measured: 60 blocks for 3-10 ms of script, about 1 ms a tick of solver).
- Columns and statues do not fall block by block: when a node of family `drum`/`statue_part`/`capital` is lost, the
  stack above it goes over as ONE FallingShaft (`fell_stack`), costing one wake.
- **Chain-collapse budget**: per step at most `structure.wake_per_tick` (6) wakes, `structure.burst_per_tick` (2)
  chunk bursts, `debris.live_max` (32) moving pieces in all (section 7.3). A long chain (a whole wall face) takes
  several tenths of a second to come down: that is the readable cascade the effects bar asks for, not a cost hack.
- Determinism: node ids, queues and frontiers are ordered by integers; no draw of chance except the existing
  `hash("pid:i:hits")` seeds; timings are counted in physics steps (`creak_s x 120`), not wall clock. The physics gate
  runs with one worker thread (tools/gate.sh), so the same blows give the same rubble (tested by hashing rest
  transforms, section 16).

### 6.6 The build-time validator

`Structure.validate()` (tests and debug builds only): a full flood from the grounded nodes must reach every node (no
block floats at build); no `rests_on` cycle without a grounded member; every `need` is satisfiable; every through-layer
node is marked; every `hangs_from` target exists. A map that fails does not load in tests.

---

## 7. Waking, falling and breaking

### 7.1 A block falls whole

`Breakable.fall_whole(cause) -> FallingBlock`: the block's static shape and its draw cell entry are removed (the cell
switches to per-block meshes on its first change, section 11.5); a `FallingBlock` (RigidBody3D, layer RUBBLE, the
existing rubble mask, `continuous_cd`, mass = litres x density, its box or convex shape, its whole mesh when drawn)
takes its place with the block's transform and zero velocity (gravity does it; a blast's push is added when the cause
was a blast). Contact monitoring is on only while it falls (as FallingShaft).

### 7.2 Where it lands

On a contact impulse >= `masonry.land_break_J` (by kind: stone 90, marble 70, wood 60, plaster 20, glass 0) once it has
fallen at least `masonry.land_min_drop_m` (0.6), it bursts into its chunks (from the cached template), the chunks keeping
its motion x `masonry.land_keep` (0.4). If the step's burst budget is spent, or the live-piece budget is full, it does
not burst: it lies whole (a whole block is good rubble and good cover). A FallingBlock that hits a wizard gives ONE
blunt blow per fall through HitQueue, its speed x `masonry.fall_hit_kg` capped at `masonry.fall_hit_J_max` (as
`cover.topple_hit_*`), and only above `Breakable.J_MIN`.

### 7.3 The live-piece budget and CAP 220 (Debris)

- `Debris.count(p)` registers every rubble body (chunk pieces, falling blocks, shaft bands, stumps).
- **Live** (moving, not frozen) bodies are at most `debris.live_max` (32, section 1.2). When a new body would exceed it,
  the OLDEST moving body that lies on ground and moves slower than `debris.fix_mps` is fixed where it is now
  (`freeze_mode STATIC`; as `Breakable.Piece` does after a second at rest); if none does, the oldest within
  `debris.air_fix_max_m` (0.3) of ground is set down on it, or on rubble that sinks slowly under it (it is freed again
  within a tenth of a second if that goes on: `_wake`). Only the furniture of the social rooms (meta `whole_fall`) may
  be `debris.live_burst` (24) more, so that two pieces broken at once both come down before the eyes; past that a fast one
  is stopped where it first touches ground.
- **Nothing hangs in the air** (`Debris.stood_on`): ground is what the solver's own contacts show under a piece: the world,
  a heap, or a piece fixed on ground itself. A piece still moving or waiting for its moment is none, nor is a man (he gets
  up again). The rule holds for the budget, for a piece's own second at rest and for a falling block. What a fixed piece
  lay on is remembered, in a heap too: when it goes (a table breaks, a piece is picked up, ice thaws), the piece falls.
- **Lying** bodies are at most CAP (220; 70 at low quality) as today; the oldest lying one sinks away first (a 0.6 s sink
  into the floor with a dust puff, never a pop).
- **Gameplay-sized** pieces (`litres >= debris.gameplay_litres`, 25 L, about a 0.3 m cube) are bodies on the host and
  everywhere (solid rubble, cover, earth/telekinesis ammunition). **Smaller pieces** are never bodies: chunks under the
  threshold become Fx debris (drawn peers only) at their place with their velocity. The chunk tool keeps most chunks of a
  reach-zone block above the threshold (k 4-6 of a 0.19 m^3 block is 30-50 L each).

### 7.4 Merge: old debris becomes heaps

Every `debris.merge_every_s` (2 s), lying bodies older than `debris.merge_after_s` (6 s) that share a `debris.merge_cell_m`
(2 m) cell merge into one **heap**: one StaticBody3D holding their convex shapes (static compounds cost nothing to the
solver) and, drawn, ONE merged mesh (`SurfaceTool.append_from` of their meshes, built over several frames, at most
`debris.merge_per_tick` (8) pieces a step). A heap counts as its pieces in CAP (so CAP still bounds memory) but is one
node and one draw call. A piece that a spell or a wizard moves leaves its heap (the heap is rebuilt without it).
Telekinesis grabbing a heap piece (later phase) takes it out the same way.

### 7.5 Burst budget

`structure.burst_per_tick` (2) bursts a step (blows, landings, collapses all share it); a blow beyond it is applied in
full (hit points, events, effects) but its pieces come off on the next step. Target after the template cache: a burst
under 0.3 ms; the budget is raised to what the measured cost allows (tested).

---

## 8. The floor

### 8.1 Layers

```
y = 0             top of the floor's TOP LAYER: tiles (Breakables, family "tile"), 0.15-0.25 m thick
y = -t            top of the BEDROCK: one StaticBody3D box under the whole arena (LAYER_WORLD), never breaks
```

`FloorLayer.build(holder, asset, rect, t)` places the tile asset (generated or sliced from the map's floor sculpt: the
slabs ARE the tiles: the courtyard's 1.0 x 1.5 m field slabs, its 0.5 m setts, the library's 1.2 m slabs) and the
bedrock. Tiles are grounded (they rest on bedrock). A crater is at most one tile deep (`floor.crater_depth_m` = the
top layer's thickness, 0.2 m): nobody falls into an abyss, and the duel space stays fair.

### 8.2 Cratering

An area hit on the floor (StructureHits, section 14) of power P at point C: tiles whose centre is within
`spell.blast_crater_m` (a + b x P, the existing key) of C take the blow by the `(1 - d/r)^1.5` falloff; a tile that
breaks bursts (gameplay chunks lie in the crater, small ones are Fx), revealing the bedrock top, which is drawn as rough
bedding stone (a crater decal on the bedrock's material: darker, rubble-textured). Tiles at the crater's rim that took a
blow but did not break get a crack decal (chipped, as a Breakable chips today). Craters never stack below bedrock.
Props and walls that rested on a broken tile drop to bedrock (0.2 m) by the support graph: a short drop, no burst.

### 8.3 Marked through-layers

A through-layer is a set of floor nodes with `through: true` and NO bedrock under them: the frozen lake's ice sheet
(over water), a wooden bridge (over a chasm), a wooden gallery floor (over the floor below). They rest on their own
supports (ice on the lake's edge and on its neighbours; boards on joists). Broken, they open onto what is under them.

**Readability rule (tested):** what breaks through never looks like stone; what looks like stone never breaks through.
Through-layers are wood (boards with visible gaps and joists seen from below) or ice (translucent, with the water's
colour under it). Every through-layer node carries the meta `through` and its asset a `through_marker` visual (an edge
trim: the wood's end grain, the ice's rim). There is no wooden floor in reach over bedrock, and no stone floor over a void.

---

## 9. The academy ward (the arena bound)

Naming: the arena bound is `AcademyWard` everywhere in code and docs, never "Ward" alone: "Ward" is the player's shield
spell (DESIGN "Ward", the empty hand), which goes out in the final test at 60 s. The academy ward NEVER goes out.

### 9.1 Placement

A closed box around the playable volume: four vertical planes and an optional lid (`ward.lid_m`: the courtyard is open to
the sky, so its lid is at 12 m; the library's is above its vault). Each vertical plane stands BEHIND the outer wall AND
the structure behind it (section 10): at `ward.behind_m` (>= 2.4 m) behind the outer wall's outer face. Nothing that can
be broken stands outside the ward; what is outside is scenery (drawing only, unreachable by any spell or piece), and
nothing inside rests on anything outside (validated: section 6.6).

### 9.2 Collision

One StaticBody3D, `collision_layer = LAYER_WORLD | SpellLayers.LAYER_WARD` (1 | 128), `collision_mask = 0`, thin boxes
(0.2 m) per plane. Because it is on the WORLD layer, everything that meets the world meets it, with no mask change
anywhere: a wizard's parts (and his ground ray), missiles (Weapons collide with WORLD: they stop and burst on it),
rubble and falling blocks, the dead, the magister camera's ray (the camera never leaves the arena). It is not a
Breakable: `Combat` and `StructureHits` ignore it (`is Breakable` is false). An area blast does not pass it (the query
for Breakables beyond it is cut by a ray test from the blast centre to the candidate, ward layer only).

Physics material: friction 0.4, bounce 0.25 (a magical give: a thrown wizard or block rebounds a little rather than
stopping dead). A wizard slammed into it takes the blow Combat computes for any wall; the ward is not softer or harder
than stone (no ring-out, no free hits).

### 9.3 Seen, never invisible

Three layers of reading, cheapest first:

1. **The ward line (always visible):** a row of ward stones on the bedrock at the ward's foot and on the parapet line
   where it rises above walls: small carved posts every 2 m with a faint inlaid glow (emission <= 0.2 luma, the academy's
   brass-parchment hue). Once a wall is breached, a player sees the line before anything else beyond the breach.
2. **Proximity shimmer:** the veil (below) fades in when a wizard (any) is within `ward.show_m` (3.0 m) of a plane:
   alpha 0 at 3 m, `ward.near_alpha` (0.35) at 0.5 m, under the wizard's position (a soft disc of radius 2.5 m on the
   plane). The shader receives up to 4 wizard positions (uniform array).
3. **Hit ripple:** a spell, a piece, a body hitting it starts a ripple ring at the contact: expanding at 6 m/s for 0.6 s,
   peak alpha 0.6, a bright core at the contact for 3 frames (the impact frame), then a fading wake behind the ring; the ring bends the pattern as it passes. Up to
   8 ripples at once (uniform array, oldest replaced). Hits come from: the spell impact code (a missile's collider `is
   AcademyWard` -> `ward.touched(at, power)`), and a skin Area3D 0.3 m in front of each plane (layer 0, mask BODY |
   RUBBLE | WEAPON) whose `body_entered` reports bodies arriving faster than `ward.touch_min_mps` (1.5).

The veil (shaders/academy_ward.gdshader, procedural, no textures; the honeycomb lattice it replaces read as flat and
foreign to the academy). Three concept looks behind one switch, `ward.style`, for Guy to choose from (the bible's 6.5
line on "large faint square cells" follows his choice):

- **0 Woven light:** a loose tapestry of slubbed threads of light, warp and weft, wandering and fraying, over-under at
  the crossings (the thread beneath dims), small carved rune knots (voxel-stepped) on about one crossing in seven; three
  woven layers at three depths (0, 0.45 and 1 x `ward.depth_m`) that drift slowly apart (`ward.drift_mps`); a hit plucks
  the threads (they brighten and bend with the ring). Thread spacing `ward.weave_m`.
- **1 Leaded veil:** large irregular panes (`ward.pane_m`, taller than wide) of faint old glass (streaks, seeds) in a
  hand-bent leading whose two edges catch the light (one more than the other, as the moon falls; brighter edge-on); most
  panes hold an engraved sigil (rings, spokes, an inner polygon, dots; a lit lip on the engraving) turning slowly, seen
  through the glass at a depth and shifted by the pane's own lean (refraction), its ghost and a soft glow deeper in; a
  hit runs light along the leading with the ring.
- **2 Aurora script:** a curtain of soft vertical folds and fine rays swaying slowly, lines of an original runic script
  (a stem and one to three branches per glyph: bars, diagonals, hooks; voxel-stepped) rising through it at two depths,
  in phrases with gaps between words, motes climbing; a hit makes the script flare and pushes it out with the ring.

Common to all three: unshaded, blended by alpha (never an additive blob, albedo <= 1 so it never blooms), colours of
C* <= 25: the academy's brass-parchment (`ward.color_rgb`) in front, a cool moon-grey (`ward.deep_rgb`, no green or lilac cast) for what lies deep,
a warm ivory (`ward.flare_rgb`) only in the impact core and the brightest highlights. Depth is parallax (each layer's
pattern is offset by the view: `uv + view_t * depth`), the deeper layers dimmer, cooler and softer, and a veil seen
edge-on reads thicker (fresnel). Grain: nothing is perfectly even. The disc under a wizard has a ragged rim (its heart
is the documented rule above). It must not read as any school: not the air school's pale streaks, not levitation's
lilac, not ice shards (critic check plus a test that its colour and its deep colour are at least `ward.min_school_dE`
(20, CIEDE2000) from every launch school's colour in data/schools.json). Its shape languages (threads, leading, script
fixed to the wall, never moving with the camera) are used by no spell, and none is the player's Ward (a pane of square
light tiles in front of the camera).

Readability rule (tested):** what breaks through never looks like stone; what looks like stone never breaks through.
Through-layers are wood (boards with visible gaps and joists seen from below) or ice (translucent, with the water's
colour under it). Every through-layer node carries the meta `through` and its asset a `through_marker` visual (an edge
trim: the wood's end grain, the ice's rim). There is no wooden floor in reach over bedrock, and no stone floor over a void.

---

## 9. The academy ward (the arena bound)

Naming: the arena bound is `AcademyWard` everywhere in code and docs, never "Ward" alone: "Ward" is the player's shield
spell (DESIGN "Ward", the empty hand), which goes out in the final test at 60 s. The academy ward NEVER goes out.

### 9.1 Placement

A closed box around the playable volume: four vertical planes and an optional lid (`ward.lid_m`: the courtyard is open to
the sky, so its lid is at 12 m; the library's is above its vault). Each vertical plane stands BEHIND the outer wall AND
the structure behind it (section 10): at `ward.behind_m` (>= 2.4 m) behind the outer wall's outer face. Nothing that can
be broken stands outside the ward; what is outside is scenery (drawing only, unreachable by any spell or piece), and
nothing inside rests on anything outside (validated: section 6.6).

### 9.2 Collision

One StaticBody3D, `collision_layer = LAYER_WORLD | SpellLayers.LAYER_WARD` (1 | 128), `collision_mask = 0`, thin boxes
(0.2 m) per plane. Because it is on the WORLD layer, everything that meets the world meets it, with no mask change
anywhere: a wizard's parts (and his ground ray), missiles (Weapons collide with WORLD: they stop and burst on it),
rubble and falling blocks, the dead, the magister camera's ray (the camera never leaves the arena). It is not a
Breakable: `Combat` and `StructureHits` ignore it (`is Breakable` is false). An area blast does not pass it (the query
for Breakables beyond it is cut by a ray test from the blast centre to the candidate, ward layer only).

Physics material: friction 0.4, bounce 0.25 (a magical give: a thrown wizard or block rebounds a little rather than
stopping dead). A wizard slammed into it takes the blow Combat computes for any wall; the ward is not softer or harder
than stone (no ring-out, no free hits).

### 9.3 Seen, never invisible

Three layers of reading, cheapest first:

1. **The ward line (always visible):** a row of ward stones on the bedrock at the ward's foot and on the parapet line
   where it rises above walls: small carved posts every 2 m with a faint inlaid glow (emission <= 0.2 luma, the academy's
   brass-parchment hue). Once a wall is breached, a player sees the line before anything else beyond the breach.
2. **Proximity shimmer:** the veil (below) fades in when a wizard (any) is within `ward.show_m` (3.0 m) of a plane:
   alpha 0 at 3 m, `ward.near_alpha` (0.35) at 0.5 m, under the wizard's position (a soft disc of radius 2.5 m on the
   plane). The shader receives up to 4 wizard positions (uniform array).
3. **Hit ripple:** a spell, a piece, a body hitting it starts a ripple ring at the contact: expanding at 6 m/s for 0.6 s,
   peak alpha 0.6, a bright core at the contact for 3 frames (the impact frame), then a fading wake behind the ring; the ring bends the pattern as it passes. Up to
   8 ripples at once (uniform array, oldest replaced). Hits come from: the spell impact code (a missile's collider `is
   AcademyWard` -> `ward.touched(at, power)`), and a skin Area3D 0.3 m in front of each plane (layer 0, mask BODY |
   RUBBLE | WEAPON) whose `body_entered` reports bodies arriving faster than `ward.touch_min_mps` (1.5).

The lattice (shaders/academy_ward.gdshader, procedural, no textures): a fine hexagonal weave with small runic nodes at
the vertices, 0.25 m cells, unshaded, blended by alpha (never an additive blob), colour the academy's brass-parchment
(C* <= 25: never saturated; magic is the only saturated thing on screen), value-driven. It must not read as any school:
not the air school's pale streaks, not levitation's lilac, not ice shards (critic check plus a test that its colour is at
least `ward.min_school_dE` (20, CIEDE2000) from every launch school's colour in data/schools.json). Its shape language
(a fixed regular lattice that does not move with the camera) is used by no spell.

Readability rule (tested): a wizard can never touch a ward plane that was invisible to him: the shimmer reaches
`ward.near_alpha / 2` at least `ward.warn_m` (1.0 m) before contact for any approach speed a wizard can walk or dash.

### 9.4 Cost

A handful of static boxes, 4-6 Area3D skins (pairs only with bodies near them), one shader on 4-5 large quads. A plane's
quad is drawn only while a wizard is within `ward.show_m` of it or a live ripple can reach it (AcademyWard._process):
nobody near, nothing drawn. When drawn, the shader computes its mask (4 wizards, 8 ripples) first and discards a pixel
with nothing to show before any pattern work, so the pattern costs fill only inside the discs and ripples. No loop over
many steps: the woven light is three layers of a few noise taps, the leaded veil a 2 x 9-cell pane search and three
sigil evaluations, the aurora script two glyph lookups and a curtain. Measured on the software renderer (lavapipe, a
ward quad filling a 960 x 540 frame, a wizard at 0.5 m, medians over 200 frames, interleaved): the old honeycomb cost
+92 ms over the empty frame, the mask alone (a plane drawn, nobody within its disc) +58 ms, woven light +202 ms (+235
with two ripples), leaded veil +199 ms (+211), aurora script +176 ms (+183): about twice the honeycomb where the ward
fills the screen, nothing where nobody is near. Software milliseconds are no GPU's; read them as ratios.

---

## 10. Behind the wall

An outer wall breaks onto MORE STRUCTURE, never onto void or onto the ward directly. Per map, behind every outer wall:

| Kind | What | When |
| --- | --- | --- |
| Rooms | a corridor or cloister walk 2.4-3.0 m deep: its own floor (tiles over bedrock), a back wall (big ashlar), cross walls every 6-8 m, a ceiling of slabs on the walls (or open to the sky in the courtyard's cloister), riders for life (a bench, a door, a lantern, shelves) | behind walls with openings (gates, doors, windows) and where the map's art shows rooms behind |
| Earth | a rammed-earth bank of 1.0 m earth blocks to the ward line, its face showing roots and stones | behind blind walls, retaining walls, and the foot of towers |
| Thickness | a second wythe of big ashlar (the wall is 1.2-1.6 m thick) | where the wall carries a lot above (the library's outer walls under the vault) |

Rule: from any point in the duel space, a ray through any breach meets breakable structure (or earth) before it meets
the ward (tested over a grid of rays from both spawns: no ray from the duel space reaches the ward without first meeting
a structure node or passing a breach that is itself inside the structure). The behind-structure uses big blocks and low
chunk counts (few people ever reach it), and is lit by what lights the room it opens on, plus a dim fill so a breach
reads as "more academy, darker", never black void.

---

## 11. Performance budgets

### 11.1 The numbers

| Budget | Value | Why (measured, section 1) |
| --- | --- | --- |
| Sleeping Breakables in a map | <= 3000 (`structure.max_nodes`) | solver cost unmeasurable to 2000; 9.4 KB and 0.05 ms build each; 3000 = 28 MB, ~160 ms build headless |
| Wakes a step | `structure.wake_per_tick` = 6 | 60 whole blocks woke for 3-10 ms of script in one step; 6 a step is < 1 ms |
| Chunk bursts a step | `structure.burst_per_tick` = 2 (raised after the template cache is measured) | 2.2-3.1 ms each today |
| Moving rubble bodies | `debris.live_max` = 32 | 220 moving: 25-35 ms a step; 48: 8.8 ms; 24: 7.9 ms (the first half second, loaded machine) |
| Lying pieces | CAP 220 (70 low) | as today; heaps make them one node per 2 m cell |
| Area hits on Breakables a step | `structure.hits_per_tick` = 12 | each `struck` is a few µs, but each may burst; the burst budget is the real limit |
| Support search per event | no budget needed | < 0.1 ms whatever the map's size |
| Physics tick with two fine wizards during the worst collapse (the gate) | mean over the 0.5 s after the wake <= baseline + 2.0 ms; no step over 8.33 ms on a quiet machine | the duel's budget (DESIGN "בדיקת ביצועים (8.33 ms)") |

### 11.2 Sleep

Everything a map builds is a StaticBody3D until it falls: zero solver cost. A FallingBlock or a piece fixes itself after
`Breakable.Piece`'s rule (1 s at rest, 7 s at most) and then is static again. A woken prop that did not move (a crater
too small to drop it) never becomes a body.

### 11.3 LOD of far debris (drawn peers)

Rubble farther than `debris.lod_far_m` (25 m) from the camera casts no shadow; heaps use a decimated merged mesh (every
second voxel face merged by the greedy mesher at build of the heap) beyond it; Fx dust and chips beyond 40 m are not
spawned. `visibility_range_end` on lying pieces at 60 m (fade). None of this changes physics or the network.

### 11.4 Memory

Per block: 9.4 KB (measured). A 3000-block map: about 28 MB for the bodies, plus the merged cell meshes (the same
triangles the map's art has today) and, per drawn burst, the chunk meshes (shared resources from the template cache, so
a burst allocates nodes, not meshes).

### 11.5 Drawing (render cost)

Thousands of MeshInstance3D would cost thousands of draw calls (lavapipe in the renders, low-end GPUs in play). Intact
masonry is drawn by DRAW CELLS: one merged mesh per cell (about 2 x 2 m of wall, 4 x 4 m of floor), from
`<name>_cells.glb`, so a 2000-block courtyard is about 150 draw calls of structure (today's walls are 4 big meshes; the
cells are 30-40x more calls but far fewer than one per block). On the first change inside a cell (a block chipped, woken
or removed), the cell's merged mesh is hidden and its intact blocks are drawn as their own block meshes (from
`<name>_blocks.glb`) from then on. Generated assets whose blocks repeat (the test room's ashlar, the behind-structure)
may instead use a MultiMeshInstance3D per block model and per cell. Measured in the conversion's render pass (draw calls,
primitives, lavapipe frame time) before and after.

---

## 12. Network

Host authoritative (DESIGN "רשת והוגנות": "only big pieces that matter to play are synced from the server; small
fragments are decoration each machine runs itself").

| What | Synced how | Size |
| --- | --- | --- |
| A blow on a Breakable (block, tile, prop) | host -> all: `[pid, at xyz, J, dir xyz, gone]` (Wrecksmith's "mapb" row, unchanged in shape), as today for map props | 9 numbers |
| Support falls | NOT sent: every peer runs the same graph on the same blows (deterministic, section 6.5) and gets the same CREAK/QUEUED order | 0 |
| Gameplay-sized bodies while they move (falling blocks, shafts, chunks >= `debris.gameplay_litres`) | in STATE (30 Hz, NetMsg.STATE already says "big debris only"): `[body id, pos (3 x int16 mm-ish), rot (4 x int16)]`, only while moving, at most `debris.live_max` (32) | 16 B each; 32 x 16 x 30 = 15 KB/s at the very worst, usually 1-3 KB/s |
| A body coming to rest | host -> all: its final transform and "fixed" (so every peer's rubble lies exactly where the host's lies: cover must match) | 16 B once |
| Small chunks, dust, chips, heaps' meshes, the ward's shimmer | never sent (local; each peer draws its own) | 0 |
| A late joiner | "gone" list (pids) + the transforms of the lying gameplay bodies + the heaps' member lists | one message |

Body ids: `pid * 16 + chunk index` (a falling block is chunk 15). A guest never breaks anything by itself (as today:
`Breakable.told`); its local graph runs only on the host's word. The NetMsg contract changes (a BREAK message and the
STATE field for debris, the rest message) go through Claude (contracts rule); this spec proposes them, the build task
asks for them.

---

## 13. Effects (picture and sound)

Judged by the independent effects critic against docs/style/effects_bar.md, in a loop, before anything ships. Every
break has the bar's four beats: anticipation, release, impact, dissipation.

### 13.1 Beats of a collapse

| Beat | Picture | Sound | Timing |
| --- | --- | --- | --- |
| Blow (a chip) | the struck block's nearest chunks fly; Fx chips in the material's chip colour; a puff of dust from the contact (existing `_dust`) | the material's hit: chunk grains at F = voxels freed | the blow's frame |
| Anticipation (CREAK) | dust trickles from the joints of every creaking block (a thin falling stream, 8-12 particles a second per block, the material's dust colour), the block shifts 1-2 cm down and tilts 0.5-1 degree (its static transform, eased) | a stepped groan: stone/marble S and M grains accelerating (world_column_groan recipe), wood creaks (wood M grains 8-12/s) | `structure.creak_s` (0.25 s; arches and lintels 0.5 s) |
| Release | the block drops; a dust curtain from the gap it leaves (a flat sheet of dust, not a ball) | a sharp crack tick (marble/stone S) on the release frame | the wake step |
| Impact | a landing burst: chunks, a ground-hugging dust ring (radial, low, lifting 0.3-0.8 m), chips | the crash: a low body + a chunk burst at F (up to 24 grains), choke for marble/ice | the landing contact frame (within 1-2 frames) |
| Dissipation | the dust settles over 1.5-2.5 s (slower falloff, sinking), fresh faces stay lighter (the chunk "fresh" colour already in the art), a scatter decal on the floor | settle knocks: one grain per landing chunk above 1.5 m/s, at most 20 a second game-wide (sound_style 3.3) | 0.5-2.5 s |
| Cascade | each block in a chain repeats the beats; the dust of the whole collapse merges into one rising cloud from the breach (a bigger, slower plume when more than 10 blocks fall within a second) | grains per block, voices capped (12 per event, 24 game-wide) | the chain's duration |

Readable in 0.5 s from 12 m: the creak dust and the shift must read at duel distance (tested in the foe view render);
dust is the material's colour, never a white additive blob; a collapse never hides a wizard for more than 0.5 s at head
height (dust density at 1.2-1.8 m capped, `debris.dust_head_alpha` 0.3, as the library plan's smoke rule).

### 13.2 Per material

| Kind | Dust (colour, amount) | Chips | Fresh face | Grain set (sound_style 3.2) | Fallback today |
| --- | --- | --- | --- | --- | --- |
| stone | warm grey, medium | angular grey | lighter, warmer | stone (D3-F5, k 1.2) | `crunch`, `thud` |
| marble | pale, little | white wedges, glints | near white | marble (A3-A5, k 1.4, choke) | `crunch`, `thud` |
| slate | dark grey, little | thin dark plates | blue-black | stone, an octave up on S | `crunch` |
| wood | brown, little; splinters | long splinters | pale raw wood | wood (D3-C5, k 0.9) | `chop`, `crunch` |
| plaster | white, a LOT (it is the dusty one) | flakes | white | stone S only, -6 dB, plus noise puff | `crunch` |
| earth | brown, much, low | clods | darker, wet-looking | stone L an octave down, short | `thump` |
| glass | none; shards (Fx, glinting, falling) | shards | - | ice set, choke, brighter tick | `shatter` |
| iron | none; sparks only on hard metal-metal hits | bent bars | - | metal (sound_style "later": ratios 1, 2.76, 5.40, 8.93) | `clang` |
| ice | frost mist | shards | clear | ice (A5-D7, k 1.6, choke) | `crack`, `shatter` |

Sound: the voxel chunk layer of docs/style/sound_style.md (on branch sound/sfx-voxel, not merged yet: 84 grain files
`chunk_<material>_<size>_<take>.wav` and `chunk_burst()`): N = clamp(round(k x F^0.6), 1, 24) grains, F = voxels freed,
crunch-then-trickle onsets, settle knocks. Until it merges, the build uses the existing synthesized break sounds
(`Breakable.KINDS[kind].snd`: crunch, thud, chop, crack, shatter, thump, clang in scripts/autoload/sfx.gd) and leaves a
`chunk_sound` hook per kind so the grain bank drops in without code changes. This is reported to Guy as a gap until then.

### 13.3 The ward's look and sound

Picture: section 9.3. Sound: a hit on the academy ward is the "ward" grain set (harmonic, D4-A6, choke) at F by the
hit's power, with a soft harmonic shimmer tail (200-400 ms); the proximity shimmer is silent below 1 m and a faint
harmonic hum (-30 dB) inside 1 m. It must not sound like the player's Ward spell (cast_ward_* in sound_style 5.1): lower
register (one octave under), no crack (the academy ward never cracks).

### 13.4 The critic's material

The drawn probe `tests/ds_room_probe.gd` renders (<= 12 s each, 1600x900, --fixed-fps 30, H.264 with AAC):
breach (a load-bearing wall knocked through at its foot), arch (keystone out), columns (one column falls, the lintel
follows), stair (balusters snap, a rail falls), statue (the plinth broken, the statue topples and breaks), fountain (the
basin breaks, the pool spreads), floor (a big blast craters the floor), gallery (the gallery's joist burnt/broken, boards
and the bench on them fall through), ward (a wizard walks to the ward, a bolt hits it, a block is thrown at it), and a
foe-view still of a creak at 12 m. Frame sheets at 5-10 fps through each impact, spectrograms of each audio.

---

## 14. Spell hits on structure

- **Missiles** (Bolts: Weapons) hit Breakables through Combat's existing contact path (`Breakable.note`): unchanged.
- **Area hits** (Burst, Nova, a blast payload, a Beam's touch, a Rune going off; HitEvent with `radius_m > 0`):
  `StructureHits.area(ev)` queries Breakables in the sphere (`PhysicsShapeQueryParameters3D`, LAYER_WORLD, at most
  `structure.area_max` (48) results, sorted by distance then pid), each takes `J = P x (1 - d/r)^1.5` at the point of its
  shape nearest the centre (as SpellHits.area for parts), skipped under `Breakable.J_MIN`; blows go through HitQueue's
  Breakable lane (at most `structure.hits_per_tick` (12) a step, nearest first, the same order on every peer).
- **The floor**: the same query includes tiles; the crater rule (section 8.2) uses `spell.blast_crater_m`.
- **Element side**: heat, wet, cold on blocks and tiles go into `Matter.props` by pid (the existing sidecar). Wood burns
  through `burn_away` (P3-4's PropFire) and the support graph does the rest (a burnt joist drops its boards). Ice spell
  walls and the ice sheet melt to water cells (P3-4). Stone does not burn (the readability rule of the maps).
- **Earth and telekinesis ammunition**: gameplay-sized lying pieces and heap members are in group `ammo` with their
  kind and litres; the spells take them (later phases) and the heap rebuilds without them.

---

## 15. Tuning keys (data/tuning.json; doc "החלטות על פיזיקה והרס" unless said; all `impl: true`)

```
masonry.hp_ref_m3            0.19     a reference ashlar's volume: hp scales with volume / this
masonry.hp_scale_min / _max  0.35 / 3.0
masonry.carry_frac           0.5      a chipped block still carries while this share of its litres is left
masonry.rest_min_frac        0.15     the footprint share that makes a rests_on link (tool and runtime)
masonry.land_break_J         {"stone": 90, "marble": 70, "slate": 50, "wood": 60, "plaster": 20, "glass": 0, "iron": 400, "earth": 40, "ice": 60}
masonry.land_min_drop_m      0.6
masonry.land_keep            0.4
masonry.fall_hit_kg          25       as cover.topple_hit_kg ("מה נלקח כמו שהוא")
masonry.fall_hit_J_max       40
masonry.pool_r_m             1.4      the fountain's water as a pool on the floor (doc "כללי בניית מפות ל-PvP")
structure.creak_s            0.25
structure.creak_arch_s       0.5
structure.wake_per_tick      6
structure.burst_per_tick     2
structure.hits_per_tick      12
structure.area_max           48
structure.max_nodes          3000     ("ביצועים: הכול ישן")
floor.tile_t_m               0.2      the top layer's thickness = the deepest crater ("רצפה: בורות רדודים")
floor.crater_depth_m         0.2
debris.live_max              32       ("עד 220 חתיכות פזורות")
debris.gameplay_litres       25       ("רק חתיכות גדולות מסונכרנות", doc "רשת והוגנות")
debris.air_fix_max_m         0.3
debris.live_burst            24
debris.fix_mps               1.2
debris.stood_s               0.1
debris.merge_after_s         6
debris.merge_every_s         2
debris.merge_cell_m          2
debris.merge_per_tick        8
debris.lod_far_m             25
debris.dust_head_alpha       0.3
ward.behind_m                2.4      ("קירות החוץ ... ומאחוריהם יש עוד מבנה")
ward.lid_m                   12       the default lid height; a map overrides it (the room: 6, the library: 13.5)
ward.show_m                  3.0      ("מנצנץ כשמתקרבים אליו")
ward.near_alpha              0.35
ward.warn_m                  1.0
ward.touch_min_mps           1.5
ward.min_school_dE           20
```

The existing `cover.*`, `spell.blast_crater_m`, `spell.hit_queue_per_tick` and `Breakable.CAP/CAP_LOW` stay. No number
in the code without a key.

---

## 16. Tests

Logic suites (tests/destruction/, run by tests/run_suites.gd, no physics):

1. `support_graph` - held/not held for need 1, 2, all; arch groups (AND); hangs_from; the local search equals a full
   flood on 200 seeded random structures and random removals (the property test); determinism of the frontier order;
   no cycles accepted by the validator.
2. `masonry_layout` - the generator: running bond, openings (window lintel present, arch has springers, odd voussoirs,
   a keystone), no two blocks overlap, every block held at build (validator), block sizes within the family's buckets,
   json schema (`v`, ids contiguous, links in range).
3. `destruction_data` - every new tuning key exists with a doc; every kind in Breakable.KINDS has hp, density, dust,
   chip, sounds; data/masonry.json families valid; the ward's colour is >= `ward.min_school_dE` from every launch school.

Physics gate suites (tests/test_ds_*.gd, added to tests/GATE.txt and GATE.min):

4. `test_ds_wall_breach` - 3 foot blocks of a load-bearing wall broken: exactly the blocks the graph says fall (by id),
   the stepped breach remains; after 8 s nothing moves (no awake body); the rest transforms hash the same in two runs.
5. `test_ds_arch` - the keystone broken: after `creak_arch_s` the whole ring falls, the blocks over it that rested only
   on it fall, the wall beside stays; a springer broken does the same.
6. `test_ds_columns_lintel` - two strong hits fell a column (the cover rule) as ONE shaft (fell_stack), the lintel falls
   after its creak, the frieze with it; the other column stands.
7. `test_ds_stair_balustrade` - balusters broken one by one: the rail segment falls when fewer than 2 hold it; a broken
   step leaves the steps above standing on their fill.
8. `test_ds_statue` - the plinth's die broken: the statue goes over whole and breaks into its parts where it lands;
   a wizard under it takes one capped blow (HitQueue).
9. `test_ds_fountain` - a basin segment broken: a `water_source` still exists (the pool), within 8 m of both spawns.
10. `test_ds_floor` - a blast of 4x `cover.strong_hit_J` on the floor at 9 points: craters at most `floor.crater_depth_m`
    deep (a ray down from 1 m always meets something at y >= -t - 1 cm), bedrock never touched, a wall standing on a
    cratered tile drops at most t and does not burst; a body on the gallery's boards falls through when they break.
11. `test_ds_ward` - a wizard walked, dashed and thrown at each plane never crosses it; a bolt stops on it; blocks
    thrown at it stop; 10 s of seeded random blasts next to it: nothing crosses; the shimmer reaches near_alpha/2 at
    least `ward.warn_m` before contact; the ward is never a Breakable and is never hit by StructureHits.
12. `test_ds_behind_wall` - rays from both spawns through every breach made by knocking out a 2 x 2 m hole in each
    outer wall meet structure or earth before the ward.
13. `test_ds_budget` - the 60-block wall collapse of the probe in the room with two fine wizards: live bodies never above
    `debris.live_max`, lying never above CAP, wakes and bursts a step within their keys, the wake queue drains, the mean
    tick over the 0.5 s after the wake within baseline + 2.0 ms (baseline measured in the same run); printed.
14. `test_ds_sleep` - the room (and later each map) built: tick mean within +0.3 ms of the room without structure
    (same run), the build time and memory printed and under the map's budget.
15. `test_ds_determinism` - a scripted sequence of 20 blows run twice: the same gone pids, the same graph event order,
    the same rest transforms (1 mm); and a guest fed the host's BREAK rows reaches the same gone set and graph order.
16. `test_ds_headless_drawn` - the room built headless and drawn: the same Breakables (pid, kind, transform) and links.
17. `test_ds_merge` - 120 pieces lying 7 s: they merge into heaps (node count drops, CAP still counted), a heap piece
    struck leaves its heap.

Existing suites that must stay green: test_breakable, test_destructible (Wrecksmith's), test_ordan_column_topple,
test_ordan_spell_hits, test_ordan_spell_never_hollow, test_ordan_courtyard, test_ordan_no_wrecksmith (no Wrecksmith
names in Ordan's new files).

---

## 17. The destruction test room

`scripts/ordan/maps/destruction_room.gd` (class_name DestructionRoom; same public face as Courtyard: `open`, `build`,
`spawn_duelists`, `play`, `wizards`, `spawns`, `matter`, `hits`, `cam`), opened by `ORDAN_MAP=destruction_room`
(scripts/main.gd, 2 lines). Art: `tools/gen_masonry_art.py` (`dr_*` assets). Never ranked; it is the system's proving
ground and the critic's stage. Night lighting from the courtyard's palette (a moon, two torches as riders, a lantern).

Interior 14 x 10 m: x in [-7, 7], z in [-5, 5], floor y = 0. North is -z.

```
 z=-8.9  ======================= ACADEMY WARD (north plane) + ward line ===============================
 z=-8.6  earth bank behind the corridor's back wall (earth blocks, 1 m)
 z=-8.0  ------------------- corridor back wall (big ashlar, 3.5 m) -----------------------------------
         corridor 2.4 m deep: tile floor, cross wall at x=0, ceiling slabs at 3.5 m, a bench, a lantern
 z=-5.6  ===== OUTER WALL (north), 0.6 m, 4.0 m high, a door at x=+3 (oak) and a window at x=-1 ========
 z=-5    |GALLERY (wood, y=3.0)    |  :                                                    |   top landing |
         |x -7..-3.5, z -5..-2     |  :   C1 (0,-3)======LINTEL======C2 (2.4,-3)           |   y=2.0       |
 z=-3    |bench on it, lantern     |W :                                                    |  (x 4.5..6.5, |
         |hangs below              |A :  window (z -3.2..-2.2, sill 1.0, head 2.0)         |   z -3..-1)   |
 z=-1    |                         |L :                                                    |  STAIR down   |
         |                         |L :  ARCH (z -1.3..+0.3, springing 1.8, crown 2.6)     |  toward +z,   |
 z=+1    |                         |  :  (wall L ends at z=+1)                             |  8 steps 0.25 |
         |                                            FOUNTAIN (1.2, +2.5) r 1.0          |  balustrade   |
 z=+3    |  STATUE on PLINTH (-5.5, +3)                                                    |  on x=4.5     |
         |                         MARBLE TILE PATCH (x -2..1, z 3..5)                    |  (z -1..+3)   |
 z=+5    =============== south wall (0.6 m, 3.5 m) + earth bank + ward =======================================
        x=-7              x=-3.5                 x=0           x=2.4          x=4.5   x=7
 West wall x=-7 and east wall x=+7: 0.6 m, 3.5 m, earth bank 1.6 m behind, then the ward. Spawns: A (-1.5, 0, 4.0)
 facing -z, B (3.0, 0, 4.0) facing -z (side by side: the room is a test stage, not a duel lane).
```

| Element | Where | Built as | Tests and shots |
| --- | --- | --- | --- |
| Floor | the whole room, 1.0 m stone tiles (140), t = 0.2; a 3 x 2 m patch of marble tiles at x -2..1, z 3..5; bedrock under | `floor()` | craters, the marble patch's dust and sound |
| Load-bearing wall L | x = -3.5, z from -5 (bonded into the outer wall) to +1, 3.5 m high, 0.5 m thick; a window (z -3.2..-2.2, sill 1.0, head 2.0, stone lintel); an arch opening (z -1.3..+0.3, 1.6 m wide, springing 1.8, crown 2.6, 9 voussoirs + keystone); it carries the gallery's joist ends on its top course | `wall(openings=[window, arch])` | breach, arch, the gallery losing its bearing |
| Two columns and a lintel | C1 (0, -3), C2 (2.4, -3): marble, 3.0 m (base 0.3, 4 drums 0.6, capital 0.3), r 0.25; lintel 3.2 x 0.5 x 0.5 on both capitals; a frieze course of 3 blocks on the lintel | `column` x 2, `lintel`, `wall(1 course)` | the cover rule (two strong hits), fell_stack, lintel creak and fall |
| Balustraded stair | x 4.5..6.5; 8 steps of 0.25 x 0.5 from z = +3 (bottom) to the top landing at y = 2.0 (x 4.5..6.5, z -3..-1, on two piers of big ashlar); fill of big ashlar; balustrade on the open side x = 4.5: balusters every 0.3 m on a plinth course, rail segments of 1.0 m | `stair`, `balustrade` | balusters and rails, a broken step, the landing's piers |
| Statue on a plinth | (-5.5, 0, +3): plinth 1.0 x 0.9 x 0.8 (base, die, cap), statue 1.9 m dark stone, bareheaded (a robed scholar holding a closed book), cut into 3 parts | `plinth`, `statue(cuts=[0.7, 1.4])` | toppling, crush on a wizard |
| Fountain | (1.2, 0, +2.5): basin r 1.0 of 8 segments 0.45 high, pedestal 2 drums, bowl 2 halves; water Area3D (group water_source) | `fountain` | the pool rule |
| Wooden gallery floor (through-layer) | x -7..-3.5, z -5..-2, top at y = 3.0: 4 joists (0.15 x 0.25) from corbels in the west wall to wall L's top, board panels 1.0 x 0.5; a bench (Breakable wood) on it; a lantern hanging under it by a chain (hangs_from a joist) | `gallery` | breaks through; the bench and lantern fall; burns (with P3-4 fire) |
| Outer wall with the ward behind | north wall z -5..-5.6 (0.6 m, 4.0 m, a door and a window), then the corridor (2.4 m, floor, cross wall, ceiling slabs, back wall), then the earth bank, then the ward at z = -8.9 (lid at 6 m); the other three walls: 0.6 m with an earth bank 1.6 m and the ward behind | `wall`, `corridor`, earth `wall(kind=earth)` | behind-the-wall rays, the ward |

Estimated nodes: about 1100 (outer wall 150, corridor 130, the three other walls 360, earth banks 140, wall L 60,
columns and lintel 18, stair and balustrade 45, statue 6, fountain 12, floor 146, gallery 18, props and chains 4). Probe
cameras: `ROOM_CAM=overview|breach|arch|columns|stair|statue|fountain|floor|gallery|ward|foe12` (foe12: 12 m from a
creaking block, at wizard eye height, for the 0.5 s readability check).

---

## 18. Conversion plan: the Duel Courtyard (base: scripts/ordan/courtyard.gd; dressing: docs/maps/courtyard_dressing.md)

Done after both map branches merge (env/courtyard owns the dressing; p3 owns the cover). The art is sliced, not
redrawn; the env team's approved models are the source of the slices. Every object, and what it becomes:

| Object (where it is built today) | Today | Becomes |
| --- | --- | --- |
| Floor collider (`_floor`: one box 28 x 1 x 24 at y -0.5) | static, unbreakable | the BEDROCK: the same box, its top lowered to y = -0.2 (`floor.tile_t_m`); the map's ground level stays y = 0 (the tiles) |
| `ac_floor` / `env_floor` (20 x 16 m flagstones; field slabs 1.0 x 1.5, setts 0.5, border band, processional strip, rondels, apron) | drawing only | the TOP LAYER: `env_floor` sliced along its own slab joints: each field slab, sett, border band stone, strip slab, rondel disc and apron stone is a tile (stone; slate for the band, strip and rondels; brass inlays are riders of their tiles). About 320 field slabs + 240 setts + 60 band/strip/apron = 620 tiles |
| Dark ground plane beyond the walls | drawing | beyond the ward: scenery (unchanged) |
| Perimeter colliders (`_perimeter`: 4 boxes 0.6 thick, 4 m high) | static | removed: the sliced walls' blocks are the collision |
| `ac_wall_long` -> `env_wall_side` (21.2 m, both side walls, pilasters, cornice) | drawing | sliced masonry: courses 0.5 m (the sculpt's ashlar rows), blocks 0.5-1.0 m, pilasters as stacked blocks bonded in, the cornice as coping blocks; about 2 x 330 blocks |
| The GATE (iron gate in an arched opening 1.8 x 2.9, vestibule 1.2 m deep, stair, lantern, coat peg, keystone with the mark, fire buckets, threshold) | drawing + the perimeter plane | the opening as an arch (springers, voussoirs, the carved keystone), the iron gate leaves as Breakable "iron" hanging from the jambs; the vestibule becomes REAL behind-structure (section 10: rooms): its floor tiles, back wall, the stair's first steps (stair asset), the lantern hanging by a chain, the cloak and buckets riders |
| WINDOWS (lancets, leaded glass, sills with a candle, books, herbs) | drawing | the opening in the masonry with a lintel/pointed head of voussoirs; panes Breakable "glass"; sill objects riders of the sill block; behind the glass the rooms band (section 10) instead of a painted interior |
| A FOUNDER statue + plinth (Cartographer north, Scribe south) with votive candles | one static box | plinth (3 blocks) + the statue sliced into 3-4 parts (`statue(cuts)`), dark stone; candles and flowers riders of the plinth step |
| Bench, notice board, lectern, urns (dressing Breakables) | Breakable | unchanged Breakables, registered in Structure: they rest on their tiles; the notice board's posts and the lectern rest on the floor; the ivy urns' trees fall with the urn |
| Ivy at the corners | drawing | riders of the wall blocks they cover (a block falls, its ivy patch falls with it) |
| `ac_wall_short` -> `env_wall_end` (16 m, the DOOR recess, plain ashlar, scorch, banners) | drawing | sliced masonry; the door's portal with a lintel and the oak double door as 2 Breakable "wood" leaves hanging from the portal blocks; behind the door the rooms band (a vestibule); the scorch a decal rider; banners riders of their rod's wall block (they burn with P3-4) |
| Torches on the pilasters (+ 12 OmniLights) | drawing + lights | riders with lights of their pilaster block: when the block falls or bursts the torch falls and its light fades out over 0.3 s (fair: both players see it); the light list's symmetry test still holds at build |
| Wall tops, near ranges (`env_range_side`, z +-8.6..12, two storeys, roofs) | drawing | split at the ward: in front of the ward the courtyard's ROOMS BAND (a cloister walk 2.4 m deep behind each side wall: tile floor, back wall, cross walls, slab ceiling, a few lit doorways), the ward at +-(8.6 + 2.4 + 0.2); the ranges' faces move back behind the ward line (drawing only; the env team moves their front face to z = +-11.4); behind the end walls the same with a vestibule |
| Mid and far skyline, sky, moon, haze | drawing | beyond the ward: scenery, unchanged |
| Columns x 4 (`ac_column`, Breakable marble, topples) | one Breakable each, FallingShaft | sliced `ac_column` (after the env team's marble tone change): base, 6 drums of 0.65 m, capital; FallingShaft via `fell_stack`; the cover rule (falls in two strong hits) kept by drum hp_mul; the stage-1 probe's HASH is re-baselined in the same change (it is a different body) |
| Low walls x 2 (`ac_low_wall`, Breakable stone) | one Breakable each | sliced into 2 courses of 4 blocks + 4 coping blocks; cover rule kept by hp_mul; `topples` no longer needed (blocks fall by the graph) |
| Fountain (static cylinders + `ac_fountain`, water Area3D, FountainLamp) | static | `fountain` asset sliced from `ac_fountain`: 8 basin segments, pedestal drums, bowl halves; the pool rule (section 5.4); the FountainLamp is a free light over the fountain, hung from nothing, and stays |
| Training screen, spell wall segments | Breakable | unchanged; registered (rest on tiles) |
| The ward | none | AcademyWard: the box at the rooms band's back face, lid at 12 m; ward line on the cloister's back wall foot and on the parapets |

Estimate: about 2000 nodes (walls 900, rooms band 400, floor 620, columns 32, low walls 24, fountain 16, statues 10,
props 10). Within `structure.max_nodes`. Tests to change: test_map_rules' "the floor is unchanged by a blow" becomes
"the floor craters to at most crater_depth; bedrock untouched" (the dressing plan's test 3 and the library's), and the
courtyard dressing plan's "static, unbreakable" row is superseded by this table (to be edited in docs/maps by the env
workflow, not here). The lane and camera-cylinder rules hold at build; after destruction rubble may enter the lane
(that is play).

---

## 19. Conversion plan: the Great Library (docs/maps/great_library.md; scripts/ordan/maps/library.gd on maps/library)

| Object | In the plan | Becomes |
| --- | --- | --- |
| Floor `lib_floor` (nave slabs 1.2 x 1.2 limestone, slate bands at the pier lines, brass meridian with diamonds, spawn dials, aisle flags) | "unbreakable floor" | TOP LAYER over bedrock: sliced at its slab joints: nave slabs (about 230), slate band stones (4 x 13), dials (2, each one tile with brass riders), aisle flags (about 160); the meridian and diamonds are riders of their slabs. The plan's rule "no marked breakable layer" is replaced by the order's: stone craters, nothing breaks through on the ground floor |
| Runnels with iron grates (x = 0, cistern to catch basins) | drawing | grate tiles (Breakable "iron") over a 0.3 m channel cut in the bedrock (the channel IS bedrock-level: no void); a broken grate opens the runnel, nothing deeper |
| Cistern (curb r 1.3, water, buckets, dipper, lead spouts) | static | curb segments (8, stone, grounded); water source and the pool rule; buckets, dipper and spouts riders of their segments |
| Outer side walls `lib_wall_side` (|z| = 9, 0.8 thick, clerestory windows y 8-11.6, star-map panels, wall shelves ground and gallery, downpipes) | drawing + static | sliced masonry: 0.5 m blocks to y = 4.5, 1.0 m above (two wythes: the wall is 0.8 thick); clerestory windows as arched openings with glass panes; star-map panels riders; the wall shelves stay Breakables and `hangs_from` the wall blocks behind them; downpipes riders; behind the walls: a stacks corridor 2.4 m (rooms band) and the ward |
| End walls `lib_wall_end` (portal and door, round window with six-petal tracery, flush shelves, plain ashlar backdrop) | drawing | sliced; the portal an arch with an oak door (2 leaves, hanging from the portal); the round window's tracery as a voussoir ring group with glass panes; the flush shelves Breakables hanging from the wall; behind the door a vestibule (rooms band) |
| Arcade piers (0.6 x 0.6 at z = +-6.6, to the vault springing at 8.0) | static boxes | stacked pier blocks (0.6 x 0.5 x 0.6), grounded; sconces riders |
| Parapet (1.0 m between piers) | static boxes | 2 courses of blocks + coping, resting on the floor; bonded to the piers |
| Arcade arches (springing 3.0 m) | drawing | voussoir groups springing from the piers |
| Gallery floor over the aisles (y = 3.6) | "stone-faced" (L2) | WOODEN THROUGH-LAYER: joists from corbels in the outer wall to the arcade's arches/piers, board panels; marked (end grain trim, joists seen from the aisle); burns (paper multiplier for the shelves on it, wood for the boards). The plan's L2 worry ("does not look burnable") is answered by the order: it IS wood and it breaks through, and a wizard on it (L2) can fall 3.6 m: L2 must then be free play or the fall slow and readable (open question, section 21) |
| Gallery balustrade (wood, 4 Breakables) | Breakable | per-bay balustrade sections (6 bays x 2 sides = 12, wood, in-prop support of balusters and rail) resting on the gallery boards; flammable |
| Aisle wall shelves (ground and gallery, 8), end-wall shelves (4) with ladders | Breakable | unchanged Breakables, now resting on tiles or boards and hanging from their wall blocks; books stay chunks (`bk`) |
| Vault (barrel vault, ribs, plaster with star maps, chandelier hooks, crown 12 m) | drawing (out of reach) | REACHABLE by spells, so it breaks: ribs as voussoir groups resting on the upper piers; plaster panels (1.5 x 1.5) resting on two ribs (`need all`); star maps riders; falling panels crush through HitQueue (capped); big blocks above 8 m to keep counts low |
| Clerestory and round-window glass | drawing (env_glass) | Breakable "glass" panes (shatter into Fx shards; the moonlight shafts' meshes stay: the light still passes) |
| Chandeliers x 3 (iron hoops, candles, chains to the vault) | static, no collision | Breakable "iron" hoops hanging by a chain Breakable from the vault's hook block (DESIGN: "a chandelier whose chain is torn falls"); the chain is the weak point (low hp); the light fades as it falls and goes out when it lands; candles riders |
| Sconces (8), aisle lanterns (4) | lights, no collision | riders with lights of their pier block / hanging Breakables by a chain |
| Spiral stairs (aisle corners, to the galleries) | static | stair asset: newel drums + steps resting on the newel and the step below; iron rail riders |
| Reading tables x 2, tall bookcases x 4 (cover) | Breakable, hp_mul 4 | unchanged (the cover rule), registered: rest on their tiles; the cases' lean after one strong hit stays |
| Carrels | drawing | Breakables (wood), resting on aisle tiles |
| Carts, globe, scroll rack, cabinets, librarian's desk | Breakable | unchanged, registered |
| Catch basins (stone) and downpipes | drawing | basin a Breakable (stone) on aisle tiles; downpipe a rider of the wall blocks |
| Loose books (24 markers, group animatable_book) | markers | unchanged; a marker rides what it lies on (it falls with a table or a cart) |
| Moon shafts, dust, haze | Fx | unchanged; dust from collapses is added (section 13) and kept out of the lane at head height |
| The ward | none | AcademyWard behind the stacks corridors and vestibules; lid above the vault (13.5 m) |

Estimate: about 3000 nodes (outer walls 2 x 22 m x 12 m: about 700 with the 1 m upper zone; end walls 300; rooms bands
500; piers 14 x 16 = 224; parapets 120; arcade arches 150; vault ribs and panels 300; floor 470; galleries 150;
balustrades 12; props 40). At the budget's edge: if over, the upper wall zone's blocks become 1.0 x 1.0 x 0.8 single
wythe and the vault panels 2 x 2 m. The library's test_map_rules and test_env_library change as for the courtyard.

### 18-19 as built (maps/alive, first pass)

`tools/slice_map_art.py court|library` slices the approved art per element (no redrawing): a cut plan per element
(staggered courses for walls, slab joints for floors, polar sectors for the fountain and cistern, levels for statues, a
grid for the vaults), split by material and by connected component, tiny lumps merged; support links on a 0.1 m world
grid (rests_on, then side or above `hangs_from`; a block with neither is anchored `grounded` and reported by the tool).
It writes `art/voxel/<asset>_eNN_{blocks,chunks,cells}.glb`, `<asset>_blocks.json` and `<asset>_hulls.json`; the
models are `<asset>_eNN:bNNNN` (VoxelArt reads one node of the element's file). Drawing: the intact structure is drawn
as merged CELLS (2-4 m, `cells` in the asset); a cell is replaced by its blocks' own meshes the first time any of its
blocks changes (MasonryDraw.add_cell / _open_cell), so a whole map is about 200-300 draw calls asleep.

- Floors: a flagstone is ONE block whatever its materials (an inlay or a worn top split off as its own block gave two
  colliders on one spot, and a foot on them stood on whichever the solver met first); its collider is its box, or, where
  its footprint does not fill the box (the fountain apron's ring stones, the slabs bitten by the apron), a flat-topped
  prism over the footprint's hull (`"type": "prism"`). Under the duel lane no two flagstone colliders overlap and none is
  missing (checked by rasterising the asset: 0 % doubled, 0 % gaps off the apron; about 2 % doubled on the apron).
- Breakable.make places a body before it enters the tree: added at the origin and moved after, the 2000-odd sleeping
  blocks stood at the origin for every query until the next physics step, and a wizard's first step found the bedrock
  under his soles instead of the flagstones (his stance was yanked 10 cm down, and a draw came out differently in the
  first and in a later courtyard of one process).
- Courtyard (`ac_court`): 2152 blocks (floor, 4 walls and their tops, the fountain, the two founders), 182 cells,
  bedrock at `court.bedrock_y_m`, the ward from the asset. Not done from the table above: the rooms band, the
  columns' drums and the low walls' courses (they stay one Breakable each, as before), doors as hanging leaves; 125
  blocks anchored (the tool found nothing under or beside them: mostly ivy and plant patches on the wall tops).
- Library (`lib_hall`): 2495 blocks (floor, 4 outer walls, 2 arcades with their galleries, 2 vaults, the cistern's kerb,
  4 spiral stairs), 310 cells, bedrock at `lib.bedrock_y_m`. Not done: the rooms band, the chandeliers as riders of the
  vault (they hang in place), the shelves and balustrades as `hangs_from` (they are props that stay where they are),
  the basins and the lanterns (drawing only); 261 blocks anchored (mostly vault courses: the vault's own grid cut does
  not find the course below at the 0.1 m grid). The pier sconces ride their pier stones.

---

## 20. Build order

1. Breakable extensions (template cache, `structure`/`node`/`carrying`, `fall_whole`, Debris.count), FallingBlock,
   Debris (live budget, CAP, merge), the probe re-run with the template cache (burst cost) -> raise `burst_per_tick`.
2. Structure (graph, local search, creak/queue/budgets, validator) + the logic suites.
3. `tools/gen_masonry_art.py`: generated assets (wall with openings, column, lintel, arch, stair, balustrade, plinth,
   statue cuts, fountain, floor, gallery, corridor, earth) and the slicer; data/masonry.json; the asset json.
4. FloorLayer (bedrock, tiles, craters, through-layers), StructureHits + HitQueue's Breakable lane.
5. AcademyWard (collision, skin, shader, ward line).
6. The destruction room + its gate suites + the drawn probe; the effects pass with the critic loop (dust, creak, landing
   ring, ward shimmer, sound with the existing synth until the grain bank merges).
7. Network (BREAK rows, STATE debris, rest messages, late join) once the contract change is made by Claude.
8. Conversion of the courtyard, then the library (sections 18-19), each with its render pass and budget measurement.

---

## 21. Risks and open questions

1. **The measuring machine was loaded** (load 17-27 on 4 cores): absolute tick costs here are inflated and noisy; only
   the relative conclusions are firm (sleeping is free; whole-block falls are cheap; bursts and many moving convex pieces
   are expensive; local graph search is cheap). Re-measure on a quiet machine before the numbers go to Guy.
2. **Chunk bursts are slow today** (2-3 ms each, from instancing the chunk glb). The template cache is the fix and must be
   measured; until it lands, `burst_per_tick` = 2 makes big collapses burst over several steps (blocks lie whole first).
3. **Many moving convex pieces** are the main physics cost: the live budget (32) fixes the oldest moving pieces early,
   which can look like rubble "stopping" mid-roll. Mitigation: only fix pieces near rest (`debris.fix_mps`) first; never
   in mid-air (`Debris.stood_on`). Critic must judge it.
4. **Wizard locomotion over crater rims (0.2 m) and rubble**: the fighter rides a ground ray; a 0.2 m step at a crater rim
   and lying blocks must not trip the balance spring or make the feet float. Test early (walk, strafe, dash across a
   crater and over a fallen block) before converting maps; if it fails, crater rims get a chamfer (the rim tiles break
   at 45 degrees) and `floor.tile_t_m` drops to 0.15.
5. **Draw calls**: per-cell merged meshes multiply structure draw calls 30-40x vs today's four wall meshes; lavapipe
   frame time must be measured in the room and in the conversions. Fallback: bigger cells (4 x 4 m) and MultiMesh for
   repeated blocks.
6. **Art slicing**: the env and library sculpts were not made with block joints everywhere (the vault plaster, the round
   window's tracery, the statues). The slicer's cut plans need hand-placed overrides per model; some art may need small
   joint lines added so cuts read as joints (coordinate with the art director; the critic checks that intact walls look
   unchanged).
7. **Torches and chandeliers going out change the lighting** mid-duel: fair (both see it) but it can break the value plan
   behind a spawn (the foe readability tests measure lighting at build). Decide with Guy whether lights may go out, or
   whether a fallen torch keeps burning on the floor (a small fire, P3-4) - the spec assumes the light fades as it falls
   and the torch keeps a small flame where it lands.
8. **Determinism under the live budget**: which piece gets fixed depends on body order and timing; on guests these are
   replaced by the host's rest transforms (section 12), but host replays and the gate need the order to be stable
   (single worker thread, ordered lists): tested by test_ds_determinism.
9. **The library's galleries (L2)**: a wooden gallery floor that breaks through drops a wizard 3.6 m. In ranked play the
   doc wants slow, readable hazards: decide with Guy (free play only, or a fall that is slow and readable, or the gallery
   stays out of reach as in L1).
10. **Contract changes** (NetMsg BREAK/rest/STATE debris) go through Claude; the network part waits for it.
11. **Sound**: the voxel grain bank (sound/sfx-voxel) is not merged; until it is, breaks use the synthesized crunch/thud
    set, which does not meet the voxel sound style. Reported as a gap.
12. **Map art ownership**: the conversions touch files two other workflows own (courtyard.gd, maps/, gen_env_art.py,
    gen_library_art.py, docs/maps): they happen only after those branches merge, in one task per map.
13. **Node count in the library** is at the 3000 budget's edge (section 19): measured at conversion; the upper-zone and
    vault block sizes are the lever.

## 22. How things break (scripts/destruction/smash.gd)

One language for every `Breakable`: `Breakable` still owns hit points, when it goes and what stops blocking; `Smash` decides
what is seen and heard of it, and into which bodies it parts. Five scripts: `smash.gd` (the rules), `smash_loose.gd` (the
small whole things that come off it), `smash_matter.gd` with `shaders/smash_matter.gdshader` (the drawn matter),
`smash_ground.gd` (where that comes to rest), `smash_shiver.gd` (a standing thing's shudder).

- **The contact.** `Smash.contact`: the blow's point on the thing's own box, on the side it came from (a blast gives its
  foot or its middle; that becomes the near face). Cracks run from it: matter from a seam leaves later the further off it is.
- **Three strengths** (`klass_of`; `smash.through_J`, `smash.through_share`):
  weak, it stands with a scar, shudders, what is on it hops; middle, it just broke: cracks across the grain, legs by the
  crack give, a chest falls open, a wall loses a wedge and the rest goes over its edge; strong, the blow goes through: what
  was in its way flies on, 2 to 4 uneven boards lift and tumble, a wedge shears off, clay and glass star and rain.
- **The big bodies** (`divide`, `weld`): the model's own pieces, welded into at most `smash.bodies_max` bodies, fewer
  while others break in the same second (`_bodies`). The host counts them by his own steps (`crowd_now`) and sends the count
  with the word of the blow (`Breakable.crowd`; `DuelWorld` "hit", the seventh field), so a late word breaks it no
  differently. Nothing is added:
  every piece's mesh and solid is in one of them, with its own mass, but for the rain below. Each goes by its role
  (through, board, leg, wedge, stump, sherd, last), and what goes over an edge turns on that edge (`over_edge`), with just
  more than the least spin that takes it. They lie as rubble under Debris' caps, and later blows kick them.
- **The rain** (`_rain`, `_shatter`, `_boards`): of what a blow goes through, the pieces nearest it are no bodies but small
  matter, letting go from the contact outward: clay and glass as sherds and shards (glass glitters too), a crate or a cask as
  its boards, a low wall as the rubble of a breach. Never all of it, nothing of a table or a shelf (they go in their own
  long boards), nothing of a wall a spell raised (`sp_*`: spell matter is solid), and the same pieces on every peer. In a
  crowd less of it rains and the rest stays a body: matter is never thinned out of sight.
- **The small whole things** (`smash_loose.gd`, at most `smash.loose_max`, fewer in a crowd): bodies of their own, the same on
  every peer. A bookcase empties book by book, in its own bindings, with small books and loose pages drawn between them
  (every row within reach of a strong blow, the struck shelf of a middle one, one row when a piece is knocked off); what
  stood on the library's table (books, papers, inkwells: whatever of it is not wood) flies off it; a crate and a cask give a
  few whole boards, a wall and a pane a few stones and shards. What is cut and read for them is cut and
  read with the map (`Breakable.warm` calls `Loose.ready`), not in the first blow. A binding's colour comes from the row's cloth alone (`Loose.bindings`), not from
  its leaves or its gold.
- **What had legs does not stand on them again**: a low wooden thing's large pieces turn over about their own length, and for
  the first 0.3 s they pass through one another (`Piece.free_of`), since they were cut to lie in one another.
- **A column or a stack that comes down** (`Smash.landed`, called by `FallingShaft`): rubble, chips and a bank of dust from
  under all its length, running from the foot out, and the camera's kick. Its head (`cover.topple_head_m`: a capital, a
  statue's head) comes off and rolls on (`cover.topple_head_m_s`), the last of it to lie still. The long pieces part a little where it broke
  (`cover.topple_part_m_s`, `cover.topple_part_rad_s`); they are cover as before.
- **Dust** (`_dust`, `shaders/smash_dust.gdshader`) is lit by the place, seen through at its thickest and torn to wisps
  within two seconds: it never hides a wizard.
- **Its own colours** (`_own`, `_tint`): what comes off is coloured by the vertices of the piece it came off, so a grey urn
  rains grey and an amber pane amber; only wood shows a pale inside of its own.
- **The small matter** (`SmashMatter`): splinters, shards, slivers, sherds, chips and pages in one MultiMesh ring a shape and a
  court, `smash.pool` at most; the flight, one bounce, the skid and the rest are a closed form on the GPU, so a piece costs
  nothing after it is sent. None is longer than `smash.bit_max_m` (0.3 m of thin wood, 0.2 m of anything else): what is
  bigger reads as an object, so it is a body. They lie till the round ends, and hop when a later blow lands by them.
  `prepare` (called as the court's Debris is attached) makes and draws the pools and both shaders once, unseen.
- **Where they come down** (`smash_ground.gd`): each on the floor under the spot it truly lands on (the way there
  read on a half-metre grid, the spot where it lies by a ray of its own). Past an edge it falls to the lower floor; it stops short of a step, a wall and a wizard.
  What it lay on may go later: `Breakable._gone` calls `SmashMatter.unsettle`, and it falls on.
- **The last small thing** goes up highest, or rolls on longest, and comes down after a breath of silence, with one clink: a
  book, an inkwell, a board end over end, a round stone.
- **What has no pieces** (bells, lanterns, plaques, relics, signs) is drawn in blocks: `shed_blocks` makes those very
  blocks fall instead of hiding them (`spent`, `crumble`).
- **Feel**: a camera kick by distance and size; one short beat, only alone in a social room, never over a network, never
  twice in `smash.beat_every_s`. Reduced motion: no kick, no beat, no shudder, less than half the matter.
- **Peers.** Bodies come from a generator seeded by the prop's number and its count of blows: a guest told of the blow
  parts it the same way. Small matter, dust, sound and camera are each screen's own. A headless server has only the bodies.
- **A prop with its own script** (`PartyFurniture`) releases its own joints (`_let_go`); it gets the rest from here.
- To look at it: `-- --probe film_smash lab table,crate` (bare floor, three strengths side by side), `reel` (in
  the courtyard, by a real stone), `sweep` (every kind of breakable, relic and sign of the seven courts broken once: which
  only vanish?), `hang` (every bit of every break followed to its
  rest: does any lie on the air?), `cost`; `test_smash`.
