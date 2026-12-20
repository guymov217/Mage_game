# Spell look audit (20 Dec 2026)

Guy's order (CLAUDE.md "RUNES AND SPELLS LOOK RICH"): "invest more in the visuals of the runes and the spells; the runes'
floor mark, for example, is too simple". This is an honest pass over how EVERY spell looks today, to find what is too
simple: single flat shapes, plain rings, blobs, thin lines, recoloured copies, weak impacts, effects that read as UI.
It judges, it fixes nothing. One auditor (not the independent critic panel of docs/style/effects_bar.md): the scores are
a ranking for the fix work, and every fix still goes through the critics.

Contact sheets: shots/spell_look_audit.png (all forms, one page) and shots/spell_look_audit/<form>.jpg (full size: in_play, rune, bolt, burst, beam, nova, wall), built by tools/spell_look_audit_sheet.py.

## 1. What a player sees is not what the lab shows

There are THREE looks for spells in the build, and only the worst one is on screen in play:

| Where | Who draws it | What it is | In play? |
| --- | --- | --- | --- |
| The VFX lab (tests/vfx_*.gd) | VfxDirector -> SpellFx + BoltFx/BurstFx/BeamFx/WallFx/NovaFx/RuneFx | the bible's look, built and critic-passed per form | **no**: nothing outside tests/ calls VfxDirector.play or NovaFx.play (P3-2 never wired it) |
| The trials (the playable mode) | scripts/creatures/creature_spells.gd (`_missile_art`, `_sigil`, `_box`, `director.flash`) | placeholder boxes: a lit cube with 9 sticks for every bolt, 7 sparks for a burst, two stretched boxes for a beam, a 16-dash ring with 4 ticks for rune / nova / imbue | **yes** |
| A duel rune (RuneTrap) | scripts/spells/rune_trap.gd `_make_placeholder` (over its RuneFx where one exists) | a thin school-coloured ring of 48 boxes and 3 crossed bars (a 6-spoke asterisk); the blades get only this | yes (runes film, duel) |

So the rune floor mark Guy called too simple is literally a reticle: in the trials a thin ring with four inward ticks
(it reads as a crosshair), in a duel a thin ring with an asterisk. Both are the same shape for all seven schools, only
recoloured. Upgrading the lab looks below will not change the game until the VFX toolkit is wired into play (section 5, step 1).

## 2. How it was judged

- Renders (Godot 4.7.2, lavapipe, 30 fps fixed, stills from each lab's capture viewport at 960x540, SLOWMO 0.5):
  tests/vfx_bolts.gd look, tests/vfx_burst.gd burst_matrix, tests/vfx_beam.gd matrix (with the foe's 12 m view),
  tests/vfx_nova.gd matrix, tests/vfx_wall.gd wall_matrix (one school per run: the lab crashes in the renderer when it
  respawns its dummy for the second moment), tests/vfx_rune.gd rune_matrix, the runes film (tests/runes_film.gd) for the
  duel rune, and two new drawing-only probes: tests/spell_look_trial.gd (a real wizard in the alchemy toad's trial draws
  every school x form through StrokeSynth -> Caster -> the trial executor) and tests/spell_look_staged.gd (the same
  executor art and RuneTrap's glyph, built by their own functions, stood on the lab stage; the trial room is too heavy
  for the shared machine: the trial probe and part of the staged one were stopped by the out-of-memory killer, so the
  in-play rows hold the schools that finished).
- Each (school x form) is scored 1-5 on four axes:
  **Rich** (layers, matter, motion: 1 = one flat shape), **Read** (in 0.5 s at the duel distance and from the foe),
  **Unique** (told apart from the other schools by shape and motion, not hue), **Punch** (the release and impact beats).
  The overall is their mean. Anything under 3 is "too simple" in Guy's words.

## 3. Ranked table, worst first

Scores: Rich / Read / Unique / Punch = overall. "Lab" = the VFX toolkit look (not in play yet); "Play" = what the player
sees today.

| # | Spell (where) | Scores | What is wrong | Upgrade |
| --- | --- | --- | --- | --- |
| 1 | **Mark, Tether, Orbit, every school (Play)** | 1/1/1/1 = **1.0** | The recognizer reads them and the grammar pays for them, but the trial executor has no branch for them: nothing appears in the world (only the name label). | Executors + looks per DESIGN: Mark = the school's sigil branded on the struck part (a 3-band voxel seal that sinks into the robe, a slow pulse, a x2 detonation flash); Tether = a cord of the school's matter with sag and tension shimmer (fire ember chain, water braided jet, stone links, air open twisting streaks, ice crystal links, violet bead lens chain), snapping into its links; Orbit = 3-5 half-size bolt bodies circling at chest height with short trails, each flaring as it intercepts. |
| 2 | **Raise, Imbue, Mark, Tether, Orbit (Lab)** | 1/1/1/1 = **1.0** | No form FX at all: SpellFx._frame falls through to the bolt path, so each would render as a Bolt. | RaiseFx (bible 4.6: the school's ground disc 0.3 s, then the pillar/golem rises one voxel row a frame with a dust skirt), ImbueFx (the glyph collapses into the wand/body, a 1-voxel school rim and the school's idle, small), and MarkFx/TetherFx/OrbitFx as above, each with a lab row and a critic pass. |
| 3 | **Rune floor mark, all 7 schools (Play: trial `_sigil`, duel RuneTrap glyph)** | 1/2/1/1 = **1.25** | A thin ring of dashes with 4 inward ticks (trial) or a thin ring of 48 boxes with a 6-spoke asterisk (duel), identical for every school, only recoloured. From the side it is a thin ellipse; it reads as a targeting reticle, not magic in stone. No carve, no relief, no idle life beyond a pulse. Air's is unlit and nearly vanishes from the foe at 7 m (against the 18 Dec "visible at every range" decision); the blades' pale #fff096 ring reads as a thin white ellipse, close to the Ward's reserved #f3ead2. | The carved, layered sigil of CLAUDE.md, per school (design: docs/style/rune_sigils.md, named by CLAUDE.md, not written yet): an outer band with its own stepped micro-script, two inner rings, the school's own geometry in the middle (fire: flame-tongue serrations round the M; water: crest scallops and a wet dark well; earth: interlocking square blocks raised in relief; air: three OPEN broken arcs, never a ring; ice: a hex of facets with star points; telekinesis: a closed lens with a dark warped heart; blades: a serrated tooth ring), cut one voxel into the floor with a lit groove and a raised chipped lip, its own idle motion, a build-up on the carve, a crescendo on trigger and a scar after. Replace both placeholders with it. |
| 4 | **Blades, every form (Lab and Play)** | 1/2/1/1 = **1.25** | The toolkit has no blades entry (data/vfx.json mvp_schools has six; rune_fx.gd and vfx_beam.json carry TODO(blades)). In play the blades bolt is the generic lit cube with sticks in pale yellow; the blades rune is RuneTrap's ring plus a placeholder ring of 14 pale slabs. | A blades language: thin S-voxel slats of blued steel with a single white edge line (shaded matter, an emissive edge only), spin and scything arcs, glints that hang 2 frames, cuts that leave a hairline. Bolt = a spinning crescent of 3 slats; Burst = a fan of 5-7 skimming blades; Beam = a stream of edge flickers; Wall = a turning hedge of upright blades; Rune = the serrated ring below; palette in vfx.json and the 2.3 gate. |
| 5 | **Burst, every school (Play)** | 1/2/1/1 = **1.25** | `director.flash` at 7 points of the cone: seven sparks in the school colour; no cone, no matter, no shape language. | Play BurstFx (the lab cone) through the VfxDirector in the trial executor. |
| 6 | **Nova / Imbue field, every school (Play)** | 1/2/1/1 = **1.25** | The same `_sigil` ring as the rune, static under the caster: a nova reads as a floor decal, not a wave. | Play NovaFx (the expanding wave) and an ImbueFx; never the rune's mark. |
| 7 | **Beam, every school (Play)** | 1/3/1/1 = **1.5** | Two stretched boxes (a lit core and a 34% translucent sheath) recoloured per school. | Play BeamFx (lab) in the trial executor. |
| 8 | **Wall, curtain schools fire/water/air/telekinesis (Play)** | 1/3/1/1 = **1.5** | A row of translucent coloured bars with lit caps (a fence of glass sticks) for all four. Earth and ice use the real sp_wall_stone / sp_wall_ice Breakables (fine). | Play WallFx for the curtain schools. |
| 9 | **Telekinesis Nova (Lab)** | 1/2/1/2 = **1.5** | The wave is one thin WHITE ellipse ring on the floor: no violet, no lens, no warp; the plainest shape in the whole set. | A thick violet lens band (3-4 voxels) with a darkened refraction wake inside, two ripples following at a constant 3 m/s, floor pebbles lifted at the front and hanging behind; bright violet rim only (never white). |
| 10 | **Earth Beam (Lab)** | 1/1/2/2 = **1.5** | A sparse dotted line of small grit: from the foe at 12 m it is nearly invisible (the foe tile shows a few specks). | A dense pebble stream (M and L voxels, 90-degree stepped tumble) around a seam-gold core line (emissive every third voxel, L* 85, bible 1.3), a grinding dust cone and stone sparks at the contact. |
| 11 | **Rune wait mark, every school (Lab: RuneFx)** | 2/2/2/1 = **1.75** | The waiting glyph is a 1-cell-wide dotted line of the school glyph (0.8 m) on flat stone: no band, no relief, the carve chips lie on it like litter; water's is nearly invisible at 5 m, air's pale spiral reads like ice's pale triangle. | As item 3 (the carved sigil), with RuneFx's carve, breathing and trigger kept; line 2 cells wide in the dark schools' accent (water crest, earth seam) at L* 85. |
| 12 | **Air Nova (Lab)** | 2/2/2/1 = **1.75** | A closed dashed ellipse with tick marks: a closed ring, against CLAUDE.md (air is open shapes only) and too close to the telekinesis ring. | Three open spiral arms (gaps of at least 25%) running out along the floor, dust and grit swept into a heap at their tips, streaks bent outward; no closed outline anywhere. |
| 13 | **Earth Nova (Lab)** | 2/1/2/2 = **1.75** | A dark ring of grit on dark stone: it does not separate from the floor (no seam light), no heave. | A wave of floor slabs that heave one voxel row as the front passes (the floor's own stone), seams glowing gold between them, a dust skirt; the front's crest lit. |
| 14 | **Water Burst (Lab)** | 2/2/2/1 = **1.75** | A flat blue wedge outlined in white (a chevron) with a few drops. | A thick sheet that tears into falling drops at 60% of its length (bible 4.2), a white crest on its leading edge only, spray. |
| 15 | **Bolt, every school (Play)** | 2/3/1/2 = **2.0** | One lit cube with 9 thin sticks behind it (telekinesis: the rune's ring sigil on its side); every school the same object recoloured; air has the same sticks unlit. Impact: one spark and 2-4 coloured cubes. | Play the lab's bolts (BoltFx / SolidPieces bodies) in the trial executor. |
| 16 | Water Wall (Lab) | 2/2/3/1 = 2.0 | A dark noisy blue curtain; by the "damaged" beat it is gone and the break tile is empty: no wash, no puddle, the end pops. | The foam lip and falling bands of bible 4.4, a splash skirt at the base, and a break that collapses into the 1 m wash and a puddle (never an empty frame). |
| 17 | Earth Burst (Lab) | 2/2/2/2 = 2.0 | A glowing hollow cube frame and two soft white puff blobs: reads as a selection box. | 3-6 L chunks skidding along the floor and grit (bible 4.2), shaded dust (cubes, never a soft round puff). |
| 18 | Air Burst (Lab) | 2/2/2/2 = 2.0 | Dashed closed ellipses (the bible's "3 stacked rings" contradicts the newer CLAUDE.md rule). | Three open arcs that turn as they open, streaks and dust; fix bible 4.2 to say open arcs. |
| 19 | Air Beam (Lab) | 2/2/2/2 = 2.0 | A thin dashed line and a soft white puff at the contact. | A refraction tube with two turning ribbons and dust stripping off at the contact (no puff ball). |
| 20 | Ice Nova (Lab) | 2/2/2/2 = 2.0 | Sparse cyan dots on the floor; only the fade (frost) reads. | A frost front of crisp shards rising in a crown and stepping out. |
| 21 | Ice Beam (Lab) | 2/2/3/2 = 2.25 | A thin cyan laser line; the frost crawl at the contact is small. | Facet segments 0.1 m with dark edge lines and glints along the beam, frost that creeps out over the contact. |
| 22 | Earth Bolt (Lab) | 2/3/2/2 = 2.25 | The charged orb is a hollow wireframe cube (a UI box); in flight a banded crate; on stone no visible impact. | A rough stone of 3-4 stacked blocks with seams, 90-degree tumble, a chip burst and dust on impact. |
| 23 | Air Wall (Lab) | 2/2/3/2 = 2.25 | Sparse vertical dashes, reads as rain. | Denser streaks with refraction, dust hanging in it, a visible deflect. |
| 24 | Water Nova (Lab) | 2/3/2/2 = 2.25 | A dotted white-blue ring. | A low wave that breaks and splashes outward, leaving a wet sheen. |
| 25 | Water Rune burst (Lab) | 2/3/3/2 = 2.5 | The geyser is a solid dark-blue cylinder with lighter squares: a blocky pillar, no crest, no spray crown. | A jet that narrows at the top, a white foam crown that tears into drops falling back, a splash ring on the floor. |
| 26 | Water Bolt (Lab) | 2/3/3/2 = 2.5 | A dark capsule with a flat white cap and a long straight dashed line; the stone impact is a small white dot. | A sloshing slug (its silhouette wobbles), a crest and foam only on the nose, a splash sheet on impact (bible 4.1). |
| 27 | Ice Burst (Lab) | 2/3/3/2 = 2.5 | Flat teal bands; the shards are small. | 5-9 large faceted shards with dark edges and a frost fan decal. |
| 28 | Telekinesis Wall (Lab) | 3/3/3/2 = 2.75 | A violet rectangular frame with a circle inside: a picture frame / HUD window. | Keep the warp, lose the clean rectangle: a frame of hanging pebbles and violet rim beads, an irregular lens pane. |
| 29 | Fire Rune burst (Lab) | 3/4/3/3 = 3.25 | Straight vertical glowing sticks with blown-out white cubes at their bases (candles). | Tongues that taper, lean and curl, white only at one core, dark smoke over them. |
| 30 | Fire Burst / Fire Wall / Fire Nova (Lab) | 3/4/4/3 = 3.5 | Readable but flat: a horizontal pancake of flame (burst), a single-plane picket (wall). | Give the fan and the wall depth (two or three staggered layers) and rising embers. |
| - | Air and telekinesis bolts, telekinesis burst, earth and ice walls, ice / earth / air / telekinesis rune bursts (Lab) | 3.25-4.0 | Rich enough; the shared defect below remains. | - |
| - | Nova aura (Lab) | not judged | Every aura tile of the nova matrix is an empty dark frame: the lab's aura camera misses the robe. | Fix the lab's aura capture, then audit. |

## 4. Defects across forms

- **Soft round white puff blobs** after air, telekinesis, earth and ice impacts (bolt "stone +0.5 s" and "wound" tiles, beam
  contacts, earth burst): exactly the "muddy additive blob" effects_bar.md forbids. Replace with shaded dust cubes
  (bible 1.2) or the school's own secondaries.
- **Plain rings everywhere**: trial sigil, RuneTrap glyph, the six nova waves, the beam's TK rings, the air burst. A ring is
  the cheapest shape and reads as UI; keep closed rings for telekinesis only, and even there give them matter (pebbles,
  lens wake).
- **Recoloured copies**: every in-play form is one shape recoloured seven ways; Unique scores of 1 across the play rows.
- **Thin lines at 12 m**: the earth, ice and air beams and the water and ice bolt trails are 1-2 px from the foe.
- **Bible contradictions**: bible 4.2 (air burst = "3 stacked expanding rings") and 4.6 (nova = "a ring") predate the air
  rule and the "never a plain ring" rule; update them with the fixes.

## 5. Order of work suggested

1. Wire the VfxDirector into play (the trial executor and the duel), so the lab looks are what players see.
2. The carved rune sigil (items 3 and 11), in RuneFx and replacing both placeholders.
3. FX for Raise, Imbue, Mark, Tether, Orbit (items 1-2) and the blades language (item 4).
4. The lab's weakest: telekinesis/air/earth nova, earth beam, water wall/burst, earth/air burst, water geyser.
5. The cross-form defects (puffs, rings, thin lines) and the bible text.

## 6. Step 1 done: the toolkit is wired into play (20 Dec)

One presentation path, scripts/ordan/vfx/spell_presenter.gd (SpellPresenter): every executor asks it for the form's look
and the scene's VfxDirector plays it, with the director's budgets (light pool, decal pool, ClutterGovernor).

| Executor | Mode | What plays |
| --- | --- | --- |
| The trials (scripts/creatures/creature_spells.gd) | draw-only: the executor owns the blow and the contact (creatures are traced cell by cell) | Bolt: SpellFx riding the live shot (`ride`), `strike()` at the sweep's contact (body, cover, floor, pool), `graze()` on a bounce, `spent()` out of range. Burst: BurstFx's cone, its strikes where the cone really landed. Beam: BeamFx on the executor's own sweep. Wall: WallFx curtains (fire, water, air, telekinesis); earth and ice stay the executor's Breakable panels. Nova: NovaFx's wave, then the school's aura while the field pulses. Rune: RuneFx, tripped by the field. Backfire: SpellFx's backfire at the wand. |
| The duel (scripts/spells/duel_spells.gd, attached by main.gd and AcademySession) | physical: the effect IS the spell (docs/tech/spell_physics.md) | Bolt: SpellFx's live SolidPieces / EnergyBody piece. Burst and Nova: area blows through HitQueue (Knockback throws from the centre). Beam: SpellPhysics.beam_contact / beam_window. Wall: WallFx media and Breakables. Rune: RuneTrap carves the mechanic, RuneFx is its look. |

Removed from play: `_missile_art` (the lit cube with sticks), `_sigil` (the ring with ticks), the 7-spark burst flash, the
two-box beam, the glass-stick fence. Still in play and owned elsewhere: RuneTrap's lit glyph over the RuneFx (the
visible-at-every-range mark until vfx/rune-sigils' carved sigil replaces it), creature behaviour flashes (beasts/bestiary).

Schools with no look of their own are drawn as the nearest launch school's matter (data/vfx.json vfx.play.stand_in): the
blades as ice shards until the blades language lands (TODO(blades group)), every academy school by its physics class.
Forms with no FX (Raise, Imbue, Mark, Tether, Orbit) go through `SpellPresenter.form_hooks[form]` (TODO(new-forms VFX
work)); until then Imbue wears the school's aura (NovaFx aura) and Raise is its Breakable pillar.

Gate: tests/test_spell_look_wired.gd (every school x form drawn in the trials and in the duel plays its form's FX and
frees it; the bolt's impact at the contact with one blow; the hooks; determinism). Film: tests/spell_look_wired_film.gd
(the lab stage, both views, every cast through DuelSpells).
