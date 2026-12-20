<!-- Ordan handover, part 9. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 9. Glossary

Terms as this project uses them. "§" points into Part 1 unless another part is named.

**People and process**

- **Guy.** The owner. He writes in Hebrew and decides design, name, price, Steam and licences.
- **The lead.** The orchestrating session. It writes CLAUDE.md rules, owns contracts, GATE.min and gate.sh, integrates and promotes. **Now that is you.**
- **Workflow / journal.** Claude's scripted pipelines and their run logs (Part 8). They exist only on Claude's machine.
- **Critic / verifier.** An independent judge who did not build the work. The verifier measures by running code and probes. The critic judges rendered frames (or sound). Output: `{pass, summary, issues}` (Part 8).
- **Panel.** The three effect critics: READ, MOTION/TIMING and CRAFT/MATERIAL (§7).
- **Deliverable.** An mp4 plus a labelled contact sheet png (sometimes stills) that Guy sees. It is rendered by a probe and not stored in git.
- **"Stage 2" (Guy, 20 Dec).** Stage 2 of the lead's 5-stage estimate (Part 7.1.2): the duel core vs a bot. It is NOT DESIGN phase 2, which was casting and is already on main.
- **Phase / step.** DESIGN's phases 0-9 ("שלבים") and build-order steps 1-12 (§1.14).

**Branches and tests**

- **Integration branch.** `integration/YYYY-MM-DD-x`, cut from main. Every active branch is merged into it, gated, played and critiqued (Part 3A).
- **Promotion.** Merging one finished, critic-passed, integration-green branch into `main`, in Guy's order (Part 2.5).
- **Gate.** `tools/gate.sh`, which runs the physics suites listed in `tests/GATE.txt` headless at `--fixed-fps 120`. **GATE.min** is the minimum ok count, measured on that branch (§5.4). A **chunk** is one Godot process of the gate; on small machines a chunk holds ≤ 8 suites.
- **Pure suites.** Logic tests without physics (`tests/casting`, `tests/data`, `tests/destruction`), run by `tests/run_suites.gd`. They extend `OrdanTest`.
- **Probe.** A scene script under `tests/` (not in the gate) run with `-- --probe <name>`. Probes make shots, films and audits and are configured by env vars.
- **Lab.** The VFX lab stage (`vfx_lab` and the per-form labs), a neutral stage for judging effects. Final deliverables must be shot in a real map.
- **HOOK (Rn).** A minimal, default-off edit in a file another package owns, named after the plan's request Rn (duel plan R1-R9).
- **Contracts.** `scripts/contracts/`: `stroke.gd`, `recognition_result.gd`, `spell_spec.gd`, `hit_event.gd`, `net_msg.gd`, `tuning.gd`. Pending contract asks: `NetMsg.LOOK` (title/maker); a `HitEvent.push` field and contact fields (spell physics / knockback).
- **Tuning.** `data/tuning.json` holds `{value, doc, impl?}`, read with `Tuning.f("key")`. `impl: true` marks a number chosen while building, not taken from DESIGN.

**Casting**

- **Stroke.** One continuous mouse drawing with the wand hand's button held. It splits into **symbol** (what), **ending** (how it leaves: the last 20%) and **motion quality** (size, speed, accuracy, orientation, end hold, loops, dots) (§1.4).
- **Glyph.**
  - The drawn symbol of a school, with its template in `data/glyphs.json`. Examples: fire M, water wave, earth square, air spiral, ice triangle, telekinesis C, blades cut-and-barb.
  - Also the lit symbol shown in a rune trap.
  - **Glyph read:** a foe must recognise the glyph at 15% of his screen (Guy, 18 Dec).
- **$Q recognizer.** The point-cloud recognizer plus feature extraction in GDScript, not a neural net. **RecognitionResult** is its output; the **grammar** turns it into a **SpellSpec**.
- **Grammar.** Subject (first symbol: the body and how it moves) + optional payload (second symbol: what happens on contact) + verb (the form) + adverbs (motion) (§1.5).
- **School.** A kind of magic, one per symbol.
  - 27 on main; 28 on branches with **blades**.
  - 17 launch schools in families: elements, forces, mind, life & death, meta.
  - 11 academy schools (unlocked from chapter 5).
  - **MVP schools:** fire, water, earth, air, ice, telekinesis, plus blades on branches.
  - The **21 non-MVP schools** are listed in Part 4 §5.
- **Element.** The physical property behind a school (hot gas, liquid, heavy solid, pressurised gas, cold solid, ...). Interactions come from elements: steam, mud, magma, freeze, blizzard, firestorm, thrown rubble, shatter (§1.5).
- **Combination / matrix.** All 28 × 28 = 784 ordered subject × payload pairs in `data/interactions.json`, each with a unique hook. **Rule 11** governs cost (Part 7.10).
- **Form (= ending).** How the spell leaves:
  - **Burst:** no ending; a short cone; instant.
  - **Bolt:** a straight flick; a physical missile.
  - **Beam:** hold; at most 3 s; follows at ≤ 120°/s.
  - **Wall:** a wide horizontal line; a barrier.
  - **Nova:** close a circle; a wave or aura.
  - **Rune:** stab down; a trap carved at the crosshair.
  - **Raise:** sharp upward; structures and summons.
  - **Imbue:** hook back; charges body, wand or item.
  - Guy's new forms: **Mark** (stamps the school's sign; the next hit detonates it, ~×2), **Tether** (a physical cord pulling two things together) and **Orbit** (3-5 bodies circling the caster).
  - 11 in `data/endings.json` on branches. **MVP forms:** Burst, Bolt, Beam, Wall, Rune. **Duel forms** (`duel.forms`): those five plus Nova.
- **Forms A / forms B.** The VFX form workflows: A = burst, beam, wall, rune; B = nova, raise, imbue, variants (Part 7.2).
- **Modifiers.** Size (small/medium/large by the drawing's diagonal), charge (end hold up to 1.2 s → ×1 to ×2.5), copies (dots), stance, cancel.
- **Mana.** 100, regenerating 8/s from 1 s after a cast. Cost = school base × size × charge × copies × payload × accuracy discount. The **spark floor** means a small Burst is always castable, paid in focus. Casting in debt opens a bleeding wound on the casting arm.
- **Focus.** 100, regenerating 20/s when not drawing. Drained by drawing (10/s), hits and falls. Low focus makes casts fail.
- **Failure bands.** By recognizer confidence:
  - clean > 0.65;
  - mixture 0.45-0.65;
  - crumble 0.30-0.45;
  - backfire < 0.30;
  - **perfect cast** > 0.85 (0.9 ranked): 30% cheaper, white flash and a bell.
- **Stance.** Body state at the cast: standing +15% power, running adds momentum, crouched is low, airborne is angled down. In draw-then-aim the stance bonus is fixed at release; momentum and angle are taken at the fire.
- **Cancel.** The middle mouse button before release: 30% of the mana back, and the trace turns grey.
- **Echo.** Press and release without drawing: recasts the last spell at 60%. Never twice in a row.
- **Crescendo.** Three different schools in rhythm make the third +25%.
- **Seals.** Q/E/R/F while drawing: return, delay, homing, turn onto yourself.
- **Draw-then-aim (Guy).** Fired forms charge at the wand tip after release. The player aims freely and clicks to fire. **Auto-fire after 1.5 s**, even under the Ward. Mana is never lost. Instant forms (Burst, Nova, Imbue, Orbit) leave at release.
- **Magister camera.** The third-person duel camera. It freezes while you draw and has a crosshair.
- **Trace / trail.** The drawn line of light, which the foe can read (a "visible trace").

**Combat**

- **Ward.** The empty hand's button raises a pane of light in front of the wizard.
  - Durability 100; a break means 2.5 s with no Ward; it regenerates 20/s when lowered; no mana regen while held; it is off in the final test.
  - **Its colour is always neutral warm white `#f3ead2`.**
  - The **academy ward** is a different thing: the shimmering arena boundary.
- **Deflect.** A counter symbol drawn on a held Ward within 0.7 s. Not built.
- **Dash.** Shift: 3 m (measured 2.88), with 0.3 s during which aimed spells pass through. 2 charges, 3 s each.
- **Hitstop.** A 40-60 ms freeze on strong hits, **offline only**. Networked duels have none.
- **Knockback tiers.** **rock**, **stagger**, **knockdown** and **fly**, by the spell's momentum. Blasts throw away from their centre.
- **Rune.**
  - The Rune form: a trap carved on the floor that triggers when stepped on. **Every rune is different (Guy):** each school has its own effect and knockback (`data/runes.json`).
  - The **sigil** is the rune's carved floor mark, layered, one per school (`docs/style/rune_sigils.md`).
  - **Rune leg cap:** `rune.leg_J_max`. Blades rune pieces must stay ≤ 60 voxels; `blades.rune_leg_k` = 0.5.
- **Duel.**
  - Best of 3 rounds of 90 s.
  - The **final test** starts at 60 s: Wards sealed, mana regen ×2.
  - A time-out is won by whoever lost fewer voxels. An exactly equal time-out is a **draw** (Guy).
  - The **bow** starts a round (a press from both, or 3 s).
  - The arena is rebuilt between rounds (Guy).
  - Losing both hands, a severed head or bisection loses the round.
- **Bot tiers.** The academy ranks **Initiate, Student, Scholar, Magister, Archmage**. A new player meets **Student** (tier 2) first; it should win about half its matches against a beginner. The same names are the PvP ranks.

**Bodies and the hit path**

- **HitEvent.** The contract record of one blow. The path for one HitEvent on one part:
  1. `Knockback.on_hit`
  2. `HitChips.before`
  3. `Fighter.apply_hit`
  4. sever meta
  5. blast shock
  6. element side
  7. `HitChips.after` (Part 2.5)
  - **HitQueue** batches blows per step; a rune's own-push blow never merges with another spell's.
- **Chips / HitChips.** Voxels knocked off at the impact point, each element its own way (char, shatter, pit, sand, squeeze, crater, slice ...). They fall as real **Chunk** pieces (Part 5B).
- **Sever.** A part comes off along the real cut line. It takes two stages (broken or deep-cut first). One spell severs at most one part; traps never sever. A severed head is death.
- **Bisection.** The trunk cut in two: an upper body (head and arms) and a lower body (hips and legs), with spine, ribs and organs at both faces.
- **Never hollow.** Every opening shows flesh, bone and blood. Wrecksmith's suites `test_inner_flesh`, `test_organs`, `test_brain`, `test_arm_cracks`, `test_torn_off` and `test_bleed_out` stay green.
- **Solid matter / lodge.** Spell matter (stone, shards, bone ...) hits and either lodges in the body or bounces off. It never passes through. `SolidPieces` sweeps each piece. "Lodge" means stuck at 30-50% depth along the hit direction (Part 5C).
- **Spell physics.** `SpellPhysics`: every spell body carries momentum, pushes, and is stopped, deflected or scattered by what it meets. Scatter is mirrored about the surface normal (Part 5D).
- **Clothes layer.** `ClothLayer`: the robe holes first, and a tear never reads as a wound (`docs/tech/clothes.md`).
- **Breakable.** Wrecksmith's destructible-structure system. Everything in the maps breaks (`docs/tech/destruction.md`).

**Places and screens**

- **Courtyard.** The Duelling Courtyard, the MVP map. Spawns are **12 m** apart.
- **Great Library.** The second map (`ORDAN_MAP=library`).
- **12 m view / foe view.** The duel camera at the foe's distance. Readability is judged there; the foe must be ≥ 15% of screen height.
- **Academy hub.** The academy court as the menu (`--hub`).
- **Robing room.** The place in the academy where the look is changed after the first run.
- **Trials.** PvE academy encounters with creatures (`--trials <id>`). **Bestiary:** 12 creatures and 7 bosses (Part 6).
- **Reactions.** How a creature answers every spell: push, voxels, a flinch within 0.1 s, a cry, and the school's status on its own matter (`docs/bestiary/REACTIONS.md`).

**Tools and sound**

- **Wrecksmith.** Guy's earlier voxel physics game. Ordan ports its physics layer (from Voxel_arena commit `8e4855d`).
- **Jolt.** The physics engine, at 120 Hz.
- **Lavapipe.** Software Vulkan used for headless renders under `xvfb-run`.
- **L1 "game-crisp".** The SFX style Guy picked by ear (`sound/sfx-grounded`).
