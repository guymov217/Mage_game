# Unique pairs

Every ordered pair of schools has a designed idea in `data/interactions.json` (`matrix`). A **unique pair** is one whose idea is
built as its own mechanic, with its own matter, motion, sound and counter. This page says how to add one, what is done and what is next.

Where they work, for both seats: the offline School Lab (F2, G), any offline duel of two whose books hold both schools of a pair, and the
campaign's creature rooms. Not in ranked, cup, co-op, party or networked play, nor in puzzle and visitor rooms. The ordinary duel keeps its
seven schools: since wave 1 those have pairs of their own, so the offline ordinary duel plays them. Ranked, cup, co-op and network duels keep the old mixes. Nothing here touches the contracts or the network path.

## How a pair is built

1. **Read the row** of `data/interactions.json`: `mechanic`, `forms`, `counter`, `vfx`. The row is the brief; if the build differs, say so below.
2. **One row in `data/pairs.json`**: `"subject+payload": {script, tuning, forms, bot}`. The picker, the launch, the bot and the film read it.
   `bot` says when a bot draws it: the first line whose every condition holds (the conditions are `BotSense.now`).
3. **One file, `scripts/duel/pairs/<name>.gd`**, extending `pair_forms.gd`. One method per form (`bolt`, `burst`, `beam`, `wall`, `nova`,
   `rune`, `raise`, `imbue`); `work(dt)` for what its matter does, `paint(out)` for its cubes, `busy()` while that matter lives, and the
   counters it answers. (The first eight extend `pair_cast.gd` directly, from before the shared forms.)
4. **Numbers** go in `data/tuning.json` as `lab.<name>`; **sounds** are cues in `data/vfx.json` that point at files already in the bank.
5. **Tests** cast by drawing. A line in `BOOK` of `tests/pair_duel_kit.gd` puts the pair in the shared suites (both seats, one bolt does not
   end a duel, creature rooms). The suite of a batch extends `tests/pair_wave_kit.gd`: its three
   sweeps run every form on a man, on a beast and from the rival's seat; the rest of the suite holds what only this pair does.
6. **Film**: nothing to write. `tools/pair_reel.py` films any row the same way and joins them, with names or `--blind`.

### What the base gives (`pair_cast.gd`)

| Call | Does |
| --- | --- |
| `strike(f, part, at, dir, J, element, channel, heat)` | A blow through HitQueue: push, voxels, the element's reaction |
| `hold(f, at, secs, look)` | The one control of the cast, through the shared immunity; returns a `Grip` or null |
| `throw_body(...)` | A flying body with mass; `meet_friend()` takes it out of the air at an ally |
| `haul(...)`, `thing_ahead(...)` | A physical pull. Feet are planted and shins pass through things, so whoever is hauled looks ahead and stops at what stands there |
| `Wizard.hauled["L"/"R"]` | An arm in someone else's grip: set the world point it is pulled to, erase it when the grip ends, however it ends |
| `warded(f, dir, at, school)` | Asks the Ward, and spends it |
| `sees`, `ground`, `feet_point`, `flat_aim`, `foe`, `others`, `by_size` | Aim, floor and target helpers |
| `note(what, value)` | Records what happened (`told`), for tests and the film |

Counters arrive as overridable calls: `water`, `flame`, `blade`, `arcane`, `shade`, `spark`, `gust`, `shatter`. `ice_points()` offers shining ice to light.

### What the shared forms give (`pair_forms.gd`)

| Call | Does |
| --- | --- |
| `blow(f, part, at, way, J, school, kind, heat)` | A `strike` inside the budget of the whole cast: whatever the form throws, one body takes no more than one Bolt carries |
| `eats(blow, metres)` | Matter that eats its way in: a hole through the robe and what is under it. (A light blunt blow on a whole robe is the robe's to take) |
| `spot_ahead`, `row(n, half)`, `ring(n, r)`, `near(at, r)`, `leg(f)` | Where a form lands and who is there |
| `set_trap` / `sprung`, `beam` / `stream(dt)`, `set_coat(fn)` | The waiting Rune, the held Beam, the Imbue that answers a blow |
| `fling`, `splash` | Loose cubes that fall, bounce off bodies and lie still. A picture only: none are made headless |
| `meets()` | True: other spells' flying matter and this pair's meet in the air |

### Building blocks

| File | Block |
| --- | --- |
| `growth.gd` + `growth_art.gd` | **Spread along matter**: roots that route round cover, wrap props, burn from node to node, are cut, doused, wither |
| `grip.gd` | **Grip**: coils on a limb, a full hold or a drag |
| `cord.gd` | **Pull and anchor**: a carried line between two moving points |
| `carrier.gd` | **Throw**: draws any cubes on a solid flying piece |
| `hand.gd` | **Hand**: the violet hand of telekinesis. `cubes()` near (palm, hollow, two-jointed fingers, thumb), `far_cubes()` for rows of hands |
| `veil.gd` | **Blind**: rime over the middle of a blinded player's own view; one rise, one fade, clear edges, never opaque, thinner with reduced motion |
| `release.gd`, `payoff.gd`, `scar.gd` | **Leave, land, remain**: see the bar below |
| `crystal.gd` | **Split and reflect**: crystals, bars of light, `mirrors()` finds every shining thing near a point, `clear_eye()` shrinks cubes that fly past the player's camera |

| `floor_zone.gd` | **Zone**: floor cells of 0.2 m that run out from a pour, round corners and down steps, never through a wall. `under(f)` gives the cells beneath a body's feet |
| `steam.gd` | **Cloud**: parcels that rise, curl behind whoever runs through, thin in wind, fall as water in frost; `obscures(a, b)` hides from bots what it hides from a player |
| `ice_floor.gd` | **Slide**: a floor zone of ice. Whoever stands on it has a tenth of his grip; fire makes it water |
| `rime.gd` | **Frozen limb**: ice over some limbs or a patch of a creature's flesh; they are stiff for as long, and the next blow on him breaks it off |
| `snow.gd` | **Snow**: flakes that go where their owner's wind sends them, and the snow that stays packed on a body |
| `lodged.gd` | **Stuck on**: matter that rides on a body. On a creature it holds one cell (`Creature._nearest`) and asks `cell_world` for it every step, so it bends with the flesh and drops off with that cell |

A new pair should be mostly data plus one short file. If two pairs would look or act alike after a recolour, one of them is wrong.

### The bar

Every pair passes these six before its film goes to the critic. Each has a shared piece, so a pair that skips one has a reason.

| # | What must be seen | Piece |
| --- | --- | --- |
| 1 | **The body answers.** The spell's second half throws him back, climbs him and stays on him for seconds. A flinch is a fail | `pay_off(f, way, dv, look, school)` in `pair_cast.gd`, drawn by `payoff.gd` (`flame`, `frost`, `smoulder`) |
| 2 | **It leaves the wand as itself.** Chunks of the pair's own matter, never the common ring, discs and wash | `release_look()`, drawn by `release.gd`; `Caster.own_release` takes the common flash away |
| 3 | **It starts where the caster can see it**, 1.3 to 2 m ahead and to the wand side, with no slab of light at its near end | the pair's own start distance |
| 4 | **The arena remembers.** Scorched, frosted or broken stone, and dark smoke in clumps | `home.scar.mark(at, r, kind)`, `home.scar.smoke(at, r, secs)` in `scar.gd` |
| 5 | **Colour holds.** White only in the smallest hottest core, the school's colour on the body of the effect, voxels still countable | emission near 1, not 2 |
| 6 | **Its counter is visible**: what water, fire or a blade does to it can be seen from the other side of the arena | the counter calls above |

The recoil is a real push (`Knockback.push_only`) in m/s, held under `party.lab.dv_mps`. The heat, cold or cut of the payoff is a share of the cast's
own budget, never an extra blow.

### Filming a pair

**The standard take** (`PAIR=water+fire`, any row of `data/pairs.json`): an ordinary duel, the same yard and distance, a Bolt at a walking man, then its
Wall, at which he fires a stone (`SECOND=<form>` for another). `tools/pair_reel.py --out F --work DIR <pairs>` films, cuts and joins them; `--blind` leaves out names and drawings.

`tests/film_pairs.gd` (`--probe film_pairs`, `PAIR=<name>`, optional `CAST=0,2`) draws every cast. Film in a bright arena (`bell_market`,
`greenhouse`), with the foe at 7.6 m, and give one row `"close"` for the victim or `"self"` for the caster. Look at stills first
(`STILLS=<folder> AT=0.3,1.1`): they take two minutes where a film takes fifteen.
The still must show the pair's one thing. Close cameras stand to the side of what flies. What a cast sets alight or leaves standing can block the next
close shot, so the close shot comes early. Check once from the player's camera at 12 m (`GAP=12`).

No light flickers faster than a slow breath, on a body or on the screen: a flash rises once and falls once.

### Budget

One cast gives one body at most `SchoolBolt.recipe(...)` momentum (`party.lab.max_J`), however many rays, shards or roots reach it.
One control per body per cast. At most `combo.max_zones_per_player` lasting pairs per player.

## Built

| Pair | Name | What only it does | Counter |
| --- | --- | --- | --- |
| nature + fire | Wildfire | Roots catch the feet, then fire runs along the same roots and into whatever wood they touch | Water, a blade across the root, Ward |
| fire + nature | Wildfire | A burning seed takes in wood and sends burning roots to the next wood | Water, bare stone |
| nature (Tether) | Living root | A root between two things that pulls; it can be cut or lit from either end | Blade, fire, distance |
| life + telekinesis | Lifeline | A rope that pulls an ally out of danger, or its caster to matter | Blade, a body in the way |
| telekinesis + life | Bonesetter | A hand closes on a broken limb and sets the bone; on a foe it takes the arm and drags the man after it | Interrupt the hand, blade, Ward |
| light + ice | Prism | A ray that arrives at once and leaves its crystal as three; any ice splits it again | Fire on the crystal, shadow, Ward |
| ice + light | Snowblind | A fan of short slivers from the ice round him meets at his eyes; more ice, longer blindness, and a mask of rime for as long | Fire on the ice, shadow, bare stone, Ward |
| metal + fire | Brand | A hot iron slug bends to the wand arm, stays in it cold end out and burns deeper on every beat | Knock it off, lightning, water, Ward |
| sound + ice | Splinter | A front lays a crust; one beat later the crust bursts, nearest first | Fire on the crust, air on the front, Ward |
| fire + water | Steam cloud | A ball that goes off as a white cloud. Whoever is in it is scalded and cannot be seen; fires in it go out | Wind scatters it, frost drops it as sleet |
| water + fire | Steam vents | The jet's lane breaks open behind it as a row of geysers: a shot that crosses one goes over your head, a man goes up | Ice plugs a vent, wind bends it |
| fire + earth | Magma pool | The floor melts; a crust plate bears one step, then sinks with whoever stands on it. The Wall is a falling curtain that eats shots | Water makes it stone again |
| earth + fire | Magma rock | A boulder with its own weight rolls, bounces off walls, knocks a man aside and leaves a burning lane. A row of them rolls when struck | Water leaves a cold stone, wind or a blow sends it back |
| water + earth | Mud pool | A bog holds the first foot once, then drags. Its bank slumps on whoever comes near | Dash, fire bakes it to a crust that breaks |
| earth + water | Mud cast | A clod stays on the limb it hits and weighs: a slow pen, a leg that cannot dash, a covered face. Its Wall is five clay watchmen, arm in arm, and the one that is struck slings a clod back | Water washes it off; baked, the next blow breaks it off him |
| water + ice | Freezing, by the water | He is soaked, and a breath later it sets. He goes on down the lane as he stood, stiff, a figure in glass, till something stops him. The splash is a slide | Fire; a blow breaks him out; a dash before it sets |
| ice + water | Freezing, by the ice | A star of long spikes grows out of the hit. One that reaches a wall, a prop or wet floor nails him to it; in the open it only locks the limb | Fire, a blow on the star, keep clear of walls |
| ice + earth | Hailstone | A stone in a coat of ice that bounces: off the floor, off walls, and off him, up and down on his head behind the Ward. Its Wall is a curtain of hail that beats shots down | Step aside once it goes up, roof over the head |
| earth + ice | Permafrost | The frost runs through the floor as a crack of heaved slabs, past where the rock fell. It plants his boots: no push moves him, a blow twists him where he stands, and he walks off with clods on his feet | Jump it, fire stops it and thaws him, Ward |
| air + ice | Blizzard, driven | Snow blown one way: it pushes, blows shots back and packs on him till his legs are done. Its Wall is a snowbank that walks, its Raise an avalanche | Step out of the wind, dash shakes it off, fire |
| ice + air | Blizzard, turning | A standing white column that turns: it carries him round and lets him go sideways, bends every shot, and nobody sees through it | Wind undoes it, walk round it, fire in it |
| air + fire | Firestorm | A breaker of fire as high as a man rolls down the lane, wider at every metre, and carries him along with it. Any fire in its way makes it taller | Dash or jump through the crest, water stops it, wind turns it back on its maker |
| fire + air | Blastfire | A small hard ball sits down and breathes in: loose things and people are drawn to it. Then it goes off and throws them all outward under a mushroom of fire. Its Wall is a row that goes off in a chain | Lie down: it passes over; water puts the ball out before it goes |
| air + water | Spindrift, driven | Rain blown flat washes his feet out and slides him back down the lane. A rainbow stands where it passed, and no fire gets through under it | Turn a corner: spray does not; frost makes hail of it |
| water + air | Spindrift, blown | A bubble closes on him and lifts him off the floor; when it bursts he drops and its ring throws whoever is near. A free bubble catches a shot and floats off with it | Any blow bursts it, his friend's too |
| air + earth | Grit | Low sand that eats at the side that faces it, takes the coats off him and blinds him only if he looks into it. His clean shadow stays in the sand | Turn your back on it, close the eyes behind a Ward |
| earth + air | Shrapnel | The rock need not hit: level with him it stops, hangs, whistles and goes off in all directions, past a Ward held to the front | A pillar between, wind carries the stone off, step away while it hangs |

Built earlier, with scripts of their own beside `scripts/duel/pairs`: Shadow with Lightning (`shadow_wire.gd`), Water with Gravity
(`school_tides.gd`), Telekinesis with Gravity (`school_trawl.gd`), the spring pair (`spring_pair.gd`) and the ones `school_bolt.gd` loads.

## What stands between the pairs and the other modes

**What is in place** (`scripts/duel/pairs/rooms.gd`). A pair never asks where it is. It asks its room: may he be hit, is the fight on, how hard
may a blow be, whose hand is this, who has paid. There are three rooms.

- `Lab`: the School Lab as it was, with `party.lab`'s limits. `pairs_both_seats` lets the rival's drawing count (`test_pair_player.gd`).
- `Duel`: an offline duel of two. `opts.book` gives both seats a wider book (a match option, no screen offers it yet). Limits: `pairs.play`.
  A blow starts at the skin, not at the middle of the limb: struck there, Firewild's burn opened the heart and one Bolt ended a duel.
- `Story`: a creature room. Every blow goes through `CreatureDirector.impact`, one for each beast in a step, so a boss's guarded parts, its
  share of a push and its defeat are its own. Vines and notes reach up to a beast that hangs in the air (`pairs.afloat`).

**The bot** (`bot_sense.gd`, `pairs.bot`). With a pair in its book it draws one for one plain reason each, by rank (6 to 55 in 100 thoughts, when a
reason stands), from its own seeded stream. A flash blinds it like anybody. It walks out of the zones it notices (`hazard(at)` of each pair).
The Rector's exam keeps its syllabus and only leaves zones. `duel_bot_batch <tier> <seed> --pairs` plays it with the wide book.

**Still open**

- The campaign's ordinary bolts and the creatures' shots are not matter pieces: they neither light nor douse what a pair has grown (its bursts,
  novas and walls do). The storm boss does not bend a pair's flight.
- Blindness is a stagger to a creature: its AI never asks `blinded()`. A gripped limb of a creature is pushed, never stretched out of its pose.
- Matter already in flight is not stopped while the guide holds a creature room for reading.
- The bot leaves zones but does not melt a crystal, cut a root or knock the slug off.
- `foe()` returns the first body that can be hit. With more than two bodies it must be the one aimed at.
- The gates of Tether, Mark and Orbit open on seat 0's Caster in the lab only.

**Network play**

- The host runs all matter. A guest would have to be told of each cast (pair, form, seed, tip, aim, size, slot), then of what cannot be derived from it:
  what was hit (part and local point), beats lost to a counter, cuts, melted ice, burning roots, the end of the cast.
- `Wizard.hauled`, `reel` and grips change a pose, which already travels. The veil, the blindness flag and `claim_control` do not: the blinded guest
  has to be told, and only that guest (`Veil.mine` looks at `local_slot`).
- The second tap of the Nature Tether is read at the caster's own Caster. A guest's tap would have to travel as input does.
- The names travel as canonical English keys, as all spell names do.

### What each does to a player who is hit

Measured by `tests/test_pair_player.gd`: the rival draws a Bolt at a player who keeps walking. A raised Ward stops every one of them, and afterwards
he walks and draws again. `PAIR=on_you` shows it from the player's own camera.

| Pair | His body | His keys, wand and screen |
| --- | --- | --- |
| Wildfire (nature + fire) | thrown back 5.0 m/s, 54 voxels, burning | feet held, 0.7 s |
| Wildfire (fire + nature) | thrown back 4.9 m/s, 116 voxels, burning | gripped by the burning roots |
| Lifeline | drawn to the rival, 2.2 m/s, 14 voxels | held by the vine |
| Bonesetter | dragged 3.7 m, 23 voxels | slowed 1.8 s; a gripped arm is not his own (`hauled`) |
| Prism | thrown back 3.0 m/s, 42 voxels | one joint locked, slowed 1.3 s |
| Snowblind | thrown back 3.7 m/s, 29 voxels | slowed 0.6 s; the veil over his view |
| Brand | thrown back 2.6 m/s, 39 voxels, burning on | slowed 2.0 s by the weight on his arm |
| Splinter | thrown back 3.8 m/s, 9 voxels | slowed 0.6 s |
| Nature Tether | drawn 1.0 m to the root in a second | held on the cord |

**Why the Bonesetter may hold a player's arm for 1.8 s.** The hand takes his feet and the aim of that arm, never his pen: he can draw while he is
dragged, with the wand arm held too, and a two-glyph spell is ready after about 1.4 s, still inside the grip. So he has time for one answer. The hold
is the cast's one control and shorter than the common immunity of 2 s that follows it. Whoever makes it longer, or takes the pen away, breaks that.

## Next twenty, by value

Value here means: reads at 12 m, changes a decision, and reuses a block above. Planned pairs that were never built come first.

| # | Pair | Name | The one thing | Block |
| --- | --- | --- | --- | --- |
| 1 | lightning + water | Pulse | A live puddle that jolts on a beat | zone, beat |
| 2 | space + telekinesis | Snatch | A hand out of a ring drags him through it | hand, portal |
| 3 | shadow + water | Drizzle | A small rain cloud follows his hat and puts out fire | follower |
| 4 | blood + water | (composed) | A puddle that leaves footprints seen through smoke | zone |
| 5 | light + fire | Burning Glass | A focus that must be held on one spot to burn | crystal, bar |
| 6 | nature + ice | Hoarfrost | Frost runs along living roots | growth, crystal |
| 7 | nature + water | Grove | Watered roots stand up as cover | growth |
| 8 | necromancy + earth | Bone and Stone | Bones rise through broken floor | growth, bone art |
| 9 | necromancy + space | Open Grave | Hands from a hole hold the feet | hand, grip |
| 10 | life + blood | Leech | A cord that moves mana, not health, while it holds | cord |
| 11 | blood + earth | Clot | Spilled blood hardens underfoot | zone, grip |
| 12 | psychic + shadow | Blind Spot | One side of his view is empty | eyes (Snowblind) |
| 13 | illusion + space | Shell Game | Three rings, one real | portal |
| 14 | animation + earth | Keystone | The nearest masonry steps in front of him | prop drive |
| 15 | animation + fire | Firewood | Furniture walks in and burns | growth fire on props |
| 16 | size + ice | Icicle | An icicle that grows as it flies | crystal, carrier |
| 17 | chaos + time | Reprise | The last spell seen happens again, crooked | recorder |
| 18 | light + levitation | Sunmote | A drifting mote that lights whoever hides | crystal |
| 19 | shadow + ice | Black Ice | A sheet nobody can see until a boot slides on it | zone, crystal |
| 20 | gravity + space | Freefall | The floor under him opens and he drops from above | portal |
