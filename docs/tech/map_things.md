# The special thing of each social map: how one is added

One ordinary physical thing stands in each social map (Guy, 31 Dec 2026). The shared part is built; a builder writes one file.

| File | What it is |
|---|---|
| `scripts/ordan/maps/map_things.gd` | the board (`court.things`): places, hears the triggers, keeps the row, holds and frees, holds the limit, says what ground is dangerous |
| `scripts/ordan/maps/map_thing.gd` | what a thing extends: its hooks, each with a doc line |
| `scripts/ordan/maps/thing_shell.gd` | its solids (`add_shell`): a Breakable that is bitten, never broken; `stand(false)` takes it away |
| `scripts/ordan/maps/thing_cells.gd` | its look in voxels: `set_cells`; a blow takes voxels where it landed, `mend` puts them back |
| `scripts/ordan/maps/danger_mark.gd` | the chalk edge on the floor, from `danger()` |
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

- **Social rooms only.** Not ranked, teams, cup, trials, the School Lab, nor a room whose switch is off. An older version is refused (`DuelArenas.VERSION` 14).
- **What sets it off.** A thrown body always, any part of him. A spell of 60 N s in one cast; a weaker one (12 and up) only loosens it, and a second then sets it
  off. A dash into its face; not past it.
- **The limit.** From the first touch to standing 3.4 s at most. It is enforced, not only planned (`_in_time`): a rise that begins late or is knocked down again is
  hurried (`rise_least_s`), in the last 0.4 s his back is straightened, and at the limit he is on his feet. Coming down from a thing's throw never cuts his spine, nor does the next scratch there (`_struck_down`, `Fighter.cord_mark` and `cord_back`: what was torn then never counts, and a blade into that hole
  weakens his legs to 0.6 at worst; a cut anywhere else takes them as ever), so only a lost leg or lost blood keeps him down. A hold ends by itself in time; jump or a fresh direction key ends it sooner (a key he was
  already holding does not count). `board.lost` is who is without control now: one loss at a time. Who is felled by something else while a thing plays (a throw, a bolt) is on that list too, from his own fall on (`_felled_besides`), so the limit is his as well; not who cannot stand.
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
| 0 | He is spread flat in the copper; the dent has his outline, turned the way he came. A spell makes a round one |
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

## The hanging block of ice (the lake)

`scripts/ordan/maps/things/ice_block.gd` (rules), `ice_block_view.gd` (look), `ice_clear` / `ice_slab` / `ice_water.gdshader`, numbers `party.ice_block`,
sounds `world.iceblock_*` (`tools/build_ice_block_sounds.py`). The lake's side of it: `FrozenLake.tear(id, frame, half)`, `in_hole(at)`, `mend_holes()`, `sheet()`.

| s after the touch | What happens |
|---|---|
| 0 | He is stopped flat against it. A white star runs out from where he struck; two tonnes hardly move |
| 0.4 | One tooth of the tongs is out. The block hangs by a single point and creaks; he slides off it, into the nearest lane |
| 1.05 to 1.4 | It falls, out goes the lantern under it: one boom. It moves nobody |
| 1.4 to 2.2 | White cracks run out between everybody's boots, the one back along the throw first. Then nothing; music and night are turned down too |
| 2.35 to 3.5 | The lake rears up slab after slab, ring after ring, each with its own clap, black water running off. Who stands on one is tipped off over its foot (3.5 m/s) and soaked |
| 2.95 to 3.7 | The tripod folds in among them |
| 3.95 to 6 | One clear piece with the star in it slides down the lane to who threw him, turns once and stops a step short |

- **Lanes.** All slabs lie to the same side of their cracks, so that between two cracks a lane stays free; every seat looks down one
  (`_lay_out`, from the seats alone). What would rise into a beacon or a wall is left out. 2, 3 and 6 seats: six cracks, three rings; 5: five; 4, 7 and 8: as many as
  seats or eight, two rings. None is higher than 1.2 m.
- **The warning** is the white outline of each slab, half a second before the first rises and more than one before the last; `danger()` names them for bots, and for who comes back into the game.
- **Answers.** Ice before it falls: it stays up there, sheathed. Fire on the tongs: it falls at once. Off the lines. A strong blow on block or leg, a dash, or the lake thawed under
  it or under a foot sets it off as well as a body. The slabs stay for the round as cover: 240 points of blows, or fire, break one.
- **`extra`**: where the star is (24 places), +32 ice holds it, +64 x a bit for each broken slab; once the block is down the first five bits say where the last piece goes (lane x 4 + how far).
- **Holes.** They are cut in the floor's plates as solids (strips of a quarter of a plate) on every machine at the same age, and drawn by `lake_sheet.gdshader` from one picture of
  1/32 m, laid once. `LakeIce` soaks boots in them as in its own. A late guest needs nothing but the row.
- **Ice pushes, it never puts.** Nobody is set down anywhere. While a piece of it comes down, comes up or slides (`_comes`), whoever is where it will lie (`_lies`) slides out of there over
  the ice by the shortest way (`_way_clear`: no hole, no slab yet to rise, nobody else, nothing of the room), at `slide_mps` 5.5 m/s at most; he passes through it meanwhile and it is solid to him again as soon as he is clear.
  Who stands on a slab is thrown off it as far as it is to its foot (`tip_mps`). A slab that still has somebody in it after `crumble_s` goes to pieces round him. **The ruin is ordinary ice**: it
  moves nobody, who walks against it stops (a standing man's thighs and shins meet nothing, here as at any table: so who got up with his legs in a piece of it, looked at for `upright_s`, slides clear of it once). No fall it causes breaks a spine or a pelvis (`MapThings._struck_down`; the throw's own blow against the block is the throw's).
- **Soaking** is spread: one part of one man in a step (`_run_off`); a whole man at once took 8 to 25 ms.
- **The middle.** With four, six and eight seats it stands 2.1, 2.5 and 3.4 m off the middle, halfway between two seats (`MapThings.SPOTS`, `foot_of`): in the middle it hid everybody's opposite number. Its legs stand there by a table (`LEGS`), found by trying every place beside the slabs: a leg near the line of sight hides a man far behind it. Each seat
  sees at least half of every other (`tests/thing_kit.gd`, the clear ice counted as a wall). The lanes still lead to the seats, so the slabs on the far side are a little narrower. With three, five and seven it stands in the middle.
- **The lantern** stands on the ice UNDER the block, not behind it as in the design: so its light goes up through the ice for every seat, and the fall puts it out.

Checks: `test_thing_ice_block`, `test_thing_ice_block_many` (`THROWS=n LANDINGS=n SEATS=n`), `test_thing_ice_block_people` (bystanders, the bell in the middle, the ruin, who sees whom: `PLAYS=n SEATS=n`). Film: `-- --probe film_ice_block` (`STILLS=folder AT=ages`, `VIEWS`, `HALL`).
