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
| `haul(...)` | A physical pull |
| `warded(f, dir, at, school)` | Asks the Ward, and spends it |
| `sees`, `ground`, `feet_point`, `flat_aim`, `foe`, `others`, `by_size` | Aim, floor and target helpers |
| `note(what, value)` | Records what happened (`told`), for tests and the film |

Counters arrive as overridable calls: `water`, `flame`, `blade`, `arcane`, `shade`. `ice_points()` offers shining ice to light.

### Building blocks

| File | Block |
| --- | --- |
| `growth.gd` + `growth_art.gd` | **Spread along matter**: roots that route round cover, wrap props, burn from node to node, are cut, doused, wither |
| `grip.gd` | **Grip**: coils on a limb, a full hold or a drag |
| `cord.gd` | **Pull and anchor**: a carried line between two moving points |
| `carrier.gd` | **Throw**: draws any cubes on a solid flying piece |
| `hand.gd` | **Hand**: the closed violet hand of telekinesis |
| `crystal.gd` | **Split and reflect**: crystals, bars of light, `mirrors()` finds every shining thing near a point |

A new pair should be mostly data plus one short file. If two pairs would look or act alike after a recolour, one of them is wrong.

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
| telekinesis + life | (composed) | A hand closes on a broken limb and sets the bone | Interrupt the hand |
| light + ice | Prism | A ray that arrives at once and leaves its crystal as three; any ice splits it again | Fire on the crystal, shadow, Ward |
| ice + light | Snowblind | A flash returned by every piece of ice near the eyes; more ice, longer blindness | Fire on the ice, shadow, bare stone, Ward |

Built earlier with their own scripts: fire and water (tides), shadow and lightning (wire), gravity and telekinesis (trawl), springs, portals,
and the pairs in `mixed_order.gd`.

## Next twenty, by value

Value here means: reads at 12 m, changes a decision, and reuses a block above. Planned pairs that were never built come first.

| # | Pair | Name | The one thing | Block |
| --- | --- | --- | --- | --- |
| 1 | metal + fire | Brand | A hot slug lodges and keeps sinking into the plate | carrier, a lodged heat source |
| 2 | lightning + water | Pulse | A live puddle that jolts on a beat | zone, beat |
| 3 | sound + ice | Splinter | A crust that bursts one beat later | crystal, beat |
| 4 | space + telekinesis | Snatch | A hand out of a ring drags him through it | hand, portal |
| 5 | shadow + water | Drizzle | A small rain cloud follows his hat and puts out fire | follower |
| 6 | blood + water | (composed) | A puddle that leaves footprints seen through smoke | zone |
| 7 | light + fire | Burning Glass | A focus that must be held on one spot to burn | crystal, bar |
| 8 | nature + ice | Hoarfrost | Frost runs along living roots | growth, crystal |
| 9 | nature + water | Grove | Watered roots stand up as cover | growth |
| 10 | necromancy + earth | Bone and Stone | Bones rise through broken floor | growth, bone art |
| 11 | necromancy + space | Open Grave | Hands from a hole hold the feet | hand, grip |
| 12 | life + blood | Leech | A cord that moves mana, not health, while it holds | cord |
| 13 | blood + earth | Clot | Spilled blood hardens underfoot | zone, grip |
| 14 | psychic + shadow | Blind Spot | One side of his view is empty | eyes (Snowblind) |
| 15 | illusion + space | Shell Game | Three rings, one real | portal |
| 16 | animation + earth | Keystone | The nearest masonry steps in front of him | prop drive |
| 17 | animation + fire | Firewood | Furniture walks in and burns | growth fire on props |
| 18 | size + ice | Icicle | An icicle that grows as it flies | crystal, carrier |
| 19 | chaos + time | Reprise | The last spell seen happens again, crooked | recorder |
| 20 | light + levitation | Sunmote | A drifting mote that lights whoever hides | crystal |
