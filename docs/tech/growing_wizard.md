# The wizard who truly grows

One place makes a living wizard larger or smaller: `scripts/ordan/growing_wizard.gd`. Every number is in `data/tuning.json` under `growing.body`, `growing.hand` and `growing.poses`. The suite is `test_growing_wizard`, the pictures and the film are `tests/film_grow.gd`.

## How a spell asks for it

```gdscript
const Growing := preload("res://scripts/ordan/growing_wizard.gd")

var man := Growing.grow(wizard, 2.9, {"by": self})     # to 2.9 m; null when refused, and Growing.why says for what
Growing.grow_by(wizard, 1.5, {"by": self})             # or so many times the size he was built
Growing.let_go(wizard, self)                           # back to himself
Growing.hand(wizard, "L", 5.0, {"by": self})           # one hand, five times its size
Growing.pose(wizard, "L", "fist")                      # its fingers: rest, slap (flat), fist, grab
Growing.swat(wizard, "L")                              # it swings across before him; a third number, -1 to 1, is how low or high
Growing.flick(wizard, "L")                             # a finger is drawn back behind the thumb and let go
Growing.hand_go(wizard, "L", self)
Growing.metres(f); f.grown                             # how tall he is now; how many times his own size
```

What can stand in the dictionary:

| Key | Meaning |
| --- | --- |
| `by` | Who asks. When that object is freed he goes back by himself, so a spell that is cut short leaves nobody a giant. |
| `s` | Seconds for the change. Without it: 0.3 for a small one to 0.6 for a doubling. |
| `hold_s` | So long at that size, then back by itself. |
| `replace` | Take him over from another spell. |

Ask on the host only. A guest is told.

## What it does

His physics bodies themselves are scaled, and Jolt scales their shapes and the places where the joints hold them. All that is told in a part's own frame goes with it and is never written again: voxels, wounds, what sticks in him, the robe, the hat. So nothing of it can be lost, and there is no step or rebuilding in flight.

* `Fighter.S` is his size in the world, `Fighter.Sb` the size he was built, `f.grown` the one over the other. A length in the world goes by `S`. A length in a part's own frame goes by `Sb`. New code that turns a part's own length (`pa`, `ca`, `half_ext`) into one in the world multiplies by `f.grown`.
* He grows up from the floor he stands or lies on, and about his middle in the air.
* His weight goes by his size to the power of 2.5, his strength with it. At 2.9 m that is 3.2 times his weight, at 0.9 m about a sixth.
* Stride, reach, the line he draws in the air, the ward's pane, the camera and the bots' eyes go with him.
* A limb cut off while he is large stays as large on the floor.
* While he is not his own size the C++ shortcuts for arms and legs are left out and the script does the same work.

## Limits, and what it refuses

* From 0.9 to 2.9 m. A hand up to 6 times its size.
* Who dies stays as large, or as small, as he died, until the next round is built; `let_go` does nothing to a dead man.
* Refused: a creature, a dead man, one turned to stone, a guest's puppet, a hand that is gone or whose arm is broken, a man another spell has.
* A solid ceiling stops him (`man.stuck` is `"ceiling"`), and he grows on by himself once it is gone. A wall moves him aside; with no room to move he stays (`"wall"`).
* His shoulders and arms count too. A wall at one side moves him over; while an arm has a wall at it that arm goes slack and he grows at two fifths of the speed; while a joint of his stands open more than before he waits. Between two walls he grows until his shoulders fill the room (2.5 m tall in a passage of 1 m), stays so, and grows on when he is out of it.
* What can break, he goes through with his head: each knock is one blow, until it breaks or he is through.
* The older size spells (Marrow and its kin, `scripts/duel/pairs/measure_body.gd`) still make a body thicker and heavier, not taller. Sending them through here was tried and taken back: ten of their suites hold them to a weight that changes and returns at once, and here it takes 0.3 to 0.6 s. Such a spell asks here by itself, and its suite is rewritten with it.

## Held by the arm

Anybody, of any size, whom the aimed throw holds by an arm has both hands beside his head and paws with them (`Knockback._by_part`, `party.held_part.arm`); off his feet the wide sleeve of a raised hand falls back to the elbow (`WizardLook.sleeves_fall`), sized with him. This is the mend of the lifted-furniture branch, taken over word for word except for `fi.grown` in `sleeves_back`, so that the join finds one and not two. What a blow tears off his robe keeps the robe's colour (`chip.cloth_tint_k`).

## The large hand

It has a model of its own, `data/large_hand.json`, baked by `tools/gen_large_hand.py`: fifteen jointed pieces, each closed, in cells as fine as his body's are at five and a half times the hand's size. `scripts/ordan/large_hand.gd` colours it with his own skin and bends it. It is made off the game's own thread the first time a skin is met, and his own hand is drawn for those few frames.

What things meet is one box round the hand as it is bent now: a fist is shorter than an open hand. A slap has at least 6 m/s along its round, whoever leans on it. A flick points first: the finger drawn back is brought before the chest of whoever stands within 2 m before him, and strikes once, only what its end reaches (a man 1.5 to 1.9 m away, middle to middle; nearer, the hand lies against his side). It sends him nearly where he who flicks looks, takes hold of his trunk and not of his head, and he leaves the floor he stood on whole. It lies on a visual layer of its own (`LargeHand.LAYER`), lit by all but the glow of a wand's tip, which coloured the whole palm.

What it does not do yet:

* `grab` is a pose. It does not hold a man or a thing.
* The large hand has no wounds of its own. When the flesh of his own hand under it is gone, it is no longer drawn.

## Over the net

`DuelPose` sends `sizes` for a wizard only while something of him is not his own size: the whole, each hand, what its fingers do, then each part. Otherwise nothing is added.

## The match looked at again

`ReplayArchive` keeps each part's size with its place (as the length of the quaternion it stores, so no frame is larger), and how large a hand was and what its fingers did while one was. `ReplayStage` draws both.

## What was measured

Headless, 120 steps a second, on a machine shared with other work.

| What | Measured |
| --- | --- |
| Joints, standing, growing and shrinking | opened 0.7 mm at most |
| Joints, walking, thrown, lying | 6 mm at most |
| Joints, growing beside a wall or between two, 0.5 or 0.7 m from his middle | 3.7 mm by his size at most (it was 39) |
| The same 0.35 m from his middle on both sides | 7.3 mm, which is what that passage does to him at his own size; he cannot grow in it |
| Joints, growing just after he was turned about at once | 8 mm by his size for a few steps; 7.5 at his own size without growing |
| All over after the spell | every length, mass, inertia and joint as before, to the last digit |
| Lowest point of him, walking | 4 cm under the floor at 0.9 m, 10 cm at his own size, 18 cm at 2.9 m |
| Lowest point of him, landing from a throw | 9 cm under at 0.9 m, 21 cm at 2.9 m; 22 cm at his own size |
| His line for the same C, across | 0.14 m at 0.9 m, 0.33 m himself, 0.86 m at 2.9 m |
| The same throw over the same tea table | 89 N s into it himself, 268 at 2.9 m |
| Cost in script | two growing 0.3 ms a step, two held large 0.08 ms; up to 0.55 and 0.2 when the machine was busiest |
| The large hand's model | 33 ms once for each skin, off the game's thread |

Feet going into the floor for a moment is how the game's landing already is. Size does not make it better.
