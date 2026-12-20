# Ordan rune sigils

The look of a waiting rune: the mark carved into the floor, from the carve to the scar. Guy's order (20 Dec, CLAUDE.md
"RUNES AND SPELLS LOOK RICH"): "invest more in the visuals of the runes and the spells; the runes' floor mark, for
example, is too simple". Today's mark is a thin ring of the school's colour with a small glyph inside
(scripts/spells/rune_trap.gd `_make_placeholder`, over RuneFx's carved glyph decal). It reads as a UI marker, not as magic
cut into stone. This page replaces it with a **sigil**: a carved, layered seal in voxel relief, different for each school.

This page covers the LOOK only. Every mechanic, number, status and knockback stays as DESIGN "הרונות: כל רונה אחרת" and
data/runes.json have it, and so do the form's frames (bible 4.5, data/vfx_rune.json `vfx.form.rune.frames`, the 0.1 s warning
beat, the 15 s wait). Where this page names a number that is not yet in data, it is a lookdev target. It goes into
data/vfx_rune.json as `rune.sigil.*` (impl: true) when it is built, and the lab and the critics tune it from there.

Concept board: shots/rune_sigils_concept.png (painted by tools/rune_sigils_concept.py, one panel per school, each with its
true on-screen size from the foe's camera at 4 m, 12 m and 25 m).

---

## 1. What strong games and old seals do (the research, boiled down)

References studied: ARPG and MMO ground telegraphs (Path of Exile, Diablo IV, World of Warcraft's swirlies rework, Final
Fantasy XIV's unified telegraphs), trap glyphs that wait on the ground (The Witcher 3's Yrden, Skyrim's fire, frost and
shock runes), the magic-circle grammar of anime and of the asset stores (Fullmetal Alchemist's transmutation circles, the
"rune band + counter-rotating star" circles sold for Unity and Unreal), the old seal and circle drawings (the Goetia's
double circle with names written between the rings, the Secret Seal of Solomon's thick script band), and the VFX-as-design
writing of senior effects artists (shape, colour, timing, scale, contrast, diegesis; Riot's VFX style guide: gameplay
clarity before beauty). What they agree on:

1. **A seal is concentric bands, not a ring.** The outer bound is a double line with a band of script between the lines.
   That band carries most of the "this is magic" read. It works at a glance as rhythm (ticks and dots), and close up as
   writing.
2. **Geometry carries the meaning.** Inside the band sits one strong figure: a triangle, a square, a star, waves or a
   spiral. In alchemy and in FMA the figure says which element is involved. Here it says which school.
3. **One focal point.** The drawn symbol sits in the middle and is the brightest thing. Everything else is subordinate.
   Circles that light every line equally read as noise.
4. **Opposed motion makes it alive.** Two layers turning opposite ways, a chase of light running round the band, and a
   slow breath. A still decal reads as a sticker.
5. **The edge of the seal is the edge of the danger.** Good telegraphs (FFXIV, the WoW rework) draw the exact area, and the
   bound is the brightest, most continuous line. PoE's complaints show what fails: "same-on-same colour palettes",
   markers hidden by ground clutter, "no above-ground indicator". So the sigil's outer band is the trigger radius exactly.
   It separates from the floor by value. It has height (relief and matter), so it never reads as paint.
6. **Carved versus inlaid.** Real seals are cut into the stone, and the magic shows as light at the bottom of the cut.
   The cut keeps its shape when the light is low, so the sigil stays readable while it is "asleep".
7. **Matter sells the element.** Skyrim's runes and the Witcher's Yrden lean on the element doing something on the mark:
   embers, frost, crackle. A coloured outline alone is a recolour.
8. **Build-up, crescendo, aftermath.** The circle draws itself (inside out, or outside in), holds, peaks on the trigger
   (the band "breaks" and lifts), and leaves a scar. Each beat is short and has one clear peak frame.
9. **Few layers, clean silhouette.** The marketplace circles that work keep 3-4 layers. The cluttered ones stack ten and
   melt into a disc at distance.
10. **Line weight is a distance decision.** A circle readable at 25 m is drawn with lines that survive mip-mapping. Fine
    script is pre-filtered into a solid band at range, never left to shimmer.

---

## 2. The shared anatomy of a sigil (voxel style)

Every sigil is built from the same four layers. Each layer has one job. A builder who cannot say which layer a mark belongs
to deletes it (bible 1.1).

| Layer | Job | Material | Rule |
| --- | --- | --- | --- |
| **1. Outer band** | Says *where the danger is*: its outer cut is the trigger radius | Two carved bounding cuts with the school's **micro-script** stamped between them | Always readable. Its outline is the school's far silhouette: a circle with ticks for most schools, **three open arcs for air**, a **hexagon for ice**, a **sawtooth ring for blades** |
| **2. School geometry** | Says *which school* by figure | Carved lines with emissive inlay, or a raised figure | One figure only (2.1). Medium and great sizes add its second ring (5) |
| **3. Focal glyph** | Says *what was drawn*, and is the sigil's peak | The school's symbol (data/glyphs.json templates[0], carved as drawn, as RuneFx does today), deepest cut, brightest inlay | The only element allowed near the core colour while waiting. One focal point per sigil |
| **4. Matter** | Says *what the element is doing* in the cut | Voxels of the school's matter: shaded, or emissive where the bible makes it energy | Sits in or on the cut, never floats above 0.5 m while waiting, never hides a foot |

### 2.1 Relief: depth in the floor as real stepped voxels

- **The sigil grid** (critic fix 1): a sigil **cell** is vfx.voxel_m S, 2.5 cm, half of RuneFx's glyph cell (rune.cell,
  M 5 cm), so each of today's glyph cells is 2 x 2 sigil cells. (The floor's matter cells are 0.25 m, matter.cell_m;
  the sigil is far finer than they are and is never snapped to them.) Every "cell" and "step" on this page is this
  2.5 cm cell.
- **The cut is real depth.** The floor is cut in steps of one sigil cell (2.5 cm): the band and geometry go 1 step down,
  and the focal glyph 2 steps. The cut has a wall and a floor, at stepped edges on the cell grid (never anti-aliased
  curves: bible 1.2).
- **What the depth buys** (critic fix 2): from the foe's camera a 1-step cut is under 1 px from 4 m on, so the cut's
  depth carries the read **at 4 m only**. Past it, the read is the inlay, the lit lip (baked into the plate's albedo
  too) and the **raised** parts, which grow in the grazing view instead of vanishing. So the raised relief is not
  optional: every school has at least one raised element (the table in 2.4).
- **The floor breaks under it** (critic fix 3; CLAUDE.md: everything breaks): when a crater or a crack takes floor
  cells under a sigil, the sigil's cells over the missing floor are dropped with them (the plate is re-masked from the
  cached height map, its raised parts there fall as matter), and the rest keeps waiting. The band never floats over a
  hole. The mechanic (the trigger radius) does not change.
- **Moon shading, as the world's bevel.** The lip on the moon side is lit. The wall under it is in shade, and the far wall
  catches the light. That is what tells a cut from a painted line at 4-12 m, even with the inlay dark.
- **Raised relief** (stone teeth, ice facets, the blades' steel slats, the earth focal block) stands 1-3 steps above the
  floor. It is a stack of cubes with the world bevel and a cast shadow toward the bottom right.
- **Scorch round the cut.** The floor within 2 cells of every cut darkens, and takes the school's tint where the school
  has a residue (fire soot, water wet, ice rime, earth grit). This lifts the sigil off the slab without any glow.
- **How to build it** (for the implementer; the lab picks):
  1. *Preferred:* a cached **sigil plate** mesh per (school, size), built from the sigil's cell height map. The cut is
     drawn below the floor through a stencil hole: the cut mask writes stencil on the floor plane, and the groove walls
     and bottoms draw only where the stencil is set. Godot 4.5+ materials have stencil. The raised parts are ordinary
     MultiMesh cubes. **Gate** (critic fix 2): the stencil plate is built only if the lab's blind A/B at 4 m from the
     foe's camera shows it beats option 3's baked relief plus the raised MultiMesh. If it does not, option 3 plus the
     raised relief is the high setting too.
  2. *Fallback:* the floor's own top layer is cut as a crater would cut it. This is cosmetic only and deterministic, and
     it is restored after the scar fades.
  3. *Low graphics:* today's projected decal, with the relief **baked** into its albedo (the lit lip and the shaded
     wall painted on the cell grid). The shapes stay the same and only the depth is faked (bible 6.11: no effect becomes
     a flat blob at low).

### 2.2 Emissive inlay

- The light lives **at the bottom of the cut**. It is one cell narrower than the cut, so a dark rim of stone frames
  every glowing line. That frame is what keeps it a carving and not a neon sign.
- The inlay colour is the school's palette (data/vfx.json `vfx.school.<s>.palette`). The band takes `edge` or `body`,
  the geometry takes `body` or `accent`, and the focal glyph takes `body` round a `core` spine.
- **Value ladder** (bible 2.3): each sigil's rendered median stays on its school's step. The dark schools (water, earth)
  keep their bright accent (crest, seam) at L* >= 85 over at least 8% of the sigil's lit pixels.
- At most 5% of the waiting sigil's pixels are above L* 95 (the focal spine only). The inlay covers at most 18% of the
  disc, so the sigil stays a drawing and never becomes a disc of light.
- **Energy ranks** (critic fix 4: the concept board breaks the rules above; measured on its top views, about 9% of the
  fire disc and 8% of the earth disc are above L* 95, and earth's square, diamond and band all clip to white or
  #ffffd9): the focal glyph is the only layer that may reach `core`. The geometry peaks at 70% of the focal's energy
  and the band at 55%, before the chase (the chase's head may lift its stretch to 80%). **No line except the focal
  spine clips to white**, and no inlay line is lighter than its school's `core` hue (earth's lines stay seam gold
  #ffd08a, never pale yellow-white, which also keeps them off the Ward's family).
- The concept board is **repainted to these ranks** before the lab starts, and the critics re-measure it.
- **Air has no inlay glow** (CLAUDE.md: air carries no glow or light). Its lines are pale, unsaturated grey-white cuts
  that are swept clean, and they read by value and by their moving dust.
- **The Ward's colour #f3ead2 is reserved.** No sigil uses it in any layer. The blades' steel stays cool (blue above red),
  and their glint is the school's #fff096, never warm white.

### 2.3 Micro-script (the outer band's writing)

- Each school has **its own original alphabet** of 9 letters, 3 cells wide by 5 tall (7.5 x 12.5 cm), with 2 cells between
  letters. The letters are built from fragments of the school's own symbol: fire from the peaks of its M, water from
  wave hooks, earth from squares and brackets, air from hooks and dashes, ice from triangles and ticks, telekinesis from
  C-arcs, blades from barbs and notches.
- The script is never a real-world alphabet: no Latin or Norse runes, no Hebrew, nothing from the Harry Potter books
  (CLAUDE.md). It is never read as text and is never translated.
- The alphabet is fixed per school (a seed per school, so the school's "script" is always the same). The order of letters
  in the band is seeded per rune id, so two fire runes are siblings, not copies.
- Letters stand on the circle (they are rasterised in polar cells, upright to the band). Their count follows the
  circumference, and their size is constant (5).
- At 12 m the script reads as a ticked band. At 25 m the far LOD replaces it with a solid band line (4.1).

### 2.4 Matter on top

Matter is the element acting on the seal. It is the school's secondary voxels (bible 1.1) at the three effect sizes
S/M/L, varied and never uniform:

- Shaded matter (stone, droplets, frost, dust, lifted chips, steel) takes the moon and casts a shadow.
- Emissive matter (embers, glints) follows C1/C4: energy fades, never alpha alone, and nothing pops.
- **Motes the sigil sheds while waiting** (rune.recipe.<s>.wait, today 6-12 per school) are the school's **accent at
  40% energy**, the same rule as glowing dust (bible 10.4). Air's and earth's motes are shaded grit with no glow.

### 2.4.1 The above-floor tell (critic fix 5)

Research point 5 names PoE's "no above-ground indicator" as a failure, and from the foe's camera the whole flat sigil is
17 px tall at 12 m and 5 px at 25 m (4.0). So each school keeps **one small thing standing above the floor**, under the
0.5 m waiting cap, at **every range** (the far LOD keeps it when it drops the rest of the matter, at L voxels). It is
the vertical half of the sigil's far read. It is a few voxels, inside the 120-voxel wait budget, and never hides a foot.

| School | The tell (height) | Look |
| --- | --- | --- |
| Fire | 3-4 embers rising in a thin column from the M's spine to 0.4 m, re-spawned at the base | accent at 40%, flickering |
| Water | one droplet thread: a drip climbs from the focal to 0.25 m, hangs 2 frames, falls (g -9.8) | dark `body` drop with a `core` crest pixel |
| Earth | the focal block stands 3 steps (7.5 cm) and the 7 teeth 2-3 steps, as dark raised stone with a gold seam at the foot; a grit puff hops 0.15 m off a tooth once per breath | shaded, no glow |
| Air | a dust whirl: 5-6 grit cubes spiralling up from the eye to 0.35 m and dropping back, stuttering with the gusts | shaded grit, no glow, open (never a ring) |
| Ice | the focal facet stands 2 steps, and 3 frost crystals 3 steps tall at the vertices on the side ends (4.0) | shaded pale cubes, glints on their tips |
| Telekinesis | 3 of the lifted chips hover at 0.3 m over the heart (the rest orbit low), with violet under-rims and the faint tether | slow, smooth bob |
| Blades | the slats stand 2 steps on their outer edge, and the focal barb rises 3 steps as a standing steel fin | shaded steel, one glint on its point |

### 2.5 Light, draw and voxel budget

| Stage | Lights | Draw calls | Live effect voxels | Notes |
| --- | --- | --- | --- | --- |
| Waiting | **0** | <= 3 (plate or decal, relief MultiMesh, matter and motes MultiMesh); telekinesis 4 (its floating ring); fire +1 heat distortion at high only | <= 120 at **great** size (matter x2.6 and the above-floor tell included; small about 60) | Was 40 voxels / 1 draw (bible 6.11). **The bible's rune row must be raised to this** |
| Carve | 1 (the cutter head, rune.head.light_k, as today) | <= 4 | <= 160 (carve chips included) | 12 frames, then a 30-frame settle |
| Warning beat | 0 new (the trigger light, rune.trigger.light_k, as today) | +0 | +0 | 6 frames |
| Crescendo | 1 (the burst light, rune.burst_light, as today) | +1 (the lifting script ring) | +90 (the script letters) | Inside the burst's own budget. The ring is **one cached ribbon mesh** with the band's script in its texture (one draw), plus at most 90 letter-voxels sampled evenly from the band (critic fix 6: a great sigil has about 2 x 105 letters, more than 90 voxels) |
| Scar | 0 | 1-2 | <= 40 | 10 s (rune.aftermath_s), the oldest first when the 32-decal cap is hit |

- The plate meshes, textures and materials are **cached per school, size and stage** (RuneFx already caches its decal
  textures this way). Nothing is built per spawn.
- At most 2 waiting runes per caster (rune.max_waiting), so at most 4 sigils are on screen in a duel: <= 12 draws,
  0 lights.
- Overlap dimming (bible 6.10): when more than 3 effects overlap, the motes drop to 50% and the inlay chase stops. The
  band and focal never dim, because a rune must stay visible.

---

## 3. The five stages

Frame numbers are those of bible 4.5 and data/vfx_rune.json. N is the release, T the trip, and I the burst's peak frame
(T+6).

### 3.1 Carve (N+8..N+20, 12 frames, then a 30-frame settle into the wait)

The white-hot cutter (rune.head) draws the sigil **from the inside out**. The order teaches the eye where the focal point
is:

| Frames | What |
| --- | --- |
| +0..+4 | The cutter strikes the centre and traces the **focal glyph** as drawn (today's carve, kept), 2 steps deep. Floor chips fly from the cut in the floor's own colours |
| +4..+8 | The **geometry** runs outward from the glyph's ends: spokes, figure lines and rings, one voxel row per frame (bible 1.2: rune carving grows one row at a time) |
| +8..+12 | The **outer band** closes round. Its two bounding cuts race round from the top (the caster's aim) in both directions and meet at the bottom (air: its three arcs draw at once and never meet). The micro-script is stamped in 3 bursts of letters behind them |
| settle, 30 frames | Each cut is white-hot for rune.hot_frames (4) after it is cut, then cools through `core` to its school colour. The **matter arrives last** (embers settle, water wells up, teeth push up, dust is swept, frost grows, chips lift, steel slats rise and lock) |

The wait's mechanics start at carved_f as today. The settle is look only.

### 3.2 Idle wait (up to 15 s)

- **Breath:** the inlay breathes on 8 quantised levels with a 2 s period (rune.wait, as today), between 0.7 and 1.3.
  Over its last seconds the breath quickens (rune.look.last_s).
- **The carving never moves. The light and the matter do.** Each sigil has one **chase**: a brighter stretch of inlay
  that runs round the band in stepped jumps (one letter per step). Where a school has a second ring, that ring's chase
  runs the other way. This gives the "counter-rotating rings" read without spinning stone. Telekinesis is the exception:
  its floating ring really turns (smoothly, against its lens figure's chase).
- **The school's own idle** (the per-school pages): embers, ripples, grit, dust spirals, frost creep, orbiting chips,
  a travelling glint.

### 3.3 Warning beat (T..T+6, 0.1 s)

- The sigil lights **centre-out**, one layer per 2 frames: focal (T+0), geometry (T+2), band (T+4). Every inlay goes to
  `core` at rune.emission.trigger. This is today's beat, now carried by the layers.
- The matter **flinches** on T+2. Each school's reaction is on its page.
- The whole sigil contracts toward the trip foot (rune.look.tell_shrink, as today), so the burst visibly gathers where
  it will rise.

### 3.4 Trigger crescendo (T+6 = I)

- **The seal breaks.** On frame I the band's micro-script **lifts off the floor as a ring of letter-voxels**: emissive
  (air: grit), rising 0.3 m (small) to 0.6 m (great) in 8 frames, turning a quarter turn, and fading to nothing by
  energy (C1). This is the sigil's one peak, and it rides the school's burst. It never replaces the burst.
- The geometry lines become the burst's base. The school's burst (bible 4.5, rune.<s>, unchanged) rises **out of the
  sigil's own figure**: fire's tongues out of its tongue cuts, earth's spikes out of its teeth, the blades' ring out of its
  slots. The sigil and the burst are one thing.
- After I the inlay drains to 0 over 20 frames (C1: never more than 35% per frame), and the cut turns into the scar.

### 3.5 Scar (10 s, rune.aftermath_s)

- The carved relief **stays**: the stepped cuts are now dead (no inlay), wearing the school's residue (per school). It
  fades over the last 2 s, the relief first flattening to the baked decal and then fading (bible 1.1: decals fade over
  their last 2 s).
- The school's glow in the scar lasts rune.aftermath_glow_s (fire 3 s, earth 0.6 s, ice 0.4 s, telekinesis 0.8 s,
  water and air 0).
- An expired rune (nobody stepped) does not crescendo. Its inlay goes out over rune.expire.fade_frames, and the cut stays
  as a cold groove for rune.expire.groove_s.

---

## 4. Reading it at every range (Guy, 18 Dec: visible at every range, faint past 8 m, never hidden)

The foe's magister camera (bible 6.9): 48.6 px/m at 12 m on a 900p screen. A small sigil is 2.0 m across (the trigger
radius, 1.0 m). Medium is 3.0 m and great is 4.4 m.

| Range (from the foe) | Small sigil on screen | What must read |
| --- | --- | --- |
| **4 m** | ~200 x 70 px | Everything: the relief, the micro-script as letters, the geometry, the focal glyph, the matter and its idle motion |
| **12 m** (the duel) | ~97 x 17 px (medium 146 x 26, great 214 x 38) | The **band** as a ticked outline in the school's silhouette (circle, 3 open arcs, hexagon, sawtooth), the **geometry's** big figure, the **focal** point, and the idle motion (the chase, embers, dust). Named in 0.5 s, in greyscale too |
| **25 m** | ~53 x 5 px (medium 79 x 8, great 116 x 11) | One outline and one hue with its focal dot: **never gone**. The far LOD (4.1) keeps it at no less than rune.look.far_floor (0.4) of its energy |

### 4.0 The foe sees it edge-on (critic fix 7)

The table's sizes say what the concept board's top views hide: from the foe's camera the sigil is squashed about 5.7:1
at 12 m and 10:1 at 25 m. A 1-cell (2.5 cm) inlay line is about 1.2 px wide at 12 m where it runs toward the camera
(the sigil's left and right ends) and about 0.2 px tall where it runs across the view (its near and far edges). So:

- **Plan-shape silhouettes read only at the side ends.** Every school's far silhouette feature is placed on the axis at
  ±90° to the caster's aim, so it lands at the left and right ends of the ellipse for both players (the caster's aim
  is the foe's depth axis):
  - air: three gaps 120° apart cannot all sit on the side ends, so they sit at 90°, 210° and 330° from the aim: one
    gap is exactly on a side end and the other two are 30° from the other side end, each gap 40° wide (the arcs are
    80° each). Never a gap on the aim axis, where the depth squash closes it;
  - ice: two hexagon vertices on the side ends (the pointed ellipse is its 12 m silhouette);
  - blades: the slats are raised (2.4.1), so the saw teeth stand up along the whole near edge;
  - fire's triangle apex stays on the aim (it is a 4 m read), earth's star puts its diamond points on the side ends.
- **The 12 m and 25 m reads are judged on foe-camera stills from the engine** (or a board strip painted in that
  perspective), never on a top view shrunk to size. The board's strips are re-painted in perspective.
- The sigil's textures use anisotropic filtering (x16) and their own pre-filtered far mips (4.1), never the default
  trilinear mip chain, which turns the depth-running lines to mush first.

### 4.1 The far LOD (past rune.look.near_m, full at rune.look.far_m)

- **Inlay lines widen radially, not evenly** (critic fix 7): the band and the geometry's rings grow to at least 5 cells
  (12.5 cm) of inlay at rune.look.near_m and 8 cells (20 cm) at rune.look.far_m, toward the centre, so the near and far
  edges keep at least 1 px at 25 m; the outer cut stays on the trigger radius. Radial spokes widen by one cell each
  side. Painted as separate cached textures (one per school, size and LOD step), not a shader blur.
- The micro-script becomes one solid band line. Matter and motes are dropped **except the above-floor tell (2.4.1)**,
  and the chase stays as motion.
- Each school keeps one far tell, plus its above-floor tell (2.4.1): fire its white focal; water its dark body and
  inward-running crest flecks; earth its gold square on the darkest disc; air its swept pale disc and its three arc
  ends (thickened, still no glow); ice its bright spokes and vertex glints on the pointed side ends; telekinesis its
  dark heart and bright rim; blades two steady glints on the side ends plus one that flashes every 1.5 s.
- **Pairs the far read must separate** (by value and motion when hue fails, in greyscale and the three colour-blind
  modes): air and blades (pale open vs. light/dark toothed and glinting), water and ice (dark and moving inward vs.
  bright and still), fire and earth (bright orange with a white focal vs. dark with gold seams), air and telekinesis
  (2.4's table).

### 4.2 Caster and foe

- **Both see the same sigil, at every range** (Guy, 18 Dec). Nothing about the sigil is hidden from the foe, and nothing
  extra is shown to him.
- The focal glyph's top points away from the caster (RuneFx: -Z is his flat aim), so he reads it upright. The foe sees
  it upside down, which does not matter: the sigil reads by its radial figure, not its orientation.
- **The caster's aim preview** (rune.preview: today a dashed circle) becomes a ghost of layers 1 and 2: the band's
  outline and the geometry, at preview energy 0.4, and only the caster sees it. Air's ghost is 3 open arcs, so it
  is never a closed ring.
- The outer cut **is** the trigger radius, so the foe reads where not to step from the sigil itself, with no extra
  marker.

---

## 5. Size (small / medium / great) and charge

Radius follows spell.size_radius (x1.0 / x1.5 / x2.2) times the school's radius_scale.

| | Small | Medium | Great |
| --- | --- | --- | --- |
| Line width (cut / inlay) | 3 / 1 cells | 4 / 2 cells | 5 / 3 cells near; the far LOD (4.1) widens them radially |
| Micro-script | 1 row, letters 7.5 x 12.5 cm (constant), about 45 round | 1 row, about 70 | **2 rows** (the band doubles), about 2 x 105 |
| Geometry | its single figure | **+ its second ring** (each page) | + the figure's outer satellite marks (each page) |
| Focal glyph | 0.8 m (bible 4.5) | 1.0 m | 1.3 m |
| Matter / motes | x1 | x1.6 | x2.6 (bible 3.3 secondary counts) |
| Relief depth | 1 step (focal 2) | 1 step (focal 2) | 2 steps (focal 3) |
| Crescendo script lift | 0.3 m | 0.45 m | 0.6 m |

- More size means more detail **inside the same four layers**, never a fifth layer.
- The blades' rune stays medium-deep at every size (blades.rune_max_size), and "great only widens the ring" (DESIGN):
  its sigil grows in radius and slat count, not in depth.
- **Charge** brightens the inlay by sqrt(charge) (as bible 3.3 does light) and adds nothing else.
- **Perfect cast:** the band's micro-script is carved hot-white and holds `core` through the settle (the quality variants,
  bible 5).

---

## 6. The seven sigils

Each page lists the sigil's geometry, its 4 layers, its matter, its colours, its idle, its stages, its read at 4 / 12 /
25 m, its size growth, and the failure to watch. The colours are data/vfx.json palettes (blades: the proposal in 6.7).

### 6.1 Fire: the crown of tongues

- **Geometry:** the up-pointing triangle (alchemy's fire: fire rises), its apex away from the caster. Six tongue spokes
  run out from round the glyph as **flame licks**: wide at the root, wavering in a stepped S, and **forked** at the tip
  (critic fix 9: the board's tongues are single smooth sickles curling one way, which is the blades' crescent and,
  with the soot, a pinwheel; the crescent and the lean belong to the blades, the open swirl to air).
- **Layers:**
  1. Band: a circle with fire's micro-script of angular peaks.
  2. The triangle and the six tongues.
  3. Focal: the M, cut 2 deep, a `core` white-hot spine inside `body` orange.
  4. Matter: embers lodged in the cut, and soot.
- **Matter:**
  - Embers (M voxels, `accent` #ffd27a and `core`) sit in the bottom of the cuts and flicker.
  - A fan of **soot** (`matter` #2b2321) licks **straight outward** from the band in 9 radial, flame-shaped scorches
    (forked, never curved one way: no pinwheel), as if the fire had tried to escape.
  - A **heat shimmer** rises 0.4 m over the focal (distortion "heat", bounded disc; off at low).
- **Colours:** band `edge` #c2410f; triangle `edge`; tongues `body` #ff9a2e going to `accent` at their tips; focal `body`
  with a `core` #fff4c8 spine; soot #2b2321. Ladder step 1 (the brightest sigil).
- **Idle:**
  - The tongue inlay re-rolls its embers at 15 Hz (held 4 frames, bible 1.2), and its energy flickers ±20% at 8-12 Hz
    (rune.look.idle.fire).
  - The chase is a **heat pulse running up each tongue**, root to tip, every 0.6 s, offset per tongue so the crown seems
    to turn.
  - 10 embers rise off the triangle's corners (rune.recipe.fire.wait), at accent, 40%.
- **Carve:** the cutter's cut glows longer in fire (hot_frames x2), and the tongues spit 2-3 embers as they are cut.
- **Warning:** the embers flare to `core`, and the soot fan glows red at its roots for 2 frames.
- **Crescendo:** the pillar of tongues (rune.fire) rises out of the six tongue cuts and the M. The band's letters lift as
  burning glyph-voxels and burn out into smoke cubes.
- **Scar:** a charred sigil. The cuts are black, ember specks live 3 s (rune.aftermath_glow_s), and the soot fan is
  doubled. Char stays 10 s.
- **Read:**
  - 4 m: the triangle, the curling tongues and the letters.
  - 12 m: a bright orange ring and a white-hot centre with an inner triangle; the embers' flicker.
  - 25 m: an orange ellipse with a white dot.
- **Size:** medium adds the inner ring (a thin cut circle through the triangle's sides, embers in it). Great adds 6
  outer satellite marks: short ember-filled notches beyond the band between the soot tongues.
- **Failure to watch:** the whole sigil glowing yellow-white (bible: the yellow blob). Only the M's spine is white, and
  the band stays deep orange-red.

### 6.2 Water: the drowned wave

- **Geometry:** three **wavy concentric channels** (8 waves round, each ring a phase behind the next), fed by four
  straight conduits on the diagonals.
- **Layers:**
  1. Band: a circle with water's micro-script of small wave hooks.
  2. The wave channels and their conduits.
  3. Focal: the wave glyph, cut 2 deep.
  4. Matter: water standing in the cuts.
- **Matter:**
  - **The cut is full of water.** The channels hold a dark, glassy blue body (`body` #143c9e, shaded, with a moonlight
    sheen). The **crest** (`core` #e9fbff) lights only where each wave peaks, on its outer side, as a 1 x 2-cell fleck,
    and only the chase's ring is at full crest; the others hold 40% (critic fix 10: the board's crests are 8 big white
    blocks per ring on every ring at once, which reads as speckle at 12 m, the "glass smash" ice is warned against).
  - **Small has 2 channels** (medium 3, great 4), so the channels never merge into a blue mush at 12 m.
  - **Droplets climb**: S voxels rise 3-6 cm out of the channels, hang 2 frames and fall back (reverse drips).
  - A **wet halo** darkens the stone round the band.
- **Colours:** band `accent` #8fc0ff dim; channels `body` with `accent` sheen and `core` crests; focal `body` with a `core`
  crest line on its upper edge. Ladder step 5 (dark). The crests keep L* >= 85 over >= 8% of the lit pixels (2.2).
- **Idle:**
  - The chase is a **ripple running inward**: the crest highlights step from the outer channel to the next one in every
    0.7 s (rune.look.idle.water ripple_hz), so the water seems to drain toward the glyph.
  - Droplets climb (rune.recipe.water.wait). They fall under g = -9.8, and water never hangs.
- **Carve:** the cut fills from the conduits **after** it is carved. Water wells up from the focal outward over the
  settle, and the crest lights last.
- **Warning:** the channels **boil**: every crest goes white, and 10 droplets jump 0.1 m.
- **Crescendo:** the geyser (rune.water) rises from the glyph. The channels empty inward into it (a 4-frame drain
  animation), and the band's letters lift as spray.
- **Scar:** the channels still hold water and dry **from the rim inward** over 10 s. The stone stays darkened (the
  puddle, puddle_s, as the rune's mechanic has it).
- **Read:**
  - 4 m: the three wavy rings and their water.
  - 12 m: a dark-blue ring with bright white flecks running inward.
  - 25 m: a **dark** blue ellipse (median at most L* 40) with white flecks running inward. Ice's is bright (median at
    least L* 65) with still glints. Value and motion tell them apart when the hue cannot (critic fix 10).
- **Size:** medium adds a 3rd channel, great a 4th. Great adds an outer ripple ring beyond the band: a shallow uncut wet ring that
  pulses outward once per breath.
- **Failure to watch:** water reading as ice (pale, still, glassy). Water is dark, heavy and moving inward. Ice is bright,
  straight and still.

### 6.3 Stone (earth): the toothed seal

- **Geometry:** a square and a diamond crossed into an **eight-point stone star**, deep **dark** grooves with gold seams
  at the bottom. The seams run in **broken segments** over about 40% of each line's length (a seam showing through
  cracked stone), not as continuous lit lines; only the focal block's seam is whole (critic fix 11: on the board the
  square, the diamond and the band are continuous white-gold lines, so stone, the darkest school, reads as the
  brightest sigil, a holy gold diagram rather than stone). Radial **cracks** run out from the star's points through the band and beyond it.
- **Layers:**
  1. Band: a heavy band cut 2 steps deep in **dark stone**, with blocky square-bracket micro-script; gold shows only in
     the letters' bottoms, at band rank (2.2), never as a pale-gold ring.
  2. The eight-point star.
  3. Focal: the square glyph as a **raised stone block** (2 steps up), bound by a gold seam.
  4. Matter: the stone teeth, the grit and the cracks.
- **Matter:**
  - **Seven raised stepped stone teeth** stand on the band (6, 4 and 2 cells wide, rising 2-3 steps), dark shaded
    stone big enough to read as blocks at 12 m (the board paints them as small gold dots). They are the
    roots of the burst's seven spikes (rune.earth.spikes), each in the earth stone shades with a gold seam at its foot.
  - Grit heaps at their feet. The cracks are stepped zig-zags, lit low by seam gold within the band and dead beyond it.
- **Colours:** stone `body` #55402c, `edge` #4b3825, `accent` #614a33; seams `core` #ffd08a; grit `matter` #6d6658.
  Ladder step 6 (darkest). The seams carry the read at L* >= 85 over >= 8% of the lit pixels.
- **Idle:**
  - Earth is inert: **nothing turns**.
  - The chase is a **seam pulse** that travels out along the cracks, one segment per 4 frames, once per breath (a slow
    heartbeat of the stone).
  - Grit trickles off a tooth every ~0.8 s (rune.recipe.earth.wait, shaded, no glow).
- **Carve:** the cuts are deep and slow-looking (the chips are larger L voxels). The **teeth push up** out of the band in
  90° stepped jolts during the settle, one tooth per 4 frames.
- **Warning:** the teeth **jolt** up one step and the cracks split one segment further. Grit jumps.
- **Crescendo:** the crown of spikes (rune.earth) bursts **out of the teeth** (the centre spike out of the focal block).
  The band's letters lift as stone chips and fall (matter, g = -12).
- **Scar:** the spikes stand 5 s (spikes_stand), and the star stays cracked and grey, its seams dead after 0.6 s. The
  focal block is split in two.
- **Read:**
  - 4 m: the star, the teeth and the cracks.
  - 12 m: a dark stone disc broken by gold seams, a gold-seamed square dot, and dark bumps standing on the rim (the
    teeth break the outline). Its median stays the darkest of the seven.
  - 25 m: a gold ellipse with a gold square dot.
- **Size:** medium adds a second, inner diamond. Great adds 7 more teeth between the first ones (a double crown) and
  longer cracks.
- **Failure to watch:** glowing dust or a bright stone (the phase-1 failure). The stone and the grit are shaded and dark.
  Only the seams glow.

### 6.4 Air: the open gust (never closed)

- **Geometry:** a **triskele**: three open spiral arms curving out from the centre, dashed. There is **no closed line
  anywhere**: the outer band is three open arcs (80° each, with 40° gaps placed as 4.0 says), and each arc curls inward at its
  trailing end like a gust arm.
- **Layers:**
  1. Band: three open arcs with hook-and-dash micro-script.
  2. The triskele.
  3. Focal: the spiral glyph, thin and pale, round an **empty, swept eye** (plain clean floor, never dark: a dark centre
     is telekinesis's alone).
  4. Matter: dust and grit.
- **Matter:**
  - **The cut is swept clean.** The disc inside the band is a paler, cleaner stone than the floor round it (at least
    +12 L* over the floor under the moon: critic fix 8, it is air's far read without any glow; the board barely shows
    it), and the floor's dust lies **heaped at the rim** in three arcs.
  - Dust and grit cubes (shaded, `matter` #8d8170, no glow) are **drawn inward along the arms**, spiralling.
  - **Chimes:** the band's letters are cut as tiny open slots, and on each gust the grit in them ticks (a sound cue for the
    sound pass; visually a 1-voxel hop).
- **Colours:** lines `body` #e0f9ed and `edge` #9fc9bd, as **pale cuts** (low energy, no bloom, no light); dust #8d8170.
  Unsaturated. Ladder step 3.
- **Idle:**
  - **Fast and gusty.** The arcs' dashes chase clockwise in stepped jumps at about 1 turn per 1.5 s (faster than today's
    rune.look.idle.air spin_rps 0.3). Every 2-3 s a **gust stutter** doubles the speed for 0.3 s and lifts the rim dust.
  - The dust spirals inward along the arms (rune.recipe.air.wait).
  - Nothing breathes in light, because air has no light. It breathes in motion.
- **Carve:** the cutter's chips are **blown outward** as it cuts, so the disc sweeps itself clean during the settle.
- **Warning:** all the dust is **sucked into the eye** in 4 frames (the breath in before the gust).
- **Crescendo:** the open gust (rune.air) launches from the eye. The band's letters lift as a ring of grit letters and
  scatter outward, and the arcs flare pale for 2 frames (no light).
- **Scar:** a **swept-clean disc** with the dust heaped at its rim in three arcs (the gust's shape). The cuts stay clean
  and pale, and there is no glow (aftermath_glow_s 0).
- **Read:**
  - 4 m: the open spiral, the swept disc and the moving dust.
  - 12 m: three pale curling arcs round a pale spiral, mostly empty, moving fast.
  - 25 m: three pale arc ends (far LOD thickened). Faint by design, never gone.
- **Size:** medium adds a second set of three arcs inside the first, offset 60° (still open). Great adds three more
  trailing gust arms outside the band.
- **Air vs telekinesis** (CLAUDE.md, checked side by side, unlabelled, in colour, greyscale and the three colour-blind
  modes, at 12 m):

  | | Air | Telekinesis |
  | --- | --- | --- |
  | Lines | open | closed |
  | Centre | empty bright | dark heart |
  | Colour | pale grey, no glow | saturated violet glow |
  | Motion | fast, stuttering, inward dust | slow, smooth counter-rotation, hovering chips |

- **Air vs blades** (new risk, seen on the concept board at 25 m): both are pale. Blades is a **closed sawtooth ring**
  with dark steel edges and yellow glints. Air is open, low-contrast and glint-free.
- **Failure to watch:** any closed ring, any glow, any dark centre.

### 6.5 Ice: the hexagonal frost seal

- **Geometry:** a **hexagon**. Ice is straight lines, and this is the only sigil whose bound is not round. Six spokes run
  from the glyph to the hexagon's vertices, with **frost feathers** branching off them at ±60° (a snowflake, stepped).
- **Layers:**
  1. Band: two concentric hexagons with micro-script of triangles and ticks.
  2. The six spokes and their feathers.
  3. Focal: the triangle, as a raised two-tone **ice facet** (light `accent` on its moon side, `matter` blue on the
     other), outlined by dark edge lines, with a star glint at its top vertex.
  4. Matter: frost crystals and rime.
- **Matter:**
  - **Frost crystals grow along the lines**: shaded pale cubes 1-2 steps tall, clustered on the spokes.
  - A **rime** frosting spreads on the stone round the seal: matte, shaded, in patches of 3-6 cells, never lit and
    never single-pixel speckle (critic fix 12: the board's rime is a cloud of bright specks, the "glass smash"
    failure this page warns against).
  - Cold vapour creeps outward along the floor (g = -0.6).
- **Colours:** band `edge` #1b6f9a; spokes `body` #5de4fa; feathers `accent` #c9f6ff; facets `accent` and `matter`
  #2f9fc8; glints `core` #f4fdff. Ladder step 2.
- **Idle:**
  - Still and crisp, with no flicker.
  - The chase is **frost creep**: the feathers regrow one 2-cell segment per 4 frames from the spoke outward, pause, and
    melt back (rune.look.idle.ice creep_s 2.2).
  - **Star glints** flash for 6 frames at the six vertices in turn and hang for 0.4 s (bible: glints hang).
- **Carve:** the cuts **frost over** during the settle. Crystals grow in steps behind the cutter.
- **Warning:** the frost **cracks**: every feather snaps out one more segment, and all six glints flash at once.
- **Crescendo:** the frost bloom (rune.ice) grows out of the spokes and grips the feet. The band's letters lift as
  frost-glyph shards. When the hold ends, the crown shatters (rune.recipe.ice.shatter), as today.
- **Scar:** rime stays on the stone and **melts over 8 s into a wet mark** (glints for 0.4 s, aftermath_glow_s).
- **Read:**
  - 4 m: the snowflake, the facets and the crystals.
  - 12 m: a **hexagon** (the far silhouette no other school has), bright spokes and a bright triangle.
  - 25 m: a cyan hexagonal ellipse with vertex glints.
- **Size:** medium adds an inner hexagon turned 30° (a six-point star). Great adds frost spikes at the six outer
  vertices, growing outward beyond the band.
- **Failure to watch:** "glass smash" soup, many small bright specks. Ice is few, clean, straight lines with 6-7 glints,
  never more.

### 6.6 Telekinesis: the lens seal

- **Geometry:** **the lens**: two closed **vesica** outlines (pointed-oval lenses, each as long as the inner disc)
  crossed at 90°, the school's own figure, turning slowly as one piece round a **dark warped heart**, with **one**
  thin ring floating a hand above the floor (its shadow offset on the stone) and turning the other way (critic fix 13:
  the board's sigil is four concentric circles, a bullseye; at 12 m it is the one sigil that still reads as "rings",
  the very thing Guy called too simple. Closed curves stay, as CLAUDE.md wants, but the figure is a lens, not a ring).
- **Layers:**
  1. Band: a closed circle with C-arc micro-script.
  2. The crossed lenses (cut, inlaid) and the one floating ring, with a near-white voxel every 3rd (bible).
  3. Focal: the **dark heart**. The floor inside is pulled toward the centre (refraction, "lens") and darkened to 45%,
     with a bright violet rim, and the C glyph is cut faintly in its depth.
  4. Matter: lifted floor chips.
- **Matter:**
  - **Floor chips lifted out of the band** (their sockets left as dark holes in the band) **orbit** at the band's inner
    edge: 6 (small), each a floor-coloured cube 0.08-0.1 m across, 8-12 cm up, with a **violet under-rim**, casting a
    shadow; 3 more hover over the heart at 0.3 m (2.4.1). On the board they are 1-cell dots; they must read as
    objects at 4 m.
  - The chips' tether is a faint 1-voxel violet line to the heart, at 30%.
- **Colours:** band and rings `body` #bd6cf2 with `core` #f3dcff voxels; rim `body` with `core` every 3rd; heart:
  the floor at 45% (shaded); chip rim `body`. Saturated. Ladder step 4.
- **Idle:**
  - **Slow, smooth and uncanny** (telekinesis is the one smooth school, bible 2.2).
  - The lens figure and the floating ring counter-rotate (lenses clockwise 0.05 turn/s, ring anticlockwise
    0.08 turn/s; slower than today's rune.look.idle.telekinesis orbit_rps 0.3). The lens's turn is light only, as the
    chase is (the cut never moves); the floating ring really turns.
  - The chips orbit at 0.1-0.15 turn/s and bob 1 cm on a 2 s period, and the heart's warp breathes with the inlay.
- **Carve:** as each letter of the band is cut, its chip **rises** out of it instead of flying away (the chips are the
  carve's own chips, held).
- **Warning:** the chips **snap inward** to the heart in 4 frames, and the rings stop dead.
- **Crescendo:** the lens (rune.telekinesis) lifts from the heart. The chips ride up with the lifted foe and drop with
  him (rune.recipe.telekinesis.drop). The band's letters lift as a closed violet ring.
- **Scar:** a **round concentric dent**: a crush ring, the rings' cuts pressed flat, and the chips dropped crooked into
  their sockets (they glow for 0.8 s, aftermath_glow_s).
- **Read:**
  - 4 m: the floating rings, the orbiting chips and the dark heart.
  - 12 m: a violet band with a crossed-lens figure round a dark centre with a bright rim, hovering chips above it.
  - 25 m: a violet ellipse with a dark middle.
- **Size:** medium adds a second floating ring (outside the lenses). Great adds a second orbit of chips outside the band, turning the other way.
- **Failure to watch:** a violet disc (the heart must stay dark), a bullseye of plain rings (the old look), or any
  open, dashed or gusty shape (that is air).

### 6.7 Blades: the ring of edges

- **Geometry:** a **ring of raised steel slats**, 16 (small) wedge-shaped blades lying in tangential slots and leaning
  clockwise, like a circular saw. A hairline inner ring and fine tangential **scratches** sit between it and the
  glyph.
- **Layers:**
  1. Band: the ring of edges itself. Its micro-script is cut into the slats' backs as barbs and notches.
  2. The hairline ring and the scratches.
  3. Focal: the barb glyph as a **polished steel inlay**: a raised steel strip with a bright moon-side bevel and a dark
     edge line, and one hot glint on its point.
  4. Matter: glints and steel slivers.
- **Matter:**
  - The **glints** (S-voxel stars in the school's #fff096, emissive, small) sit on blade tips and catch the light.
  - Bright **steel slivers** are shed from the cut outside the band.
  - The scratches are bright where they catch the moon.
- **Colours** (proposal: the blades have no vfx palette yet, data/vfx.json):

  | Role | Colour |
  | --- | --- |
  | `body` (steel light) | #c9ced6 |
  | `matter` (steel mid) | #7d848f |
  | `edge` (dark steel) | #3a3f47 |
  | `accent` (glint) | #fff096 (data/schools.json) |
  | `core` (glint peak) | #ffffff |
  | `light` (at the trigger only) | #fff6c0 |

  The steel stays cool, never the Ward's warm white #f3ead2. Steel is **shaded metal** (metallic specular), not glow.
  Only the glints are emissive, and they carry the read with the dark/bright contrast of the slats.
- **The dark half** (critic fix 14): `edge` #3a3f47 is the floor's own value (the board's floor is about #353b47), so
  it cannot be the dark of the alternation. The slots are cut 2 steps and their bottoms are in shadow, at least 12 L*
  under the floor, so the ring reads light slat, dark slot, light slat in greyscale.
- **Idle:**
  - **One glint runs round the ring** (today's "bright notch", rune.look.idle.blades spin_rps). Each slat it passes
    flashes its edge for 2 frames.
  - Every 0.5 s the ring **ratchets**: the slats tick a fraction of a cell, as a stepped motion, while the glint moves.
- **Carve:** the slats **slide into their slots** one after another round the ring during the settle (2 frames each),
  ringing (sound).
- **Warning:** the slats **rise 1 step** together and all glint at once.
- **Crescendo:** the slats **are** the burst. They scythe up out of their slots in a ring and spin closed on the shins
  (the blade_ring mechanic, the steel razor ring of fix round 6), then fall flat. The band's letters lift as thin steel
  slivers.
- **Scar:**
  - Empty slots, and fresh bright **scratches in a spiral** (the ring's turn).
  - Steel slivers on the stone, and the fallen blades lying flat for 2 s before they fade.
  - No glow.
- **Read:**
  - 4 m: the saw ring, the polished barb and the scratches.
  - 12 m: a toothed ring (dark and bright alternating) with a travelling yellow glint.
  - 25 m: the far LOD merges the slats into 8 bold teeth (light steel on dark slots), with **two steady glints** at
    the side ends (4.0, accent at 40%) and the flash every 1.5 s on top. Between flashes it is never a plain grey ring
    (critic fix 14: a tell that exists only every 1.5 s leaves it reading as air's grey for most of the time).
- **Size:** medium makes 20 slats. Great makes 24 slats and **widens** the ring (its depth stays medium, by the blades'
  rule), with a second hairline ring.
- **Failure to watch:**
  - A grey ring that reads as air at range (keep the sawtooth silhouette and the glint).
  - A yellow ring that reads as fire or as light.
  - Anything warm-white (the Ward's colour).

---

## 7. Building it (for the implementer)

- **Where:** RuneFx (scripts/ordan/vfx/rune_fx.gd) already carves the glyph as cells on a grid and caches its decal
  textures per school, size and stage. `glyph()` becomes `sigil()`: the same cells, plus the band, geometry and matter
  cells, each with a **layer tag** and a **height** (-3..+3 steps). The waiting look in rune_trap.gd's
  `_make_placeholder` (the thin ring and the glyph made of boxes) is **retired** for the seven schools. It stays only
  for the academy schools until each gets its sigil.
- **The blades** have no RuneFx branch yet (the TODO in rune_fx.gd's header). Their sigil lands with that branch, using
  the proposed palette (6.7) added as `vfx.school.blades.palette`.
- **Data:** `rune.sigil.<school>`: band (radius_k, script seed, arcs for air, sides 6 for ice, slats for blades), geometry
  (figure params), focal (depth), matter (counts, sizes), idle (chase speed and direction), far (line_add, tell). All
  impl: true until Guy's critics settle them.
- **The concept painter** (tools/rune_sigils_concept.py) is the reference for the shapes and the colours. It is not the
  engine.
- **Tests:** tests/vfx_rune.gd checks per school:
  - the band's outer cut = trigger radius ±1 cell;
  - air has no closed loop of lit cells at any radius;
  - telekinesis's centre is the darkest region and air's is not;
  - no pixel is within ΔE 5 of #f3ead2;
  - lit-pixel share above L* 95 <= 5% while waiting;
  - the waiting budget (2.5) holds, at great size;
  - the energy ranks (2.2): no lit cell outside the focal spine above L* 95, earth's lines never lighter than #ffd08a;
  - the silhouette features sit on the ±90° axis (4.0): air has a gap there and none on the aim axis, ice has vertices
    there;
  - every school has a raised element and an above-floor tell that survives the far LOD (2.4.1);
  - the crescendo ring stays at <= 90 letter-voxels (2.5).
- **Lab:** the Rune lab's stills at 4 m, 12 m and 25 m from the foe's magister camera, for all seven sigils side by side.
  These stills (not the board's top views) are what the critics pass (4.0).
  Every stage gets a contact sheet (carve, wait, warning, crescendo, scar).
- **Critics:** the independent effects critics (effects_bar.md and bible 8.5). They judge:
  - the 12 m read in colour, greyscale and the three colour-blind modes;
  - air and telekinesis side by side, and air and blades at 25 m;
  - "too simple?" against Guy's words;
  - "cluttered?" (one focal, 4 layers).

## 8. Open for Guy

- The blades' steel palette (6.7) is a proposal.
- The waiting budget rises from 40 voxels and 1 draw to 120 voxels and 3 draws (2.5). It needs the perf test's OK.
- The relief technique (2.1): the stencil plate is preferred, and the lab proves it before the fallback is considered.
- The board's strips must be repainted in the foe's perspective and to the energy ranks (2.2, 4.0) before the lab.

## 9. Critic review, 20 Dec (independent art direction): REVISE, applied here

The direction answers Guy: six of the seven sigils read as carved, layered magic and no longer as a UI ring, and the
school figures are distinct at 4 m. The changes marked "critic fix 1-14" above were required before building:

1. The grid: a cell is 2.5 cm (vfx.voxel_m S), not a "2 cm floor voxel" (the floor's cells are 0.25 m); letter sizes and
   counts follow (2.1, 2.3, 5).
2. Relief depth reads only at 4 m from the foe's camera; the stencil plate is gated on a blind A/B, and every school
   gets raised relief (2.1).
3. The sigil breaks with the floor under it (2.1).
4. Energy ranks: one focal; no line but the focal spine clips to white; the board breaks its own 5% and 18% rules (2.2).
5. An above-floor tell per school, kept at every range (2.4.1).
6. The crescendo ring is a ribbon mesh plus at most 90 sampled letter-voxels (2.5).
7. Edge-on reading: 17 px tall at 12 m, 5 px at 25 m; silhouette features on the ±90° axis; radial far-LOD widening;
   anisotropic filtering; judged on foe-camera stills (4.0, 4.1).
8. Air's swept disc at least +12 L* over the floor (6.4).
9. Fire's tongues are forked flame licks and its soot is radial: no sickles, no pinwheel (6.1).
10. Water: small crest flecks, 2 channels at small, dark at 25 m against bright ice (6.2).
11. Earth: dark grooves, broken seams, dark raised teeth; the darkest sigil, not a gold diagram (6.3).
12. Ice: matte rime patches, not bright speckle (6.5).
13. Telekinesis: the crossed-lens figure and one floating ring replace the bullseye of four rings (6.6).
14. Blades: shadowed slots as the dark half, bold teeth and steady side glints at range (6.7).

## 10. Built (20 Dec)

- **Code:** scripts/ordan/vfx/rune_sigil.gd (`RuneSigil`: the cached cell model per school, size and variant; the plate's
  shader art/shaders/vfx/rune_sigil.gdshader(inc) with stepped parallax relief, moon-lit walls and lips, the inlay on its
  energy ranks, the chase, the far LOD, the scar and the crater holes; one VoxelShape for the raised relief, the matter and
  the above-floor tell, its buffers allocated once and rewritten in place at `rune.sigil.grid.fps_step`). RuneFx carves it
  for the six RuneFx schools; RuneTrap carves its own where no RuneFx plays (the blades, a trap alone), and keeps the old
  flat ring only for the academy schools that have no sigil yet. Every number: data/vfx_rune.json `rune.sigil.*`.
- **Relief technique (2.1):** option 3 (baked relief with stepped parallax in the plate, plus the raised MultiMesh) is the
  high setting; the stencil plate was not built (its blind A/B is still open, 8).
- **Tests:** tests/data/test_rune_sigil.gd (pure suite): the four layers and the script per school and size, the band's
  outer cut on the trigger radius, determinism (cells and matter), air open to its centre and telekinesis closed with the
  darkest heart, the side-axis features (4.0), the value rules (no texel near the Ward's colour, white only on the focal
  spine, earth never past #ffd08a), the budget per size (wait, carve, crescendo, scar), the read at 4/12/25 m (far LOD,
  energy floor, the tell standing). They found and fixed: the blades' slats over the waiting budget at small and medium
  (now 2 cubes each), the ice and blades scars over 40 voxels (thinned evenly), telekinesis's heart not the darkest at
  small (its faint C dimmer there: `faint_rank`).
- **Film and sheets:** tests/rune_sigils_film.gd (per school, by the game's own path: the VfxDirector's Rune effect on a
  RuneTrap, the blades' own trap sigil; carve, idle close, dolly to 12 m and 25 m, a wizard's step, the crescendo, the
  scar; a lean stage, one wizard, so a take fits the shared machine), joined by tools/rune_sigils_edit.py into
  shots/rune_sigils.mp4 (7 takes of 8.8 s, 61.6 s, 1600x900, 30 fps, H.264 yuv420p crf 20), shots/rune_sigils_sheet.png
  (carve, idle close, idle 12 m as a 2x crop, trigger, scar) and shots/rune_sigils_before_after.png
  (tests/rune_look_stills.gd's waiting rune 3/4 from 4 m on the build before the sigils and on this one).
- **What the film shows still to fix (for the critics):** at the trigger every school's seal blooms to near-white for
  ~0.3 s (by design the brightest beat, but the blades' and earth's read white-gold rather than their school); the
  blades' band of slats reads light grey-white close up; earth's band is gold during the carve before it darkens.
- **Still open:** the independent critics' pass on the film (7), the bible's rune row raised to this budget (2.5), Guy's
  palette call on the blades (6.7, 8).
