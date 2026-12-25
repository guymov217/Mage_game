# How creatures move their bodies

Guy, 25 December: no boss or monster may be static or without animation. A creature that slides, turns or bobs as one block is
a statue on a trolley, however busy its fight is.

## The parts

| file | what it does |
|---|---|
| `art/creatures/source/bones.py` | the skeleton of each model, in the cell coordinates its sculpting module uses; baked by `export_models.py` into `art/creatures/bones/<model>.json` |
| `scripts/creatures/creature_bones.gd` | the bend: where every bone stands, where every cell is because of it, the follow-through of its own weight, the throw of a blow |
| `scripts/creatures/creature_motion.gd` | what all motions share: time, eased moods, the wind-up and the blow, blinking, handing the bend to the picture and to the colliders |
| `scripts/creatures/motion/<model>.gd` | how this one creature moves: only `pose(dt)` |
| `data/creatures/motion.json` | its numbers |

A model without a skeleton keeps its rigid parts; nothing changes for it.

The same bend drives all three: what is seen (the vertex shader, wounds included), what is struck (`cell_world`, `_nearest`,
`chip`) and what is touched (the collider's boxes follow their bones). A new way of hitting a creature must ask those, never the
resting model.

## Adding one

1. A skeleton in `bones.py`: one bone that stands still for whatever is fixed (a pool, a root, a stand), one that carries the
   body, chains from it. A layer for each piece that opens away from its neighbour (a jaw, a wing, a page). At most 32 bones.
2. `cd art/creatures/source && python3 export_models.py <module>`; only that model's files may change. In its `.glb.import`:
   `meshes/generate_lods=false`. Import.
3. `scripts/creatures/motion/<model>.gd` and its row in `motion.json`; the model's name in `CreatureRig.BENT`, so the old
   turning of whole parts stops.
4. What every motion must have: a rest that is never still, a look at the wizard, a wind-up that can be read from the body
   alone, a blow that is faster than the wind-up, a flinch, a way of moving about, and a way of lying open or hurt.

## Judging it

Never from single stills: that is how a whale made of one block was approved.

- `ONLY=<encounter> OUT=x.json godot --headless ... --probe creature_motion`, then `python3 tests/creature_motion.py x.json`:
  how much of the body bends once its turning and sliding are taken away. No large part may be stiff.
- `ONLY=<encounter> ... --write-movie x.avi -- --probe creature_stage`: rest, blow, hit, run and lying open on a plain floor.
  Look at consecutive frames, then at the film of a real fight.
- `test_creature_bones`: every skeleton at rest is its own model, bends without a tear, and is struck where it is seen.
- `creature_cost` (probe): what the motion costs a step. The hit boxes take turns (`boxes_a_step`, 20 for a whole creature), because the engine
  rebuilds the shape of the whole body for each box that moves: all of them at once cost 2 to 7 ms on a busy machine.

## Breaking and cutting

- A blow takes little: only the heart of its crater goes (`break_share` in `body.json`), the whole crater counts as wear
  (`last_wear`, `part_left`). Ask those, never how many cells are gone.
- What no longer holds to the body's base falls whole (`drop_cut`): the biggest lump is the base, or the one named in
  `Creature.BASE` (the lecturer, not his blackboard). It repeats until all that is left holds.
- What floats is noted before the first blow (`note_floating`). A leaf that nearly touches its twig falls with the twig. A drop
  or a rune in the open air falls when the flesh nearest to it is cut off. Of a floating thing that is itself cut, one piece hangs on.
- A fallen half has boxes fitted to its form (`_fit`), so that it lies on its own flesh.
- Anything drawn on a creature stands on its flesh: `flesh_at(p)`, `flesh_frame(p)`, `visual.on_part(part, p)`,
  `visual.carry(node, part, spot)`.
- Film a cut before saying that it works: `CUT=<share>[,axis] ONLY=<encounter> ... --probe creature_stage`, six blows and a
  cut through the body. Look for things left in the air. `test_break_off` holds the numbers.

## Great moves

- `build(id,dt)` rises 0 to 1 while a great move is drawn back, `after(id,lag,span)` is the blow itself, later for what hangs
  farther out; `beat(x,span)` is one swing there and back. `act` is what the fight (BossLife) says the boss is doing.
- Film them: `MOVES=1 ONLY=<boss> CAM=yaw,height,distance,aim height ... --probe creature_stage`, ten seconds; judge
  consecutive frames.
- A bone that is one point (an eye, a pool) holds its own cells wholly (`bones.py`, `weights`). What stays behind on the floor
  when its owner leaps, as the whale's ink does, is moved down by the height of the leap.
- `Creature._tired`: a cell that a blow has worn and left standing is worn only once, so repeated blows on one place do not add
  up to a boss's step.
- The Mirror: sound makes a limb ring and only chips it; a limb broken off is the whole of that blow, not wear as well.
