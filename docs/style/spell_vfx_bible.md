# Ordan spell VFX bible

The visual language of every spell and every fight in Ordan. It is concrete enough that a builder can make an
effect from it and a critic can judge one against it. Casting and fighting are the main mechanic, so this is the
most important art document in the project (CLAUDE.md, "SPELL AND COMBAT VISUALS ARE THE TOP PRIORITY").

- **Source of truth for rules:** docs/DESIGN.md. Where this bible and the design disagree, the design wins and this
  file is fixed. Section names of DESIGN.md are quoted in Hebrew so they can be found.
- **The pass/fail bar:** docs/style/effects_bar.md. This bible is the *how*; the bar is the *whether*.
- **Sound:** docs/style/sound_style.md (branch sound/sfx-voxel) owns recipes. This file names the sound *beat* every
  picture needs and the file that should play on it.
- **Evidence:** the concept boards in section 9, painted by tools/vfx_concept_boards.py (deterministic, seeded).
- **Units:** frames are at **60 fps** (the render rate; physics runs at 120 Hz and does not set VFX timing).
  Sizes are in **metres** in the world. "Small / medium / great" are the size classes of DESIGN "פרמטרי התנועה".
- **Status:** v1, lookdev target. Every number here is a starting value. When it moves into code it moves into
  data/vfx.json (section 8) with `{value, doc}` or `{value, impl: true}`, never as a literal in a script.

Contents:
1. Principles that apply to every effect
2. Schools: the six MVP schools, the value ladder, the other 21 schools
3. Beats, sizes and charge
4. Forms: Burst, Bolt, Beam, Wall, Rune (and summons, Nova, Imbue in one line each), Mark, Tether, Orbit
5. Quality variants: Perfect cast, crumble, mixture, backfire, Echo, copies, homing
6. Combat feel: hitstop, camera, hit flashes, bodies and wounds, Ward, deflect, beam struggle, round end, the foe's read, clutter, performance
7. Interactions at a glance
8. Building it: data, files, the lab, what P3-2 wires, the critic's checklist
9. Concept boards and the measured ladder
10. Open questions for Guy

---

## 1. Principles that apply to every effect

### 1.1 Seven layers

Every spell effect is built from up to seven layers. Each layer has one job. A builder who cannot say which layer
a particle belongs to should delete it.

| Layer | Job | Material | Rule |
| --- | --- | --- | --- |
| **Core** | Says *where* the spell is, and its peak | Emissive, white-hot centre lerped to the school's core colour | The only layer allowed to reach white. At most 5% of the effect's pixels are above L* 95 on any frame, except the release frame N and the impact peak frame I |
| **Body** | Says *which school* (shape language) | Emissive OR shaded matter, per school (2.2) | Carries the ladder step (2.3). Never clips to white. Never a round soft blob |
| **Secondary** | Says *what it is doing* (embers, droplets, grit, shards, glints, lifted stones) | Voxels: emissive or shaded per school | Square or faceted cubes of varied size (never uniform). Moves under its school's motion law (2.2) |
| **Light** | Says *it is real*: the world reacts | One OmniLight3D per effect at most, on its own curve | Bounded radius, never floods a wall (effects polish C3). Counts against the scene light budget (6.10) |
| **Distortion** | Air and telekinesis only, and heat shimmer above great fire | Screen-space refraction in a bounded mesh | Off at low graphics: replaced by a thin outline ring of the same shape |
| **Decal** | Says *what happened* after the effect is gone | Projected decal or voxel recolour of the surface | Lasts 8-20 s, fades over its last 2 s. At most 32 live (6.10) |
| **Sound** | Says it in the ear, in sync | Per docs/style/sound_style.md | Key frames (release N, impact I) in sync within 1 frame |

### 1.2 Voxel-native

Ordan is a voxel world: half-size voxels on smooth, detailed wizards, under a night sky, with warm torches against
a cool moon. Magic belongs to that world, so it is made of the same stuff.

- **Effect voxels.** There are three sizes of effect cube: **S 0.025 m** (sparks, glints, droplets), **M 0.05 m**
  (embers, grit, chips, foam), **L 0.10 m** (debris, chunks, smoke puffs). Debris that comes from a surface uses that
  surface's own voxel size and colours (Breakable `chip` / `dust` in scripts/game/breakable.gd), never effect colours.
- **Crisp shapes.** Every body shape is rasterised on its voxel grid: tongues, rings, sheets and shards have stair-
  stepped edges at the effect voxel size, not anti-aliased curves. Softness exists only in the glow, the light and
  the distortion.
- **Varied, never uniform.** A single burst of secondaries uses at least three sizes (for example 60% S, 30% M,
  10% L "hero" pieces that live twice as long). Lifetimes vary by ±40%. Nothing is a round particle.
- **Stepped motion where it reads as craft; smooth motion where it must be aimed.** Projectiles, beams and anything
  the foe dodges move smoothly every frame (an aim must never look like it jitters). The *texture* of the effect
  steps:
  - flame tongues and frost creep update their shape at 15 Hz (hold 4 frames);
  - earth blocks rotate in 90° steps (one step every 6 frames in flight);
  - the charged orb's idle pulse is quantised to 8 brightness levels;
  - wall rise, rune carving and Ward cracks grow one voxel row at a time.
- **Bevel.** Shaded effect cubes (earth, water body, ice facets, smoke, dust) get the world's voxel bevel: the top
  and left face lit, the bottom and right in shade. Emissive cubes get no bevel; their edges are hard.

### 1.3 Matter is shaded, energy is emissive

The most common failure in spell art is making everything glow. In Ordan:

- **Shaded (lit by the scene and by the spell's own light):** earth chunks and dust, the water body and droplets,
  ice facets, smoke, steam, mud, stone debris, lifted stones. Their colour is an albedo; at night they are dark.
- **Emissive:** fire tongues and embers, earth's *seams*, water's *crest and foam*, air's ribbons, ice's *edges and
  glints*, the telekinesis *rim*, every core, every release pinpoint, every rune line.
- **Consequence:** the two dark schools (water, earth) must carry a bright emissive accent (crest, seam) that covers
  at least 8% of their silhouette and reaches L* 85, or they vanish against night stone. The concept board proves
  this: at the release, water's dark slug barely separates from the floor in greyscale, and only its crest saves it
  (section 9).

### 1.4 The four cross-cutting rules (from effects polish list 1, kept)

- **C1. Fade energy, not alpha.** On additive HDR elements, `energy *= f^2` and `alpha *= f`. A fade is monotonic,
  never holds for more than 1 frame and never drops more than 35% of its peak between two frames.
- **C2. One school = one shape language, readable in greyscale and under deutan, protan and tritan** (2.3 is the
  gate).
- **C3. Magic is the only saturated thing on screen.** No light makes stone more saturated than the effect's own
  core.
- **C4. No pops.** Everything appears or vanishes over 2-4 frames (scale or energy), except the release frame N and
  the impact peak frame I, which are allowed to cut in (they are the punctuation).
- **How the voxel shapes keep C1 and C4** (fix round 1). A solid emissive cube whose energy fades is a dark cube: the
  first bolts left grey release squares and black Perfect rings and petals over the target. So every VoxelShape draws
  its *energy* cubes (emissive, unbevelled) solid only while the shape is at full strength; once it fades they go
  additive (a depth pass, then `blend_add` with `energy x f^2`), so a spent pinpoint, ring, petal or seam fades to
  nothing. Its *matter* cubes (shaded or bevelled) shrink out about their centres in quarter steps over the last half
  of the fade. The orb's own secondaries end on the release frame N (which may cut), so nothing orb-sized hangs at the
  wand after the bolt leaves.

### 1.5 Glow

- Two bounded radii: a tight glow of 1 effect voxel (weight 0.55) and a wide glow of 3.5 voxels (weight 0.22). No
  third, wider bloom. The world's post-process glow threshold stays above the robe and stone values, so only magic
  blooms.
- The body is tone-mapped with a soft knee (`1 - exp(-E)`). Its colour stays saturated in the middle, and only the
  core goes white. "A blown-out white blob with a coloured fringe" fails.

### 1.6 Deterministic

Every random choice in an effect draws from an RNG seeded by `(spell id, beat, sub-emitter index)`. The same cast
in a replay, a kill cam or a networked peer looks the same. Effects never feed back into physics; the physical
debris they show is the Breakable / Matter debris, which already has its own deterministic path.

---

## 2. Schools

### 2.1 The six MVP schools at a glance

| | Fire | Water | Earth | Air | Ice | Telekinesis |
| --- | --- | --- | --- | --- | --- | --- |
| Glyph | M | wave | square | spiral | triangle | C |
| Identity hue (schools.json) | #f37c1b | #1049c1 | #86643f | #e0f9ed | #5de4fa | #c765f7 |
| **Shape language** | Licking tongues that rise, embers, dark smoke above | Heavy arcs, sheets that tear into droplets, a white crest | Chunky blocks bound by glowing seams, grit, grey dust | Thin curling ribbons (a twin spiral), pressure gusts (3 open arcs that turn, never a closed ring), see-through | Sharp two-tone facets, shards, hard dark edges, star glints, frost creep | Warped space: a dark lens with a bright rim, concentric ripples, lifted debris |
| **Motion signature** | Up and outward; flicker at 8-12 Hz; tongues curl back from travel and climb walls on impact | Heavy and ballistic; everything falls (g = -9.8); sloshes, never floats | Inert mass; 90° stepped tumble; falls fast (g = -12, heavier than real for weight) | Fast, thin, spinning; no gravity; rings expand and thin out | Still and crisp; straight lines; the cold sinks (vapour g = -0.6); glints hang 0.4 s | Smooth, slow, uncanny; things orbit and hang (g = 0); ripples expand at constant speed |
| **Material** | Emissive body, dark shaded smoke | Shaded dark body, emissive crest and foam | Shaded dark blocks, emissive seams, shaded dust | Emissive thin lines + refraction | Shaded facets (two tones) + emissive edges and glints | Darkened refraction lens + emissive rim |
| **Ladder step** (rendered median L*, 2.3) | **84** | **42** | **32** | **64** | **74** | **54** |
| **Pattern code** (the second channel) | bright-bottom, dark-top gradient | dark mass with a bright crest; drops below | dark squares with bright lines between | thin bright lines, mostly empty | bright facets cut by dark lines; star points | dark centre, bright ring |
| **Light** colour / energy / range | #ff8a3a / 1.0 / 3.0 m, flicker ±15% at 10 Hz | #4f86ff / 0.5 / 2.0 m | #c89a5a / 0.2 / 1.2 m (seams only) | none | #8eeaff / 0.5 / 2.0 m, steady | #b070ff / 0.35 / 2.0 m |
| **Decal left behind** | Scorch: soot ring, glowing ember specks for 3 s, char 12 s | Wet darkening (value ×0.6, slight blue, sheen) with drip streaks running down; dries over 10 s | Stepped radial cracks + shallow crater (the floor's real crater where it is floor) + dust heap | Swept ring: a cleaner disc with dust heaped at its rim | Frost rime: branching stepped crystals, glints, melts over 8 s | Round dent: concentric crush ring, small pulled stones left hanging 1 s, then fall |
| **Sound beat** (release / impact) | Whoomph with rising stepped band + ember grains / whoomph + material chunks + embers | Body slap + tuned droplets / splash: slap + 6-20 droplets + spray | Dry thunk + grit / low dry crunch: stone chunk burst (L) + dust hiss | Sharp swish with a tuned whistle / soft thump + reversed swish | Crack-chime / shatter: ice burst + high crackle | Hum-thump (suction, then tick) / bend-thump: hum steps down 2 + material chunks |

### 2.2 Per school, in detail

Each school below lists: the palette by layer, the charged orb, the travel trail, the impact signature, and its
failures to watch for. The palette is the one painted on the concept boards and measured in 2.3.

#### Fire

- **Palette:** core #fff4c8, body #ff9a2e, edge #c2410f, smoke #2b2321 (shaded), light #ff8a3a.
- **Shape:** tongues are tall voxel triangles, 2-4 voxels wide at the base, 3-8 tall, leaning *up* whatever the
  direction of travel (fire rises). Inside each tongue, a shorter core tongue in #fff4c8. Embers are M voxels in three
  colours (body, edge, #ffd27a), rising with g = +0.9 m/s², damping 2.
- **Motion:** tongue shapes re-roll at 15 Hz; the body's energy flickers ±20% at 8-12 Hz; smoke rises at 0.6 m/s
  and grows ×2 over its 1.2 s life.
- **Charged orb:** a 0.22 m ball (medium) of body colour around a 0.12 m core, 4-5 tongues licking up off its top
  0.15-0.30 m, 6-10 embers rising off it, a thin wisp of smoke above. The hand and sleeve are lit warm.
- **Trail:** tongues stream back and bend upward; embers fall out of the trail and keep rising; a smoke ribbon (L
  voxels, shaded, #2b2321) follows 0.6 m behind and lingers 0.8 s.
- **Impact:** the core flattens against the surface for 1 frame, then 7-9 petals splash outward and climb (on a wall
  they go up the wall, on a floor they rise into a short column). 20-30 embers, a smoke cap above, scorch decal.
  On wood: the wood takes a burn spot (Matter Fire.tick) that keeps a small flame of its own; on stone: the scorch only.
- **Failure to watch:** the body turning into a yellow-white blob. Fire is the brightest school, but its body is
  orange (L* ~80), and only its core is white.

#### Water

- **Palette:** foam/crest #e9fbff, body #143c9e (shaded), deep #0b2f7a, spray #8fc0ff, light #4f86ff.
- **Shape:** a heavy slug, longer than tall (aspect 2.5:1), with a rounded nose. A white crest rides the upper
  leading edge (emissive, 1 voxel thick). The trailing sheet tears into droplets.
- **Motion:** droplets are ballistic (g = -9.8) and fall out of every arc; the body wobbles at 3 Hz (±8% radius). Water
  never hangs in the air for long: a droplet lives at most 0.6 s.
- **Charged orb:** a wobbling 0.22 m sphere of shaded blue with a white rim line on top; 1 drop forms at the bottom
  and falls every 0.25 s (the orb is heavy; it drips).
- **Trail:** a droplet arc that falls below the line of travel; spray specks (S voxels, #8fc0ff) at the nose.
- **Impact:** a crown splash: two heavy sheets fan sideways with ragged leading edges breaking into drops (never a clean
  white rim: it read as a letter), 25-35 droplets on arcs that come
  down, a flat sheet that runs down a wall in 5-9 drip streaks (the decal). Puddle on the floor (Matter wet), which
  later feeds freeze and electrified water.
- **Failure to watch:** water reading as ice (pale, static, glassy). Water is *dark, heavy and falling*, ice is
  *bright, crisp and still*.

#### Earth

- **Palette:** seam #ffd08a (emissive), body #55402c and two darker shades #614a33 / #4b3825 (shaded), dust #6d6658 to
  #8d8170 (shaded, alpha 0.5), light #c89a5a (seams only).
- **Shape:** a cluster of L voxels (3x3 small, 4x4 medium, 5x5 great, corners missing so it is never a perfect
  square), with two crossing seams that glow. The magic is in the cracks.
- **Motion:** tumbles in 90° steps, one step every 6 frames; grit (M voxels) falls out of it with g = -12; a dust puff
  at the release.
- **Charged orb:** a 3x3 block (0.2 m) turning in 90° steps every 10 frames; grit trickling off the bottom; a small
  dust shadow under it.
- **Trail:** grit and a short dust wake (shaded, never glowing).
- **Impact:** the block bursts into 30-45 chunks of every size, mixed with the hit surface's own chips; a grey dust
  cloud that hugs the surface, moonlit on top; stepped radial cracks and a shallow crater decal (on the floor, the
  floor's real crater, `spell.blast_crater_m`). The seams flash once (2 frames) then die.
- **Failure to watch:** the "glowing white dust" of phase 1 (effects polish item 19). Dust is shaded, darker than the
  moonlit stone, and never self-lit.

#### Air

- **Palette:** core #ffffff, body #e0f9ed, edge #9fc9bd (all emissive, thin), dust (from the surface).
- **Shape:** two thin ribbons (1 S voxel wide) winding around an empty centre (a corkscrew of 2-3 turns per metre),
  broken dashes along the travel, and gust spirals (3 arms that turn as they open; bolt pass 2: never a closed circle,
  which read as a reticle and as telekinesis at 12 m) at release and impact. Most of the effect's area
  is empty: coverage at most 25% of its bounding box.
- **Motion:** fast; rings expand at 8 m/s and thin out; the twin spiral turns at 3 turns per second; no gravity.
- **Distortion:** a bounded refraction tube around the travel line (strength 0.9 of the TK lens), and a refraction
  ring at impact. Low graphics: a second faint ribbon instead.
- **Charged orb:** a tiny vortex: three spiral ribbons tightening to a point, no ring, 0.25 m; refraction around it
  (shown faintly: the bent copy at 30%); almost no light.
- **Impact:** 2 gust spirals flatten on the surface turning opposite ways, 10 blow-out streaks that curl 40 deg as they
  run, the surface's dust blown outward in
  a ring; a swept-clean disc decal. On a body: robe flutter, the hat lifts (Wrecksmith's armour-plate rule: a hat flies
  off a strong hit), and an air *blade* leaves one clean cut that opens onto red (2.2 shape: a line, not a hole), its
  cloth edges frayed pale either side so it reads at duel distance.
- **Failure to watch:** air turning into a white glowing sun. Air is the faintest school in *energy* (lowest light,
  thinnest lines) even though its line colour is the palest.

#### Ice

- **Palette:** glint/core #f4fdff, light facet #c9f6ff, body facet #5de4fa, dark facet #2f9fc8 (all shaded), edge
  lines #1b6f9a (emissive at low energy: the edge reads dark against the facets and bright against night), light
  #8eeaff.
- **Shape:** an elongated faceted shard (length 3-4x width), pointed forward, two-tone (the upper facet light, the
  lower mid), outlined by hard dark edge lines. Star glints (a cross of 5 S voxels) on facet corners.
- **Motion:** perfectly straight, no wobble, no flicker; glints flash for 6 frames and hang where they were left for
  0.4 s; cold vapour sinks (g = -0.6).
- **Charged orb:** an octahedron crystal (0.22 m tall), slowly turning in 45° steps every 15 frames, with 2 glints and a
  thin vapour falling from it.
- **Trail:** a line of hanging glints and a faint frost vapour.
- **Impact:** shatter into 20-25 crisp triangles (never round), 3-5 short ice spikes left growing out of the surface,
  frost creep that grows outward in steps (one 0.12 m segment per 4 frames, 4 segments, branching at ±45°). On a body
  the shard stays in (stab) and the rime spreads over the robe; the limb takes the frozen tint (2.2 of 6.4).
- **Failure to watch:** "glass smash" soup of tiny bright noise. Ice is few, sharp, clean pieces.

#### Telekinesis

- **Palette:** rim highlight #f3dcff, body #bd6cf2, edge #5a1d86 (emissive rim), lens heart: the background darkened
  to 45% (shaded), light #b070ff.
- **Shape:** a lens. The centre warps and *darkens* the world behind it (the only school whose heart is darker than
  its surroundings), with a bright thin violet rim and an outer faint halo ring; 2-3 ripples follow it.
- **Motion:** smooth and slow; ripples expand at a constant 3 m/s; lifted things orbit at 0.5 turn/s and hang
  (g = 0) until released.
- **Distortion:** a swirl-and-pull refraction (strength 1.0) inside 1.8x the rim radius.
- **Charged orb:** a 0.2 m lens with 3 pebbles orbiting it, lifted from the floor near the caster (real Breakable chips
  when there are any; effect stones otherwise).
- **Impact:** a round dent: the lens presses into the surface, 2 concentric rings expand, the surface is crushed in a
  circle (concentric decal) and 8-12 stones are pulled out and hang with a violet underglow for 1 s, then drop. On a
  body: a squeeze, a bruise ring, robe bits lifted.
- **Failure to watch:** a violet blob. Without the dark heart, telekinesis collapses into water under protan
  (with the first palette they were the closest swatch pair in protan, 12.1; 2.3).

### 2.3 The value ladder and the colour-vision gate

Hue alone fails: under deuteranopia and protanopia telekinesis violet becomes water blue, and ice becomes near-white
like air (effects polish item 5). So every school owns **a step on a value ladder** and **a pattern**. Hue is the third
signal, not the first.

**The ladder** is the median CIELAB L* of the effect's own pixels (its emitters and its matter, after glow and
blending, not the light pool or decal it casts), averaged over the release and the stone impact. Targets ±4:

| Step | School | Target L* | Measured on concept board 02 | Pattern that carries it in greyscale |
| --- | --- | --- | --- | --- |
| 1 | Fire | 84 | 85.4 | bright-bottom, dark-smoke-top; flicker |
| 2 | Ice | 74 | 73.1 | bright facets cut by dark lines; star points |
| 3 | Air | 64 | 64.7 | thin lines, mostly empty, refraction |
| 4 | Telekinesis | 54 | 56.3 | dark centre, bright ring, ripples |
| 5 | Water | 42 | 41.7 | dark mass, bright crest, drops fall |
| 6 | Earth | 32 | 32.8 | dark squares, bright seams, grey dust |

**The gate** (tools/vfx_concept_boards.py measures it on paintings today; the lab's capture probe measures it on engine
renders from P3-2 on, and it replaces the swatch-only tools/palette_check.py as the pass/fail for effects):

- Body swatches: minimum CIEDE2000 between any two MVP schools **>= 12** under normal, deutan, protan and tritan
  (Machado 2009, severity 1.0). Measured: 19.6 / 18.5 / 17.8 / 17.9.
- Rendered effect medians: minimum CIEDE2000 **>= 10** under the same four. Measured: 13.9 / 10.2 / 10.3 / 18.0 (the
  closest pair is air/ice in every mode, and they are told apart by pattern: lines versus facets).
- Greyscale: every rendered median within ±4 of its target, and adjacent steps **>= 8 L*** apart. Measured steps:
  12.3, 8.4, 8.4, 14.6, 8.9.
- Pattern test (human): from a greyscale crop of the release and of the impact at 12 m, a viewer who knows the six
  patterns names the school, 6/6.
- References that must stay apart from every school: the unread-trace chalk #9aa6ba (L* 68) and the cancel grey #6d727a.
  Measured worst cases: chalk/ice 12.8 (deutan), cancel/water 18.6 (tritan). In greyscale the body *swatches* of water
  (#143c9e) and earth (#55402c) are both L* 29: the swatch is an input, not the ladder. Water's rendered effect sits
  9 L* above earth's because of its crest, and the two never share a pattern (slug and drops versus blocks and seams).

Rules that follow from the ladder:

- A dark school (water, earth) keeps its bright accent (crest, seam) at L* >= 85 over at least 8% of its silhouette.
- Air is the faintest school in energy. Its lines are pale, but it is mostly empty.
- Telekinesis is the only school that darkens the world inside it. No other school may use a dark-centred lens.
- Any new school (2.4) gets a ladder step, a pattern, and passes the gate against all MVP schools before it ships.
  Where two launch schools must share a step, their patterns must differ in *both* outline and motion.

**Fix round 1, measured in the engine** from the foe's own magister camera (1600x900, the bolt's own pixels: L* > 45, or
chroma > 30 and L* > 25; median L* / share over L* 95, at the charge and at flight +26):

| School | Charged | Flight +26 | What changed |
| --- | --- | --- | --- |
| Fire | 70 / 12% | 66 / 9% | shell and tongues lifted (it was 54) |
| Ice | 71 / 18% | 81 / 37% | held star glint at 0.55 of the release star, tip glints 1.8 |
| Air | 61 / 0% | 57 / 1% | line energies about halved, 3 open gust arcs (it was 80 / 28%) |
| Telekinesis | 49 / 0% | 55 / 1% | violet rim with a near-white voxel every 3rd, violet lens rim (it was 78-80 / 16-26%) |
| Water | 63 / 0% | 92 / 1% | crest 2.2 -> 0.85, release lip 2.2 -> 1.4 (it was 22-74% over 95) |
| Earth | 80 / 0% | 89 / 0% | unchanged: only its gold seams pass the bright-pixel mask; its dark blocks carry its step |

How the conflicts were resolved: fire's target 84 is the top of the ladder, but rule 1.5 keeps its body saturated
orange (the failure to watch is the yellow-white blob), and saturated orange cannot render above about L* 74. The bible's
1.5 wins: fire sits at 64-70, still the brightest *energy* body in flight, with the white kept to its core. Ice keeps
its star glint as the pattern code the readability critic asked for, so its share over 95 stays above the 5% core rule
in flight; the star is small (a 4-point cross 0.12 m across) and its median is 81 against 74. The dark schools (water,
earth) are measured here on their bright accents only, which is why they read above their steps. Air (57) and
telekinesis (55) now share a grey value in flight; they differ in outline (3 open turning arcs and thin lines against a
closed violet ring round a darkened heart) and in motion (2.2), as the rule for shared steps asks, and by CIEDE2000 22
under deutan.

### 2.4 The other 21 schools (one line each, so the language scales)

The ladder step is the target L* of the rendered body. Patterns are chosen so no two schools on a near step share
an outline. All shapes are original.

| School | Glyph | Shape and motion | Step L* | Pattern | Light | Decal |
| --- | --- | --- | --- | --- | --- | --- |
| Lightning | Z | Instant jagged polylines of S voxels that redraw every 2 frames, branching to conductors; no travel time | 90 | zig-zag lines, strobe | #fff04a, 2 frames at 2.0, range 4 m | blackened pinpoint star, wet puddles crackle |
| Levitation | Ω | Soft upward columns of slow pale motes; things lift and turn slowly | 80 | vertical rising dashes | none | none (a faint lifted dust ring) |
| Metal | horseshoe | Polished grey ingots and filings that snap along field lines in arcs; metallic specular, not glow | 50 | parallel curved filings | none (reflects the scene) | iron filings left in arcs |
| Psychic | eye | Thin concentric "lens" outlines that wobble out of phase; the target's own glyph seen mirrored | 70 | double outlines, shimmer | #ff7ad9 weak | none (on the mind) |
| Shadow | crescent | Ink-dark voxel smoke that eats light, edges rimmed in thin violet-grey; it lowers the light around it | 15 | dark mass with a thin pale rim | negative: dims nearby lights 30% | soot shadow that fades 6 s |
| Necromancy | star | Pale green-white wisps that stitch bones together; skeletal voxel assembly from corpses and limbs | 66 | thin threads joining white chunks | #7dff9a weak | grave dust, bones |
| Life | heart | Small leaves and vines that grow in steps from the ground; pale green glow at the growing tips | 58 | branching, growing from the floor up | #5dff5d tips only | moss patches |
| Blood | drop | Dark red liquid voxels drawn from the caster's own wound, tight spirals; heavy, falls | 24 | dark spiral with bright wet highlight | #d0102a weak | blood spatter (or the dust toggle) |
| Arcane | ∞ | Clean white-violet rings and figure-eights of light; geometric, perfectly smooth, no secondaries | 92 | perfect thin geometry, no debris | #ffffff 0.6 | faint ring burn |
| Time | hourglass | Amber clock-like ticks; afterimages (ghost copies of the body every 4 frames); everything inside steps at 8 fps | 76 | stuttering ghost copies | #ffd27a weak | none (the scene rewinds) |
| Gravity | an anchor | A dark inward-pulling well; debris spirals in; the floor dust streaks toward it | 20 | dark well, inward streaks | none (it bends light: lens pull) | a pressed-in circular crater |
| Space | two stairs | Paired portal rings: thin teal frames whose inside shows the other place | 72 | two linked frames | #33ffd6 at the rims | none |
| Alchemy | S | Surface-swap wipe: a bright line crawls over a material and changes it voxel row by voxel row | 78 | a travelling wipe line | #e0a030 at the wipe | the changed material itself |
| Size | a small bow over a big one | Concentric squares that scale in or out; the target's silhouette pulses before it resizes | 70 | nested squares | #ff9a5c weak | none |
| Illusion | ? | False glyphs and decoy bodies; real ones shimmer by a 1-voxel offset every 6 frames | 62 | doubled offset outlines | none | none (that is the point) |
| Sound | ((( | Visible shock arcs: thick stepped arcs in sets of three; glass and ice nearby ring and crack | 60 | three nested arcs | none | cracked glass, rattled dust |
| Nature | Y | Roots and thorns that burst from the floor in segments; wooden, shaded, green tips | 36 | branching segments from below | none | broken floor + roots |
| Light | an open 4 (also +) | Hard straight rays with crisp square cross-sections; prisms split them | 95 | straight parallel rays | #fffbe0 1.2, the strongest | none (reveals hidden things) |
| Animation | a 7 (also T) | Puppet threads: thin lines from above to objects that jerk to life in stepped moves | 68 | thin vertical threads | none | none |
| Beasts | a head with two horns | Summoned creatures arrive from a three-slash tear; claw-swipe afterimages | 46 | three parallel slashes | none | claw marks |
| Chaos | three loops | Takes the rolled school's look, with a magenta flicker outline every 8 frames | per roll | the rolled pattern + flicker frame | per roll | per roll |

---

## 3. Beats, sizes and charge

### 3.1 The beats

Every cast has the same five beats (effects bar). The glyph and its trace belong to the casting work (wand_trace,
cast_flash and their polish); this bible starts where the glyph ends.

1. **Anticipation / charge:** the glyph collapses into the wand tip and becomes the charged orb (draw-then-aim), or,
   for Burst / Nova / Imbue, gathers for a few frames before it goes off.
2. **Release:** frame N, the brightest frame of the cast at the wand. A white pinpoint, the school's release ring, a
   streak along the aim, the body leaving.
3. **Travel:** the school body and its trail.
4. **Impact:** peak frame I (the brightest frame of the impact), hitstop, the school's burst, the surface's debris,
   the light, the decal.
5. **Dissipation / aftermath:** the tail that tells what happened (smoke, steam, frost, dust, drips, embers), then
   only the decal and the physical debris remain.

### 3.2 Draw-then-aim: the charged orb (DESIGN "צייר, ואז כוון")

Shot spells (Bolt and flowing spells, Beam, Wall, Rune, summons) are charged at the wand tip on release, aimed freely,
fired with a click, and fire on their own after 1.5 s. This is the beat the player looks at most; it gets the most
care.

| Frame (60 fps) | What happens |
| --- | --- |
| 0 (button up) | The glyph's reveal frame (2 frames at energy x2, polish item 3a) |
| 2-10 | The glyph pours into the wand tip (collapse over 8 frames, ease-in); its school colour flows down the thread |
| 10 | The orb forms: a 2-frame pop from 0.5x to 1.1x, settling to 1.0x by frame 16 (the only pop allowed: it is a beat). The "seat" sound (a short tonal tick + the school's charge hum starting) |
| 10 to fire | Idle: the school's orb motion (2.2), the hum loop, the wand arm following the crosshair. The orb pulses on 8 quantised levels at 2 Hz |
| forming to fire (the last 0.5 s marked) | The **fuse**: a ring of 24 S voxels around the orb fills clockwise from 12 o'clock, one voxel every 3.75 frames from the moment the orb formed (so it is 2/3 full at 1.0 s); in the last 0.5 s the pulse doubles to 4 Hz and the hum steps up one scale step at 1.25 s |
| fire (click or 1.5 s) | Release (3.3, per form). An auto-fire looks exactly like a clicked fire: the mana was paid, the shot is real, and the foe must not be able to tell |

- **Size of the orb:** 0.15 / 0.22 / 0.32 m (small / medium / great), times `charge^0.25`. At 12 m from the foe's camera
  (15.4 m from the lens with the magister camera at 3.4 m behind, fov 62°, 900-high screen = 48.6 px/m) a medium orb
  is 11 px plus its glow ring at 20 px: readable (6.9).
- **The aim preview** (owned by the aim code; this bible sets its look): Bolt = a cream crosshair dot plus, for an
  arc, a dotted path of M voxels in the school colour at 30% energy; Wall = the wall's silhouette on the floor as a
  1-voxel line of the school colour at 40%, turning with the view; Rune = a ground circle (radius = trigger radius) with
  the school glyph faint inside; summon = a ring of 8 rising motes where it will appear. Previews are visible to the
  caster only; the foe reads the orb, the wand's pointing, and the sound.
- **Wand reach:** the orb hangs 0.04 m beyond the tip on the aim line, so it never sits inside the hand or the sleeve.
- **Light:** the orb lights the caster's hand, sleeve and face at 60% of the school's light (2.1), range 1.5 m. Air: none.
- **Cut short:** if the wand arm is severed, the orb bursts in 6 frames into 12 secondaries that fall and fade, no
  damage, a dull fizzle (cast_misfire at -6 dB).

### 3.3 Size classes and charge scaling

| | Small | Medium | Great |
| --- | --- | --- | --- |
| Radius / body size (spell.size_radius) | x1.0 | x1.5 | x2.2 |
| Bolt visible body diameter | 0.30 m | 0.45 m | 0.66 m |
| Speed (spell.size_speed) | x1.0 | x0.85 | x0.65 |
| Gather / orb form time | 8 frames | 10 frames | 14 frames |
| Secondary count | x1 | x1.6 | x2.6 |
| Light energy | x1 | x1.3 | x1.7 |
| Release ring (radius at frame 6) | 0.30 m | 0.40 m | 0.55 m |
| Streak length at release | 0.6 m | 0.8 m | 1.0 m |
| Sound | base | -2 scale steps | -4 scale steps, +1 chunk layer |

Charge (x1 to x2.5, the hold at the end of the stroke): radius `x charge^0.25` (spell.charge_radius_exp), speed
`/ charge^0.5` (spell.charge_speed_exp), secondaries `x charge`, light `x sqrt(charge)`, hitstop +1 class at charge
>= 2.0, and the trail gets 1 more layer: fire a second smoke ribbon, water a second sheet, earth a ring of orbiting
grit, air a third ribbon, ice a second shard alongside, TK a third ripple. A full charge is readable on the orb before
the release: it is larger and its pulse is brighter (not faster; the fuse owns the tempo).

---

## 4. Forms

The frame counts below are at 60 fps for a medium, uncharged cast. N is the release frame, I the impact peak frame.

### 4.1 Bolt (a physical missile with mass and speed)

| Beat | Frames | Size | What |
| --- | --- | --- | --- |
| Charge | 3.2 | orb 0.22 m | per school |
| Release | N | pinpoint 0.10 m, ring 0.15 -> 0.40 m over N..N+6 | white pinpoint (gaussian, frame N only at full, half by N+2); the school's release ring facing the aim (fire/water: a thin ring; air: a 3-arm gust spiral that turns as it opens, never a circle (circles read as a reticle and as telekinesis at 12 m); earth: a dust puff instead; ice: a hexagonal ring of facets and a 4-point star; TK: 2 ripple rings); a streak along the aim, 0.8 m, thinning over N..N+3 |
| | N+1..N+4 | | the body leaves the tip; the wand kicks 5 cm along the aim (polish item 18) |
| Travel | 12 m at 22 m/s = 33 frames | body 0.45 m, trail 0.25 s of path, max 3 m | per school (2.2); the foe sees the nose first: the nose is the body's brightest part (except TK: the rim) |
| Impact | I-1 | | the body squashes 30% against the surface (anticipation of the hit) |
| | I | core 0.3 m, peak | the core's brightest frame; light at full; hitstop starts (6.1) |
| | I+1..I+6 | school burst to 1.2 m (x size) | petals / sheets / chunks / rings / shards / lens press |
| | I+6..I+40 | | secondaries fly and fall; light under 10% by I+15 |
| Dissipation | I+40..I+120 | | the tail per school; then only decal and debris |

**Impact by surface** (the school's own burst always plays; the surface adds its layer):

| Surface | Surface layer |
| --- | --- |
| **Stone / marble** | Breakable chips of the stone (`chip` colour, its voxel size), shaded dust ring hugging the surface, the school's decal; a strong hit (> cover.strong_hit_J) starts a crack decal; a break hands over to the Breakable's own break |
| **Wood** | Splinters (thin L x S voxels, long), sawdust (lighter, slower than stone dust); fire leaves a burning spot that keeps a small flame and a char decal; water darkens the wood more than stone (x0.5 value) |
| **Wizard body** | 6.3 hit flash, 6.4 body reaction and wound; the robe takes the decal (char, wet, rime); no surface dust; blood (or glowing dust when the toggle is on) |
| **Ward** | 6.5: the Ward's ripple and crack; the spell's burst plays flattened on the Ward's plane (petals spread along the pane, never through it) and 50% of its secondaries are deflected back off the pane |
| **Water (fountain, puddle)** | Fire: a steam puff (7); earth: a heavy splash and a sinking block; ice: a freezing patch (7); TK: a dimple and a lifted column of drops |
| **Ice (wall, frozen lake)** | Ice-chip shower (crisp triangles), white scratch decal; fire melts a hole and steams |

### 4.2 Burst (the short cone in front of the caster; no aim)

| Beat | Frames | Size | What |
| --- | --- | --- | --- |
| Gather | N-6..N | 0.25 m | the glyph collapses into the tip (6 frames, faster than a charge) and 6-10 motes spiral in |
| Release | N | cone 1.6 m x size, 50° | pinpoint + the cone front, which reaches full length in 8 frames (ease-out) |
| Body | N+8..N+14 | | holds 6 frames at 70%, then the school's tail |
| Dissipation | N+14..N+50 | | per school |

School cone shapes: fire = a fan of tongues that curl up at the tips; water = a thick sheet that breaks into falling
drops at 60% of its length; earth = a spray of grit and 3-6 L chunks skidding along the floor; air = 3 stacked
expanding rings + streaks (it pushes; it is the most visible form of air); ice = a fan of 5-9 shards and a frost
fan decal on the floor; TK = a lens wave that pushes everything in the cone outward with a ripple. At zero mana the
"spark floor" small Burst (DESIGN "רצפה של ניצוץ") is the same Burst at 50% size and 50% secondaries, with no light.

### 4.3 Beam (a channel; held; follows the camera at up to 120°/s)

| Beat | Frames | Size | What |
| --- | --- | --- | --- |
| Charge | 3.2 | | the orb, elongated 1.3x along the aim |
| Strike | N..N+6 | | the beam front shoots out at 120 m/s (12 m in 6 frames), with the release pinpoint at the tip |
| Sustain | while held, max 3 s | core 0.08 m, body radius 0.25 m x size (spell.radius_m.beam) | a solid core plus a school body that scrolls *along* the beam at the school's speed; a contact flower at the hit point (a continuous small impact, 1/3 of a Bolt's secondaries per 0.1 s); the light rides the contact point, not the beam |
| Release | button up, 8 frames | | the beam retracts toward the wand (the far end first), the contact flower gets a final burst at 50% |
| Dissipation | 30 frames | | per school, along the beam's last line |

School beams: fire = a roaring stream of tongues streaming forward, embers peeling off upward; water = a pressure jet:
a tight dark-blue core with a white sheath and spray along it, a heavy splash at the contact; earth = a stream of grit
and pebbles in a tight line, the contact grinds (sparks of stone, dust); air = a refraction tube with 2 spiral ribbons
(the faintest beam: its push is shown at the contact by the target's robe and the dust); ice = a beam of white-blue
facet segments (0.1 m) that freeze where they touch (frost crawls out from the contact); TK = a chain of lens rings
along the beam that pulls (the target slides toward or away, the rings flow in that direction).

The mana drain shows on the caster: the orb's light at the wand flickers down as mana runs out, and the beam thins
to 60% in its last 0.3 s of mana.

### 4.4 Wall (a barrier perpendicular to the view at the crosshair; 6 s, x2 with two loops)

| Beat | Frames | Size | What |
| --- | --- | --- | --- |
| Aim | 3.2 | silhouette | the floor line preview |
| Release | N | | the orb leaves the wand and arcs to the target point in 8 frames as a small comet |
| Rise | N+8..N+26 | 2.4 m long (x size), 1.9 m tall, 0.3 m thick | the wall rises one voxel row at a time from the floor (stepped), with a skirt of the school's matter at its base |
| Hold | 6 s | | the school's idle (below); hit reactions; damage states at 66% and 33% |
| Expire / break | 30 frames | | per school, never a fade-out pop |

School walls: fire = a curtain of tongues and embers you can see through dimly; it burns what crosses it, and
missiles that pass it catch fire; it collapses down into the floor as smoke. Water = a falling sheet with a white
foam lip at the top, scrolling falling bands, a splash-and-drip skirt at the base, darker and more saturated than ice
(polish item 25); it collapses into a wave that washes 1 m forward and leaves a puddle. Earth = stone blocks (the
sp_wall_stone art) rising with dust; it cracks progressively at 66/33% and breaks into Breakable chunks (it is cover).
Air = a curtain of vertical streaks with refraction; it deflects light missiles upward; it disperses as 3 rings. Ice =
faceted slab (sp_wall_ice art) with glints; it cracks with white lines and shatters into crisp shards; it melts to a
puddle (it is cover). TK = a pane of warped space with a violet frame; missiles that enter slow and bend; it closes
like an iris.

### 4.5 Rune (a trap carved into the floor at the crosshair; waits 15 s)

| Beat | Frames | Size | What |
| --- | --- | --- | --- |
| Aim | 3.2 | circle = trigger radius 1.0 m x size | the ground circle preview |
| Release | N..N+8 | | the orb dives from the wand to the point (8 frames) and strikes the floor |
| Carve | N+8..N+20 | glyph 0.8 m | the school glyph is carved one voxel row at a time: floor voxels darken, a glowing line runs in the cut; chips fly from the cut |
| Wait | up to 15 s | | the carved glyph at 15% energy, breathing (quantised, 8 levels, period 2 s); visible to both players at every range (Guy, 18 Dec): readable within 8 m, faint beyond but never hidden |
| Trigger | T..T+6 | | the glyph lights from its centre outward in 6 frames (the warning beat: 0.1 s) |
| Burst | T+6 | radius 1.0 m x size, up to 2 m tall | the school's burst *upward*, like a geyser: fire = a pillar of tongues; water = a geyser that falls back; earth = spikes of stone; air = a vertical gust ring that launches; ice = a frost bloom that grips the feet; TK = a lens that lifts |
| Aftermath | | | the carved glyph stays as a decal (burned, wet, frosted) for 10 s |

### 4.6 The other endings (one line each)

- **Nova / aura:** a ring of the school's burst expanding along the floor from the caster at 8 m/s to its radius; an
  aura is the school's idle wrapped around the robe (no light beyond 0.5 m).
- **Raise / summon:** a ground disc of the school's decal (0.3 s), then the thing rises one voxel row at a time with
  dust; a summon arrives through the school's tear (stone pillar, golem, skeleton).
- **Imbue:** the glyph collapses into the target (wand, body, held object) and the school's idle plays on it, small,
  with a 1-voxel rim of the school colour.

### 4.7 Mark (a sigil sealed on a foe or an object; no damage; the next spell on it detonates; DESIGN "שלוש צורות חדשות", סימן)

The Mark is a *sign*, not a blow. Everything about its look says so: it flies flat like a stamp, it lands with a ring
that closes *inward*, it never throws secondaries at the body when it lands, and it sits on the robe in the school's
own glyph until a spell finds it. Its detonation is the only loud beat, and it must read as "two spells, one blow".

| Beat | Frames | Size | What |
| --- | --- | --- | --- |
| Charge | 3.2 | orb 0.22 m | the orb, as every shot spell |
| Release | N | ring as 4.1 | pinpoint and the school's release ring; the **sigil-dart** leaves the tip |
| Travel | 12 m at x1.2 a bolt (`mark.speed`) = 28 frames | dart 0.16 / 0.20 / 0.26 m | the school's glyph itself, flat, its face toward where it flies (the foe sees the sign coming at him), lit toward the core, a thin 0.05 m trail (0.18 s), 35% of a bolt's travel secondaries. No body, no mass, no nose: a flying sign, never a missile |
| Land | L..L+8 | sigil 0.15 / 0.22 / 0.33 m (DESIGN: the drawn size) | **the stamp**: the sigil slams flat on the cloth (x1.4 to x1 in 3 frames), a ring of S voxels *closes* from 0.42 m to 0.10 m onto it (sealed, not struck), a 4-frame flash at x2.4 its idle energy, 25% of the school's release secondaries, the seat tick. **No hitstop, no knock, no wound, no decal**: the mark is not a hit (Guy's decision) |
| Idle | up to 8 s (+0.5 per loop) | sigil + beacon 1.0 m | the sigil rides the part it struck, pulsing on 8 steps at 1 Hz; over it the **beacon**, a thin column (0.10 m wide, M voxels) of the school's motes that keeps the school's motion law, so the mark reads at 12 m and over the body's shoulder (DESIGN, readability) |
| Detonate | D..D+3 flare, D..D+45 | rings to 0.7 m x size | (the next spell hits within `spell.radius_m.mark` x size) the sigil flares white-hot for 3 frames; its own lines fly out as shards (3 m/s, 0.45 s) by the school's law; the school's hero burst and impact secondaries at 0.9; the school's extras (air's gust spirals, telekinesis's ripples, ice's spikes); **two rings**, the mark's school and the trigger's, 3 frames apart: the eye reads two spells; the hitstop takes the doubled energy (great class) |
| Clear | C..C+30, then 0.6 s | | (the school's counter, the Ward held 0.6 s, the robe piece lost, or time) the sigil **unravels** in reverse stroke order, each line leaving by the school's law; the counter's touch puffs at the point (water hisses on a fire mark); the beacon sinks into the point in 12 frames |

The trigger keeps its own impact point (DESIGN: the mark never moves a hit): its burst plays where it struck, and the
mark's detonation plays at the sigil, which is within the radius. Echo, homing spells, ticks, debris and the tether's
bite never detonate: they pass and the sigil keeps pulsing (no beat at all, so nobody misreads a fizzle).

| School | Sigil (idle) | Beacon | Detonation (on top of the shared beats) | Clear (its counter) |
| --- | --- | --- | --- | --- |
| Fire | a smouldering M singed into the robe: orange lines, a dark char ring 0.62 x its size round it, embers flickering off its top edge | embers rising (g +0.9), a wisp of shaded smoke at the top | flare, then the robe there catches: fire's tail keeps licking up from the point (Fire.tick at the mark) | water: the lines peel upward as embers and a white hiss of steam where it was |
| Water | a dark wet print: shaded blue lines (sheen), a bright crest on every top edge, a drip hanging and falling from its lowest cell | a fine jet: drops spurting up 0.65 m and falling back | a heavy splash: the extra water burst 2 frames after the flare, the limb soaked | heat: the lines fall as drops (g -9.8) |
| Earth | a stud of packed grit: shaded blocks standing 2 voxels out of the cloth, a gold seam voxel every third | a plumb line of gold seam light, grit falling down it | the stud bursts into gravel: earth's impact chunks from the point | air or a blunt hit: the blocks drop off (g -12) |
| Air | a whorl turning on the cloth: the spiral's lines at half density, turning in steps, the middle empty | a twin spiral of dashes winding up, mostly empty | gust spirals thrown off the point (never a closed ring) | earth or pressing to stone: the dashes blow sideways and thin out |
| Ice | a rime triangle in two-tone facets cut by dark edge lines; a star glint walks its corners | a line of five hanging glints that flash in turn, cold vapour sinking | a frost shell grows over the joint one row at a time (10 frames), holds 1 s (the lock), then cracks off | fire: the facets melt down as slow drips |
| Telekinesis | a lens: the only dark heart, gripping and puckering the cloth; the C in a violet rim with a near-white voxel every third, its ripple ring puckering out and back | three pebbles hanging in a slow turn round a faint violet thread | the hand closes: a ring pulled INTO the point in 8 frames, then the throw along the trigger's flight line (never a blast away from the mark: that is air) | Arcane or the Ward: the pebbles hang 0.3 s, then drop |

The other 21 schools (one line each, from DESIGN "מה כל אסכולה עושה: סימן"; their sigil is their glyph in their 2.4
shape and motion): lightning a crackling Z, the cloth's fibres standing up in S-voxel spikes, an arc to the nearest
conductor on detonation; levitation a pale feather Ω, the cloth floating up a voxel, a column of rising pale motes, the
body lifted straight up on detonation; metal a crust of filings in arcs that bend toward passing metal; psychic an open
eye on the forehead or chest seen by both, double outlines; shadow an ink stain that dims the light round it, an ink puff
on the head on detonation; necromancy a pale green grave star, threads to the wound; life a seed of green light, vines
bursting to the nearest floor; blood a drop drawn in the caster's blood, every nearby wound reopening; arcane a thin
perfect white ring, a clean white impact; time an amber hourglass ticking, a ghost replay of the hit 0.5 s later at 50%;
gravity a dark dimple, the
body slammed down with a pressed crater; space a tiny portal ring, the two wizards blinking places through paired frames;
alchemy a gold sigil, the layer under it wiped to glass and shattering; size nested squares, the body pulsing one step
smaller; illusion another school's sigil with a 1-voxel shimmer every 6 frames; sound a humming ((( whose arcs crack
glass and ice; nature a seed that roots, thorns pinning the limb; light a bright + that makes the whole body glow and
show through thin cover; animation puppet threads sewn in, the garment jerked one step toward the caster; beasts a
three-claw scent mark, three spectral claw swipes; chaos a magenta-flickering sigil in the rolled school's colour.

### 4.8 Tether (a cord of the school's matter pulling two things together; DESIGN "שלוש צורות חדשות", קשירה)

The Tether is a *line under tension*. Its whole language is the cord's shape: slack it sags, taut it is straight, under
strain it trembles and glows at its weakest point, and when it breaks it whips. Its matter flows toward the end that
reels, so a still frame already says which way it pulls. The pull itself is physics (a spring constraint whose rest
length reels in); the effect is drawn from the tension and slack the physics hands it every frame, never the other way.

| Beat | Frames | Size | What |
| --- | --- | --- | --- |
| Charge | 3.2 | orb 0.22 m | the orb |
| Release | N | ring as 4.1 | pinpoint and ring; the **head** leaves: the school's travel body at 0.16 / 0.20 / 0.26 m with three barbs swept back 32 deg (a hook, never a bolt's nose) |
| Travel | 12 m at x0.8 a bolt = 41 frames | cord width per school | the cord pays out behind the head from the wand, slack (12% longer than the gap) and sagging |
| Latch | L..L+6 | bite at 0.35 of a bolt's hero | the head bites (DESIGN: a small hit at 0.2 of the power: the school's burst small, a few voxels and a small knock through the damage path) and its barbs clamp from 32 to 8 deg in 6 frames. Until the second end is set the cord hangs slack from the wand; the shrinking ring on the crosshair is the HUD's |
| Second | S..S+8 | | the second click: the cord's wand end lashes to the point in 8 frames on an arc 0.6 m high and bites at 0.2 |
| Pull | while it reels | sag from slack, `sqrt(3/8 x gap x slack)` x the school's sag | the cord straightens as the slack goes; its matter flows toward the reeling end at 2.5 m/s; its core brightens with the tension (x1 to x1.6); its light rides the cord's middle and rises with the tension |
| Strain | tension over 70% of break | jitter 0.05 m x strain | it trembles sideways at 15 Hz (stepped), gaps open in it (up to 35% of its cells at the middle), cells within 15% of the middle go toward the core colour, and every 6 frames it sheds the school's tail at its middle; the creak cue |
| Snap | B..B+10, halves to B+50 | flash 0.08 m | a white pinpoint at the break; the school's release burst both ways off the break; the two halves whip back to their anchors in 10 frames (0.5 m lateral whip) and end by the school's law (below); a camera bump for anyone within 8 m |
| End | 4 s (+0.5 per loop) | | at its time it goes slack where it is and dissolves from the middle outward in 0.5 s |

| School | Cord | Head | Snap |
| --- | --- | --- | --- |
| Fire | a braided rope of flame: two strands of body and edge twisting along it, an accent core, tongues of 1-3 voxels licking up off its top, sag 0.6 | a fireball hook | the halves gutter out in 0.6 s, a puff of smoke at the break |
| Water | a dark flowing rope (shaded, sheen) with a white crest along its top, bright bands running toward the reeling end; sag 1.0 | a water slug hook | a splash at the break, the halves fall as water (g -9.8) |
| Earth | a chain of stone links (shaded blocks alternating their plane every link) pinned by gold seam voxels; the heaviest, sag 1.35 | a stone block hook | the links fall and lie on the floor (g -12), earth's chunks at the break |
| Air | **no rope**: a draft line, twin dashed spirals streaming along it, mostly empty (the emptiest cord, the test checks it), never sags | a gust-spiral hook | two gust spirals off the break, the dashes thin out |
| Ice | a frozen rope of two-tone faceted segments with dark edge lines and glints, frost patches at both anchors; sag 0.45; at its shortest it goes rigid for 1 s (straight, glints) | an ice shard hook | it shatters into crisp triangles along its length (three ice bursts, 2 frames apart) |
| Telekinesis | the unseen hand's **rod**: dead straight (never sags), a thin violet line with a near-white voxel every third, lens beads (a ring round a dark heart) sliding along it toward the reeling end, a dark-hearted grip ring at each end | a lens hook | two ripple rings and a lens at the break; the rod simply lets go |

Air and telekinesis never look alike here either (Guy's order): air has no cord, only moving dashes and no grips;
telekinesis is a solid straight line with dark-hearted beads and grips.

**Brace** (the reversed tether, a rod pushing the ends apart): the same cord held dead straight at its full length, its
flow running *outward* from the middle to both ends, the grips flattened into plates. Not built in the lab yet.

The other 21 schools (DESIGN "מה כל אסכולה עושה: קשירה"): lightning a live jagged arc redrawn every 2 frames, a spasm
flash at the bite and at the snap; levitation a buoyant pale cord that bows *upward*; metal a magnetised iron chain with
filings creeping along it; psychic a thin double-outlined thread; shadow a rope of smoke that dims the light along it;
necromancy a spine of linked vertebrae; life a living vine that grows tighter, leaves along it; blood a dark red cord with
a wet highlight; arcane a perfect white line, no sag, no element; time an amber cord with ghost copies of the tied end
along its path; gravity a dark cord whose ends fall toward
each other (it sags *toward the heavier end*); space a folded cord in two portal frames, the end blinking through;
alchemy a cord that turns what it holds to lead (a grey wipe at both ends); size nested squares along it; illusion a
cord that shimmers by a voxel every 6 frames; sound a humming string with three arcs when plucked; nature a root from
the floor; light a beam, rigid at its shortest, dazzling along its length; animation a puppet string from above;
beasts a rune serpent drawn as the cord itself, coiling shorter; chaos the rolled school's cord with the magenta flicker.

### 4.9 Orbit (3-5 bodies circling the caster; DESIGN "שלוש צורות חדשות", מסלול)

The Orbit is an *active defence around*, never a pane in front (the Ward is the pane, and it is not a school's colour).
Its bodies are the school's charged orb at fist size, so the foe reads "five fire orbs" as "five interceptions": each
body is spent once. The circle itself is never drawn after it forms; only the bodies and their short arc trails show it.

| Beat | Frames | Size | What |
| --- | --- | --- | --- |
| Gather | N-8..N | | the glyph collapses into the tip and motes spiral in (not shot: no orb, no fuse) |
| Release | N | | a pinpoint at the tip; the caster's push-back kick (6.2, as Burst and Nova) |
| Form | N..N+22 (3 bodies) | ring 0.9 / 1.2 / 1.6 m at 1.2 m high; bodies 0.16 / 0.20 / 0.26 m x charge^0.25 | the bodies leave the tip one by one, 4 frames apart, each on an arc rising 0.45 m to its slot in 14 frames (growing from 40% to full); a faint dotted guide ring in the school's edge (energy 0.35) fades in and out over 36 frames, once |
| Circle | 8 s (+0.5 per loop) | | 1 turn a second (earth x0.7), a gentle 0.04 m bob, a 0.16 s arc trail per body; one light at the circle's centre at 60% of the school's |
| Intercept | 6 frames | the body's burst at 0.55 | the nearest body darts to where the missile will be in 6 frames and they meet on that frame: the body's hero burst, impact secondaries and extras; the missile's own impact plays there (stopped: within the body's share) or, for air, the missile is turned up and over the caster, its body carried on climbing for 0.6 s, never striking; the others close the gap in 12 frames |
| Strike | 8 frames | a small bolt's impact at 0.5 | a body breaks off at whoever comes within 0.6 m of the ring (at most one each 0.5 s), easing in; it lands as a small bolt of the school: hero burst, hitstop by its energy, the hit through the damage path (voxels at the point, knock by power) |
| Expire | 24 frames | | each body leaves by its school's law: fire gutters up to smoke, water falls, earth drops to the floor, air unwinds outward, ice melts down as glints, telekinesis lets its stones fall |

| School | Body | Intercept | Strike |
| --- | --- | --- | --- |
| Fire | a fist-sized fireball (the charged orb: tongues licking up, embers) | bursts on the missile | darts in, the robe catches |
| Water | a wobbling dripping globe with its crest | bursts to spray, the missile stopped and wet | a slap of water |
| Earth | a 3x3 stone block stepping 90 deg, slow (x0.7) | the most solid stop: earth's chunks | a blunt blow that takes voxels |
| Air | a small whirlwind: 3 open arms turning about its outward axis, never a ring | **deflects**: the missile climbs away over the caster | a gust that shoves |
| Ice | a shard pointing the way it turns, its star glint on the nose | shatters into triangles | a stab |
| Telekinesis | a lifted stone (real loose debris in play, 0.2-5 kg; effect stones in the lab) hung in a violet rim laid flat round it | the stone smashes into the missile | the stone thrown (blunt) |

The other 21 schools (DESIGN "מה כל אסכולה עושה: מסלול"): lightning ball sparks with no body that strobe; levitation pale
motes rising and settling as they turn; metal iron ingots snapping along a field line; psychic three open eyes circling;
shadow ink wisps that dim the light; necromancy small skulls or bone shards; life seed motes with green tips; blood drops
that harden into red shards when something comes; arcane rings of pure white force; time amber ticks with ghost copies
every 4 frames; gravity dark marbles, small wells that pull dust in; space small portal
frames; alchemy bright motes with a wipe line; size nested squares pulsing; illusion mirror shards showing three false
casters; sound humming triple arcs; nature thorny seed pods; light motes of hard light; animation small objects nearby
that wake and hop into the circle; beasts rune moths; chaos each body a different rolled school, each with the magenta
flicker frame.

### 4.10 The three new forms in combination, in the foe's read, and against clutter

- **Combinations (DESIGN "צירופים: נושא ומטען בשלוש הצורות"; 7):** the subject school draws the form's body (the sigil,
  the cord, the bodies); a payload school draws only its contact: the mark's detonation, the cord's bite and snap, the
  orbit body's burst take the payload's secondaries at 40% and its interaction look where the matrix names one (a fire
  sigil detonated by a water Lance is Steam at the point, never a fire burst plus a water burst).
- **Polarity:** a reversed school flips its look as its effect flips (a reversed fire sigil is a cold blue-white char, a
  reversed air orbit's whirls turn inward); the reversed Tether is the Brace (4.8).
- **Copies:** 2-3 darts in a fan (one sigil per target); 2-3 cords from one release, only the main one bright enough
  to hold a foe (copies at 60% energy); 4-5 orbit bodies.
- **The foe's read from 12 m (6.9):** the sigil 0.22 m is 11 px, its beacon 1.0 m is 49 px tall and 5 px wide: the beacon carries the
  read, the sigil the school. A cord is a line 3-5 px wide across the whole view. An orbit body 0.20 m is 10 px, and
  five of them round a caster read as a crown of the school's orbs.
- **Clutter (6.10):** the sigil and beacon are "tail" for the governor (they dim to 50% under clutter, never vanish);
  the cord is "travel"; the orbit's bodies are "release" while forming and "travel" while circling; a mark's
  detonation, a snap and an intercept are "impact". Lights: one per form at most (the dart / the head / the cord's
  middle / the circle's centre), released when the form ends.

---

## 5. Quality variants (DESIGN "כשל הטלה", "Perfect cast")

| Variant | When | Look | Sound |
| --- | --- | --- | --- |
| **Perfect cast** | accuracy above 0.85 (ranked 0.9) | A soft-edged white ring (a shape no school uses: a perfect thin circle with 8 voxel beads on it) blooming 0.2 -> 0.7 m around the orb at its forming frame; a 2-frame value lift (+8 L*) on the orb; for the spell's whole life a 1-voxel white pin-line on the nose of its body. Never a different school colour | cast_perfect_bell, on the orb's forming frame |
| **Crumble** | 0.3 to 0.45 | The orb forms at half size and wobbles; at release 30% of its body breaks off and falls to the floor as desaturated (saturation x0.5) secondaries; the rest travels at half size; its impact plays at half scale | a dull de-tuned fizzle under the release |
| **Mixture** | 0.45 to 0.65 with two close symbols | Two school bodies braided: the core and body of the first, the trail and secondaries of the second; at travel, a helix of two strands, one per school; at impact both signatures 60/40. An *interaction* result (steam, mud...) is not a mixture: it takes its result look (7) | both schools' release layers, the first louder |
| **Backfire** | below 0.3 | At the wand tip: the orb inflates over 3 frames, then pops back over the caster's arm at 25% power: the school's burst aimed at the caster, dark smoke (L* 15) and 2-3 wand voxels chipping off (dark cubes plus a splinter); the caster's camera kicks (6.2) and his hand takes a hit flash | cast_misfire (sputter + knock) |
| **Echo** | a tap with nothing charged | The original glyph appears above the wand for 0.3 s (DESIGN), then the spell at 60% power: 0.8x size, 60% secondaries, no Perfect ring | the release at -4 dB |
| **Copies** (dots) | 1 to 3 copies | Each copy is a full body at 0.8x size, fanned by spell.copy_spread_deg; one release pinpoint, one ring | one release, plus a tick per extra copy |
| **Homing** (sigil R) | locked on | A red lock mark above the target (the foe's warning); the missile's trail curves visibly; a thin seeking tail; no Perfect or crescendo look | cast_lock for the target |
| **Crescendo** (third of a rhythm chain) | +25% | The release ring doubles (two rings, 3 frames apart) and the body is x1.15; the wand's rhythm pulse lights | the school release + a short rhythm chime |
| **Cancel** | middle button | Owned by the trace (polish item 17): grey, crumbles downward | cast_cancel |

---

## 6. Combat feel

### 6.1 Hitstop (DESIGN "היד מרגישה את הקסם": a strong hit stops both bodies for 40-60 ms)

| Impact energy (of the HitEvent, vs cover.strong_hit_J) | Hitstop | Notes |
| --- | --- | --- |
| graze, under 0.25x | 0 | no stop; the hit flash still plays |
| light, 0.25x to 0.6x | 25 ms (1.5 frames) | impl value, below the doc's strong range on purpose |
| solid, 0.6x to 1.0x | 40 ms (2.4 frames) | DESIGN low end |
| heavy, 1.0x to 2.0x, or a broken bone | 50 ms (3 frames) | |
| great, above 2.0x, a sever, a Ward break, a charged great spell | 60 ms (3.6 frames) | DESIGN cap; never longer in play |

- **What freezes:** the two bodies' visible poses and the spell's effect on its peak frame I. Secondaries spawned on
  I freeze too, then release with their full velocity (it reads as a "snap"). The camera shake, the sound and the
  UI keep running.
- **How:** offline (practice, the lab, the academy tests) by `Engine.time_scale` dipping to 0.05 for the hitstop and
  back over 2 frames. **In a networked duel there is no hitstop at all** (Guy, 18 Dec): the hit
  reads through the flash, the camera kick and shake, the sound and the body's own reaction. Offline only (practice,
  the lab, the academy tests, a local duel). Hitstop never delays input and never changes physics.
- **Stacking:** a second hitstop within 150 ms extends the first to its own length, never adds.

### 6.2 Camera: kick and shake

- **Caster's release kick:** pitch up 0.3° (small), 0.5° (medium), 0.8° (great), +0.2° at full charge, over 3 frames,
  recover over 120 ms (ease-out). No roll. Burst and Nova: a push back of 4 cm instead of pitch.
- **Victim:** a directional kick *away from the hit direction*, 0.5° (solid) to 1.5° (great), over 2 frames, recover
  over 180 ms; plus a trauma shake: rotation only (yaw and pitch, roll at most 0.3°), noise at 25 Hz, amplitude
  `trauma^2 x 1.2°`, trauma decays to 0 in 0.25-0.4 s. Never translation larger than 2 cm.
- **Other impacts nearby:** shake falls with distance, 0 beyond 8 m, except great impacts and structure collapses
  (column landing: 0.4° for 0.15 s within 8 m; polish item 19).
- **Never nauseating:** no shake while the camera is frozen for drawing (it would move the glyph under the cursor);
  the total rotation offset is clamped at 2°; a settings slider scales all shake 0-100% (default 70%) and a "reduce
  motion" option sets kicks to 30% and shake to 0.
- **Charging:** DESIGN "השרביט רועד בטעינה": the camera shakes gently (0.05°) while a full charge builds; the wand tip
  shakes strongly (5 mm); the full-charge "click" stops both.

### 6.3 Hit flashes on bodies

- On the hit frame I, the struck region (the voxels within 0.25 m small / 0.35 m medium / 0.5 m great of the contact)
  lifts 55% toward white and desaturates for 2 frames, then tints in the school's colour for 6 frames (fire orange
  rim, ice blue-white, water a dark wet sheen, earth a dust grey, TK a violet edge, air none), then returns.
- The whole body flashes only on a great hit, at 20%.
- The flash never hides the wound: it is drawn under the wound's decal and fades before the wound's own beat.
- Bones breaking add a 1-frame white "crack" glint at the joint (visible through the robe as a short line of light),
  synced with body_bone_crack.

### 6.4 Bodies, reactions and wounds (never hollow)

Wounds go through the existing damage path only (SpellHits -> Fighter.apply_hit; Matter for heat, cold, wet and
charge). The VFX adds the surface look on top of what the voxels already do. A wound always opens onto flesh and
bone, exactly as in Wrecksmith.

| Damage | Sequence on the body | Timing |
| --- | --- | --- |
| **Burn** (fire) | robe voxels darken to char (#140f0d) with an ember edge (orange S voxels along the boundary), then burn away (Breakable.burn_away / Fire.tick), skin chars, flesh shows red (#7a2018 / #a8392c), deeper burns show bone (#e6d9c0); small flames keep licking up from the wound; smoke | the char ring grows over 0.3 s; burning per Fire.tick |
| **Frost** (ice) | a white rime (#c9f6ff) grows over the robe in stepped crystals from the contact; the frozen limb takes a blue-white tint (value +15%, saturation x0.5) and stiffens (joints lock: VoxelPart.frozen_until); glints | rime 0.4 s; thaw over matter.frost_spot_s with drips |
| **Frozen limb shatter** (frost + blunt) | the frozen limb breaks into ice-crusted chunks that show red flesh and white bone inside their faces; a frost cloud; crisp triangles of ice | 7 |
| **Wet** (water) | the robe darkens (value x0.6) with a sheen, hangs heavier (cloth damping up), drips from the hem and sleeves for 3 s; the hat brim drips | dries over 10 s |
| **Cut** (air blade, ice edge) | a thin line opens across the robe, the robe flaps apart, then skin, then red flesh; blood beads as M voxels along the line (or glowing dust) | the line opens over 3 frames |
| **Stab** (ice shard) | the shard stays in the body for 2 s (shaded, its facets catch the light), a small red ring around it; it melts away and leaves the wound | |
| **Crush** (earth, TK) | a dent in the robe, a bruise (#2a1418 to #5a1a1c) spreading 0.2 s, a white crack line where a bone cracked (when the robe opens); the body folds around the hit | |
| **Push** (air, water, TK) | robe flutter along the push, the hat flies on a strong push (Wrecksmith's plate rule), the feet slide with dust | |

Body reactions come from the physics (the voxel wizard is a ragdoll on balanced joints). VFX never fakes a reaction
animation; it only adds the flutter, the dust under the feet and the hat.

### 6.5 Ward (DESIGN "הגנה והתחמקות": a pane of light in front of the camera, durability 100)

- **Look:** a curved pane of square light tiles (M voxels on a 0.1 m grid) covering head, chest and arms from the front;
  pale warm white (#f3ead2) at 25% energy with a brighter 1-voxel frame. It is not a school colour (it is the hand's,
  not a spell's), and it is never a round bubble or a hexagon.
- **Hold:** a slow shimmer: one row of tiles brightens and travels down the pane every 0.8 s (stepped); cast_ward_hum_loop.
- **Impact:** a ripple of tile brightness expands from the hit point at 6 m/s across the pane; the tiles at the hit
  flash the attacking school's colour for 4 frames; the spell's burst flattens on the pane (4.1); cast_ward_crack.
- **Damage:** below 66% durability, white crack lines (stepped, along tile edges) appear from the hit points; below
  33%, cracked tiles flicker and a few drop out (dark gaps).
- **Break:** the pane shatters into its tiles, which fly forward and fall, spinning, for 0.6 s (chunk_ward sounds);
  the hand recoils (physics); hitstop 60 ms; for 2.5 s the empty hand shows faint broken-tile sparks when the button is
  pressed (nothing rises).
- **Regenerating:** the frame redraws tile by tile at the regen rate.
- **Final test** (60 s, DESIGN): the Ward cannot be raised; pressing the button shows the frame flicker grey.
- **The academy's arena ward** (the map bound) is a different object: a huge transparent barrier that shimmers in
  large faint square cells only when someone comes within 2 m or a spell hits it; never confused with a player's Ward.

### 6.6 Deflect (a counter glyph drawn on a held Ward)

- On success: a 3-frame "catch": the incoming spell freezes on the pane (hitstop 40 ms), the Ward's tiles flare in a
  ring around it in the deflecting school's colour, the counter glyph flashes on the pane for 6 frames.
- The spell reverses toward the camera's aim at 70% power: same school body, now with a 1-voxel rim in the deflector's
  school colour so both players read "it is coming back, and who sent it".
- Mana refund: 50% shown as 6 motes flowing from the pane into the wand.
- Sound: a bright snap (ward chunk S grain + the counter school's release layer).

### 6.7 Beam struggle (DESIGN "מאבק קרניים")

- Two beams that meet lock at a **node**: a sphere of both schools' secondaries, 0.4 m, spitting sparks of both, with
  a short-range light of each school on its side.
- Each full mouse circle by a player is a pulse: that player's beam thickens 1.2x for 6 frames and a bright bead runs
  up it to the node; the node moves toward the losing side at the push rate. The winning beam is visibly thicker.
- School pairs change the node: fire vs water = a wall of steam grows at the node and separates the beams (DESIGN);
  fire vs ice = the node drips and steams; earth vs air = a grinding dust ring; TK vs anything = the node is a lens
  that distorts both beams.
- The end: the node bursts toward the loser as the winner's impact at 150%, hitstop 60 ms.

### 6.8 The round end and the replay look

- **The killing blow:** 0.25x slow-motion for 1.2 s from 0.3 s before the impact (presentation only), the world
  desaturated 40% and darkened 15% while magic keeps full colour; hitstop shown at 3x its length.
- **The kill cam** (not built: Guy, 30 Dec, wants no recording that plays by itself; DESIGN "מצלמת ההריגה מראה את הקסם"): from the recorded 30 Hz history, an orbiting camera (30° arc
  over 2 s) around the victim; the killing spell's glyph is drawn again as an overlay above its trail, stroke by
  stroke, at the speed it was drawn; its name in the label's style, small.
- The ragdoll stays; the victim's wand lies where it fell, its tip glow fading over 3 s.
- Then the round card. No damage numbers, ever.

### 6.9 The foe's read from 12 m

The magister camera is 3.4 m behind the wizard, so a foe at the duel distance of 12 m is about 15.4 m from the lens.
At fov 62° on a 900-high screen that is **48.6 px per metre** (58 px/m at 1080p).

| Thing | Minimum size | On screen at 12 m (900p) |
| --- | --- | --- |
| Charged orb (body + glow ring) | 0.22 m + 0.4 m ring | 11 px + 20 px |
| Bolt body (small) | 0.30 m | 15 px |
| Bolt core (any) | 0.12 m | 6 px, the brightest pixels on the foe |
| Release ring (frame 6) | 0.30 m | 15 px |
| Impact school burst (small) | 1.2 m | 58 px |
| Wall | 2.4 x 1.9 m | 117 x 92 px |
| Rune (carved glyph) | 0.8 m | 39 px on the floor (foreshortened) |
| The caster's drawn glyph (trace) | 15% of the foe's screen height (Guy, 18 Dec) | 135 px (about 2.8 m at this range); the foe's presentation scales up to it |

- Silhouette first: at 12 m, each school must be named from the **shape** of its travel body alone in a 0.5 s look
  (tongues, slug, block, twin spiral, shard, lens). The concept board's release row is the reference.
- The wand points to its aim while charged; the orb's light on the caster's face says "something is coming".
- Every foe-view picture is taken from the foe's own magister camera as the game places it (tuning `camera.*`: pivot
  at his head, 3.4 m back along his look, 1.05 m up, 0.3 m to his wand side, pitch -6 deg, fov 62), never from a
  camera at his eyes (fix round 1: that showed every effect about 44% too large).
- The charged orb carries its school's pattern code at orb scale: fire bright and tongued, water's crest bar, earth a
  dark block framed by a 1-voxel seam line on every edge, air only its 3 arms as lines round an empty middle, ice its
  4-point star glint, telekinesis its rim alone (no halo). The fuse is drawn in the school's edge colour under the
  orb's step, so it is a clock, never the shared bright shape (fix round 1).
- Nothing of the caster's own effects covers the foe's view of the incoming threat: the caster's own trail and release
  draw at 60% energy inside a 0.3 m screen-space circle around the crosshair while an enemy missile is on screen.

### 6.10 Clutter and the budget

- **Lights:** at most **6 dynamic lights** in a 1v1 (2 traces + 2 orbs/flashes + 2 impacts; polish list). A new light
  steals the oldest dissipation light; impact lights beat travel lights; the local player's incoming threat beats all.
- **Emitters:** at most 24 live effect emitters; at most 4000 live effect voxels (GPU particles / MultiMesh instances).
- **Decals:** at most 32 live; the oldest fades over 0.5 s when a new one needs a slot.
- **Debris:** the 220-piece cap (duel.loose_pieces_cap) is the Breakables'; effect secondaries are not physical and do
  not count.
- **What dims when many effects overlap** (more than 3 effects' bounding boxes intersect on screen): dissipation tails
  to 50%, ambient embers and glints to 50% spawn rate, decal glow (scorch embers) off, distortion of tails off. Never
  dimmed: incoming spells aimed at the local player, cores, release and impact peak frames, the Ward.
- **Order of draw priority:** incoming threat > Ward > own release > impacts > own travel > tails > decals.

### 6.11 Performance budget per effect (target: two fine-look wizards in the phase perf test, plus these)

| Effect | Live voxels | Draw calls | Lights | Overdraw (additive % of screen at 12 m) | Notes |
| --- | --- | --- | --- | --- | --- |
| Charged orb | 60 | 3 | 1 | 0.5% | |
| Bolt in travel | 300 | 4 | 1 | 1% | trail as one ribbon mesh + one MultiMesh |
| Bolt impact | 600 (first 0.3 s) | 6 | 1 (0.25 s) | 3% peak | |
| Beam | 400 | 5 | 1 (at contact) | 2% | |
| Wall | 800 (fire / water / air) | 6 | 1 | 4% | earth and ice walls are Breakable meshes, 0 effect voxels |
| Rune (waiting) | 40 | 1 | 0 | 0.2% | |
| Steam cloud | 250 | 2 | 0 | 6% (alpha blend, shaded) | |
| Mark (idle on a foe) | 60 | 2 | 0 | 0.3% | sigil + beacon; the dart in travel is a Bolt's |
| Mark detonation | 700 (first 0.3 s) | 7 | 1 (0.25 s) | 3% peak | two rings, shards, the hero burst |
| Tether (pulling) | 350 | 2 | 1 (the cord's middle) | 1.5% | the cord is rebuilt every frame from the physics (one MultiMesh) |
| Orbit (5 bodies circling) | 400 | 7 | 1 | 1% | one MultiMesh per body + one arc ribbon each |

- Low graphics: half the voxels, no distortion (an outline ring instead), one glow radius, decals 16, lights 4. The
  shapes stay the same; only the counts drop. No effect is allowed to turn into a flat blob at low.
- Cache meshes and materials per school; never build a mesh or material per spawn.

---

## 7. Interactions at a glance

An interaction takes its **result's** look, never the first school's (polish item 21). It lives as a Matter state on
the arena or the body, so it can last.

| Interaction | Look | Motion | Duration | Light | Sound | Decal |
| --- | --- | --- | --- | --- | --- | --- |
| **Steam** (fire + water) | White-grey billows: L voxel puffs (#d8e4e8 body, blue-grey shade #8fa3b0 underneath), a thin blue rim at the edges | rises at 0.8 m/s, drifts with the wind (air disperses it instantly), each puff grows x2 over 1.5 s | 4 s, blinds inside (the smoke-bomb rule) | none (it is lit by others) | a 200-400 ms shaped puff + 3-5 droplets (sound_style 5.5) | wet stone |
| **Freeze** (water + ice) | Rime races over everything wet in stepped crystals (one 0.12 m segment per 3 frames); a wet wizard is encased in a crust of ice voxels at the joints; a puddle becomes a glossy sheet with glints | crisp, fast, then still | the freeze per matter.chill_s; thaw with drips | ice light, 0.3 s | freeze grains stepping up, ending in a crisp click | ice sheet (slippery) |
| **Firestorm** (fire + air) | Tongues stretch into spiralling flame ribbons; the cone widens and turns; embers swirl in a vortex | turns at 1.5 turns/s, grows | the spell's | fire light x1.5 | the whoomph with a swish layer | wider scorch |
| **Mud** (water + earth) | Dark glossy brown blobs (#3a2a1a, L* 20) with a wet specular highlight; a sticky puddle decal; feet sink 5 cm visually | heavy, slow, sticky; blobs plop | the puddle: 10 s | none | wet plops (water droplets lowered 1 octave + a soft stone grain) | mud puddle |
| **Flying rock** (earth + TK) | Stones and real debris pulled out of the arena, each with a violet underglow line; a dust trail; impacts as earth | lifted (g = 0) for 0.3 s, then thrown straight | | TK light at the lift | TK grab + earth impact | earth's |
| **Frozen limb shatter** (frozen + blunt) | The frozen limb breaks into ice-crusted chunks showing red flesh and white bone in their faces; crisp ice triangles; a frost glitter cloud | sharp burst, chunks fall | | a 2-frame white flash | ice shatter + body_bone_crack + chunk_flesh | blood and ice chips on the floor |
| Magma (earth + fire) | Black crust voxels over a bright orange flow; crust cracks open in steps | slow flow | 8 s | fire light, low | low bubbling pops | burnt rock |
| Electrified water (water + lightning) | Jagged white-yellow polylines crawl over the puddle's surface every 2 frames | strobe | 2 s | flicker | crackle | none |
| Blizzard (ice + air) | Horizontal streaks of S ice voxels + a white haze that lowers visibility | fast sideways | the spell's | none | ice grains in a gust | frost |

---

## 8. Building it

### 8.1 Data

- **data/vfx.json** (new), the same shape as data/tuning.json: every value `{value, doc}` (doc = the DESIGN section or
  this bible's section) or `{value, impl: true}`. Keys by school and form, for example:
  `vfx.school.fire.palette` (core, body, edge, accent, light hex), `vfx.school.fire.ladder_L` (84),
  `vfx.school.fire.light` (energy, range, flicker_hz), `vfx.school.fire.motion` (gravity, flicker_hz, step_hz),
  `vfx.form.bolt.frames` (release, impact, dissipation), `vfx.size.radius_mult`, `vfx.charge.radius_exp` (reads
  spell.charge_radius_exp, never duplicates it), `vfx.hitstop.ms_by_class`, `vfx.camera.kick_deg`,
  `vfx.budget.lights_max`, `vfx.budget.voxels_max`, `vfx.budget.decals_max`.
- A suite (tests/test_vfx_data.gd) checks: every MVP school has every layer; every ladder target is within the 2.3
  gate; no value is missing its doc; budgets add up.

### 8.2 Files (new, so they merge cleanly with the work that owns casting and maps)

- `scripts/ordan/vfx/` - `vfx_style.gd` (reads data/vfx.json), `vfx_voxels.gd` (a pooled MultiMesh emitter of
  effect cubes with per-instance colour, energy, size; the one primitive for secondaries), `charge_orb.gd`,
  `release_fx.gd`, `bolt_fx.gd`, `impact_fx.gd`, `beam_fx.gd`, `wall_fx.gd`, `rune_fx.gd`, `ward_fx.gd`,
  `hit_flash.gd`, `hitstop.gd`, `camera_kick.gd`, `decal_pool.gd`, `light_pool.gd` (the 6-light budget),
  `fx_director.gd` (priority, clutter dimming, budgets).
- The three new forms (4.7-4.9): `mark_fx.gd`, `tether_fx.gd`, `orbit_fx.gd` (created lazily by `spell_fx.gd` for the
  forms `mark`, `tether`, `orbit`), their numbers in `data/vfx_new_forms.json` (read by `nf_data.gd`; the gameplay
  numbers mirror DESIGN "שלוש צורות חדשות" and say so), the lab `tests/vfx_new_forms.gd` (`VFX_SCENE=mark_matrix |
  tether_matrix | orbit_matrix | nf_reel`, `ONLY=`), its suite `tests/data/test_vfx_new_forms.gd`.
  The lab's tether pull is a spring constraint on real bodies (the dummy's torso, a RigidBody crate) with impulses;
  the pillar is a Breakable column. The game's own pull belongs to the gameplay work; the effect only reads tension.
- `art/shaders/vfx/` - `fx_emissive_voxel.gdshader` (energy-faded per C1, quantised flicker), `fx_matter_voxel.gdshader`
  (shaded, bevel), `fx_ribbon.gdshader` (trails and beams, stepped scroll), `fx_distort.gdshader` (air ring/tube and
  TK lens; bounded mesh), `fx_decal_*.gdshader` (scorch, wet, rime, cracks, dent).
- `tests/vfx_lab.gd` - the VFX lab probe: `SCHOOL=`, `FORM=`, `BEAT=`, `SIZE=`, `CHARGE=`, `QUALITY=`, `SURFACE=stone|wood|body|ward`,
  `CAM=caster|foe12|side`, `SLOWMO=0.25` (Engine.time_scale for frame detail), `LOWGFX=1`, `CVD=1` (writes the
  ladder measurement from the render, as tools/vfx_concept_boards.py does from paintings).
- Not touched by this work: courtyard.gd, maps, caster_input.gd, wand_trace.gd, cast_flash.gd, spell_label.gd.
  P3-2 wires the real spells to these effects; the effects polish pass later replaces cast_flash's release with
  `release_fx.gd`.

### 8.3 What P3-2 wires

- On release (the charged orb's forming frame): `charge_orb.gd` at the wand tip; on fire: `release_fx.gd` then the
  form's effect riding the missile / beam / wall / rune node.
- On every HitEvent: `impact_fx.gd` with the school, form, size, charge, surface (from the collider: Breakable kind,
  Fighter part, Ward) and the energy class; `hitstop.gd` and `camera_kick.gd` from the same event; `hit_flash.gd` on
  Fighters.
- On Matter state changes (wet, burning, frozen, steam): the interaction looks of section 7.

### 8.4 Sound: what exists and the gaps

The sound beat of every picture is named in 2.1 and in the tables above. Existing files (branch sound/sfx-voxel,
art/audio/sfx, read-only for this work) and what each beat should use; the gaps are listed, not invented: they go to
the sound work (CC0 / own synthesis / ElevenLabs on the paid plan, per CLAUDE.md), processed per sound_style.md.

| Beat | Existing file(s) | Gap |
| --- | --- | --- |
| Orb forms (the "seat") | cast_lock_1-3 (a seat clicking into place) as a stand-in | a per-school charge *hum loop* (6 loops: fire breath, water gurgle, earth grind, air whistle, ice ring, TK phasing hum) and a fuse tick (1.0-1.5 s) |
| Release | cast_placeholder_cast_1-2 (to be replaced: too long, too whoosh) | per-school release (6 x 3 takes), sound_style 5.1 "School casts" |
| Travel | none | per-school short travel layer (fire breathing, water slosh, earth tumble ticks, air swish, ice whine-free shimmer, TK hum) |
| Impact | cast_placeholder_impact_1-2; chunk_stone/marble/wood/ice/flesh/bone_s/m/l; body_flesh_hit, body_bone_crack, body_cut, body_stab, body_sever | per-school impact layer (6 x 3); the material chunks exist |
| Perfect / crumble / backfire | cast_perfect_bell_1-2; cast_misfire_1-3 | crumble fizzle (a de-tuned misfire variant) |
| Ward | cast_ward_hum_loop, cast_ward_crack_1-3, chunk_ward_s/m/l | deflect snap; Ward break (can be built from chunk_ward_l) |
| Beam | none | 6 beam loops + start/stop; beam-struggle node loop |
| Wall / Rune | world_column_crack/crash/groan, world_rubble (earth wall break) | wall rise (per school), rune carve, rune trigger |
| Interactions | world_wood_burn_loop (burning) | steam puff, freeze, mud plops, magma, firestorm |
| Hitstop / camera | none needed (the impact carries it) | |
| Mark | cast_lock_1-3 for the stamp as a stand-in | mark stamp (a seal pressed: soft thud and a rising tone), mark idle hum (quiet, per school), mark detonate (the school's impact plus a bright double crack), mark clear (an unravelling tick-tick) |
| Tether | the bite uses the school's impact | tether shoot (a cord paying out), latch (a clamp), reel loop (creak per school), strain (a rising creak), snap (a whip crack) |
| Orbit | the release uses the school's release | orbit form (motes spiralling in), circle loop (a soft per-school hum), intercept (the school's impact, short), expire (per school) |

### 8.5 The critic's checklist for this bible (in addition to effects_bar.md)

- [ ] The six schools are named 6/6 from greyscale crops of release and impact at 12 m.
- [ ] The rendered ladder passes 2.3 (the lab's `CVD=1` report).
- [ ] Release frame N is the brightest frame at the wand; impact frame I is the brightest frame of the impact; both
      have their sound within 1 frame.
- [ ] No body clips to white; at most 5% of the effect's pixels above L* 95 outside N and I.
- [ ] No round particles, no uniform sizes, no flat camera-facing cards seen edge-on.
- [ ] Dust is darker than the moonlit stone; smoke is shaded.
- [ ] Every wound on a body shows flesh (and bone where deep) and matches 6.4.
- [ ] Hitstop by class (6.1), never over 60 ms; camera rules (6.2), never translation over 2 cm.
- [ ] Lights at most 6; voxels, emitters, decals within 6.10; the perf test holds; low graphics keeps the shapes.
- [ ] The auto-fired orb looks the same as a clicked one.

---

## 9. Concept boards and the measured ladder

Painted by `python3 tools/vfx_concept_boards.py <screens dir> <out dir>` over real frames
(screens/stage1_wizard_closeup.png); `--measure` prints the ladder only. Seeded; the same inputs give the same pixels.
The committed copies live in screens/ (vfx_concept_bolts.png, vfx_concept_cvd.png, vfx_concept_ladder.json).

- **vfx_concept_bolts.png** - the six MVP Bolts in four rows: charged at the wand tip (with the fuse ring 70% closed),
  release (frame N + 6), impact on stone (peak + 2), impact on a wizard (peak + 2: hit flash, the robe opening onto
  flesh and bone).
- **vfx_concept_cvd.png** - the release and stone rows through normal, deutan, protan, tritan and greyscale; the
  ladder (body swatch vs rendered median); the closest pair per mode; the pattern key; the layer swatches per mode.
- **vfx_concept_ladder.json** - the numbers.

What the boards showed, and what this bible changed because of it:

- The first paint had every body glowing near white (fire 89, ice 86, water 66 rendered L*); the ladder only held
  once emission per school was tuned down and the dark schools were made of shaded matter. Hence 1.3 and the "never
  clips to white" rule.
- Water's release is the weakest read in greyscale (a dark slug on a dark floor). Its crest had to be raised to L* 85+
  and kept on the leading edge. Earth's release is the second weakest; its seams carry it. Hence the 8% bright accent
  rule for dark schools (1.3). These two are the first things the lab must verify in engine renders at 12 m.
- Air and ice are the closest pair in every vision mode (rendered ΔE 10.2-18.0); they separate by pattern (lines vs
  facets) and by 8.4 L*. Telekinesis and water were the closest swatch pair in protan with the first palette (12.1);
  darkening water's body and keeping telekinesis's dark lens heart moved them to 25.2.
- The boards are paintings, not renders: their glow, light and refraction are approximations. The gate numbers must
  be re-measured on engine renders in the lab before any school's look is signed off.

## 10. Guy's decisions (18 Dec 2026; these were the open questions)

1. **Rune visibility: at every range.** A waiting rune is visible to the foe at any distance: readable within 8 m,
   faint beyond, never hidden (4.5).
2. **Ward colour: neutral warm white, chosen by the lead at Guy's request.** The Ward stays #f3ead2 with its brighter
   frame (6.5). It never takes the last school's colour: a violet Ward would read as a telekinesis spell and a blue one
   as water, and the Ward is the hand's, not a spell's. Only the tiles at a hit flash the attacker's colour (4 frames).
3. **Hitstop in online duels: none.** Networked duels have no hitstop, not even presentation-only (6.1). Offline modes
   keep it.
4. **Glowing dust colours, chosen by the lead at Guy's request.** With the blood toggle off, a wound sheds fine dust
   motes in the colour of the school that made it, at 40% energy, the accent where the school has one (water's crest
   #bfe4ff, earth's seam gold, ice's glint, fire's ember orange, air's pale line, telekinesis violet). A wound with no
   school (a fall, debris, a crush, a trap's raw stone) sheds the Ward's warm white #f3ead2 at 30%. Wounds, stumps and
   cut faces keep their shapes and their inner layers (never hollow); only the colours change, and the dust variant
   still passes the 2.3 gate.
5. **The foe's read of a drawn glyph: at least 15% of the screen height** (Guy chose the lead's recommendation). From
   the foe's own magister camera at the 12 m duel distance a drawn glyph must cover at least 15% of his screen height
   (135 px at 900p, 162 px at 1080p; about 2.8 m at 48.6 px/m), drawn as the caster's trace in the school's colour.
   The world glyph stays as drawn for the caster; only the foe's presentation of it scales up to the 15% floor, so the
   recognizer, the mana and the physics never change.
