# The people of the academy

The pupils, the porter Bram, the Rector and the readers of the tower stand beside the player's wizard, so they are made of the same
fine voxels: a real face, hands, folds, a shaped hat, and a silhouette of their own. They are scenery with one
capsule each (`AcademyPerson.solid()`, on `VoxelPart.LAYER_WEAPON`): a wizard is stopped by them as by a wall, and they never walk through
him, through each other or through a wall (Guy, 25 December; `tests/test_people_walk.gd`, `tests/people_walls.gd`). They take no random numbers of
the match, and no spell or blade reaches them, so nothing in them can be cut open.

## One sculpted mesh each

A full wizard (a physical, cuttable body) times thirty is far more than a lobby can pay for, and nobody fights here. Each person is
sculpted offline and drawn as one mesh.

1. `data/academy_people.json` describes a person: height, build, robe, face, hair, hat, what they carry, colours.
2. `tools/gen_academy_people.py` (numpy, scipy) builds them as distance fields on the wizard's lattice: 1.4 cm for the body, 0.9 cm for the head,
   with the wizards' own faces (`data/fine_head_wizard_*.json`, `tools/gen_wizard_head.py`). Only the skin is kept, in four levels
   of detail (1, 2, 4 and 7 voxels to a tile). The coarsest also throws the shadow, from a twin node (`shade`).
3. `tools/bake_academy_people.gd` writes `art/people/<id>.res`; Godot picks the level by its size on the screen (`level_edge_m`).
4. `scripts/ordan/hub/academy_person.gd` is the person in the hub; `shaders/academy_person.gdshader` paints the palette slots and does the moving:
   the free arm (`reach`, `point`), the head (`look`), the step (`walk`), and a blink.

        python3 tools/gen_academy_people.py <out dir> [id ...]
        $G --headless --path . --script res://tools/bake_academy_people.gd -- <out dir>

## Who stands where

`seats` in the same file names a person for every place, by group and in the order the hub fills it. `lad@water@f3` is the person `lad` in the
colours of the water school and the complexion `f3`. The story's people have a mesh of their own; six more meshes, recoloured,
fill the other places. School colours are on robe, trim and scarf, muted, and half of the classes wear a slate robe with the school in its trim.

Pupils within `LOOK_M` look up at the player. The Rector stands by the exam board once it is open.

## What it costs

Same cameras, 1600x900, against the box people they replace: the same number of draws (arrival 269 for 270), 1.3 to 1.8 % more
triangles in the whole frame with shadows, and 43 MB more video memory. The coarse twin (`shade_level`) keeps the shadows cheap and is not drawn beyond `shade_m`.

## Looking at them and measuring

`tests/people_look.gd`: `VIEWS=arrival,court,hall SHOT_DIR=<dir> COST=1 ... -- --probe people_look`, and `ROW=bram,nera` for a row beside the player.
