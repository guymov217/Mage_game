# Ordan environment bar

What the ENVIRONMENT CRITIC judges every map, dressing pass and backdrop against (the courtyard, the Great Library and
every map after them). A map ships when every criterion scores 4 or more AND every hard gate passes, or when Guy accepts
a written exception. It sits beside docs/style/effects_bar.md (effects) and docs/style/style_guide.html (palette): where
they speak, they win; this file adds what they leave out (the world around the duel).

Sources in the design doc: "האקדמיה והמפות הקסומות" (the academy, the PvP map rules, the maps), "מראה" and
"קריאוּת לפני יופי" (readability before beauty: muted robes, saturated magic, the wizard read in 0.5 s).

## The one sentence

A lived-in night academy, moonlit stone and warm candle pools, that frames the duel and never competes with it:
the wizards and their magic read first, the lane is calm, the edges are rich, and both players see the same world.

## Hard gates (binary; any failure blocks the map, whatever the scores)

Measured by the builder, re-measured by the critic. Every number below lives in data/tuning.json (env.* / lib.*,
impl: true unless the doc gives it).

1. **Lane clear.** The lane box (both spawns, the line between them and the strafe room: |x| <= 9.0, |z| <= 3.0,
   0.25 m <= y <= 2.4 m, map frame, duel axis along x) holds nothing but the map's declared cover, its water source,
   the wizards and their spells. Floor-flush dressing (inlays, puddles, cracks, decals: under 2 cm) is allowed. Checked
   by a test over every collider AND every visual AABB the dressing adds.
2. **Camera clear.** In the cylinder of radius 3.9 m around each spawn, from y = 1.5 to 4.2 m (the magister camera's
   orbit: 3.4 m behind the head plus its 0.2 m probe and margin), nothing but the existing walls and cover; wall dressing
   there stands out at most 0.3 m from the wall face. Nothing visual closer than 0.5 m to any camera position a test
   samples on that orbit.
3. **No hiding place.** Only declared cover can hide a wizard. Every declared cover piece falls in two strong hits
   (cover.strong_hit_J: survives one, breaks on the second, tested). Any other prop a wizard can stand behind is under
   1.0 m tall, or flush with a wall, or outside the walkable area.
4. **Value separation.** In each player's magister view (default pitch) the foe's silhouette separates from what is
   right behind him by VALUE: |median luma(foe mask) - median luma(ring 4..20 px around the mask)| >= 0.10, and for
   the hat (top 25 % of the mask rows) >= 0.08, at every foe position of the grid z in {-3, -1.5, 0, 1.5, 3} on his
   spawn line, both directions (A sees B, B sees A). Luma = Rec.709 on the final sRGB frame (0..1).
5. **Fair light.** The two directions agree: for each grid position, |dL(A sees B) - dL(B sees A)| <= 0.03. Geometry
   and gameplay props are point-symmetric about the map centre (180 degrees about y); lights near the lane are symmetric
   under both point and x-mirror (so the moon's horizontal direction is perpendicular to the duel axis).
6. **Magic stays brightest and alone in saturation.** No environment pixel above 0.85 luma within 120 px of the foe in
   his opponent's view (his own wand and spells excepted). Environment emissives (flames, windows, lamps) cover at most
   1.5 % of any duel-view frame above 0.85 luma. Environment surfaces stay under HSV saturation 0.45 wherever value >
   0.25, except flames, lit window glass (<= 0.7) and the water's own faint glow; cloth and banners under C* 20 (CIELAB).
7. **No false magic.** Nothing ambient borrows a school's signature: no sparks or rising embers (fire), no glints or
   sparkle (ice), no violet ripples or bending (telekinesis), no fast streaks (air), no blue splashes away from the
   water (water), no glowing strokes or shapes that resemble a glyph of data/glyphs.json. Dust and moths are soft, slow,
   unlit, warm-neutral and never brighter than 0.5 luma. No figure in the environment carries a wizard silhouette (a
   human shape with a pointed hat): statues are bareheaded or hooded and stand on plinths.
8. **No readable text, no Hebrew, no generative AI.** Signs, notices, book spines and inscriptions are illegible marks
   (lines, dots, our own non-letter ornament), never letters of any script. Every model, texture and shader is made by
   our own generators and code (tools/gen_env_art.py, tools/gen_ordan_art.py, scripts/ordan/maps/*), never a generative
   AI asset, never a bought or ripped asset.
9. **Originality.** See "Originality" below: any hit on the list is a fail.
10. **Budgets.** See "Performance" below: over budget is a fail, not a score.
11. **Deterministic and headless-safe.** Everything with collision exists in a headless build exactly as in a drawn one
    (same colliders, same Breakables, same order); visuals only when drawn. Variation comes from fixed seeds. The
    map's physics HASH in its probe is the same over two runs.

## Criteria (scored 1-5 each)

Each criterion: what 5 looks like, what 3 looks like, what 1 looks like. Anything under 4 is a finding with a concrete
fix (what to change, where, by how much), and the builder fixes, the critic re-judges.

### 1. Mood: a night academy
Moonlit stone, warm candle and torch pools, deep blue shadows; quiet, scholarly, a little solemn (a ritual duel, not a
brawl). Life without noise: flames flicker, water moves, cloth sways, clouds drift, dust floats in light.
- 5: you can tell the hour, the weather and the place from one still; cool and warm are deliberately balanced (courtyard
  about 70 % cool / 30 % warm by area, library the reverse); the motion is gentle and everywhere you look at the edges.
- 3: night is "dark blue tint over everything"; warm lights are there but read as isolated points; the world is still.
- 1: flat, evenly lit, or murky; the scene could be noon with a filter; or it is busy and theatrical.

### 2. Value structure: wizards and magic first
Planes from dark to light: sky and far skyline darkest (0.02-0.10), walls mid-dark (0.08-0.18 in shadow, up to 0.50 at
the hottest spot of a torch pool, back to shadow within 3 m), lane floor mid (median 0.15-0.28), wizards separated by
value (gate 4), magic brightest (core >= 0.85). Light pools lead the eye along the lane and frame the spawns; the
brightest large non-magic surface in a duel view is under 0.45 mean (the marble columns today are about 0.61: too bright).
- 5: squint and you still see two wizards and the lane; a fire trace and an ice trace both pop against every background
  in the map; the light pools form a path from spawn to spawn.
- 3: wizards read, but some background (a pale column, a lit wall, a window) is as bright as they are; values are
  evenly spread without hierarchy.
- 1: wizards sink into the background or blink between dark-on-light and light-on-dark as they strafe; the brightest
  things are props.

### 3. Detail density: rich at the edges, calm in the lane
The lane floor and the panel of wall right behind each spawn (|z| <= 3, y 0..2.8 m: the foe's backdrop) are calm:
large forms, low-contrast joints (under 0.06 luma against the slab), no small repeated pattern. The edges (walls, bays,
corners, skyline) carry the detail: props, cracks, moss, ivy, objects of daily life. Measured: luma std-dev in 64x64 px
windows of the lane floor <= 0.05; at the edges up to 0.09. No voxel "salt and pepper" (single-voxel speckle reads as
noise at 12 m: use 2+ voxel clusters and soft value steps).
- 5: the eye rests in the lane and explores at the edges; every edge bay rewards a close look; nothing flickers or
  aliases at 12 m.
- 3: detail is spread evenly; the lane floor has a strong grid or speckle; the edges are bare in places.
- 1: noise everywhere (busy floor, busy walls) or nothing anywhere (a grey box).

### 4. Storytelling: an academy that is lived in
Scholars, study and ritual duels: things left by people. Books and scrolls on benches, a notice board and a duel
register, fire buckets by the doors (duels burn things), repaired flagstones where duels happen, old scorch on the walls,
votive candles at the founders' statues, worn paths, a forgotten satchel. Every prop answers "who put this here, and why".
- 5: a still tells you who uses this place, for what, and since when; small stories in every bay; nothing random.
- 3: generic medieval props scattered; plausible but anonymous.
- 1: no trace of people, or props that make no sense where they stand.

### 5. Material language
Stone (rough, weathered, mossy at the foot), marble (veined, worn, not white), wood (grain, oiled, dark oak and
walnut), iron (black, rust at joints), brass (dull, polished where hands touch), cloth (muted, heavy, sagging), paper
and parchment (warm off-white, curled), water (dark, glossy, moving), plants (ivy, moss, potted bay: muted greens).
Each reads at 12 m by value, roughness and shape, not by saturated colour. Readable rule: what looks like wood or paper
burns, what looks like stone does not (a stone floor everywhere a wizard walks).
- 5: you could name every material from a grey-scale still; materials age plausibly (wear where touched, grime where
  water runs, moss where it is damp).
- 3: materials differ by colour only; everything has the same roughness.
- 1: materials are ambiguous (is that wood or stone?), or contradict their behaviour (wood that never burns).

### 6. Silhouette and skyline
Above the walls, a layered skyline: near buildings with dormers and chimneys, mid towers, a dome or a bell cote, far
roofs fading toward the sky colour (aerial perspective), a few lit windows (about 1 in 7, warm), the moon and clouds.
Roof edges catch a cool moon rim. Varied heights and roof shapes, never a row of identical cones. Props have clear
silhouettes too (a bench reads as a bench in silhouette).
- 5: the skyline alone says "academy town at night"; three readable depth layers; no tangents (roof lines that touch
  the wall top or each other exactly).
- 3: one flat layer of boxes with windows; or a black void above the walls.
- 1: repeated shapes, a busy skyline that competes with the duel, or a famous silhouette.

### 7. Scale: human scale everywhere
Doors 2.4-3.2 m, steps 0.15-0.18 m risers, benches 0.45 m seats, tables 0.76-0.8 m, railings 1.0 m, bookshelves
0.32-0.38 m apart, ladders with 0.3 m rungs, windows with sills at 0.9-1.6 m. The wizard (about 1.8 m, 2.3 m with his
hat) must look right against every one of them.
- 5: a wizard beside any prop looks exactly as tall as he is; the space feels big but walkable.
- 3: most props fit; a few are a size off (giant torches, toy benches).
- 1: no human-scale references; the space reads as a toy or a hangar.

### 8. Gameplay clarity
Cover reads as cover (a solid mass you can stand behind, and you can see it will break: cracks, chips, a lean after the
first strong hit). Spawns are marked on the floor (rondels). The water source reads as water from both spawns. Every
hazard is marked in colour and in sound, the same for both players. Decoration never looks like cover, a hazard, a
pickup or a spell.
- 5: a new player names cover, spawn, water and hazards in a 3-second look at the overview; nothing misleads.
- 3: cover reads, but decoration in the lane band is ambiguous (is that low wall dressing or cover?).
- 1: the player cannot tell what blocks, what breaks, what burns.

### 9. Originality
An academy of our own: Ordan's own mark (a closed ring with a single stroke rising from its
centre up through the ring's top, ending above it in a small diamond: a wand through the duelling circle; never drawn
glowing), one academy livery (deep slate-indigo field, parchment marks, iron
fittings), five tower families, founders of our own. Fail list (any of it is a fail, not a low score):
- any famous fictional wizard school's look, crest, animals, house colours or names; four houses or four founders or
  four banner colours; livery pairs red+gold, green+silver, blue+bronze, yellow+black;
- floating candles in a hall, moving staircases, moving portraits, owls as the academy's emblem, a points hourglass,
  a sorting ritual, a castle-on-a-cliff silhouette with clustered spires over a lake;
- casting glyphs used as ornament (data/glyphs.json: among them a crescent, a five-point star, a heart, an eye, a
  triangle, a spiral, a plus): the moon is full or gibbous, never a crescent; star ornaments are dots or small
  diamonds, never five-pointed; letters of any script.
- 5: someone who knows the genre cannot point at a source; the place has its own logic (the stroke motif, the firebreak
  piers, the duel register).
- 3: generic fantasy, no specific source but nothing of its own.
- 1: evokes a known franchise.

### 10. Performance
Budgets (hard gate 10) and how close to them. Measured, never estimated:
- Physics: dressing is static. No RigidBody at rest; Breakables are StaticBodies until struck. Two fine-look wizards in
  the dressed map: mean physics tick within +0.15 ms of the undressed map, p99 under 8.33 ms (the 120 Hz budget), headless
  probe over 600 ticks. Courtyard dressing adds at most 40 static collision shapes and 12 Breakables; a whole new map
  (library) at most 140 shapes and 40 Breakables.
- Rendering: lights in the scene <= 20 OmniLight/SpotLight, 1 shadowed light (the moon; a second only if measured and
  argued); particle emitters <= 4 per map, <= 300 particles alive; meshes merged per wall/zone (draw calls: courtyard
  dressing <= +80, a map <= 400 in its overview); sky shader skips clouds and stars in the cubemap pass, small radiance.
  Lavapipe 1600x900: report frame time (RenderingServer.viewport_get_measured_render_time_cpu/_gpu and wall-clock over
  120 frames) undressed vs dressed in the overview and both magister views; dressed <= undressed x 1.3, or the critic
  is told why.
- Build: headless build of the dressing adds <= 0.2 s; Breakable.warm for every new chunked model at build.
- 5: well under every budget with numbers in the report; 3: at the edge of one budget; 1: over (fails gate 10).

## How the critic works

- It never built the map. It reads the plan, then judges stills, contact sheets of the movies (5 fps through the
  motion), 2x crops, and the measurement sheet (value table per grid position, frame times, counts), against this file.
- Fixed shots per map (each map's plan lists them): overview (high three-quarter), both magister views at default
  pitch, the foe grid (5 positions x 2 directions, with the foe mask and ring drawn and the numbers printed), a low
  lane-level view, two or three edge close-ups, a sky/skyline shot, a top-down rules sheet (lane box, camera cylinders,
  cover, spawns, water, hazards, drawn from the real colliders), a 8-12 s movie, and a before/after pair when it is a
  dressing pass. Plus a fire trace and an ice trace cast in the dressed map (magic first, from the effects bar).
- Squint test: the duel views blurred (Gaussian 8 px) and in grey: the two wizards and the lane must still read.
- It scores the ten criteria, lists the hard gates pass/fail with the measured numbers, and writes findings with fixes.
  Loop until every criterion is 4+ and every gate passes; what cannot pass is reported to Guy honestly.
- Captions and sheets in English only.
