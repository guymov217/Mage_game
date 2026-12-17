# Courtyard dressing plan (the Duel Courtyard, dressing pass 1)

For the builders. Judged against docs/style/environment_bar.md by an environment critic who did not build it.
Doc: "חצר הדו-קרבות" (a fountain in the centre, marble columns and arches; the basic, fair map), "כללי בניית מפות ל-PvP".

## What is wrong today (measured on screens/stage1_courtyard.png and stage2_foe_view.png)

- Values are flat and inverted: the marble columns are the brightest large thing on screen (mean luma 0.61), the floor
  (0.28) is brighter than the wizards (0.16-0.17); the foe's hat against the wall behind it differs by only 0.044.
- The lane floor is the noisiest surface: huge slabs with near-black joints, a hard grid right under the duel.
- The walls are a single flat plane of blind arches with single-voxel speckle; no doors, no windows, no human scale.
- The sky is an empty black-navy gradient; the backdrop is a few boxes, one of them a flat wall face behind the far wall.
- Nobody lives here: no objects, no wear, no plants, no water you can believe.
- The moon (yaw -35 degrees) lights one duellist's front and the other's back: unfair visibility.

## Principles of this pass

1. The DUEL FIELD (|x| <= 7.5, |z| <= 4.5) is calm: floor-only dressing (inlays, worn stones, a few puddles by the
   fountain). Inside it, the LANE (|x| <= 9, |z| <= 3, y 0.25..2.4) holds only cover, the fountain and the wizards.
2. The EDGES (the side walls z = +-8, the corners, the wall tops, the skyline) carry the richness.
3. The FOE BACKDROP (each end wall x = +-10, |z| <= 3, y 0..2.8; and the floor from the spawn to that wall) is calm and
   even: a dark door recess in the middle, plain ashlar either side, no emissive, no banner, no statue.
4. Point symmetry for geometry (the side walls use ONE model, the second turned 180 degrees, so every bay has its twin at
   (-x, -z)); lights near the lane symmetric four ways; the moon perpendicular to the duel axis.
5. Visual walls are replaced, collision is NOT changed: openings (the gate, the windows) are closed by an iron gate and
   glass, which explains why a wizard and a spell stop at the wall plane.

## Files (new) and the few lines elsewhere

- `scripts/ordan/maps/courtyard_dressing.gd` (class_name CourtyardDressing): `static func dress(c: Courtyard, headless: bool)`.
  Headless: adds only the dressing's colliders and Breakables (benches, notice board, lectern, urns, statue plinths),
  in a fixed order. Drawn: also the visuals, lights, sky, water, particles. Hides the old visuals it replaces by model
  name (ac_floor, ac_wall_long, ac_wall_short, ac_tower, ac_hall), never their colliders or the torches mounted on the
  perimeter bodies; re-aims the Moon node; swaps the WorldEnvironment's sky material and sets the haze.
- `tools/gen_env_art.py` writes `art/voxel/env_*` (models below), same sculpting kit as gen_ordan_art.py (voxlib,
  gen_voxel_art, gen_map_art), seeds fixed, `python3 tools/gen_env_art.py [name...]`.
- `scripts/ordan/maps/env_sky.gdshader`, `env_water.gdshader`, `env_sway.gdshader` (cloth), `env_glass.gdshader`
  (leaded windows), `env_moth.gdshader` (tier 3). Procedural only, no texture files (noise made in code).
- `tools/value_check.py`: the value-separation measurement (foe mask from a second render with everything but the
  wizards hidden over a black background; ring = dilate(mask, 20 px) minus dilate(mask, 4 px); prints the table and
  writes a sheet with the mask outline and numbers).
- Tests: `tests/test_env_courtyard.gd` (gate suite) and `tests/test_map_rules.gd` (shared with the library; see the
  library plan). Probe: `tests/env_court_probe.gd` (SHOT_DIR, MOVIE=1, like tests/ordan_court.gd).
- data/tuning.json: a block of `env.*` keys (impl: true, doc "חצר הדו-קרבות" or "כללי בניית מפות ל-PvP") placed
  right after the `court.*` block.

Merge notes (the only edits outside new files):
- `scripts/ordan/courtyard.gd`, `build()`: one line after `_backdrop()`: `CourtyardDressing.dress(self, headless)`
  (p3 edits the lines above it for the training variant: resolve as both).
- `tools/gen_ordan_art.py`: the marble palette two lines (`MARBLE = (0.74, 0.72, 0.68)`, `MARBLE_SHADE = (0.64,
  0.63, 0.60)`) and a grime gradient in `ac_column` (darker toward the foot, two or three vertical weather streaks under
  the abacus); then regenerate ac_column(+chunks). Coordinate with p3 (FallingShaft uses the chunks): do it after p3
  merges, or hand the change to p3. Target: column mean luma <= 0.45 in the duel views, broken faces stay lighter
  (fresh 0.92) so damage reads.
- tests/GATE.txt + GATE.min: add the two suites (union with p3's additions).

## Tiers

Tier 1 must pass the critic; tier 2 should; tier 3 if time allows. Do not start tier 2 before tier 1's critic round.

- Tier 1: floor, side walls (gate, windows, statue, bench, notice board), end walls (door), sky, moon re-aim, haze,
  fountain water, marble tone, light list, value measurement, tests.
- Tier 2: skyline ranges, ivy and corner urns, banners with sway, fire buckets and the lived-in small props, puddles
  and moss, torch flicker, doorway dust.
- Tier 3: moths at the torches, star twinkle, slow window life (a window lights or dims every minute or two),
  fountain splash particles.

## Layout (map frame: duel axis along x, spawns A (-6,0,0) and B (6,0,0), y up; walls: side walls z = +-8, end walls x = +-10)

Top view, north (z = -8) at the top. Side-wall bays are 2.5 m wide, centred at x = 0, +-2.5, +-5, +-7.5; pilasters at
x = +-1.25, +-3.75 (torch), +-6.25, +-8.75 (torch). End-wall bays centred at z = 0, +-2.5, +-5, +-7.5; torches at z = +-3.75.

```
 z=-8  +--nb/reg---win----win----GATE----win---STATUE--bench--+     north wall (env_wall_side, yaw 0)
       |urn  (-7.5)  (-5)  (-2.5)  (0)   (2.5)   (5)   (7.5)urn |
 z=-6.6|. . . . . . . . . edge band (props here) . . . . . . . |
 z=-4.5|  +================ duel field border =============+   |
 z=-3.5|  |        C(-3,-3.5)               C(3,-3.5)       |   |
 z=-3  |  |- - - - - - - - - - lane - - - - - - - - - - - - -|   |
  DOOR |  | (A)=====LW=======( F )=======LW=====(B)          |   | DOOR   (end walls, env_wall_end)
 x=-10 |  | -6,0   -3.5,0     0,0      3.5,0    6,0         |   | x=10
 z=+3  |  |- - - - - - - - - - - - - - - - - - - - - - - - - |   |
 z=+3.5|  |        C(-3,3.5)                C(3,3.5)        |   |
 z=+4.5|  +==================================================+   |
 z=+6.6|. . . . . . . . . . . . . . . . . . . . . . . . . . . . |
 z=+8  +--bench--STATUE---win----win----GATE----win----win---nb/reg--+  south wall (the same model, yaw PI)
          (-7.5)   (-5)  (-2.5)  ...
```
`====` between A and B: the processional strip (floor inlay). C: marble columns (cover). LW: low walls (cover).
F: fountain (water source). The side wall at z = +8 is the north wall turned 180 degrees: north (x, -8) <-> south (-x, 8).

### Floor: env_floor (replaces ac_floor's visual; the Floor body's collider is unchanged)

20 x 16 m, voxel 0.05 m, one voxel thick (plus inlays sunk in). Three zones:
- Duel field (|x| <= 7.5, |z| <= 4.5): large dressed slabs (1.0 x 1.5 m, offset courses running along x), each slab its
  own shade within +-0.03 albedo of (0.40, 0.40, 0.43); joints 1 voxel, only 0.05-0.06 darker than the slab (not black);
  slightly smoother and lighter along a worn path from each rondel to the fountain and around the low walls (+0.03);
  hairline cracks on 15 % of slabs (2-voxel dark lines, contrast <= 0.05); 6-8 patched slabs, cleaner and a touch warmer
  (repairs after duels), point-symmetric.
- The field border: a 0.2 m band of dark slate (0.22, 0.23, 0.26) with a 3 cm brass edge on the inner side (brass:
  (0.55, 0.42, 0.23), metallic 0.6, roughness 0.4) at |x| = 7.5 and |z| = 4.5.
- Outside the field (the edge band and corners): smaller, older setts (0.5 x 0.5 m, uneven), darker (0.34..0.38),
  more cracks (35 %), moss in the joints within 1 m of the walls and in the corners (moss (0.26, 0.32, 0.24) in
  2..4-voxel clumps), a few sunken setts.
- The processional strip: polished dark slate 0.4 m wide along z = 0 from each rondel to the fountain apron (x from
  +-5.3 to +-2.6), interrupted by the low walls' footprint; few joints. It leads the eye down the lane.
- Spawn rondels at (+-6, 0): a dark slate disc r 0.7 m, a 4 cm brass ring at r 0.66, the Ordan mark (a closed ring, a
  single stroke rising from its centre up through the top to a small diamond) in brass at 0.5 m across, centred; and a short
  brass "bow bar" 0.6 m long across the strip 0.9 m in front of each rondel (where the duellists bow). Flush.
- Fountain apron: a ring of radial-cut stones r 1.4..2.6, darker when wet in r 1.4..1.9 (-0.06), a bronze drain grate
  at one point of the ring and its twin opposite.
Values to hit in the duel views: lane floor median 0.15-0.28, 64 px window std-dev <= 0.05.

### Side walls: env_wall_side (replaces ac_wall_long's visual on both long walls; same pilaster positions; the
perimeter collider is unchanged)

21.2 m long, 4.1 m high face, voxel 0.05 m for the lower 3 m and the openings, 0.1 m above. Ashlar in larger blocks
than today with calmer joints (contrast <= 0.08), plinth course, cornice; weathering: darker grime below the cornice
drip line, moss at the plinth, no single-voxel speckle. Model-local bays (local x; north wall world x = local x, south
wall world x = -local x):

| local x | bay | what | collision |
| --- | --- | --- | --- |
| 0 | THE GATE | An arched opening 1.8 m wide x 2.9 m high in the wall plane, closed by a wrought-iron gate (bars 2 cm, 0.12 m apart, a scrolled top, a ring handle). Behind it a vestibule 1.2 m deep (inside the model, behind the collider's face is fine: it is drawing): flagstones, a warm plaster back wall, the first steps of a stair going up to the left, an iron lantern on a chain (emissive), a coat peg with a hanging cloak. Keystone carved with the Ordan mark (not glowing). Three leather fire buckets on iron hooks on the left jamb. A 0.15 m stone threshold flush with the yard. | none (the perimeter body's box is the gate plane) |
| +-2.5 | WINDOWS | Each blind arch becomes a lancet window recessed 0.2 m: sill at 1.6 m, top 3.5 m; leaded diamond panes (lead lines dark, glass env_glass: warm amber, emission so the brightest pane reads <= 0.45 luma; about half the panes dark as if curtained, seeded per window). Deep stone sill: on one window a candle stub, on another a stack of two books, on the third a pot of herbs. | none |
| -5 | WINDOW | As above (a third window, different curtains). | none |
| +5 | A FOUNDER | A statue on a plinth standing in front of the blind arch: plinth 0.8 x 0.6 x 0.5 m, statue 2.0 m (1.1x life). Weathered dark-grey stone (albedo 0.30-0.38), never white, BAREHEADED (no pointed hat: never a wizard silhouette). North wall: "the Cartographer" (an old woman holding an open ring instrument of three nested hoops and a rolled chart under her arm). South wall (its twin by rotation, same model slot but a second statue model): "the Scribe" (a bearded man, a long scroll unrolling over his forearm, a quill). Votive candles on the plinth's step: 6-8 stubs (emissive only, no light), wax pools, two dried flower bundles. Moss on the plinth foot. | one box (plinth + statue), static |
| +7.5 | BENCH | An oak bench 1.6 x 0.42 m, seat 0.45 m, against the wall; on it: a stack of three books, an open book face down, a scroll case, a satchel; under it a wooden box of practice wands. | Breakable "wood" (hp_mul 1.0: one strong hit; harmless) |
| -7.5 | NOTICE BOARD and REGISTER | A wooden notice board 1.4 x 1.0 m on two posts (top 1.9 m) with a little pitched roof; pinned papers with illegible marks only (lines, dots, one sketch of a duel stance), a torn corner, pins. Beside it the duel register: a slanted lectern 1.1 m with a chained open ledger, a quill in an ink pot, an ink stain on the floor. A tally of chalk strokes on the pilaster next to it. | notice board and lectern: Breakable "wood" (hp_mul 1.0) |
| corners (+-10) | IVY | Ivy climbing from the plinth to the cornice over 1.5 m of each wall at every corner, spilling 0.5 m over the cornice (voxel leaves in 2-3 muted greens, darker inside the mass); a stone urn with a small bay tree at (+-9.2, +-7.2) (all four corners). | urn: Breakable "clay" (shatters, harmless) |

Keep the bays x in [-4, 4] of the side walls flush (nothing standing out more than 0.25 m): that is where a struck
column falls (probe stage1 strikes column 0 toward the north wall), and the probe's HASH must not change.

### End walls: env_wall_end (replaces ac_wall_short's visual on both end walls; torches stay where they are)

16 m long, the same stone language, mirror-symmetric in its local x:
- z = 0 (behind the spawn): THE DOOR. A recessed oak double door 2.0 x 3.0 m in a stone portal (the recess 0.45 m,
  inside the wall's thickness), iron strap hinges and dark studs, a 0.15 m threshold, a plain lintel with the Ordan
  mark carved shallow. The recess reads dark (target luma 0.05-0.10 in the opposite magister view): the darkest calm
  field directly behind the foe's head and body. Nothing hangs on it.
- z = +-2.5: plain ashlar, the calmest bays of the map (no cracks, no moss above the plinth). One faded old scorch fan
  (grey, not black: a duel long ago) low on one bay, its twin on the other wall by rotation.
- z = +-5: a banner on an iron rod at 3.8 m, hanging to 1.3 m: the academy livery (deep slate-indigo (0.15, 0.16,
  0.25), darker than any robe, with the Ordan mark in parchment (0.72, 0.68, 0.58)); bottom edge cut in three tails;
  env_sway.gdshader: amplitude <= 4 cm at the hem, 0.2-0.35 Hz, rod fixed; seeded phase per banner.
- z = +-7.5: corner ivy (as above).
Nothing on the end walls in |z| <= 3 stands out more than 0.3 m (gate 2: the camera orbits there).

### Wall tops and skyline: env_range_side, env_skyline_* (replace ac_tower/ac_hall instances)

Three layers, value darkening toward the sky colour with distance (aerial perspective):
- Near (directly behind the side walls, z = +-8.6..+-12): two-storey college ranges rising to 9 m, slate roofs to
  11.5 m, dormers, four chimneys a side, windows small and deep (about 1 in 6 lit, warm, seeded; most dark with a moon
  glint on the glass). Their faces value 0.06-0.10, roof edges a cool moon rim 0.12-0.18. Behind the end walls only a
  low parapet range to 6 m (so the foe's backdrop wall top stays simple).
- Mid (20-35 m): behind B (+x) the Great Hall (a long gabled hall with five tall arched windows, two lit, a small bell
  cote on the ridge); behind A (-x) the Library (a long roof with a row of clerestory windows, warm, and at its end a
  square tower with a shallow dome: the observatory); on the sides, two flat-topped towers with crenellated parapets
  and one with a conical roof (the existing ac_tower may serve, one only). Values 0.04-0.08.
- Far (45-80 m): a ring of rooftops and two distant towers as low-detail silhouettes (voxel 0.5 m), 0.03-0.06, a
  faint far ridge on the north. No clustered spires, no castle on a cliff.
Voxel 0.25 m near, 0.5 m mid and far; one merged mesh per layer and side.

### Sky: env_sky.gdshader (replaces the ProceduralSkyMaterial; ambient stays a colour, as now)

- Gradient: zenith (0.03, 0.04, 0.09) to horizon (0.09, 0.11, 0.2) (the style guide's sky #26305a only near the
  horizon on the moon side); a faint lighter band 0-6 degrees above the horizon for the skyline to read against.
- Moon: at the DirectionalLight's direction (LIGHT0_DIRECTION), disc 2.2 degrees (larger than life, for read), full or gibbous, never a crescent (the shadow glyph), cool
  white (0.86, 0.9, 1.0), soft procedural maria, halo falling off over 25 degrees.
- Stars: hashed on the sky sphere, three magnitudes, ~1500 above 12 degrees elevation, 1-2 px at 1600x900, brightest
  <= 0.6 luma, fading toward the horizon and inside the halo and behind clouds; tier 3: a slow twinkle <= 10 %.
- Clouds: two thin fbm layers (streaks), cover ~30 %, drift ~0.002 rad/s, dark blue-grey with a silver edge toward the
  moon; never brighter than 0.15 luma away from the halo.
- Performance: skip clouds and stars in AT_CUBEMAP_PASS; radiance size 32; measure the sky's cost on lavapipe.

### Atmosphere

- Haze: Environment height fog, cool (0.10, 0.13, 0.22), fog_height ~0.5 m, low density: a thin veil over the far
  floor and the wall feet, wizards' upper bodies clear. Keep the existing depth fog, add aerial perspective so the
  skyline sinks toward the sky colour.
- Doorway dust (tier 2): one emitter in each gate's light spill (40 particles, warm-neutral, 3-6 mm, alpha <= 0.15,
  drift 2-5 cm/s, never brighter than 0.5 luma). Nowhere in the lane.
- Moths (tier 3): three per torch at the four side-wall torches nearest the fountain (x = +-3.75), a vertex-animated
  shader orbit 0.3-0.6 m around the flame, 3 cm wings, unlit/lit by the torch only, no emission.
- No torch embers or sparks (gate 7: that is fire magic's signature).

### Fountain (the water source must read as water from both spawns)

- env_water.gdshader on the basin and the upper bowl: dark deep blue-teal (0.05, 0.11, 0.14), C* < 20 (never the water
  school's saturated blue), two scrolling normal layers (gentle ripples), a moon specular streak (roughness 0.1-0.15,
  broad glints, never sparkle points), a faint emission <= 0.06.
- Four thin streams from the upper bowl's lips into the basin: curved ribbons (world-fixed geometry, not billboards),
  a UV-scrolled streak texture made in the shader, alpha edges; ring ripples where they land (shader rings on the
  surface). Tier 3: tiny splash particles (2 emitters x 30), soft, white-grey, under 0.4 luma.
- Moss along the basin's foot and the water line (already in ac_fountain: keep), wet darkening on the apron, puddles
  (tier 2): four irregular puddles r 0.2-0.6 m in the apron, point-symmetric, flush, glossy dark (roughness 0.1).
- The FountainLamp: keep as the warm "light over the fountain", energy re-tuned so the fountain's top reads <= 0.4 luma
  in the duel views (it lies on the line between the duellists: it must not glare).

## Destructible or static

| Prop | Count | Behaviour |
| --- | --- | --- |
| Floor, walls, gate, door, windows, statues and plinths, banners, ivy, skyline, sky | - | static, unbreakable (statues: one box collider each; the rest drawing only or the existing perimeter colliders) |
| Benches (with their books) | 2 | Breakable "wood", hp_mul 1.0, chunks k = 8 (planks, books) |
| Notice board, register lectern | 2 + 2 | Breakable "wood", hp_mul 1.0, chunks k = 6 |
| Urns with bay trees | 4 | Breakable "clay", chunks k = 8 (shards, soil, the little tree falls) |
| Fire buckets, window sill objects, votive candles, chalk, ink stain | - | drawing only, no collision (in the wall plane or on sills) |
Total: 10 Breakables, about 16 static shapes (statues 2, Breakables 10, plus 4 for future). All out of the lane and
the camera cylinders; all harmless (nothing heavy above a wizard's head). Breakable.warm for every new chunked model at
build. All Breakables get pids after the courtyard's own (dressing runs after `_backdrop()`), same order every build.
Group "flammable" on the wood ones (p3's PropFire may burn them: benches and notice boards are fine to burn).

## Light list (16 lights, 1 shadowed)

| # | Light | Where | Notes |
| --- | --- | --- | --- |
| 1 | Moon, DirectionalLight, shadow | re-aimed: horizontal direction along -z (it shines from the +z side, over the south wall), elevation 55 degrees | perpendicular to the duel axis (fair); the south wall's shadow band (4 m / tan 55 = 2.8 m) stays out of the lane; cool (0.62, 0.7, 1.0); energy re-tuned |
| 2-13 | 12 torches (existing) | side walls x = +-3.75, +-8.75; end walls z = +-3.75 | add a flicker (energy +-8 %, 0.4-1.5 Hz noise, seeded per torch, render only), no shadows, no embers |
| 14 | FountainLamp (existing) | (0, 2.6, 0) | re-tuned (see fountain) |
| 15-16 | Gate spills, SpotLight | (0, 2.2, +-7.7), aimed toward the centre and 35 degrees down, angle 45, range 6.5 | warm (1.0, 0.7, 0.42); the pool on the floor reaches about z = +-5.5, not the lane; no shadow |
Window glass, lanterns, votive candles: emissive only (baked-looking fill, no lights).
Fallback lever if gate 4 fails after tuning: a "wizard key" DirectionalLight (no shadow) whose cull mask is the
wizards' visual layers only, cool-neutral, from high above along the moon's azimuth; symmetric by construction. Count
it (17) and say so.

## Value plan per view

- Opposite magister view (the critical one): door recess 0.05-0.10 directly behind the foe; the calm bays at +-2.5
  around 0.12-0.18; the torch pools at +-3.75 peak <= 0.5 and fall off before z = +-2; the floor behind him 0.15-0.22;
  the foe himself lit by the moon from the side and the torches, mean 0.20-0.30 with a cool rim: light on dark.
- If measurement shows the polarity flips as he strafes to z = +-3 (the torch pool behind him), lower and narrow the
  end-wall torches' pools (court.torch_range_m applies to all torches: add env.end_torch_range_m for the end-wall ones,
  set by the dressing) until the worst grid position passes.

## Tests (tests/test_env_courtyard.gd, gate suite; plus tests/test_map_rules.gd)

1. Lane box: no collider and no visual AABB of the dressing intersects |x| <= 9, |z| <= 3, 0.25 <= y <= 2.4.
2. Camera cylinders: nothing of the dressing within r 3.9 of a spawn for y in 1.5..4.2 except wall dressing standing
   out <= 0.3 m.
3. Headless = drawn: the list of colliders (type, transform, size) and Breakables (model, kind, pid, transform) is the
   same in a headless and a drawn build.
4. Symmetry: every dressing collider has its twin at (-x, -z); every light within 6 m of the lane has its twins under
   both point and x-mirror (position 1 cm, energy and range equal); the moon's horizontal direction is along z (<= 0.5
   degrees).
5. Counts: lights <= 20, shadowed <= 1 (or 2 with the fallback), particle emitters <= 4, dressing Breakables <= 12,
   static shapes <= 40.
6. The stage1 probe (tests/ordan_court.gd) prints the same HASH with and without the dressing.
7. Breakables of the dressing: each breaks within its stated hits and leaves no RigidBody awake after 8 s.
8. Physics tick: two fine-look wizards in the dressed courtyard, 600 ticks headless: mean within +0.15 ms of the
   undressed, p99 < 8.33 ms. Printed in the report.

## Shots that prove it (drafts to the scratchpad shots dir as env_court_*_draft.png; finals to screens/)

Render first the BEFORE set from main at the same cameras (one run), then the AFTER set.
1. `env_court_overview` (before/after): the stage1 overview camera (-9, 5.5, 9.5) looking at (0, 1, 0), FOV 60.
2. `env_court_duel` (before/after): the stage1 DUEL_EYE camera (2.5, 1.9, 7.4) -> (0.7, 1.0, -0.4), FOV 52.
3. `env_court_foe_A`, `env_court_foe_B`: each magister view at default pitch.
4. `env_court_value_sheet`: the foe grid (z = -3, -1.5, 0, 1.5, 3, both directions) as 10 crops with the mask outline,
   the ring, and dL printed; plus the squint version (8 px blur, grey) of shots 3.
5. `env_court_high`: a high corner three-quarter (x = -11, y = 12, z = 10) showing the calm field and the rich edges.
6. Edge close-ups: `env_court_gate` (the gate, its spill, the fire buckets, a window), `env_court_founder` (a statue
   with candles), `env_court_notice` (notice board, register, bench, ivy corner). Camera at 1.7 m, 3-4 m away.
7. `env_court_sky`: from (0, 1.7, -5) looking up toward the moon over the south wall: moon, clouds, stars, the ranges.
8. `env_court_fountain`: low, 3 m from the basin: water, streams, apron, puddles.
9. `env_court_rules`: top-down orthographic render with the lane box, camera cylinders, cover, spawns, water source and
   every dressing collider outlined (drawn from the real colliders).
10. `env_court_magic`: a fire trace and an ice trace cast in the dressed courtyard (foe view) to show magic still reads
   first (reuse the phase-2/3 probes if merged; else the stage2 drawing probe).
11. Movie `env_court_walk.mp4` (MOVIE=1, 10 s): a slow dolly along the north wall at 1.7 m (gate, windows, statue)
   turning to look down the lane at the two wizards bowing; flicker, water, banners, clouds, dust visible.
Plus the measurement report: lights, shapes, Breakables, draw calls, primitives, physics tick (mean/p99) and lavapipe
frame time (overview, both magister views) before and after.
