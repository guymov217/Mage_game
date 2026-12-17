# The Great Library (the second map)

For the builders. Judged against docs/style/environment_bar.md by an environment critic who did not build it, and by
tests/test_map_rules.gd. Doc: "המפות" (the Great Library: wooden shelves and paper that burn fast, balconies and
ladders, books that can be animated; ranked; favours fire and animation), "כללי בניית מפות ל-PvP" (a water source, 3+
cover each falling in two strong hits, the floor unbreakable except marked layers, symmetric spawns 12 m apart, every
hazard marked in colour and sound for both players), "האקדמיה כתפריט" (the library is where the grimoire, the replays
and the symbol lessons live: the same room later serves the menu).

## The idea in one paragraph

A tall reading hall at night. A stone nave between two arcades; above the arcades, wooden galleries of books reached by
ladders and corner stairs; high windows on one side let the moon in as slanted shafts through drifting dust; three iron
chandeliers hang warm pools down the middle; at the centre a round stone cistern of rainwater, fed by grated runnels from
the walls, with fire buckets hung on its curb, because everything here burns. The duel happens between reading tables
and tall bookcases that are cover, kindling and, one day, ammunition (animated books). Warm wood and parchment, candle
light, moonlight as the cool accent: the courtyard inverted (about 30 % cool / 70 % warm by area).

## Rules of the map (how each PvP rule is met)

| Rule | How |
| --- | --- |
| A water source | The cistern at (0, 0): curb r 1.3, water r 1.1, an Area3D in group "water_source". Equidistant from both spawns. The runnels are drawing only (not water sources). |
| 3+ cover, each falls in two strong hits | 6 pieces: 2 reading tables (low cover) and 4 tall bookcases, Breakable "wood", hp_mul 4.0 (140 x 4 = 560 hp; one strong hit at cover.strong_hit_J = 60 takes 360: survives one, falls on the second). Tested. |
| No place to hide all fight | The aisles are closed by a 1.0 m stone parapet between the piers (the walkable nave is |z| <= 6.3); the piers are engaged in the parapet; the end-wall shelves are flush. Only the six cover pieces hide a wizard, and they burn and break. |
| Unbreakable floor | Stone everywhere a wizard walks. Readability rule: what looks like wood or paper burns, what looks like stone does not; there is no wooden floor in reach. No marked breakable layer in this map. |
| Symmetric spawns 12 m apart | A (-6, 0, 0) and B (6, 0, 0), facing each other along x. All geometry and gameplay props point-symmetric about (0, 0); lights near the lane symmetric under point and x-mirror; the moon perpendicular to the duel axis. |
| Every hazard marked in colour and sound | Burning wood and paper: flames in the fire school's hue (the hazard IS the fire spell's matter: one look for both players), a crackle loop per burning prop; wood about to catch shows a glowing orange edge and a hiss. A weakened bookcase (after its first strong hit) leans 3 degrees away from the blow, trickles dust and creaks every 2-3 s until it falls. Smoke rises to the vault (no lingering smoke in the lane: opacity at head height under 0.3 after 2 s). Nothing else in the map is a hazard. |
| Ranked rotation | Slow, readable hazards only (fire spreads at the speed p3's PropFire gives wood, with the "paper" multiplier below; no instant hazards). |

## Dimensions (map frame: duel axis along x, y up; metres)

- Interior x in [-11, 11], z in [-9, 9]. Floor at y = 0.
- Nave (walkable): |z| <= 6.3, |x| <= 11 minus the end-wall shelves (flush, 0.45 deep, at |x| 10.55..11 for |z| 3.4..6.3).
- Arcades: piers 0.6 x 0.6 m on z = +-6.6 at x = 0, +-3, +-6, +-9; a stone parapet 0.3 m thick, 1.0 m high between them;
  round arches springing at 3.0 m; the gallery floor at y = 3.6 over the aisles.
- Aisles (not walkable in L1): |z| in [6.9, 9].
- Galleries: y = 3.6 over the aisles, a wooden balustrade 1.0 m high on z = +-6.6 between the piers (drawn in 6 bays a side).
- Upper piers continue to the vault springing at 8.0; a stone barrel vault with transverse ribs over each pier pair,
  crown at 12.0, lunettes over the clerestory windows.
- Outer side walls |z| = 9 (0.8 thick). Clerestory windows on both: x = +-1.5, +-4.5, y 8.0..11.6, 1.4 m wide,
  round-headed (only the -z ones cast moonlight). At x = +-7.5: blind panels painted with star maps (dots and lines of
  our own constellations, no letters).
- End walls x = +-11: the portal and a closed door at z = 0 (opening 2.2 x 3.2, recess 0.6), a round window
  above it (y 6.5..10.1, 3.6 m across, original tracery: six petals around a hexagonal centre, leaded, dark and cool,
  emission low), flush shelves at |z| 3.4..6.3, plain ashlar at |z| <= 3 up to 2.8 m (the foe's backdrop).
- Corners of the aisles (|x| 9..11, |z| 6.9..9): stone spiral stairs with an iron rail up to the galleries.

## Top view

North (z = -9, the moon's side) at the top. P = pier, = parapet, | balustrade above.

```
 z=-9  +======= outer wall: windows at x=+-1.5,+-4.5 (y 8-11.6), star-map panels at +-7.5 =======+
       |SPIRAL  wall shelves + ladders | carrels | cart | catch basin (0,-8.4) | globe | shelves  SPIRAL|
 z=-6.9|   aisle (behind the parapet, not walkable in L1)                                       |
 z=-6.6|  P(-9)====P(-6)====P(-3)====P(0)====P(3)====P(6)====P(9)                              |
 z=-6.3|- - - - - - - - - - - - - - - - - nave edge - - - - - - - - - - - - - - - - - - - - - - -|
 z=-4.4|SH  [K -4.5,-4.4]                  : runnel :                  [K 4.5,-4.4]          SH|
 z=-3  |. . . . . . . . . . . . . . . . . lane . . . . . . . . . . . . . . . . . . . . . . . . .|
  DOOR |      (A) -6,0      [T]-3.4,0      (CISTERN 0,0)      [T]3.4,0      (B) 6,0           | DOOR
 x=-11 |. . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . | x=11
 z=+4.4|SH  [K -4.5,4.4]                   : runnel :                  [K 4.5,4.4]           SH|
 z=+6.3|- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -|
 z=+6.6|  P====P====P====P====P====P====P                                                       |
 z=+9  +================================ outer wall (windows, no moon) ===========================+
```
T: reading tables (cover, 1.0 x 2.8, long axis along z). K: tall bookcases (cover, 2.4 x 0.6 x 2.7, long axis along x).
SH: end-wall shelves (flush). Chandeliers above (0, 7.2, 0) and (+-5.5, 7.2, 0). Runnels along x = 0 from the cistern
(z = +-1.3) under the parapet to the catch basins at (0, +-8.4).

Lane: |x| <= 9, |z| <= 3, y 0.25..2.4: holds only the two tables, the cistern and the wizards (the bookcases stand at
|z| 4.1..4.7, outside it). Camera cylinders r 3.9 around each spawn (y 1.5..4.2): clear (the tables are 1.0 m tall, the
end wall is 5 m behind the spawn, the nearest bookcase corner (5.7, 4.1) is 4.11 m from the spawn's axis; do not move
the cases closer than that). Behind each case 1.6 m of floor to the parapet: room for a wizard to take cover.

## The pieces

### Cover (6), Breakable "wood", group "flammable" with the "paper" burn multiplier

- **Reading tables** at (+-3.4, 0, 0), long axis along z: 1.0 x 2.8 m, top at 0.78 m with a double slanted reading desk
  along the spine to 1.0 m; four chairs pushed fully under (inside the footprint); on the desks two open books, a
  closed inkwell, loose sheets, a reading stone (a glass dome on a book: not glowing), a candle in a covered glass
  lantern that is NOT lit (no light source in the lane: the chandeliers light the tables). Chunks k = 12 (planks, desk
  lids, chairs, books, sheets). hp_mul 4.0.
- **Tall bookcases** at (+-4.5, 0, +-4.4) (all four sign combinations), long axis along x: 2.4 x 0.6 x 2.7 m, double-sided,
  7 shelves 0.36 m apart, a plain cornice, end panels with the Ordan mark carved shallow; full of books (see Books).
  Chunks k = 16 (uprights, shelves, cornice, and book clusters as their own chunks). hp_mul 4.0. First strong hit:
  books burst from the struck face (book-cluster chunks fall), the case leans 3 degrees away from the blow (a static
  tilt of the whole body, its collider too) and creaks; second: it comes apart or topples away from the blow (use p3's
  topple path if it fits a box; else the burst). A toppling case is the player's doing, not a map hazard.
- Fire: "paper" multiplier on p3's PropFire burn rate for anything with books or sheets: lib.paper_burn_mul (start at
  2.5x wood). Stone piers are firebreaks: fire spreads only between pieces that touch, so a bookcase fire does not jump
  to the arcade shelves (6.3 m away from the nearest case: never touching). Smoke rises fast (lib.smoke_rise_m_s) and
  spreads under the vault, lit by the chandeliers and the moon shafts: the most beautiful thing in the map, and out of
  the lane.

### Not cover

| Prop | Where | Behaviour |
| --- | --- | --- |
| Cistern | (0, 0) | stone curb r 1.3, 0.5 m high, unbreakable; water surface at 0.35 m; four leather fire buckets hung on iron hooks around the curb's outer face (drawing only), a stone dipper on the curb; two lead spouts where the runnels enter (z = +-1.1) with a thin trickle (shader ribbon) |
| Runnels | x = 0, from z = +-1.3 to the catch basins | 0.3 m wide, flush iron grates (bars along x, 3 cm, 8 cm apart) over dark slowly moving water (env_water variant); they pass under the parapet through a small arch; drawing only, no collision change |
| Catch basins and downpipes | (0, +-8.4) in the aisles | a lead downpipe from the vault level down the outer wall into a stone basin; tier 3: a slow drip |
| Arcade piers and parapet | z = +-6.6 | stone, static colliders (one box per pier, one per parapet section) |
| Gallery balustrade | y 3.6..4.6 on z = +-6.6 | Breakable "wood" (one per side and half, see the budget), hp_mul 1.0, group flammable (out of the lane, above heads: pieces fall into the aisle side; they may land on the parapet top; harmless) |
| Aisle wall shelves | outer walls, ground and gallery level, drawn in 3 m sections between pier lines | Breakable "wood" (one per side, half and level), hp_mul 2.0, flammable (paper multiplier). Flush with the wall; burn in place; stone pilasters between sections are firebreaks |
| End-wall shelves | |x| 10.55..11, |z| 3.4..6.3 | as the aisle shelves; each with a rolling ladder on a brass rail |
| Rolling ladders | on every second shelf section, leaning at 75 degrees, rungs 0.3 m | part of their shelf's model and chunks (fall and burn with it), harmless. Climbing: not in L1 (see Later) |
| Carrels, book carts, a celestial globe on a stand, a scroll rack (honeycomb), card-catalogue cabinets, a librarian's desk with a bell and a ledger | aisles (behind the parapet) | Breakable "wood" (the globe: wood stand, painted sphere), harmless, out of reach of a walking wizard but hittable by spells over the parapet |
| Chandeliers | (0, 7.2, 0), (+-5.5, 7.2, 0) | iron double hoops (r 0.9 and 0.5), 16 + 8 candles, chains to the vault; static, no collision (they hang 4.8 m above the lane's top) |
| Sconces | nave faces of the piers at x = +-3, +-9, y 2.3 | brass back-plate and two candles; no collision (flush) |
| Aisle lanterns | (+-4.5, 3.1, +-7.9) under the gallery | hanging iron lanterns, no collision |
| Spiral stairs | aisle corners | stone, static colliders behind the parapet (L1: decoration) |

Breakable budget (the bar: <= 40 for a map). Merge so that each Breakable is a burnable unit between two firebreaks:
- cover 6;
- balustrade: one Breakable per side and half (x in [-9, 0] and [0, 9]): 4;
- aisle wall shelves, ground level: one per side and half: 4; gallery level: one per side and half: 4 (the ladders on
  them are part of their model and chunks, so nothing floats when a shelf goes);
- end-wall shelves: 4 (with their ladders);
- aisle props: 6 (two carts, the globe, the scroll rack, a cabinet, the librarian's desk); the carrels drawing-only;
Total 32. The pier at x = 0 and the outer wall's pilaster behind it are 1.2 m wide (the downpipe runs down that pilaster): with the end walls they are the firebreaks between units. Static shapes: piers 14,
parapet 12, gallery floor 2, stairs 4, cistern 2, walls 6, floor 1, vault 0 (out of reach): about 41, plus the
Breakables' own 32.

### Books (the doc's animated books: marked, not implemented)

- Spines in muted leathers and cloth (albedo, sRGB): oxblood (0.36, 0.17, 0.15), moss (0.22, 0.27, 0.18), navy
  (0.17, 0.20, 0.30), tan (0.52, 0.40, 0.27), umber (0.30, 0.22, 0.16), vellum (0.68, 0.62, 0.50); all C* < 25; runs
  of 3-12 of one colour and height (sets); heights 0.22-0.32 m, folios 0.40 m on the bottom shelves; 6 % gaps, 4 %
  leaning, 2 % lying stacks; spine bands and illegible gilt marks (dots and lines, value <= 0.5). Seeded per shelf.
- On a shelf the books are part of the shelf's model and its chunks: every book-cluster chunk gets the name tag `bk`
  (or a meta "book": true) so the animation school can find what fell.
- Loose books: 24 Marker3D in group "animatable_book" with meta {"id": int, "size": "octavo"|"folio", "on":
  "table"|"floor"|"cart"}: 6 on each reading table's desks (12), 2 on the floor at each bookcase's foot (8, flush, not
  in the lane), 4 on the aisle carts. Each has a small closed-book model (lib_book_a..e). Point-symmetric. Not
  implemented beyond the markers; a test counts them.

### Floor: lib_floor (voxel 0.05 m in the nave, 0.1 m in the aisles)

- Nave: large limestone slabs 1.2 x 1.2 m (0.46, 0.43, 0.39), joints 0.05 darker; transverse bands of dark slate (0.24,
  0.24, 0.27) 0.25 m wide across the nave at the pier lines (x = 0, +-3, +-6, +-9), contrast <= 0.06 against the
  limestone after lighting (a rhythm that helps judge distance, not a pattern).
- A brass meridian line 4 cm wide along z = 0 from dial to dial, interrupted by the cistern, with small brass diamonds
  every 1.5 m (never five-point stars).
- Spawn dials at (+-6, 0): a slate disc r 0.7 m, a brass ring and 8 short brass ticks (a reading-room dial), the Ordan
  mark at the centre; a bow bar 0.9 m in front of each. Flush.
- Wear: a lighter, smoother path along the meridian and around the tables; scuffs by the chairs; an old ink stain by
  each table (point-symmetric). No scorch on the floor (it would read as live fire).
- Aisles: smaller older flags, darker. No rugs anywhere: a rug looks burnable and the floor under it never burns.

### Walls, vault, windows

- Stone: a warm grey limestone ashlar (0.45, 0.42, 0.38), larger blocks than the courtyard, crisp joints in the upper
  walls, calmer (contrast <= 0.06) in the end-wall backdrop zone.
- Vault: plastered between stone ribs (0.50, 0.48, 0.44), painted with faint star maps of our own constellations
  (parchment lines and dots, (0.62, 0.56, 0.42), never glowing), an iron hook for each chandelier chain.
- Clerestory glass (env_glass): pale cool panes with dark leading in a diamond lattice; the -z windows lit by the
  moon from outside (emission <= 0.25 luma), the +z ones dark with a faint sky glow (<= 0.12); through them only the
  night sky (the courtyard's env_sky shader, a cheaper variant: no clouds in the windows' small solid angle is fine).
- Round windows over the doors: the same glass, darker (<= 0.15 luma).

## Light list (16 lights, 1 shadowed)

| # | Light | Where | Notes |
| --- | --- | --- | --- |
| 1 | Moon, DirectionalLight, shadow | horizontal direction along +z (shining from the -z side through the north clerestory), elevation 55 degrees, light_angular_distance about 1.5 (soft edges) | lands on the floor in four soft patches at x = +-1.5, +-4.5, z about -3.4..-0.9 (cool, luma <= 0.32, 0.08-0.12 over the floor around); never behind a spawn |
| 2-4 | Chandeliers, OmniLight | (0, 7.2, 0), (+-5.5, 7.2, 0) | warm (1.0, 0.68, 0.38), range 9, no shadow; the outer two put each spawn in a warm pool (the foe reads light on the dark end wall); flicker +-5 % |
| 5-12 | Sconces, OmniLight | nave faces of the piers at x = +-3, +-9, z = +-6.3, y 2.3 | warm, range 4.5, low energy; they light the parapet line and the shelf fronts; flicker +-6 % |
| 13-16 | Aisle lanterns, OmniLight | (+-4.5, 3.1, +-7.9) | warm, range 4, low: the aisles stay deep but their books and objects can be seen |
Candles everywhere else (carrels, librarian's desk, chandeliers' flames, sconces' flames): emissive only. No light
source in the lane (the table lanterns are unlit on purpose). Fallback for gate 4: the wizard key light (cull mask =
wizards only), as in the courtyard plan, counted.

## Atmosphere

- Moon shafts: four slanted prisms from the -z windows to their floor patches (lib_shaft meshes with a shaft shader:
  soft edges by fresnel and depth fade, slow drifting noise, additive, low). Where a shaft crosses a line of sight to
  a spawn it adds <= 0.04 luma (measured in the foe grid). Tier 2: try Godot's volumetric fog with a FogVolume per
  shaft instead and keep whichever passes the critic cheaper.
- Dust: two emitters, one along the shafts, one in the central chandelier's pool (150 particles each at most, warm
  neutral, 2-5 mm, alpha <= 0.15, 1-4 cm/s, unlit-looking, never brighter than 0.5 luma, never a glint).
- Haze: a faint warm-grey depth haze (the room is large and dusty), stronger up toward the vault (fog height
  inverted: use the depth fog plus a little fog on the upper volume) so the vault recedes and the duel stays clear.
- Life: candle flicker (lights and flames), the cistern's slow surface and the runnels' flow, the trickle from the
  spouts, chandeliers turning very slightly (0.5 degree, 0.05 Hz), a page lifting in a draught on an open book (tier 3).

## Storytelling (who uses this room)

Scholars who left their work: open books with a ribbon, spectacles folded on a page, a cold cup on a saucer, a quill
across a sheet of illegible notes, a stack waiting to be shelved at a ladder's foot, chalk marks on a shelf end
(a scholar's tally), a card cabinet with one drawer pulled out, a librarian's desk with a bell and a returns ledger,
a "quiet" sign made only of an ornament (a raised-finger silhouette of our own, no letters). Fire safety everywhere
(this is a room of paper where duels happen): buckets at the cistern, sand buckets by the stairs, the stone firebreaks.
A few books on a cart are bound in chains and an iron hasp (rare books, not a "restricted section": no chains on the
shelves, no barrier rope).

## Material language

Oak (0.35, 0.24, 0.15) and walnut (0.25, 0.17, 0.11) with grain in 2-voxel streaks and lighter worn edges; parchment
(0.78, 0.72, 0.58); leather spines (above); brass (0.55, 0.42, 0.23) dull with polished rails; iron (0.12, 0.12, 0.13);
limestone and slate (above); plaster (0.50, 0.48, 0.44); lead (0.30, 0.31, 0.33); glass; water (0.06, 0.12, 0.14),
C* < 20. Nothing saturated: the fire school's orange must separate from the warm room by VALUE (the room's warm
surfaces under 0.45 luma near the lane; a fire trace core >= 0.85).

## Mood, distinct from the courtyard

- Key: darker overall (duel-view median 0.14-0.22), warm-dominant, many small soft sources instead of a few torch
  pools, the moon as the cool counterpoint in shafts and on the floor.
- Value structure: vault and upper walls darkest (0.04-0.10), gallery shelves dark-mid (0.08-0.16), the nave floor
  mid (0.15-0.25) with the moon patches and chandelier pools, the end-wall backdrop calm and dark (0.06-0.12) so the
  foe in his chandelier pool reads light on dark.
- Detail density: the highest in the game at the edges (thousands of book spines), so the lane must be the calmest:
  no spines behind a spawn (the end-wall shelves start at |z| = 3.4), no busy floor, nothing hanging into the lane.

## Files

- `scripts/ordan/maps/library.gd` (class_name GreatLibrary, extends Node3D): the same public face as Courtyard (static
  `open(parent, headless)`, `build`, `spawn_duelists`, `play`; vars `headless`, `spawns`, `wizards`, `water`, `cam`,
  `magister`, `caster`, `cover`, `floor_body`, and p3's `matter` and `hits` attached the same way as in Courtyard.build
  once p3 merges), so the wizards, the camera, the casting and the spells run in it unchanged. Its own `_light`,
  `_floor`, `_walls`, `_arcades`, `_galleries`, `_cistern`, `_cover`, `_spawns`, `_dressing`, `_atmosphere`.
- `tools/gen_env_art.py`: lib_floor, lib_wall_side (outer wall with windows and wall shelves, ground and gallery),
  lib_wall_end, lib_arcade (piers, parapet, arches, gallery floor), lib_balustrade (+chunks), lib_vault, lib_bookcase
  (+chunks, book clusters as chunks), lib_table (+chunks), lib_cistern, lib_runnel, lib_chandelier, lib_sconce,
  lib_lantern, lib_ladder (merged into the shelf models and their chunks), lib_shelf_wall (+chunks), lib_spiral, lib_carrel, lib_cart, lib_globe,
  lib_scroll_rack, lib_cabinet, lib_desk, lib_book_a..e, lib_shaft. Voxel 0.05 for props within 6 m of the lane, 0.1
  for walls and aisles, 0.25 for the vault.
- data/tuning.json: a block of `lib.*` keys: lib.size_x_m 22, lib.size_z_m 18, lib.nave_half_z_m 6.3,
  lib.gallery_y_m 3.6, lib.vault_y_m 12, lib.table_x_m 3.4, lib.case_x_m 4.5, lib.case_z_m 4.4, lib.cover_hp_mul 4.0,
  lib.cistern_r_m 1.2, lib.water_y_m 0.35, lib.paper_burn_mul 2.5, lib.smoke_rise_m_s, lib.chandelier_y_m 7.2,
  lib.chandelier_x_m 5.5, lib.*_energy / _range_m for each light kind, lib.moon_pitch_deg -55, lib.moon_energy,
  lib.case_lean_deg 3. Doc "המפות" for the map's own numbers, "כללי בניית מפות ל-PvP" for the spawn distance (reuse
  duel.spawn_distance_m) and the cover rule (reuse cover.strong_hit_J), impl: true for the rest.
- Probe `tests/env_library_probe.gd` (SHOT_DIR, MOVIE=1). Tests below.
- Merge notes: `scripts/main.gd`: 2 lines, ORDAN_MAP=library opens GreatLibrary instead of Courtyard (default unchanged).
  tests/GATE.txt + GATE.min: add the suites. No other existing file is touched.

## Tests

`tests/test_map_rules.gd` (gate suite, runs on Courtyard AND GreatLibrary, headless):
1. At least one node in group "water_source" (an Area3D), reachable: its centre within 8 m of both spawns, equidistant
   within 0.1 m.
2. At least 3 cover Breakables; each survives one blow of cover.strong_hit_J and breaks on the second (struck at its
   centre, from the nearest spawn's side).
3. The floor: a blow of 4x cover.strong_hit_J on the floor at 9 sampled points changes nothing (no Breakable, no hp).
4. Spawns: exactly 2, |A - B| = duel.spawn_distance_m within 1 cm, facing each other (yaw within 0.5 degrees).
5. Symmetry: every collider and every Breakable has its point-symmetric twin (1 cm, same size and kind).
6. Lane box and camera cylinders clear (as in the bar).
7. Hazards: every node in group "hazard" has meta "hazard_color" and "hazard_sound" (the library tags burning props
   through p3's fire when it lands; until then the test checks the tags on the bookcases' weakened state).

`tests/test_env_library.gd` (gate suite): headless = drawn (the same colliders and Breakables in the same order);
counts (lights <= 20, shadowed <= 1, emitters <= 4, the Breakable total as reported); 24 "animatable_book" markers,
point-symmetric; the bookcase lean after one strong hit (3 degrees within 0.5, collider included) and its fall after
the second; no awake RigidBody 8 s after the last blow; physics tick with two fine-look wizards (mean, p99 < 8.33 ms,
printed); a fire set on one bookcase (once p3's fire is merged) does not ignite the arcade shelves within 60 s.

## Shots that prove it (drafts env_lib_*_draft.png in the scratchpad shots dir; finals to screens/)

1. `env_lib_overview`: high three-quarter from the gallery corner (-10, 6.5, 8) looking at (0, 1, 0).
2. `env_lib_foe_A`, `env_lib_foe_B`: both magister views at default pitch.
3. `env_lib_value_sheet`: the foe grid (5 positions x 2 directions) with masks, rings and dL; the squint versions.
4. `env_lib_nave`: lane level (0, 1.7, 5.5) looking along the nave toward B: tables, cases, cistern, chandeliers.
5. `env_lib_shafts`: from the +z aisle side across the nave toward the -z windows: moon shafts, dust, floor patches.
6. `env_lib_aisle`: inside the -z aisle at 1.7 m: wall shelves, ladders, carrels, a lantern, the catch basin.
7. `env_lib_gallery`: from a gallery corner along the gallery: balustrade, upper shelves, vault, chandeliers.
8. `env_lib_cistern`: low near the curb: water, buckets, spouts, runnel grates.
9. `env_lib_rules`: top-down orthographic with the lane box, camera cylinders, cover, spawns, water, hazards and every
   collider outlined, drawn from the real colliders.
10. `env_lib_break`: a bookcase after one strong hit (lean, spilled books) and after the second.
11. `env_lib_burn` (when p3's fire is merged): a bookcase burning; smoke to the vault; a water cast from the cistern
    side dousing it; the arcade shelves untouched.
12. `env_lib_magic`: a fire trace and an ice trace in the dressed library, foe view (magic first in a warm room).
13. Movie `env_lib_crane.mp4` (MOVIE=1, 10-12 s): from the A door at 1.7 m along the meridian, rising past the
    chandeliers to the gallery level, turning to look down on the duel.
Plus the measurement report as for the courtyard.

## Order of building (each step ends with a critic look at drafts)

1. Greybox: floor, walls, arcades with parapet, vault, cistern, cover as plain boxes, spawns, lights: rules test green,
   foe grid measured (value first, before any detail).
2. Kit: the voxel models (cover and cistern first, then walls and arcades, then vault and windows), books.
3. Light and atmosphere: moon patches, chandeliers, sconces, shafts, dust, haze; the value sheet.
4. Dressing: aisles, galleries, storytelling props, loose books; the edge close-ups.
5. Break and burn: the lean, the fall, the paper burn multiplier (with p3); the movie.

## Later (not in this pass; noted so nothing blocks it)

- L2, the galleries in play: open two point-symmetric stairs from the nave to the galleries (at the end bays, replacing
  a parapet section with a stair), a walkable gallery floor (stone-faced, so it does not look burnable), the wooden
  balustrade as the only thing between a wizard and a 3.6 m fall (it breaks: a ranked map then needs the fall to be
  slow and readable, or the galleries go to free play). Needs the wizard's locomotion checked on 0.18 m steps first;
  climbing the rolling ladders needs a climbing state the wizard does not have.
- The animation school: the 24 markers and the book chunks are its ammunition.
- The library as a menu room (grimoire, replays, lessons): the librarian's desk and the carrels are the anchors.
