# The special thing of each social map: how one is added

One ordinary physical thing stands in each social map (Guy, 31 Dec 2026). The shared part is built; a builder writes one file.

| File | What it is |
|---|---|
| `scripts/ordan/maps/map_things.gd` | the board (`court.things`): places, hears the triggers, keeps the row, holds and frees, holds the limit, says what ground is dangerous |
| `scripts/ordan/maps/map_thing.gd` | what a thing extends: its hooks, each with a doc line |
| `scripts/ordan/maps/thing_shell.gd` | its solids (`add_shell`): a Breakable that is bitten, never broken; `stand(false)` takes it away |
| `scripts/ordan/maps/thing_cells.gd` | its look in voxels: `set_cells`; a blow takes voxels where it landed, `mend` puts them back |
| `scripts/ordan/maps/danger_mark.gd` | the chalk edge on the floor, from `danger()`; the angel has none (Guy, 1 Jan 2027): its own shadow says where (`marks = false`) |
| `tests/map_thing_block.gd` | the smallest whole example |

## Adding one

1. Write `scripts/ordan/maps/things/<kind>.gd`, `extends "res://scripts/ordan/maps/map_thing.gd"`. The kinds, their places and switches are already
   there (`KINDS`, `SPOTS`, `party.fun`): `fountain`, `open_book`, `ice_block`, `boiler`, `cactus`, `tomb_angel`. Until the file exists nothing is placed. A new
   kind goes at the END of `KINDS` (its place is its number on the wire).
2. `build()`: the solids always, the look only where `drawn`. Fill the voxels; nothing is hollow. Set `room`, the box that must be empty before it stands again.
3. `play_s()`: from the touch to the ruin. `pose(age)`: where the solids are. `draw(age)`: where the look is. `look(state, old)`: once at each change (LOOSE: the
   visible loosening; ACTIVE; SPENT: the ruin and the trace, `stand(false)`; READY: whole). A late guest goes from READY to any state, so `look` alone must be enough.
   **Everything comes from `age` and the row (`blow`, `seat`, `extra`), never from a clock or a random number of your own.**
4. `took(f, hit)`: the host, at the first touch by a body. `board.hold(self, f)` takes him along wherever `carrier(age)` says; `board.release(f, v, true)` throws him.
   `step(age, dt)`: the host, every step: `board.push(f, v, from)`, and with `fell` it takes his feet. Nobody is taken twice; the Ward and a dash answer as to any pulse.
5. `danger(age)`: discs, rings and strips. The mark, the bots and the open arena's return places read it. Give it early: a bot needs its reaction time first.
6. A suite of its own `tests/test_thing_<kind>.gd`, a line in `tests/GATE.txt`, and a film.

## What the base promises

- **Social rooms only.** Not ranked, teams, cup, trials, the School Lab, nor a room whose switch is off. An older version is refused (`DuelArenas.VERSION` 16).
- **What sets it off.** A thrown body always, any part of him. A spell of 60 N s in one cast; a weaker one (12 and up) only loosens it, and a second then sets it
  off. A dash into its face; not past it.
- **What it does to him.** He is hurt where he met it, as on a wall or a table: `_meet` calls `crash.crash` (crash_wounds.gd), by what the shell is made of
  (`add_shell`'s matter), and an aimed throw's harder crash is told as everywhere (`Knockback.smashed`, party_smash.gd). Taken along by a hold he gets the rest of
  his wounds there, and the crash and the floor are one bill (`release`). While it holds him, and until he is up, his arms pass his own
  trunk (`PartyRise.arms_pass`): a hard throw leaves one behind his back, and no pull brings it round. Whom a thing throws (`release(f, v, true)`, `push(..., true)`) smashes on into whatever
  comes next. All of it inside the limit.
- **The limit.** From the first touch to standing 3.4 s at most. It is enforced, not only planned (`_in_time`): a rise that begins late or is knocked down again is
  hurried (`rise_least_s`), in the last 0.4 s his back is straightened, and at the limit he is on his feet. Coming down from a thing's throw never cuts his spine, nor does the next scratch there (`_struck_down`, `Fighter.cord_mark` and `cord_back`: what was torn then never counts, and a blade into that hole
  weakens his legs to 0.6 at worst; a cut anywhere else takes them as ever), so only a lost leg or lost blood keeps him down. A hold ends by itself in time; jump or a fresh direction key ends it sooner (a key he was
  already holding does not count). `board.lost` is who is without control now: one loss at a time.
- **The wire.** Seven numbers for each thing in every pose: kind, state, due, bearing, strength, seat, extra (0 to `extra_most`).
- **The round's end, and the match's.** The thing plays on to its end in "over" and in "match_over", on a guest too: the board counts on by itself (`_after`). Whoever is
  still held is let go once (`let_go(f)`); `aftermath(age, last, dt)` moves people out of the way of what comes down: no blow, no fall.
- **Open arena.** It stands again after `rearm_s` (60 s), when nobody and nothing is in its `room`. Every new round has a whole one.
- **The arena's own pulses** are silent while it plays. A hanging sign that hung over its place is taken down before the match. Those within
  7.5 m (`signs_m`; all but the far one of the two-seat hall) hang `signs_up_m` (2.2 m) higher than elsewhere; those within 6 m edge-on to it
  besides (the open arena's, at 7.1 m, face it: edge-on they would fall on its vats and walls). They hang halfway between the seats: from a
  seat nothing of it is ever hidden, and who stands between two seats sees it under the sign, from its foot to its chimney; only higher up
  does a rising thing pass behind the sign there. They drop and give cover as ever. The floor's jets within `jets_m` (3.6 m) sink to 0.16 m while it plays and beside
  its ruin, and rinse as ever.

## Measured on the bare block (31 Dec, the aimed throw of `game/fun2-2026-12-30`; the harder throw is to be measured again after the join)

Fifty throws each, from 1.8 to 4.6 m, the thrower anywhere within 70 degrees of straight behind him, 5 degrees of error (least / median / most):

| Shape | She looks along the line from him to it | She looks at the thing itself | First touch, height | His middle then | Speed | Touch to standing |
|---|---|---|---|---|---|---|
| boiler (1.86 m wide, 2.2 m high) | 50 of 50 | 45 of 50 | 0.34 / 1.0 / 1.85 m | 0.32 / 1.3 / 1.56 m | 5.3 / 6.8 / 7.5 m/s | 2.15 / 2.7 / 3.09 s |
| tomb (2.2 m wide, 1.3 m high, a statue on it) | 48 of 50 | 46 of 50 | 0.18 / 1.0 / 1.64 m | 0.59 / 1.3 / 1.57 m | 6.0 / 6.8 / 7.5 m/s | 2.22 / 2.6 / 2.97 s |

- It is mostly a shin or a thigh that touches first (127 of 189), and his middle is at 1.3 m then: a thing that swallows or dents him starts from where
  **he** is (`Knockback.com(f)`), not from the touch.
- She who looks at the thing sends him past its middle by 0.75 m on the median. `blow` is the way he flew; from the middle to him is another way.
- A man held 1.4 m up is let down after 1.2 to 1.5 s, so that he stands in time. A longer play goes on without him.

Numbers: `party.things` in `data/tuning.json`. Checks: `test_map_things`; `-- --probe map_things_throws` throws fifty men at the bare shapes.

## The copper boiler (alchemy hall)

`scripts/ordan/maps/things/boiler.gd` (rules), `boiler_view.gd` (look), numbers `party.boiler`, sounds `world.boiler_*` (`tools/build_boiler_sounds.py`).

| s after the touch | What happens |
|---|---|
| 0 | He is spread flat in the copper; the dent has his outline, turned the way he came. An arm that lies across his chest first swings out round its shoulder (`swing`); about one man of six still has a forearm folded back. A spell makes a round one |
| 0.9 | He peels off by himself (a jump or a direction key: at once) |
| 1.0 to 3.3 | The needle climbs into the red, rivets leave, each hole whistles, it trembles. It pushes off whoever is close as it goes |
| 4.35 | Through the boarded vent of the roof. The hole stays, moonlight falls through it. Then nothing |
| 4.6 to 6.7 | A shadow grows on the floor 1.1 m back along the throw |
| 6.7 | Down: cracked stone, a crooked ruin. Inside 2.3 m everybody is thrown (marked 2.6), to 3.8 m shaken. A Ward takes it |
| 8.5 | The lid and its chimney fall on a head: the thrower's if she stands within 8 m, or else the nearest one's. They stay on until he falls; on the wearer's own screen they become a shimmer after half a second, so that whoever he aims at is seen |

Water or ice before it goes: it only hops. After it is down, 120 N s of blows take the ruin apart.
`extra` carries the side of the dent, how he was turned, who wears the lid, cooled, beaten apart (see the constants in `boiler.gd`).
The dent is a wizard cut out as from dough (`boiler_view.gd` `_him`, a distance: hat, head, trunk, short arms and legs), turned 12 degrees at most, and stays
copper: dark under its upper edges, bright on its lower ones. The crater of his own blow is left out, the dent is that. It is pressed in slices of 1100 voxels a
frame, while he covers it. The moonbeam falls where the boiler will land, so its shadow is a black spot with a clear edge inside a lit one; it runs from 0.1 to 1.3 m.
Checks: `test_thing_boiler`, `test_thing_boiler_land` (many landings, `LANDINGS=n`; a rise that starts again; the round's and the match's end). Film: `-- --probe film_boiler` (`STILLS=folder AT=ages` for single pictures, `HALL=4` in a hall of four).

## The graveyard: the stone angel and the tombs

| File | What |
|---|---|
| `things/tomb_angel.gd` | The angel on its chest-high tomb (`party.fun` `tomb_angel`, numbers in `party.tomb_angel`) |
| `things/grave.gd` | Every other tomb of the map (`grave`, `party.graves`), where the social rooms had the sentinel's stones: `ArenaRelics.take_props("tomb")` hands over their places. With the switch off, and in ranked and team rooms, the old stones stand |
| `things/grave_goods.gd` | What lies inside, dealt over all the tombs from the round's own seed; bones, dead wizards, and what a man comes up with |
| `things/grave_art.gd`, `art/voxel/grave_things.json` | The stone and the bones, sculpted by `tools/gen_grave_art.py`: every part in cells, with the irregular lumps it breaks into and each lump's hull |

- **The clock of the angel** (seconds since the blow): the side bursts at 0, he is inside at 0.24, it leans from 0.25, it is
  off its foot at 1.15, down at 1.7; its head is beside the hole at 2.0; the hand is out from 1.45 to 2.7. All of it is
  `figure_at`, `wing_at`, `head_at` of `age`.
- **Rubble and the man in it**: lumps and bones do not press on him who came in till he stands (`GraveGoods.spare`, `spare_s`).
  Else he lies on a heap in there, his hand does not reach, and he comes up too late.
- **`extra`**: the side that burst (0-7), + 8 the side was struck and not the statue, + 16 a man came in, + 32 x (1 + thirtieths
  of a second) it was broken on its foot by a strong spell; then only rubble falls and there is no danger. + 1024 the wing that
  stays comes down on the other side, + 2048 x (0 never opened before, then 1 and 2 by turns). A tomb: 1 a man came in, + 2 x the
  same count. So a guest who comes after a tomb was opened and stood again finds in it what the host finds.
- **Which way it falls**: struck at the side, back towards him who threw; struck at the statue itself, on the way he flew.
- **The dead** are real wizards (`Wizard.spawn`), dead before the fight, unseen and out of the simulation until their tomb opens.
  They are in `Combat.current.fighters` (so spells, blasts and grips find them) and in no list of the round's rules.
- **The dead wizard on him**: he folds down over him who came in, his head leads (`_nuzzle`); at `off_him_s` he is shrugged off
  and the two pass each other until the living one stands. So nobody is late on his feet because of the body on him.
- **Nobody at home**: one old moth (`GraveGoods.Moth`, only for the eye, each machine its own) comes up and sits on his head.
- **The hand on the stone face** (`_grope`): the empty hand, his arms slack meanwhile (`slack_arms`): a whole arm pulls back to where
  its own muscles want it and never arrives. It feels about on the step, goes up high while the head rolls in under it, and comes
  down on brow, nose and chin; from behind or beside it goes round before the face first.
- **On the stone, never in it** (`_off_the_stone`): while the head rolls, his forearms are pushed out of the place where it will lie;
  from when his hand is before the face, the head is a solid for his forearms alone (`ARMS_ONLY`, one hull), and it stays one as
  long as a forearm is over it, also when he is on his feet. A solid for all of him could hold him down in there.
- **His body behind the stone, never in it** (`head_rest`, `_grope`, `_body_off`): the stone face looks up and in over the edge, so his
  hand reaches it although he lies well back; his own head is laid beside the reaching arm, 0.47 m short of the stone one. What of
  head, trunk, upper arms or legs still comes into the stone is moved off it: in the hold each part back into the tomb, else all of
  him along the floor. He is carried nearer (`far`) only while nothing of him is in the stone.
  Measured on his living voxels against the head's real cells, 26 throws from all sides and 6 dashes: trunk and upper arms never in
  it, his head at the most in its third layer (2.5 cm each) for 0.07 s, his forearms in the second for 0.07 s, a shin in the third for
  0.03 s. The middle of his hand came within 0.1 m of the stone in 24 of the 26 throws, within 0.19 m in all. Five who jumped free
  before or while the head came: nothing of them deeper than 5 cm for longer than 0.07 s.
- **His arm is turned as well as drawn** to where it should be: with a push at the middles alone the forearm lagged and the hand hung
  beside the stone.
- **Whom it strikes** (`_strike`) is thrown out from under the trunk, and he who stands by its head before it, never back under it; the
  wing that stays comes down on the side where nobody is about to lie (`OTHER` in `extra`); the rubble about him is let through
  him till he stands and is clear of it (`GraveGoods.unburden`). 36 men struck 2.9 to 4.3 m out: up after 2.27 to 2.91 s.
- **Raw stone is dark**: a face of a lump that was inside the whole part is drawn at `GraveArt.FRESH` of its colour; bones are not.
- **Events are once only**: `pose()` and `look()` both come to `_events()` in the step it is set off; `_over` is emptied only
  when the thing stands again.
- **Bones** are rubble (`Breakable.Piece`): counted, merged, blown about and thrown like all rubble, each machine its own. A jolt
  over `snap_mps` breaks one in two.
- **The skull or the arm** he comes up with is held by the tomb's own clock (`keep_from_s`, `skull_to_s`, `arm_to_s`), so every
  machine sees the same; only the host lifts his hand (`Wizard.hauled`), and any step, stroke or blow comes first.
- Suite `test_thing_grave`; film probe `film_graves` (`SCENE=angel` or `tombs`).
