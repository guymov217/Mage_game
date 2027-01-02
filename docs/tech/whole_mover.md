# One mover for whole furniture (WholeMover)

`scripts/duel/pairs/whole_mover.gd`, numbers in `data/tuning.json` `whole_mover`, suite `tests/test_whole_mover.gd`.

A spell that lifts, turns, tips, spins, throws, hangs or sets down a **standing thing of the room** asks this node for it and never
moves a Breakable by itself. The thing stays the same Breakable all the while: the same number on the wire, hit points, weight,
joints and solids. It can be struck and shot, it can be stood on, and it breaks as it always breaks. Its first two owners are the
telekinetic throw (`PartyHeave`) and Spinner (`lane_spinner.gd`, `coin_spin.gd`).

## Using it

```gdscript
var mover := WholeMover.of(court)
var near := mover.find(foot, 8.0, func(b: Breakable, box: Vector3) -> bool: return box.x < box.z * 1.8, self, source.slot)
var b: Breakable = near[0] if not near.is_empty() else mover.bring("round", foot, yaw)   # "round", "stool", "bucket"
var h := mover.take(b, self, source.slot)          # null: somebody else has it, it burns, it is too heavy (`why_not` says which)
var met := mover.carry(h, pose)                    # one step: {man, parts, spot, wall, at}; it does not go into a wall
if met.has("man") and not h.hit.has(met.man.get_instance_id()):
	mover.strike(h, met.man, met.parts, met.spot, way, mps, {"v": out_of_the_lane})
mover.lay(h)   # or hurl(h, v, w), or burst(h, at, way, mps, "stone")
```

- `carry` is the ordinary step. `move` does not ask, for an owner that has looked for himself. `meets` only asks.
- A man never stops it. What it does to him is the spell's word, once a man (`strike`; `nudge` moves him on his feet).
- After `hurl` and `lay` the mover flies it, drops it and ends it. The owner is told with `whole_ended(h, met)`.
- Optional answers of an owner: `whole_struck(h, at, J, way)` (a blow on it: returns what is left of the blow), `whole_breaks`,
  `whole_lost` (it was taken away or broke), `whole_ended`.
- `mover.riders(b)` who stands on it; `shed(h)` one cup off it; `resting`, `settled`, `place` where and how it can lie; `room_above`;
  `grow(h, k)` the same thing larger or smaller; `solid(h, false)` while the spell wants its own contact rule instead of cover.

## What it keeps true

- **Loose things** on it wake, ride as far as they can and slide off. What belongs to it (the cup, the pot, a book) goes with `shed`,
  one a call, with the speed that place had; china breaks where it comes down. Who stands on it rides with it, also when it is let down:
  it never counts him as somebody in its way and never strikes him from beneath. A candle goes out when the table stands on its edge.
- **It never ends in a wall or in a man.** It rests only in a free pose, at most `place_m` from where it is; where there is none it
  breaks. An owner that dies lets it down in the same way. It is set on the highest floor under its whole outline and never leaps
  there: the way aside counts in the time, `aside_mps` at most. Where another thing is on its way down is taken; the place is asked
  for once more just before it lies, and it goes on to another if somebody has come there meanwhile.
- **Nobody is broken for good by it**: one man a thing, its wound bounded by `wound_J`, no limb taken off, never a death by itself. Its wound is small and open (`tear_k`, `vox_k`, `piece_most`): the leg fills the hole in
  the robe, and what flies off is crumbs.
- **Nothing is lost**: what a spell brought falls apart `own_s` seconds after it came to rest; the hall's own things stay where
  they were laid, for anyone to take again.

## Limits and who owns it

At once `at_once` in a room and `each` of one wizard; nothing longer than `long_m` or heavier than `kg_max`; never magic items, never
what burns or already moves. Who takes it first owns it until it is thrown or laid (`h.loose`), then another may take it, in the air too.
A second hand starts anew: whom it has struck, where it was, how old it is. The blows it took on the way stay: `take` holds back a part
of its hit points and `give_back` returns that part and no more.

**The hall's own things** move only where `halls_own()` says so: not in ranked fights, cups, exams (the
rector, two against the beasts), rival lessons or the campaign and its marked duels (`CLOSED`). There a spell
brings its own wooden thing, so that nobody wins by the furniture he happened to stand beside.

## Host and guest

The host decides everything. `told(op, b, data)` goes out as DuelWorld's row `["whole", number, op, ...]` with `new` (a spell brought
it), `take`, `at` (its pose, each `tell_every` steps) and `lay`; each pose carries its size, and who comes late
gets it too. It breaks into pieces of its size (`Breakable.sized`); breaking is the Breakable's own row. A guest's mover draws the same
thing between two poses and strikes nobody. `row_ok` refuses a pose that is no number, no turn, no size or far outside the court. Who comes back
gets `rows()`: every thing that lies elsewhere than the map put it. Pair spells themselves are not sent over the network yet; what is
measured over the wire is the telekinetic throw.
