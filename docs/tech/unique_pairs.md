# Unique pairs

Every ordered pair of schools has a designed idea in `data/interactions.json` (`matrix`). A **unique pair** is one whose idea is
built as its own mechanic, with its own matter, motion, sound and counter. This page says how to add one, what is done and what is next.

Unique pairs run in the offline School Lab only (F2, G; two seats, not ranked, not co-op, not networked), like the shadow wire,
the spring pair and the tides. Nothing here touches the contracts or the network path.

## How a pair is built

1. **Read the row.** `mechanic`, `forms`, `counter`, `vfx`. The row is the brief; if the build differs, say so below.
2. **Add the row to `UniquePairs.TABLE`** (`scripts/duel/pairs/unique_pairs.gd`): `"subject+payload": {script, tuning, forms}`.
   The picker lists the forms by itself.
3. **Write `scripts/duel/pairs/<name>.gd`**, extending `pair_cast.gd`. One method per form (`bolt`, `burst`, `beam`, `wall`, `nova`,
   `rune`, `raise`, `imbue`), then `step(dt)`, `over()`, and the counters it answers.
4. **Numbers** go in `data/tuning.json` as `lab.<name>`; **sounds** are cues in `data/vfx.json` that point at files already in the bank.
5. **Tests** extend `tests/pair_kit.gd` and cast by drawing: mechanic, counter, physics (push and voxels), every form.
6. **Film**: a row in `SHOTS` of `tests/film_pairs.gd`. `PAIR=<name>` plays it; `STILLS=<dir> AT=0.4,0.9` draws only those moments.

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

Built earlier, with scripts of their own beside `scripts/duel/pairs`: Shadow with Lightning (`shadow_wire.gd`), Water with Gravity
(`school_tides.gd`), Telekinesis with Gravity (`school_trawl.gd`), the spring pair (`spring_pair.gd`) and the ones `school_bolt.gd` loads.

## What stands between the pairs and the other modes

Today only the player's seat in the offline School Lab casts them (`UniquePairs.attach` and `Wire.paid`). `pairs_both_seats` (a match option, off
everywhere) lets the rival's paid drawing count too; `tests/test_pair_player.gd` uses it to try every pair on the player.

**Any mode**

- `attach()` asks for `school_lab`, `players == 2`, not `networked`, not `ranked`. `live()` and `can_hit()` go through the lab node
  (`PartyMagic.lab`, `SchoolBolt._active/_live`), which exists only in the lab. The pairs need their own "is this fight live" and "may he be hit".
- The endings Tether, Mark and Orbit are opened by gates on seat 0's Caster (`tether_gate`, `mark_gate`); another seat's lasso reads as a crumble.
- `_paid()` falls back on `Wire.paid`, which is written for seat 0.
- `foe()` returns the first body that can be hit. With more than two bodies it must be the one aimed at. It steers Brand's slug and some raised things.
- Blindness: `SchoolBolt.perceived` hides the player from the bot of seat 1 only, and asks through the lab.
- The budget of a cast is `party.lab.max_J`. Outside the lab the pairs need the duel's own ceiling and a balance pass.
- `DuelSpells` hands a cast to the pairs before it builds its base row, where `view` and `threat` are set from seat 0. The pairs draw no threat mark.

**Duels against the bot**

- The bot's vocabulary must hold the pairs, and its choice must know what each is for (Bonesetter only on a broken limb, Snowblind near ice).
- It must answer them: `hazard(at)` exists for zones, but nothing tells it to melt a crystal, cut a root or knock the slug off.

**Campaign and creatures**

- `attach()` is made for a duel court with a `DuelMatch`; story courts and co-op need the same room without one.
- Tried on one small beast only (`tests/test_pair_creatures.gd`). Blindness gives a creature a stagger, not lost sight: its AI never asks `blinded()`.
- Bonesetter hauls arms through `Wizard.hauled`. A creature's limb is gripped and pushed, never stretched out of its pose.
- Bosses keep their own rules for what may move, hold or stagger them. No pair has been tried on one.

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
