<!-- Ordan handover, part 4. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 4. Spell looks, rune sigils, runes behaviour

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

> Original notes from 20 Dec 2026, ~15:40 UTC. The 16:35 UTC handover snapshot is in 00_START §0.6. All workflows stopped. Earlier journals, attempts and render paths below are historical. Cross-references "01..07" / "section 0N" mean Part 1..7 of this handover.

Snapshot: 20 Dec 2026, ~15:40 UTC, taken read-only from Claude's machine. Three workstreams live here:

- **A. Runes behaviour** (what each school's Rune/Snare does to the body): branch `combat/runes`, workflow `wf_63eea826-4ad`.
- **B. Rune sigils + spell-look audit** (the carved floor mark of a waiting rune; an audit of how every spell looks):
  branches `vfx/rune-sigils` and `vfx/spell-look-audit`, workflow `wf_71fbf798-26d`.
- **C. Spell look upgrade** (wire the VFX toolkit into play, then upgrade nova / beam / walls / bolt+burst / blades):
  branch `vfx/spell-look` (+ five group branches still to be created), workflow `wf_25221d15-0fd`.
- **D. Later**: VFX for the 21 non-MVP schools (not started; no workflow written yet).

Everything machine-only that matters (critic verdicts, findings, the stage briefs of the workflow scripts, render
commands) is copied below in full. Repo things are given as `branch:path` + commit.

---

## 0. Status at a glance

**Combined work on `integration/2026-12-20-b`.** `1082a020` brings in the spell presenter, `9ecc3aea` brings in the school sigils and `b9a9f5f1` connects the Ward, dash and final seals. Check the HUD and all of these effects at normal play distance. The original visual review criteria below still apply. Keep walls first among the upgrade groups.

### Original source status

| Workstream | Branch (remote head) | Clone on Claude's machine | State |
| --- | --- | --- | --- |
| A runes behaviour | `combat/runes` @ `7205d79` (20 Dec 09:23) | /home/user/work/runes | Round 8 fixes committed and pushed. Workflow `wf_63eea826-4ad` stage `fix:r1` (3rd attempt after restarts) has run the full gate (**569 ok lines summed over 11 batches of <= 8 suites, 0 failed**; 569 is a SUM, the unique count is lower; GATE.min must be the unique count) and was re-rendering the film (fire clip in progress at 15:35). Critics (verifier + feel) for round 8 have NOT run yet. |
| B1 rune sigils | `vfx/rune-sigils` at `b75c1cd` | /home/user/work/runelook | Seven-school film and sheet committed. Review trigger whiteout, visibility at 12 m and air versus telekinesis. |
| B2 spell-look audit | `vfx/spell-look-audit` @ `9dda92e` | /home/user/work/spellaudit | DONE (deliverable only; already merged into `vfx/spell-look`). |
| C spell look upgrade | `vfx/spell-look` @ `1ba1973` (14:31) | /home/user/work/spelllook | Stage 1 "Wire" DONE in code (SpellPresenter, trials + duel executors, gate test). Paused while rendering the wired film `spell_look_wired.mp4` (fire segment done, OOM retries). Then: wire check (verifier + in-play critic, <= 2 rounds), then 5 upgrade groups, merge, 3-critic panel. **No group has started.** |
| D non-MVP VFX | - | - | Not started. Needs a new workflow after C lands. |

Merge situation (checked with `git merge-base --is-ancestor`):
- `combat/runes` is in `integration/2026-12-19-a` (merged as `1c42d41`, rounds 4-8) but NOT in `main` and NOT in `vfx/spell-look`.
- `vfx/rune-sigils` already contains `combat/runes@7205d79` (0 commits behind it) and main up to `ac7e29d`; it is 2 main
  commits behind (`6c2e364` creatures react, `9814e7a` duel decisions: both CLAUDE.md-only). Not in integration, not in main.
- `vfx/spell-look-audit` is inside `vfx/spell-look`. Neither is in integration or main.
- `vfx/spell-look` carries an older integration (`d846d8b`, which has an OLDER runes head, before round 8) and
  `vfx/spell-physics@29c4262`. It does NOT have runes round 8 nor the sigils.
- Integration-only fix touching runes: `integration/2026-12-19-a` commit `f0e5c84` sets `data/tuning.json`
  `blades.rune_leg_k` 1.0 -> **0.5**, because the sever branch's edge line (SpellHits.edge_line) made the blades ring cut a
  67-71 voxel slab off the shin (over `blades.rune_piece_max` 60; test_ordan_runes failed). At 0.5 the largest piece is
  38-39. This must survive when `combat/runes` is promoted to main together with `body/sever-anything`.

Promotion order Guy approved (lead notes, 20 Dec, "continue the rest of the plan and merge stage by stage"): once the
integration run is green, promote one branch at a time to main: knockback, voxel-loss, solid-matter, sever (after gore),
**runes (after this follow-up passes its critics)**, creatures chapter1. Rune sigils and spell-look come after, each only
when its own workflow + critics are done AND it is green on an integration run. Duel priority (reconciled, Guy 20 Dec): 10:18 Guy: no downloadable build yet; 11:31 Guy: build the duel vs bot in parallel with the promotions (promotions first when they compete).

---

## 1. Guy's rules that bind this area (CLAUDE.md on main + DESIGN.md)

- **RUNES AND SPELLS LOOK RICH** (Guy, 20 Dec: "invest more in the visuals of the runes and the spells; the runes' floor
  mark is too simple"): a rune's floor mark is never a plain thin ring with a small glyph: it is a carved, layered sigil
  (outer band with its own micro-script, inner rings, the school's own geometry and matter, real voxel relief in the
  floor, living idle motion, a build-up on carve and a crescendo on trigger, a scar after), different per school and
  readable at every range. Every spell and form gets the same bar: no effect ships as a single flat shape, ring or blob.
  Judged by the independent effect critics against docs/style/spell_vfx_bible.md; design: docs/style/rune_sigils.md.
- **EVERY RUNE IS DIFFERENT**: each school's Rune does its own thing (own mechanic and status, not a recoloured burst);
  knockback direction and tier depend on rune type, scaled by size/charge/perfect. **A charged rune must push MORE, never
  less** (DESIGN rule 7). Traps never sever. Design: DESIGN "הרונות: כל רונה אחרת", data/runes.json.
- **EVERY HIT TAKES VOXELS** at the impact point, each element its own way (fire chars and crumbles, frost shatters,
  lightning pits, air sand-blasts small chips, telekinesis squeezes out, blunt craters, an edge slices).
- **EVERY HIT KNOCKS BACK**, physically (impulses on the ragdoll), scaled by momentum; blasts throw from the centre.
- **EVERY SPELL IS PHYSICAL** (20 Dec): the picture follows the physical contact, never contradicts it
  (docs/tech/spell_physics.md).
- **AIR AND TELEKINESIS NEVER LOOK ALIKE**: air = OPEN shapes only, pale grey-white, unsaturated, no glow/light, dust and
  grit, fast and gusty. Telekinesis = CLOSED shapes (lens/ring with a dark warped heart), saturated violet, slow
  grip-then-throw. Every VFX critic checks the pair side by side, unlabelled, colour / greyscale / 3 colour-blind modes / 12 m.
- **Read decisions (18 Dec)**: the foe sees a drawn glyph >= 15% of screen height at 12 m; **a waiting rune is visible at
  every range (faint past 8 m, never hidden)**; networked duels have no hitstop; the Ward stays warm white **#f3ead2**
  (reserved: no school colour may come near it); glowing-dust mode colours wound dust by school accent at 40% energy.
- **EFFECTS ARE A FIRST-CLASS DELIVERABLE**: every effect gets an INDEPENDENT critic (an agent/person who did not build
  it) judging stills and frame sheets against docs/style/effects_bar.md, fix-and-rejudge loop; what cannot pass is
  reported to Guy honestly.
- Voxel / stepped style always (never smooth realistic). No Hebrew in the game (Hebrew only in DESIGN.md). No magic
  numbers (data/tuning.json or data/vfx*.json with a doc reference or `impl: true`). Deterministic.
- Machine rule Claude used (keep it if your machine is small): ONE Godot process at a time; check `free -m` before each
  launch and wait while "available" < 2500 MB. The machine's OOM killer stopped many renders (exit 137).

---

## 2. Workstream A - Runes behaviour (`combat/runes`)

> **Chapter card**
>
> **20 Dec continuation** · `956faf5d` ages rune scars on the director clock and releases them on clear. `bb840126` handles procedural spike debris without looking up an absent chunk scene. Keep the round 8 review separate.
>
> **Original branch record**
>
> - **Goal:** Guy, 18 Dec 14:34: "Make sure every rune has a different effect, and the knockback depends on the rune's type" (CLAUDE.md "EVERY RUNE IS DIFFERENT").
> - **Branch / clone:** `combat/runes` @ `7205d79` (GATE.min 555 on the branch; the running round summed 569 ok over 11 batches, which double-counts substring matches: set GATE.min to the UNIQUE count, not 569). Clone: `/home/user/work/runes`. Workflow `wf_63eea826-4ad` (follow-up). The original was `wf_59ff1a55-6e8`.
> - **Design docs:** DESIGN "הרונות: כל רונה אחרת". `data/runes.json`. `docs/tech/knockback.md` §11 (runes in play; 11.x is round 8). `docs/style/spell_vfx_bible.md`.
> - **DONE:** Rounds 1-8 (2.1). Round 8 (`3712e1c`, `e4925ee`, `7205d79`) answers the round-7 verifier and feel findings (2.3). It is merged into integration as `1c42d41`.
> - **IN PROGRESS at handover (16:00 UTC):** Stage `fix:r1` (3rd attempt): full gate 0 failed (569 ok lines summed over 11 batches). It was re-rendering the runes film one school at a time at 15:35.
> - **REMAINING:** 2.6: finish the film and set GATE.min to the UNIQUE count (not 569); run both critics (verifier and feel) using the check lists in 2.6; up to 3 fix rounds; promote in order, keeping `blades.rune_leg_k` = 0.5; then the scope follow-ups.
> - **OPEN DEFECTS:** 2.4 holds the FULL text of the round-7 FEEL and VERIFIER findings, each tagged [R8 code] or [OPEN].
> - **Deliverables to show Guy:** `runes_effects.mp4` (a range clip, then 7 takes, each real time and ×0.4) and `runes_effects_sheet.png`.

### 2.1 History (all on `combat/runes`, in order)

- Workflow `wf_59ff1a55-6e8` ("ordan-runes-unique": design all 28 school runes, effect + knockback per school, build on
  the knockback model, film, critics, fix) produced the branch. Then fix rounds:
  - `45e735e` round (dodger, ice root holds a walker, ledge rule, puddle and spikes, zones, tiers on the body)
  - `f21ff9f`, `244b94c` look rounds; `c0550ed` round 3 (fire pillar one sheath; glyph range); `af7e8c7` merge of
    `vfx/form-rune` (the RuneFx lab look); `fce2176` round 4 (film on merged build)
  - `bb5d185` round 5, rules (allies chip, a torn root lands a tier lower, geyser lift_m, hung takes draw and turn,
    a crater puts a glyph out, ice frost surface chips, blades turn toward the cut leg)
  - `72f88ed` round 6, look (one anchor at trigger foot, living glyph per school, steel razor ring, fire burn and flinch,
    air trail, telekinesis throw, stone spikes, reel pacing)
  - `0510861` round 7 (film re-shot; stone spikes of the burst's own blocks; takes open 1.4 s before the step)
  - **`3712e1c`, `e4925ee`, `7205d79` = round 8** (this follow-up workflow's first fix pass; details 2.3)
- The round-7 build (`0510861`) was judged by an independent VERIFIER and an independent FEEL critic; both FAILED. Their
  full reports (only on Claude's machine, /home/user/work/runes_r3_findings.md) are copied in 2.4. Round 8 was written
  against exactly that list.

### 2.2 The follow-up workflow `wf_63eea826-4ad` (script ordan-runes-fix-followup) - its plan, copied

Loop, up to 3 rounds: **Fix** (one agent) -> **Critics** (VERIFIER + FEEL critic in parallel). Stops when both pass.
If round 3 still fails, it returns the open issues (report them to Guy honestly).

Common brief (abridged only where it repeats section 1): work in /home/user/work/runes, branch `combat/runes`. Guy's
orders: every rune different; knockback by rune type, scaled by size/charge/perfect - a charged rune pushes MORE, never
less; traps never sever; runes and spells look rich; every hit takes voxels; knockback physical (see DESIGN
"הרונות: כל רונה אחרת", docs/tech/knockback.md 2.10). **COORDINATION: `vfx/rune-sigils` owns the rune's FLOOR MARK
(waiting glyph/decal, carve, idle, trigger glow, scar in scripts/ordan/vfx/rune_fx.gd and glyph-look code). Do NOT
redesign the floor mark here: keep changes to mechanics, the burst (pillar, geyser, spikes, ring, lens...), body
reactions, data, tests and the film. Commit small and push often so that branch can merge.** Gate:
`sh tools/gate.sh <suites>` (<= 8 suites per run), tests/GATE.txt + tests/GATE.min green. Never push to main.

Fix brief (each round), the must-fix list:
1. Charge makes a rune push LESS (leg blows scale with power, cripple the legs, can_stand goes false on the same frame,
   the anti-juggle guard cuts the rune's own push). The rune's own push must always land at its tier and a charged rune
   must push MORE (DESIGN rule 7). Gate test across sizes x charge (1, 1.5, 2.5) for every MVP rune: tier and push
   monotone non-decreasing with power.
2. Rune leg damage capped (blades depth up to medium, blades.rune_piece_max), never unbounded by power; test it.
3. The five MVP runes take voxels each its own way (fire chars, water/air sand-blast small chips, earth craters,
   telekinesis squeezes out, ice shatters, blades slices); test the difference.
4. Fire Snare: a real visible knockback of its own (hot updraft lift of robe and heels, then a stumble back from the heat,
   arms up to shield) and a pillar that wraps him and climbs the robe (hot core, orange edges, dark red tips), never a
   flat slab in front of the camera.
5. Razor Snare: blade ring at shin height (0.3-0.45 m), ~0.7 m across, ringing the leg and closing, lasting long enough to
   read; twist and limp on the spot (he must not walk 2.3 m away).
6. Stone spikes only inside/at the glyph, in stone matching the floor.
7. Flight and landing poses alive (active-ragdoll arms flailing, no seated puppet, no plank landing); frost's hold shows a struggle.
8. Captions match the screen; show the waiting rune at far range too (faint past 8 m, never hidden); readable contact flash.
9. The weak 'differ' test, the HitQueue merge issue, the magic numbers - as the verifier says.
Run rune suites, knockback suites and the gate. Re-film: `shots/runes_effects.mp4` + `runes_effects_sheet.png` (same
format: per row push / rise / travel / tier / hold / leaves / voxels / severed). Verify with ffprobe. Commit, push.

VERIFIER brief: independent; check HEAD against the earlier findings and Guy's rules: run suites and gate, write own
temporary probes (remove after) - especially charge vs push monotonicity for every MVP rune and size, the leg-damage caps,
per-element voxel loss, nothing severed, determinism. Do not commit. Return `{pass, summary, issues[{problem, fix}]}`.

FEEL critic brief: independent; judge the film and sheet from extracted frames (10 fps sheets + crops around each
trigger). Is every rune's body outcome clearly different and readable, does each knockback read, do fire and razor hold
up next to the others, are poses alive, do captions match? (The floor mark is on the sigils branch; judge the burst and
the body.) Do not render. Same return schema.

### 2.3 DONE in round 8 (pushed on `combat/runes`)

`3712e1c` "charge pushes more, capped leg damage, voxels each its own way, shin ring, fire pillar":
- A rune's own push lands at its tier on a fresh victim (`Knockback.rune_push` gets a `fresh` flag: the juggle guard is
  only for a man already down/flying BEFORE this rune burst). Charged rune pushes more.
- Leg damage capped: leg blow impulse = `min(rune.leg_J[size] x power, rune.leg_J_max)` (24 N s); blades at most their
  `rune_max_size` (medium) whatever size/charge (voxels off <= 1.25 x medium's, a piece <= `blades.rune_piece_max`);
  a rune blow cracks no bone below its `vox.crack_size` (`bone_safe` hit key in Fighter.apply_hit).
- Five MVP voxel styles (data/runes.json `vox`, applied through `Chunk.style` in scripts/voxel/chunk.gd): fire chars
  (dark tint, small 2-voxel crumbs falling slow), water and air sand-blast (1-4 voxel chips flung fast), earth craters
  (one wide heavy crater), telekinesis squeezes (crush radius scaled by the blow), ice shatters (pale rimed 2-voxel
  shards), blades slice (own cut).
- HitQueue never merges a rune's own-push event with another event.
- Fire: hot updraft lift `updraft_m[size] x power` (0.14 / 0.28 / 0.42 m, held to 0.6), then recoil stumble back
  (`rune.react`: 0.9 s at 1.1 m/s, free hand up). Medium measured: rise 0.22 m, travel 0.81 m, stagger. Pillar wraps him
  in bands (core / body / edge / dark tip); tongues on the camera side thinned (`front_deg`, `front_k`).
- Earth spikes only around the trigger foot inside the glyph (at most `spikes` (3) of `spike_slots` at `spike_ring_m`,
  never past R + `spike_out_m`), in the floor's own slate (`rune.earth floor`).
- Blades ring at the shin: rises to 0.38 m, closes from 1.1 to 0.7 m across over 0.3 s, spins 2.5 rev/s, bites 0.35 s with
  glints; a stagger twists him 3/4 of `twist_deg`.
- Contact flash held 0.15 s at the trigger foot with a floor ripple (air's pale and unlit); frost creeps up rooted boots.
- Tests: tier/push monotone over size x charge (1, 1.5, 2.5) folded into `test_push_grows_with_size`; leg cap; voxel
  styles differ (`_vox_differ`; the old `_differ` no longer counts status names); spikes in the glyph.
- Files: data/runes.json, data/tuning.json, data/vfx_rune.json, scripts/fighter/fighter.gd, scripts/ordan/vfx/rune_fx.gd,
  scripts/ordan/wizard.gd, scripts/spells/{hit_queue,knockback,rune_body_fx,rune_trap,spell_hits}.gd,
  scripts/voxel/chunk.gd, tests/test_ordan_runes.gd.

`e4925ee` "thrown poses, air tumble, telekinesis trail, frost struggle, ice crystals, film range clip":
- `rune.pose`: a body thrown at knockdown or more flails its arms (thighs too in flight) with slack arms for up to 0.9 s;
  on landing limbs settle in turn (legs, trunk, arms, head last). Real impulses on the ragdoll.
- Air tumbles him backward (`tumble_dps` 300 / 480 at knockdown / fly x power up to 1.5; trunk 167 deg from upright at a
  medium fly, feet over head). Telekinesis throw leaves limbs trailing (`trail_k` 0.3, momentum kept). Frost root is
  fought: facing swings `struggle_deg` (28) either way on locked boots (34 deg peak-to-peak at medium, feet stray
  0.06 m), arms flail.
- Ice shards are crystals (taper to a white-rimmed point, lean 24-48 deg), unlike stone's columns.
- Film: captions match the screen, the blades' walk-on is a short limp on the spot (0.6 s), and a RANGE_SHOW clip shows the
  waiting rune from 4, 10 and 20 m (tools/runes_film_edit.py opens the reel with it).
- Tests: air tilt, telekinesis trail, frost struggle, landings settle.

`7205d79`: docs/tech/knockback.md section "11.x Fix round 8" documents all of the above (read it on the branch).

Test names in tests/test_ordan_runes.gd: test_every_rune_its_own_effect_and_push, test_push_grows_with_size,
test_ward_aimed_down_halves_it, test_never_trips_for_its_caster, test_deterministic,
test_a_dodge_in_the_warning_beat_lets_it_through, test_a_torn_root_lands_a_tier_lower, test_no_rune_throws_anyone_off_the_map,
test_the_puddle_and_the_spikes_stay_on_the_floor, test_an_ally_in_the_circle_takes_voxels_too,
test_the_blades_turn_him_toward_the_cut_leg, test_hung_he_cannot_draw_or_turn, test_a_crater_through_the_glyph_puts_it_out,
test_the_status_clock_runs_once_a_frame. Pure suites test_runes_data and test_knockback_math also cover runes.

### 2.4 The open findings on the round-7 build (FULL TEXT - the file exists only on Claude's machine)

Status legend added here: **[R8 code]** = round 8 changed code for it but no independent critic has re-checked it yet;
**[OPEN]** = not addressed. Critic evidence images were in /tmp/claude-0/s/000975821764/scratchpad/runecrit/r7/
(machine-only: fire.png, water.png, stone.png, wind.png, frost.png, tk.png, razor.png, *_zoom.png, tk_hold.png,
captions.png, razor_second_wizard.png).

#### FEEL CRITIC (film), verdict FAIL

Summary: judged the film alone (50.9 s, 1600x900, 30 fps): 7 runes, each in real time then a x0.4 replay. Five read as
clearly different body outcomes: Water (lifted on a column, then drops to his knees and face: knockdown in place);
Stone (spikes heave him ~1.7 m, lands on his side, hat flying); Wind (immediate launch up and back ~3 m with white
streak trails, lands on his back); Frost (frozen mid-stride ~1.5 s, crown shatters, stumbles); Telekinesis (violet lens
grips his legs, holds ~0.8 s, throws him the other way ~3 m). Air and telekinesis clearly distinct in colour, timing (no
hold vs a hold beat) and direction. Every trigger has a short white flash at contact; waiting glyphs always visible.
Not yet at the level to impress Guy: fire barely knocks back (0.54 m/s, 0.09 m rise: "a yellow slab next to him");
razor is a tiny pinwheel on the floor ~0.3 s and the foe walks ~2.3 m away; two captions contradict the screen; stone
spikes rise far outside the glyph in a sandy colour; stiff flight/landing poses (wind upright seated, telekinesis lands
like a plank); "faint past 8 m" never shown (every glyph filmed at ~5 m).

1. **[R8 code]** Fire Snare has effectively no knockback: push 0.54 m/s, 0.09 m rise, 0.47 m travel. Caption promises "a
   small upward shove" but he only flinches. The pillar is a flat single-tone yellow voxel slab in front of his left side,
   not fire climbing the robe; between +0.35 and +0.9 s it hides the body reaction. Looks like the placeholder rune.
   FIX: own knockback: vertical hot updraft lift ~0.25-0.35 m lifting the robe hem, heels off the floor, then a backward
   stumble of 2-3 steps away from the heat, arms up to shield the face. Pillar wraps the body: hot white-yellow core,
   orange edges, dark red tips, tongues licking up the robe. Keep it behind/around him, not in front of the camera.
   (Round 8 measured medium: rise 0.22 m, travel 0.81 m, stagger - note 0.22 m is below the critic's 0.25-0.35 m wish.)
2. **[R8 code]** Razor Snare is the weakest read: "ring of blades" is a small flat star of slivers ~0.4 m across at ankle
   height or lower, gone in ~0.3 s, never visibly closes round the shins. He then walks ~2.3 m toward the caster,
   contradicting the caption ("twists him on the spot"); push 1.26 m/s stagger, indistinguishable from walking.
   FIX: ring at shin height 0.3-0.45 m, ~0.7 m across, spinning and visibly closing 0.25-0.35 s, steel glints and sparks
   where it bites. Then a hard hip twist 60-90 deg on the spot, the bitten knee buckling to one knee / half-kneel, a
   visible limp cycle (short step on the cut leg, shoulder dip). Cap travel at ~0.5 m.
   (Round 8 did the ring and the on-the-spot limp; the knee buckle to one knee is not mentioned in the commit: check it.)
3. **[R8 code]** Captions contradict visuals. Telekinesis says "a hidden hand hangs him by one ankle" but tk_hold shows him
   upright, lifted ~0.5 m inside a ring round his lower legs. Razor says "twists him on the spot" but he travels 2.31 m.
   Overlays disagree (sheet: razor rise 0.04 m, film overlay 0.00 m).
   FIX: make telekinesis really grip one ankle (one leg pulled up, body tipping/hanging head-low during the 0.8 s hold)
   or caption "lifts him by the legs". Fix razor or its caption. Print every on-screen number from the same measurement.
4. **[R8 code]** Stone spikes spawn 2-3 m outside the glyph (foreground towers); caption says "crown" around him; sandy tan
   stacked cubes on blue-grey slate read as wooden blocks; tops are stepped flat towers, not points.
   FIX: crown within glyph radius + at most ~0.5 m, pointing radially out from the trigger foot, tips tapering, tinted
   with the floor material at the burst point; at most 2-3 spikes standing afterwards. (Round 8: in-glyph + floor slate;
   check the taper.)
5. **[R8 code]** Flight and landing poses stiff: wind launch = upright seated pose, arms forward, puppet on a rail, no
   tumble; telekinesis throw lands as a rigid plank face down; landing weight sold only by stopping.
   FIX: angular velocity on wind launch (backward tumble, feet over head on fly tier); on landing 1-2 frame squash, short
   slide with dust/voxel scuffs, limbs settling one after another (head and arms last); telekinesis throw: limbs trail.
6. **[R8 code]** Frost hold reads like a frozen animation: pose identical 1.5 s, no struggle; ice is the same stepped-column
   shape as stone spikes, only cyan. FIX: upper-body struggle (torso twisting, arms flailing), feet locked, frost
   creeping up the boots; ice as angled translucent white-rimmed shards/crystals, not vertical stepped columns.
7. **[R8 code]** "Visible at every range, faint past 8 m, never hidden" not demonstrated (all at ~5 m, fully saturated, reads
   as a floor marker). FIX: a shot per film (or still) of a waiting rune at ~4, 10 and 20 m: near a carved low-emission
   glyph with a slow pulse, far a faint shimmer still visible. (Round 8 added RANGE_SHOW 4/10/20 m. The look of the glyph
   itself is now the sigils branch's job.)
8. **[R8 code, partly]** Minor: the caster appears only in the razor segment; the real-time contact flash lasts ~0.1 s.
   FIX: show the caster in every segment or never; stretch the flash to ~0.15 s with a small ground-ripple pre-pulse.
   (Round 8: flash 0.15 s + ripple. Caster consistency not mentioned: check.)

#### VERIFIER (physics/rules), verdict FAIL - checked `combat/runes@0510861`

Summary: existing suites pass (test_ordan_runes 14 ok; test_ordan_knockback 13 ok; pure suites 166 ok incl.
test_runes_data, test_knockback_math). At power 1 the 7 MVP runes really play their own mechanics: fire pillar lifts a
little, leaves a fire spot burning on him, hand up before his face; water geyser lifts him by the soles (~0.87 m great),
leaves a slick puddle, soaks him; earth heaves him up and out, leaves standing stone spikes as cover; air launches highest;
ice roots boots 1.51 s (walking on, feet strayed 0.036 m), crown shatters outward; telekinesis hangs him 0.45-0.5 m by one
ankle for 0.81 s then throws along the caster's aim; blades turn him 49-133 deg toward the cut leg and leave a limp.
Push direction truly comes from rune type (probe from the opposite side: earth/air/ice flip, telekinesis throws +z both
times). A hit during the TK hang ends it as "struck" and the throw is lost. Ice torn free by an outside push lands one
tier lower. Caster and team never trip it; an ally in the circle loses fewer voxels (8 vs 19). Every rune takes voxels at
feet/shins. Nothing severed even great at 2.5x. Deterministic. Air and telekinesis differ in mechanic, direction, timing,
hold and strength. Probe copy: /tmp/claude-0/s/000975821764/scratchpad/test_zzverify_runes_probe.gd (machine-only).
Env note: running pure suites with --script prints "Identifier not found: Data" from voxel_part.gd (shared VFX scripts,
not runes); suites still run and pass.

1. **[R8 code]** Charge makes a rune push LESS. Repro: `RuneTrap.carve(stage, "air", under his foot, 1, 2.5, caster)` on a
   standing dummy (probe used test_ordan_runes `_round` with {school:air,size:1,power:2.5,stand:true}): stagger 2.41 m/s,
   0.15 m rise, vs x1: fly 5.01 m/s, 0.73 m rise. Great earth at x1.5 (= chaos.power): stagger 2.37 m/s vs fly 4.65 m/s at
   x1. Cause (Fighter.trace_falls): `RuneTrap._blows` scales leg_J by power -> shins crippled -> `Fighter.control` calls
   fall(99) because can_stand() false on the same frame -> `Knockback.rune_push` sees guarded(f) and clamps to stagger.
   Breaks DESIGN rule 7 (a charged medium air rune should launch ~2.1 m). FIX: don't let the rune's own burst trigger the
   guard against itself (store "already guarded at burst" in `_strike`, pass a flag to rune_push); cap leg blows; gate test:
   medium air x2.5 rises higher than x1; great earth x1.5 keeps fly.
2. **[R8 code]** Leg damage unbounded: `J = rune.leg_J[size] x power` in `RuneTrap._blows`. Great x2.5: fire/water/earth/
   air/TK each ~165 leg voxels, leg function 0.04, both legs crippled (DESIGN rule 1: only a great earth rune may crack a
   bone). Blades cap only clamps size, not power: great x2.5 took 196 voxels, largest piece 117 (vs 57 / 30 at medium x1;
   over blades.rune_piece_max 60). FIX: charge raises only the push (rule 7; chaos's damage scaling rule 15 may keep its
   own factor) or cap leg blow at rune.leg_J[2] (blades at leg_J[blades.rune_max_size]) after power, tuning entry + doc
   ref; add power 2.5 to test_push_grows_with_size checking leg_func floor, blades voxels <= medium x1, chunk <= piece_max.
3. **[R8 code]** Five MVP runes take voxels the same way (fire/water/earth/air/TK all through the blunt path; SpellHits
   TYPE_OF maps push and burn to blunt; same rune.leg_J; 15-16 leg voxels each at medium). Per-school "voxels" styles in
   runes.json were prose with no code. FIX: own voxel-loss params per MVP rune (air shallow wide small chips via depth_k
   and wsz meta; TK squeeze on the gripped ankle; earth deeper crater); assert in
   test_every_rune_its_own_effect_and_push that count / depth / chunk size differ.
4. **[R8 code]** The pairwise "7 differ" test is too weak: `_differ()` counts different status names, true by construction.
   FIX: drop statuses from `_differ()`, require a measured physical difference (direction, rise, travel, hold or turn).
5. **[R8 code]** HitQueue merging can drop or double-count pushes: `HitQueue.push` merges a second blow on the same part and
   tick into the first entry, keeps the first event. Rune event first -> `Knockback.on_hit` returns early (own_push) and the
   other spell's push is lost; other first -> rune J added to it and the rune pushes again later. Needs a bolt on the same
   shin on the burst tick. FIX: never merge an own_push event with one that is not.
6. **[R8 code]** Magic numbers in rune_trap.gd glyph look: flicker weights 0.6/0.4 and phase 1.3, seed hash 9973/131,
   root.scale 0.01. FIX: into data/vfx_rune.json rune.look with doc refs, or named consts with a doc comment.
7. **[OPEN, scope]** Not bugs in what was built, follow-ups:
   - Runes are carved only by tests and runes_film.gd: **no cast-to-`RuneTrap.carve` wiring (P3-2)**. NOTE: on
     `vfx/spell-look` the new `scripts/spells/duel_spells.gd` (DuelSpells) now carves a RuneTrap for a Rune cast in the
     duel (commit `5ea74bb`), so this is partly solved there - but that branch lacks runes round 8.
   - Payload runes (DESIGN rule 11, `payload_examples`) not supported by RuneTrap.carve.
   - Chaos's dir "rolled" has no spec: carve("chaos") pushes along -heading with no roll.
   - The 21 non-MVP schools: only push + a status name; Wizard reads only step, dodge, turn and draw from takes(), so
     their controls (paralysed, blinded, mirrored...) do nothing yet.
   - The stab path (frost depth meta) also applies to necromancy, life, nature, not only ice: key it on mechanic
     `frost_root`, not damage_kind `stab`.
   FIX (as tracked): carve from SpellSpec in the executor; payload k and blast; a chaos roll at the trigger; frost depth
   meta for ice alone.
   knockback.md 11.x confirms still open after round 8: P3-2 cast-to-carve on this branch, payload runes, the chaos roll,
   the 21 non-MVP runes' own mechanics (data only). Also open from before: air's 53 deg launch angle is DESIGN's number
   (Guy's call); wizards have no jump/dash, so the warning-beat dodge test still teleports the stepper.

### 2.5 IN PROGRESS right now (workflow `wf_63eea826-4ad`, stage `fix:r1`, 3rd attempt)

The workflow was restarted twice (usage pauses); each restart re-ran stage `fix:r1` on top of the already pushed round-8
commits. The current attempt:
- Ran the full gate in batches of 8 suites from tests/GATE.txt (85 suites): **11 batches, all PASS, 569 ok, 0 failed**
  (61+51+34+45+93+44+53+50+45+55+38). That is a SUM over batches; substring matching repeats tests across batches
  (e.g. `test_ordan_wizard` also runs `_look` / `_inside`). tests/GATE.min on the branch is still **555** -> set it to the
  UNIQUE count (`grep -hoE '^ok +[^ ]+' <batch logs> | sort -u | wc -l`), not 569, when committing.
- Was rendering the runes film clips one school at a time into /dev/shm/rf (fire clip running at 15:35), script
  /tmp/claude-0/s/000975821764/scratchpad/film_render.sh (copied in 2.7). After the 7 schools + the range clip it joins them
  with `python3 tools/runes_film_edit.py /dev/shm/rf <out.mp4> <sheet.png>` and writes
  /tmp/claude-0/s/000975821764/scratchpad/shots/runes_effects.mp4 + runes_effects_sheet.png (the previous round's copies
  are no longer on disk).
- No uncommitted code changes in /home/user/work/runes (only untracked hitches.txt and screens/*.import, ignore them).

### 2.6 REMAINING for A (ordered)

1. Finish the round-8 film: render 7 clips + range clip (`ONLY=<school>`, `RANGE_SHOW=1`), edit with
   tools/runes_film_edit.py; verify with `ffprobe`; set tests/GATE.min to the measured UNIQUE count (not 569); commit + push to `combat/runes`.
   Acceptance: film opens with the 4/10/20 m range clip, 7 takes real time + x0.4 replay, sheet rows show
   push/rise/travel/tier/hold/leaves/voxels/severed from the SAME measurement as the overlay.
2. Run the two independent critics (2.2 briefs) on HEAD. Checks to repeat exactly:
   - VERIFIER: for every MVP rune x size 0-2 x power 1 / 1.5 / 2.5: tier and push non-decreasing; medium air x2.5 rises
     higher than x1 (>0.73 m); great earth x1.5 keeps fly; legs >= 0.3 function unless earth great; blades voxels
     <= 1.25 x medium x1 and largest piece <= 60; nothing severed; per-element voxel signatures differ (count, mean piece
     size or colour); HitQueue does not merge own_push; determinism (two runs equal).
   - FEEL: fire shows lift + stumble back + arms up and a wrapping pillar not hiding him; razor ring at the shin closing,
     twist + limp on the spot (travel <= ~0.5 m); stone spikes inside the glyph, floor-coloured, tapered; wind tumbles;
     TK limbs trail and caption matches (ankle hang vs legs); frost struggles, ice crystals differ from stone columns;
     landings settle limb by limb; captions match; range clip shows faint-but-visible far rune.
3. Fix whatever they find (the workflow allows 3 rounds), re-film, re-judge. Report anything still failing to Guy.
4. When both pass and the integration run is green: promote `combat/runes` to main in the approved order. Keep the
   integration's `blades.rune_leg_k = 0.5` (2.0 above) when merging with sever.
5. Scope follow-ups (separate tasks, ask Guy for priority): cast-to-carve wiring on main (take it from DuelSpells on
   `vfx/spell-look`), payload runes, chaos roll, frost meta keyed on `frost_root`, mechanics for the 21 non-MVP runes.

### 2.7 How the runes film is rendered (copy of the machine-only script)

```sh
cd <runes clone>; G=<godot 4.7.2>; D=/dev/shm/rf; mkdir -p $D
# per school (fire water earth air ice telekinesis blades), then the range clip:
ONLY=$sc VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json timeout 2400 xvfb-run -a -s "-screen 0 1600x900x24" $G --path . \
  --resolution 1600x900 --fixed-fps 30 --write-movie $D/$sc.avi -- --probe runes_film > $D/$sc.log 2>&1
ONLY=fire RANGE_SHOW=1 ... --write-movie $D/range.avi -- --probe runes_film > $D/range.log 2>&1
# a clip is good when its log has "MEASURE" (or "RANGE out") and no "Killed"; retry otherwise
python3 tools/runes_film_edit.py $D shots/runes_effects.mp4 shots/runes_effects_sheet.png
```
(lavapipe = software Vulkan; on a machine with a GPU drop VK_ICD_FILENAMES/xvfb. Delete the .avi files afterwards.)

---

## 3. Workstream B - Rune sigils + spell-look audit (workflow `wf_71fbf798-26d`)

> **Chapter card**
>
> **20 Dec continuation** · The sigils and trap visuals are in the combined build. Compare air and telekinesis from 12 m and check whiteout at trigger time before closing the review.
>
> **Original branch record**
>
> - **Goal:** Guy, 20 Dec ~08:15: invest more in the rune and spell visuals; the rune floor mark is too simple (CLAUDE.md "RUNES AND SPELLS LOOK RICH": a carved, layered sigil per school, never a plain ring).
> - **Branch / clone:** `vfx/rune-sigils` at `b75c1cd` includes `492389c`. Audit `vfx/spell-look-audit` at `9dda92e`. Workflow `wf_71fbf798-26d`.
> - **Design docs:** `docs/style/rune_sigils.md` (sections 1-10) on `vfx/rune-sigils`. `docs/style/spell_look_audit.md`. A Hebrew paragraph in DESIGN's runes section (`ca62fcf`).
> - **DONE:** Design, then the design critic (REVISE, applied as `c12fdd2`), then the build: sigil model, shaders, tests and the before/after sheet (3.2-3.3). The audit is DONE (3.6).
> - **DONE:** The lean stage (`492389c`) and the film and sheet for all seven schools (`b75c1cd`) are on origin.
> - **REMAINING:** Run the rune suites, the gate and both critics (3.5). Integrate after runes.
> - **OPEN DEFECTS:** The trigger washes to white, the mark is faint at 12 m and telekinesis looks too much like air. The foe perspective concept board and independent critique are pending.
> - **Deliverables to show Guy:** `shots/rune_sigils.mp4`, `rune_sigils_sheet.png`, `rune_sigils_before_after.png` (done), `rune_sigils_concept.png` (done).

### 3.1 The workflow plan (script ordan-rune-sigils-and-spell-look), copied

Phases: Design (2 agents in parallel) -> Design critic -> Build -> Critics loop (2 critics, up to 3 rounds; fix agent
between rounds). Clones: RL=/home/user/work/runelook (`vfx/rune-sigils`, cut from combat/runes + main),
SA=/home/user/work/spellaudit (`vfx/spell-look-audit`, cut from integration/2026-12-19-a + main).

Common brief: "Guy's order (20 Dec, CLAUDE.md RUNES AND SPELLS LOOK RICH) ... Today the rune's mark is a thin white
ellipse ring with a small glyph inside; it reads as a UI marker, not magic carved into stone. Read first: CLAUDE.md,
docs/style/spell_vfx_bible.md, docs/style/effects_bar.md, scripts/ordan/vfx/rune_fx.gd (header),
scripts/spells/rune_trap.gd, data/vfx_rune.json, data/runes.json, DESIGN 'הרונות: כל רונה אחרת'. 7 rune schools: fire,
water, earth (stone), air (wind), ice (frost), telekinesis (mind-hand), blades (razor). Each rune already does its own
mechanic and knockback; keep all mechanics and numbers; this work is the LOOK. Binding rules: voxel/stepped style, no
Hebrew in game, a rune visible at every range, dust is school accent at 40%, Ward #f3ead2 reserved, air and telekinesis
never alike, not cluttered, independent critics."

- **Design agent** (RL): research how strong games make ground runes/magic circles/sigils read (ARPG ground glyphs,
  magic-circle design, Noita/Magicka/voxel games, carved runic seals, alchemical circles): layered concentric bands,
  micro-script band, radial spokes, school geometry, counter-rotating rings, carved relief vs emissive inlay, idle
  breathing, carve build-up, trigger crescendo, scar. Write docs/style/rune_sigils.md: shared anatomy in voxel style
  (layers, real stepped relief, emissive inlay, matter on top, light budget, draw limits), the 5 stages (carve, idle,
  warning, crescendo, scar), then one page per school (own geometry, own matter - fire embers + heat shimmer + soot; water
  the cut fills with water, ripples, climbing droplets; stone raised stepped teeth and cracks; air swept clean, dust
  spirals inward, chimes; ice frost crystals along lines, rime; telekinesis lifted floor chips orbiting, lens rings;
  blades polished steel inlay, ring of edges that glint, scratches), colours from palette data, idle motion, look at 4/12/25 m,
  caster vs foe view, size scaling; 3-4 layers max, one focal point. Concept still shots/rune_sigils_concept.png (7 panels).
  Short Hebrew paragraph in DESIGN.md runes section.
- **Audit agent** (SA): render a contact sheet per form (bolt, beam, burst, nova, wall, raise, rune, mark/tether/orbit if
  present) across schools; score each school x form 1-5 for richness, readability, uniqueness, punch; write
  shots/spell_look_audit.png and docs/style/spell_look_audit.md (ranked table, worst first, an upgrade idea each).
- **Design critic**: independent art direction: will they read as rich carved magic in voxel? each school instantly
  distinct (air vs TK, fire vs blades)? readable 4/12/25 m? cluttered? feasible? anything still "just a ring"? Verdict
  PASS/REVISE + numbered changes; if REVISE apply them to the doc itself, commit, push.
- **Build**: first `git fetch && git merge origin/combat/runes` (keep their mechanics, our look) and merge
  origin/vfx/rune-sigils. Implement the revised doc in the game's rune visuals (scripts/ordan/vfx/rune_fx.gd,
  data/vfx_rune.json, what they use; **blades included - the razor rune needs a full sigil, it was barely visible**). Real
  stepped voxel relief + emissive inlay + school matter + idle motion + carve build-up + trigger crescendo + scar; size
  scaling; caster/foe visibility rules kept; cached textures/meshes, no per-frame allocation; within light/draw budgets;
  keep every rune mechanic, number and test. Tests for the look's invariants (layers per school, deterministic, budget,
  readability at range); rune suites + gate green. Deliverables: **shots/rune_sigils.mp4** (~45-60 s: per school the carve,
  2 s idle close-up, pull-back to 12 m and 25 m, foe steps on it, crescendo, scar; small English title card per school),
  **shots/rune_sigils_sheet.png** (7 rows: carve, idle close, idle 12 m, trigger, scar), **shots/rune_sigils_before_after.png**
  (old ring vs new sigil per school). ffprobe check, commit, push.
- **Critics loop** (2 in parallel, each returns `{verdict PASS|FAIL, defects[]}`; they extract >= 3 frames per school from
  the mp4 with ffmpeg and look at both sheets; they do not render):
  - LOOK critic: richness and beauty: rich, carved, living magic (not a UI ring)? layers, relief, matter, idle motion,
    carve and crescendo, scar; voxel style consistent; any school still weak (look hard at blades and air)? compare to
    before/after.
  - READABILITY/STYLE critic: readable at 4, 12, 25 m and distinct per school at a glance (air vs TK never alike, fire vs
    blades)? not cluttered in a duel with wizards and other effects? palette rules (Ward reserved, dust 40% accent)?
    trigger beat warns clearly? cost reasonable?
  - If any FAIL: fix agent ("merge origin/combat/runes first if it moved; fix every defect; keep mechanics/tests; rune
    suites + gate; re-render the three deliverables; commit, push"). After round 3, remaining defects are reported.

### 3.2 DONE - design (`vfx/rune-sigils`)

- `d62ff3c` docs/style/rune_sigils.md + concept board shots/rune_sigils_concept.png (painted by
  tools/rune_sigils_concept.py, ~6 s; 7 school panels + anatomy panel, each with true on-screen size from the foe's camera
  at 4/12/25 m). `ca62fcf` Hebrew paragraph in docs/DESIGN.md just before "מה נשאר פתוח לגיא" in the runes section (no
  table lines, so test_runes_data's parser is unaffected).
- Shared anatomy (4 layers max, one focal point): (1) outer band whose outer cut = trigger radius, micro-script of an
  original 9-letter alphabet per school between two cuts; (2) school geometry; (3) focal glyph (the drawn symbol, cut
  deepest, lit brightest); (4) matter (the element in/on the cut). Relief = real stepped voxel cut, inlay lit at the bottom
  framed by dark stone. Stages: carve inside-out then 30-frame settle; idle (carving still, a light "chase" runs round the
  band); warning centre-out; crescendo (band script lifts as a ring of letters, burst rises out of the sigil's own figure);
  10 s scar. Far LOD: lines thicker, script -> one solid line, matter dropped, one far tell per school. Size: line width
  and script count grow, 2nd geometry ring at medium, band doubles at great; never a 5th layer. Waiting budget: 0 lights,
  <= 3 draws, <= 120 voxels at great (was 40 voxels / 1 draw in bible 6.11 -> the bible's rune row must be raised; Guy/perf OK needed).
- `c12fdd2` **design critic: REVISE**, applied in the doc (section 9, each tagged "critic fix N"):
  1. Grid: a sigil cell is 2.5 cm (vfx.voxel_m S, half of rune.cell), not "2 cm floor voxel" (floor cells are 0.25 m).
     Letters 7.5 x 12.5 cm, ~45 / 70 / 2x105 round the band by size.
  2. Cut depth reads only at 4 m: stencil-plate relief only if a blind A/B at 4 m from the foe camera beats baked relief +
     raised MultiMesh. Every school gets raised relief.
  3. When the floor breaks under a sigil, its cells over missing floor drop, raised parts fall as matter; band never floats.
  4. Energy ranks: only the focal reaches core; geometry <= 70% of focal, band <= 55%, chase head 80%; nothing but the
     focal spine clips to white; earth lines never lighter than #ffd08a. (Concept board broke its own rules: ~9% fire and 8%
     earth disc above L* 95, limit 5%; lit coverage over the 18% cap.)
  5. Section 2.4.1: one above-floor tell per school, < 0.5 m tall, kept at every range: fire ember column; water climbing
     drip; earth raised block + teeth with a grit hop; air grit whirl, no glow; ice raised facet + crystals; telekinesis
     chips hovering at 0.3 m; blades standing steel fin + raised slats.
  6. Crescendo ring = one cached ribbon mesh + at most 90 sampled letter-voxels; 120-voxel wait budget defined at great.
  7. Section 4.0 edge-on read: sigil is 17 px tall at 12 m and 5 px at 25 m from the foe; silhouette features sit at
     +-90 deg to the aim (air's gaps at 90/210/330 deg, 40 deg wide, never on the aim axis; ice vertices on the side ends);
     far LOD widens lines radially (>= 5 cells at near_m, >= 8 at far_m); anisotropic x16 + pre-filtered far mips; critics
     judge foe-camera stills, not top views.
  8. Air's swept disc >= +12 L* over the floor (its glow-less far read).
  9. Fire: forked S-wavering flame licks, radial soot; no sickles, no pinwheel (crescent belongs to blades, swirl to air).
  10. Water: small 1x2-cell crest flecks, full only on the chase ring; small size has 2 channels; at 25 m water median
      <= L* 40 vs ice >= L* 65.
  11. Earth: dark grooves, seams broken over ~40% of each line, dark-stone band, teeth as dark raised blocks: the darkest
      sigil, not a gold holy diagram.
  12. Ice: rime = matte patches of 3-6 cells, not bright speckle.
  13. Telekinesis: two closed vesica lenses crossed at 90 deg + one floating ring replace the 4-ring bullseye ("the closest
      thing to the old mark Guy rejected"); 6 orbiting chips + 3 hovering chips, sized to read as objects.
  14. Blades: slot bottoms in shadow >= 12 L* under the floor; at range slats merge into 8 bold teeth with two steady side
      glints plus a flash every 1.5 s.
  Also: far-read pairs that must separate (air/blades, water/ice, fire/earth, air/telekinesis); new tests in doc section 7.
  Still owed by the critic's list: repaint the concept board in the foe's perspective to the energy ranks (doc 8).
- Per-school sigils (doc section 6, after the critic's changes; palette hexes from data/vfx.json):
  - **Fire - crown of tongues**: up-pointing triangle (apex away from caster), six forked tongue spokes, band edge
    #c2410f with angular peak-letters, focal M cut 2 deep (body #ff9a2e, core #fff4c8 spine = the only white), embers in
    the cuts (#ffd27a) re-rolled at 15 Hz, radial soot (#2b2321), heat shimmer; idle heat pulse root-to-tip every 0.6 s;
    warning embers flare; crescendo pillar rises out of the tongue cuts, letters burn to smoke; scar black char, embers 3 s.
  - **Water - drowned wave**: three wavy concentric channels + 4 diagonal conduits, cut full of dark glassy water #143c9e,
    crest #e9fbff flecks, wave-hook script #8fc0ff, wet halo; droplets climb 3-6 cm; crests step inward every 0.7 s (drains
    toward the glyph); warning channels boil white; crescendo drains inward into the geyser; scar dries rim-inward 10 s.
  - **Stone - toothed seal**: square x diamond eight-point star in dark grooves with broken gold seams (#ffd08a cap), dark
    band with blocky bracket script, focal raised square block, 7 raised dark stepped teeth (roots of the burst spikes),
    zig-zag cracks, grit #6d6658; nothing turns, a seam pulse travels the cracks; teeth jolt one step at warning; scar: spikes
    stand 5 s, focal block splits.
  - **Air - open gust (never closed)**: dashed open triskele, band = three open ~85 deg arcs, thin pale spiral round an
    empty bright eye (never dark), no glow, body #e0f9ed edge #9fc9bd, swept disc +12 L*, dust heaped at the rim in 3 arcs,
    grit #8d8170 drawn inward; fast dash chase ~1 turn / 1.5 s with a gust stutter every 2-3 s; warning sucks dust into the
    eye; crescendo scatters letters as grit.
  - **Ice - hexagonal frost seal**: the only non-round outline; 6 spokes with frost feathers at +-60 deg; double hex band
    edge #1b6f9a; focal raised two-tone facet (#c9f6ff / #2f9fc8) with dark edges and a star glint; crystals 1-2 steps,
    matte rime patches, cold vapour; still, feathers grow/melt (2.2 s), vertex glints 6 frames hang 0.4 s; scar melts 8 s.
  - **Telekinesis - lens seal**: closed shapes only: two crossed vesica lenses + one floating ring (shadow offset),
    counter-rotating slowly (0.05 / 0.08 turn/s), closed band of C-arc script #bd6cf2 core #f3dcff, dark warped heart (floor
    darkened to 45%) with bright violet rim; chips lifted out of the band (dark sockets) orbit 0.1-0.15 turn/s and bob;
    warning: chips snap to the heart, rings stop dead; crescendo lens lifts with the foe; scar a crush dent, chips crooked.
  - **Blades - ring of edges**: sawtooth ring of 16/20/24 raised steel slats leaning clockwise in tangential slots, hairline
    inner ring and scratches, focal barb in polished steel with a hot glint; proposed palette steel #c9ced6 / #7d848f /
    #3a3f47, glint #fff096, peak #ffffff (never near #f3ead2; only glints emissive); one glint runs round the ring, ratchet
    every 0.5 s; warning slats rise one step and all glint; crescendo slats scythe up and spin closed on the shins; scar
    empty slots + spiral scratches. Great widens the ring but stays medium-deep.

### 3.3 DONE - build (`vfx/rune-sigils`, all pushed except the last)

| Commit | What |
| --- | --- |
| `593441e` | Merge combat/runes (round 8) |
| `28e5330` | Carved layered floor sigil per school: scripts/ordan/vfx/rune_sigil.gd (`RuneSigil`, ~2000 lines: cached cell model per school/size/variant), art/shaders/vfx/rune_sigil.gdshader(+inc, +_add): stepped parallax relief, moon-lit walls and lips, inlay on its energy ranks, chase, far LOD, scar, crater holes; one VoxelShape MultiMesh for raised relief + matter + above-floor tell, buffers allocated once, rewritten at `rune.sigil.grid.fps_step`; data/vfx_rune.json `rune.sigil.*` |
| `a4d08ff` | RuneFx draws the carved sigil instead of the flat glyph decal |
| `e660545` | RuneTrap carves the sigil itself where no RuneFx plays (the blades, a trap alone): the razor rune gets its full sigil. The old flat ring (`_make_placeholder`) is kept ONLY for academy schools with no sigil |
| `1de498d` | Invariant tests tests/data/test_rune_sigil.gd (pure suite) and the fixes they found (blades slats over budget at small/medium -> 2 cubes each; ice and blades scars over 40 voxels thinned; TK heart not darkest at small -> `faint_rank`) |
| `18761a7`, `c231d69` | Film probe, edit tool tools/rune_sigils_edit.py, lab tests/rune_sigil_lab.gd, doc build notes (section 10) |
| `270fc9e` | shots/rune_sigils_before_after.png (old ring + glyph decal vs carved sigil, per school, waiting rune 3/4 view from 4 m) and its stills probe tests/rune_look_stills.gd |
| `492389c` (on origin in `b75c1cd`) | tests/rune_sigils_film.gd rewritten as a lean stage (the game's Rune effect on a RuneTrap, courtyard floor, one wizard) so a take fits memory. If it never reaches GitHub, apply `D_uncommitted_diffs.md` D.5 (the whole commit as a diff); otherwise recreate it: the previous version used the full lab stage and was OOM-killed. |

Relief technique chosen: option 3 (baked relief with stepped parallax in the plate + raised MultiMesh) = high setting.
The stencil plate was NOT built (blind A/B still open). Tests in test_rune_sigil.gd: test_every_school_has_every_layer,
test_outer_cut_is_the_trigger_radius, test_deterministic, test_air_open_telekinesis_closed_and_dark,
test_side_axis_features, test_value_rules (no texel near #f3ead2, white only on focal spine, earth <= #ffd08a),
test_budget_per_size (wait, carve, crescendo, scar), test_reads_at_every_range (far LOD, energy floor, tell standing),
test_stages_and_the_scar. tests/data/test_vfx_rune.gd updated. Files changed vs combat/runes: 24 (CLAUDE.md, shaders,
data/vfx_rune.json, docs/DESIGN.md, docs/style/rune_sigils.md, rune_fx.gd, rune_sigil.gd, rune_trap.gd (+74/-), shots,
tests, tools). **Conflict hotspots with combat/runes and vfx/spell-look: scripts/spells/rune_trap.gd,
scripts/ordan/vfx/rune_fx.gd, data/vfx_rune.json.**

### 3.4 Film and sheet completed in `b75c1cd`

The original seven-take render recipe follows for revisions.
```sh
cd <runelook clone>
ONLY=$sc VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json timeout 3600 xvfb-run -a -s "-screen 0 1600x900x24" $G --path . \
  --resolution 1600x900 --fixed-fps 30 --write-movie $D/$sc.avi -- --probe rune_sigils_film > $D/$sc.log 2>&1
# a take is good when its log has "CUT out" and 6 "SHEET" lines; then:
python3 tools/rune_sigils_edit.py $D shots/rune_sigils.mp4 shots/rune_sigils_sheet.png [BEFORE_DIR AFTER_DIR shots/rune_sigils_before_after.png]
```
All seven takes, the edit and the contact sheet are committed.
For revisions, verify the replacement edit with ffprobe before submitting it to the critics.

### 3.5 REMAINING for B1 (ordered)

1. Use `shots/rune_sigils.mp4` and `shots/rune_sigils_sheet.png` at `b75c1cd`. Re-render when fixes change a take.
2. Run the rune suites (test_ordan_runes, test_rune_sigil, test_vfx_rune, test_runes_data) and the gate in <= 8-suite
   batches; GATE.min = the measured count.
3. Critics round 1 (LOOK + READABILITY/STYLE, briefs in 3.1), each returning PASS/FAIL + defects with school, frame time,
   fix. Up to 3 rounds of fix + re-render + re-judge. Acceptance (from the doc and the critic's changes): every school
   reads as carved layered magic, not a ring; air never closed and never dark-centred, telekinesis closed with darkest
   heart; air/blades, water/ice, fire/earth, air/TK separate at 25 m on foe-camera stills (colour, greyscale,
   colour-blind); nothing near #f3ead2; <= 5% lit pixels above L* 95 while waiting; budget (0 lights, <= 3 draws, <= 120
   voxels at great); the trigger warning beat reads; a far rune is faint but visible.
4. Open items for Guy (doc section 8): the blades steel palette (proposal); raising bible 6.11's rune row from 40 voxels /
   1 draw to 120 voxels / 3 draws (perf OK); the stencil-plate A/B; repaint the concept board in foe perspective.
5. Then merge `origin/main` + current `combat/runes`, put it on an integration run, then promote after runes.

### 3.6 DONE - spell-look audit (`vfx/spell-look-audit@9dda92e`, also inside `vfx/spell-look`)

Files: docs/style/spell_look_audit.md, shots/spell_look_audit.png, shots/spell_look_audit/{in_play,rune,bolt,burst,beam,
nova,wall}.jpg, tests/spell_look_trial.gd (a real wizard in the alchemy toad's trial draws every school x form through
StrokeSynth -> Caster -> trial executor), tests/spell_look_staged.gd (executor art + RuneTrap glyph on the lab stage),
tools/spell_look_audit_sheet.py. One auditor, not the critic panel: scores are a ranking for fix work.
Render caveats: the OOM killer stopped 4 runs; the in-play row exists only for fire, air, telekinesis, blades (water,
earth, ice missing); the wall lab crashes in the renderer when it respawns its dummy (tests/vfx_wall.gd:403), so walls ran
one school per run; the nova lab's aura tiles render empty (aura not judged).

**Main finding:** the bible's lab look is not what players see. Nothing outside tests/ called VfxDirector.play or
NovaFx.play (P3-2 never wired it). The trials drew spells with scripts/creatures/creature_spells.gd placeholders:
`_sigil` (thin ring with 4 inward ticks) for rune, nova and imbue; `_missile_art` (lit cube with 9 sticks) for every bolt;
`director.flash` 7 sparks for a burst; 2 boxes for a beam; a glass-stick fence for curtain walls. A duel rune wore
`RuneTrap._make_placeholder` (ring of 48 boxes + 6-spoke asterisk). All one shape recoloured for 7 schools. Air's unlit
version nearly invisible from the foe; blades' pale #fff096 version a thin white ellipse, close to the Ward's #f3ead2.

**Ranked table, worst first** (scores Rich / Read / Unique / Punch = mean; Lab = toolkit look, Play = what players saw):

| # | Spell (where) | Score | Defect | Upgrade |
| --- | --- | --- | --- | --- |
| 1 | Mark, Tether, Orbit, every school (Play) | 1.0 | Recognizer + grammar handle them, trial executor has no branch: nothing appears | Mark = school sigil branded on the struck part (3-band voxel seal, slow pulse, x2 detonation flash); Tether = cord of school matter with sag and tension shimmer snapping into links (fire ember chain, water braided jet, stone links, air open twisting streaks, ice crystal links, violet bead lens chain); Orbit = 3-5 half-size bolt bodies circling chest height with trails, flaring as they intercept |
| 2 | Raise, Imbue, Mark, Tether, Orbit (Lab) | 1.0 | No form FX: SpellFx._frame falls through to the bolt path | RaiseFx (ground disc 0.3 s, then rise one voxel row a frame with dust skirt), ImbueFx (glyph collapses into wand/body, 1-voxel rim + school idle), MarkFx/TetherFx/OrbitFx; each with lab row + critic |
| 3 | Rune floor mark, all 7 (Play: trial `_sigil`, duel RuneTrap glyph) | 1.25 | Thin ring of dashes + ticks / ring of 48 boxes + asterisk, identical per school, reticle look, no carve/relief/idle; air vanishes at 7 m; blades near Ward colour | Carved layered sigil per school (now B1) |
| 4 | Blades, every form (Lab and Play) | 1.25 | No toolkit entry (TODO(blades) in rune_fx.gd, vfx_beam.json); in play the generic pale cube with sticks | Blades language: blued-steel S-voxel slats, single white edge line, spin + scything arcs, 2-frame glints, hairline cuts; crescent bolt, fan burst, edge-flicker beam, blade-hedge wall, serrated rune ring |
| 5 | Burst, every school (Play) | 1.25 | 7 point sparks, no cone | Play BurstFx (now wired, C) |
| 6 | Nova / Imbue field (Play) | 1.25 | Same static `_sigil` ring as the rune | Play NovaFx + an ImbueFx |
| 7 | Beam, every school (Play) | 1.5 | Two stretched boxes recoloured | Play BeamFx (wired) |
| 8 | Curtain wall fire/water/air/TK (Play) | 1.5 | Fence of translucent coloured bars (earth/ice Breakables fine) | Play WallFx (wired) |
| 9 | Telekinesis Nova (Lab) | 1.5 | One thin WHITE ellipse ring: no violet, no lens | Thick violet lens band 3-4 voxels, dark refraction wake, two ripples at 3 m/s, pebbles lifted at the front; violet rim, never white |
| 10 | Earth Beam (Lab) | 1.5 | Sparse dotted grit line, nearly invisible at 12 m | Dense pebble stream (M/L voxels, 90 deg stepped tumble) round a seam-gold core (emissive every 3rd voxel, L* 85), grinding dust cone + stone sparks at contact |
| 11 | Rune wait mark, every school (Lab RuneFx) | 1.75 | 1-cell dotted glyph line, no band/relief, carve chips like litter, water nearly invisible at 5 m, air spiral reads like ice triangle | As #3; line 2 cells wide at L* 85 |
| 12 | Air Nova (Lab) | 1.75 | Closed dashed ellipse with ticks (breaks air rule) | Three open spiral arms (gaps >= 25%), dust heaped at tips, streaks bent outward |
| 13 | Earth Nova (Lab) | 1.75 | Dark grit ring that doesn't separate from floor | Floor slabs heave a row as the front passes, gold seams, dust skirt, lit crest |
| 14 | Water Burst (Lab) | 1.75 | Flat blue chevron wedge | Thick sheet tearing into falling drops at 60% length, crest on leading edge only, spray |
| 15 | Bolt, every school (Play) | 2.0 | One lit cube + 9 sticks recoloured; weak impact | Play lab bolts (BoltFx / SolidPieces) (wired) |
| 16 | Water Wall (Lab) | 2.0 | Dark noisy curtain; gone by "damaged"; empty break tile | Foam lip + falling bands (bible 4.4), splash skirt, break collapses into 1 m wash + puddle |
| 17 | Earth Burst (Lab) | 2.0 | Glowing hollow cube frame + two soft white puffs (selection box) | 3-6 L chunks skidding + grit, shaded cube dust |
| 18 | Air Burst (Lab) | 2.0 | Dashed closed ellipses (bible 4.2 "3 stacked rings" contradicts the rule) | Three open arcs turning as they open, streaks, dust; fix bible 4.2 |
| 19 | Air Beam (Lab) | 2.0 | Thin dashed line + soft white puff at contact | Refraction tube with two turning ribbons, dust stripping at contact |
| 20 | Ice Nova (Lab) | 2.0 | Sparse cyan dots; only the fade reads | Frost front of crisp shards rising in a crown, stepping out |
| 21 | Ice Beam (Lab) | 2.25 | Thin cyan laser line; small frost crawl | 0.1 m facet segments with dark edges and glints, frost creeping over the contact |
| 22 | Earth Bolt (Lab) | 2.25 | Charged orb = hollow wireframe cube; banded crate in flight; no stone impact | Rough stone of 3-4 stacked blocks with seams, 90 deg tumble, chip burst + dust |
| 23 | Air Wall (Lab) | 2.25 | Sparse vertical dashes (rain) | Denser streaks, refraction, hanging dust, visible deflect |
| 24 | Water Nova (Lab) | 2.25 | Dotted white-blue ring | Low wave that breaks and splashes outward, wet sheen |
| 25 | Water Rune burst (Lab) | 2.5 | Solid dark-blue cylinder (blocky pillar) | Jet narrowing at top, white foam crown tearing into falling drops, splash ring |
| 26 | Water Bolt (Lab) | 2.5 | Dark capsule, flat white cap, long dashed line; tiny white impact | Sloshing slug (wobbling silhouette), crest/foam on the nose, splash sheet on impact |
| 27 | Ice Burst (Lab) | 2.5 | Flat teal bands; small shards | 5-9 large faceted shards with dark edges, frost fan decal |
| 28 | Telekinesis Wall (Lab) | 2.75 | Violet rectangular frame with a circle (picture frame / HUD window) | Irregular lens pane, frame of hanging pebbles and violet rim beads |
| 29 | Fire Rune burst (Lab) | 3.25 | Straight glowing sticks with blown-out white bases (candles) | Tapering leaning curling tongues, white only at one core, dark smoke |
| 30 | Fire Burst / Wall / Nova (Lab) | 3.5 | Flat pancake (burst), single-plane picket (wall) | Depth (2-3 staggered layers), rising embers |
| - | Air/TK bolts, TK burst, earth/ice walls, ice/earth/air/TK rune bursts (Lab) | 3.25-4.0 | Rich enough | - |
| - | Nova aura (Lab) | not judged | Aura tiles empty (lab camera misses the robe) | Fix capture, then audit |

Cross-form defects: soft round white puff blobs after air/TK/earth/ice impacts (forbidden "muddy additive blob" ->
shaded dust cubes or school secondaries); plain rings everywhere (keep closed rings for telekinesis only, with matter);
recoloured copies (Unique = 1 across play rows); thin lines at 12 m (earth/ice/air beams, water/ice bolt trails 1-2 px);
bible 4.2 and 4.6 contradict the newer rules. Suggested order: (1) wire VfxDirector into play; (2) carved rune sigil;
(3) Raise/Imbue/Mark/Tether/Orbit FX + blades language; (4) lab's weakest; (5) cross-form defects + bible text.

---

## 4. Workstream C - Spell look upgrade (workflow `wf_25221d15-0fd`, branch `vfx/spell-look`)

> **Chapter card**
>
> **20 Dec continuation** · The combined build uses the presenter during actual bot play. `3cc3b10b` removes the self-reference in Burst prop contacts. Presentation upgrades and independent visual acceptance remain separate.
>
> **Original branch record**
>
> - **Goal:** Guy, 20 Dec: richer looks for every spell ("RUNES AND SPELLS LOOK RICH"). Guy, 20 Dec 13:25: in parallel, improve the aesthetics of the **magic walls**.
> - **Branch / clone:** `vfx/spell-look` @ `1ba1973` (GATE.min 754). Clone: `/home/user/work/spelllook`. Workflow `wf_25221d15-0fd`. The group branches `vfx/spell-look-<group>` are not created yet.
> - **Design docs:** `docs/style/spell_vfx_bible.md`, `docs/style/effects_bar.md`, `docs/style/spell_look_audit.md`.
> - **DONE:** Stage 1 "Wire" in code (4.4): SpellPresenter, the trial and duel executors, and a gate test. The toolkit is finally used in play (root finding 4.1).
> - **IN PROGRESS at handover (16:00 UTC):** Rendering `spell_look_wired.mp4`, segment by segment (the fire segment is done; OOM retries).
> - **REMAINING:** 4.6: the wired film and the full gate; the wire check (verifier plus in-play look critic, up to 2 rounds); 5 upgrade groups (walls first, 3 critic rounds; the others 2); merge plus runes round 8, the sigils and the newest spell-physics; the final film and the 3-critic panel; integrate and promote.
> - **OPEN DEFECTS:** Lab issues to expect (end of 4.6). The audit's worst-first list is in 3.6. Not yet in play: Raise, Imbue, Mark, Tether, Orbit form FX.
> - **Deliverables to show Guy:** `spell_look_wired.mp4` and its sheet; `spell_look_<group>.mp4` and sheets; `spell_look.mp4`; `spell_look_before_after.png`.

### 4.1 Root finding

The VFX toolkit (VfxDirector -> SpellFx + BoltFx / BurstFx / BeamFx / WallFx / NovaFx / RuneFx, built and critic-passed
in the lab by workflow `wf_392d6d94-e68` "spell VFX language" and the form-* branches) was **never used in play**. The
trials used placeholders in scripts/creatures/creature_spells.gd (`_missile_art`, `_sigil`, `_box`, `director.flash`);
duel runes used `rune_trap.gd _make_placeholder`. So upgrading lab looks changed nothing a player sees until wired.

### 4.2 The workflow plan, copied (script ordan-spell-look-upgrade)

Phases: Wire -> Wire check (<= 2 rounds) -> Upgrade (5 groups in parallel worktrees, each with its own critic rounds) ->
Merge -> Panel (3 critics, <= 2 rounds). W=/home/user/work/spelllook, SHOTS=/tmp/claude-0/s/000975821764/scratchpad/shots.
Common brief adds: OUT OF SCOPE (owned elsewhere; wire so they plug in later): the rune floor sigil (`vfx/rune-sigils`),
rune mechanics (`combat/runes`), creature hit reactions (`beasts/bestiary`), Raise/Imbue/Mark/Tether/Orbit form FX (the
new-forms VFX work). Prefer the light lab stage over the full trial room (OOM). Contracts (scripts/contracts) change only
with the lead's OK: if a merge brings a contract change keep it but list it. Pure suites:
`$G --headless --path . --script res://tests/run_suites.gd`.

- **Wire** (brief): first `git merge origin/vfx/spell-physics` (conflicts expected in data/tuning.json,
  docs/tech/knockback.md, scripts/casting/grammar/grammar.gd: keep both intents; the physics branch's Bolt is a live
  SolidPieces body - its visuals ride on that body); import + pure suites. WIRE THE VFX TOOLKIT INTO PLAY: one
  presentation path for every cast: in the trials (creature_spells executor) and in a duel, VfxDirector plays the form's
  FX (Bolt on the live physical body, Burst cone, Beam, Wall curtains for fire/water/air/telekinesis, Nova wave, Rune via
  RuneFx), the school's impact at the physical contact point; remove the placeholder art. Forms with no FX (Raise, Imbue,
  Mark, Tether, Orbit, and blades everywhere) get a clear temporary hook + TODO naming who builds them, but blades must not
  fall back to the generic cube: nearest school matter until the blades group lands. Keep budgets (pools,
  ClutterGovernor, light pool); no per-frame allocation. Gate test: every school x form cast in play spawns its form FX
  (not the placeholder) and frees it; determinism. Render ${SHOTS}/spell_look_wired.mp4 (~40 s: a wizard in the trial
  room or the lab stage casting the 7 MVP schools' Bolt, Burst, Beam, Wall, Nova at a creature/dummy, from the caster and
  from the foe at 12 m) + ${SHOTS}/spell_look_wired_sheet.png. Look at the frames. Commit, push.
- **Wire check** (parallel, schema {pass, summary, issues[]}):
  - VERIFIER: at HEAD run import, pure suites, gate; probe every school x form in play (trials executor and duel) plays
    the VfxDirector FX, never the old placeholders (grep and runtime); FX freed; budgets respected; no errors in a headless
    trial run (`--fixed-fps 30 --quit-after 600`). Do not commit.
  - IN-PLAY LOOK CRITIC: frames from spell_look_wired.mp4 + sheet vs shots/spell_look_audit/in_play.jpg (the before). Do
    lab looks show in play? anything still a box, ring, blob, recoloured copy? read from the foe at 12 m? impacts at the
    physical contact? Do not render.
  - If either fails: a fix agent fixes, re-tests, re-renders; up to 2 rounds.
- **Upgrade**: each group agent works in its own git worktree, creates branch `vfx/spell-look-<group>` from
  origin/vfx/spell-look (which then has the wiring). Each look per bible + effects_bar: layered (core, matter,
  secondaries, dust), the school's shape language, anticipation -> release -> impact -> dissipation, readable from the foe
  at 12 m and in greyscale; touch only its form's files and data plus append-only shared lists; run its lab
  (tests/vfx_*.gd) and affected gate suites; render ${SHOTS}/spell_look_<group>.mp4 (each changed spell: cast,
  flight/peak, impact, real time then x0.5; caster view + foe 12 m) and ${SHOTS}/spell_look_<group>_sheet.png with the
  audit's before tile beside each after tile; commit, push. Then a per-group INDEPENDENT EFFECTS CRITIC (dense frames +
  sheet; judge each spell against the audit's complaint and effects_bar.md: rich, unique per school by shape and motion -
  air vs TK side by side in greyscale - readable at 12 m, punchy release and impact, no flat shapes/rings/blobs/puffs,
  voxel style; returns spell, second, fix). Fix rounds: **walls 3, others 2**; leftovers are reported as "OPEN AFTER N ROUNDS".
- **Merge**: merge origin/vfx/spell-look-nova, -beam, -walls, -boltburst, -blades into vfx/spell-look; import, pure suites,
  full gate (GATE.min = measured). Deliverables Guy sees: ${SHOTS}/spell_look.mp4 (~60-75 s, IN PLAY, not the lab: a real
  map or the trial room, a duel-like exchange where the 7 MVP schools and blades cast Bolt, Burst, Beam, Wall and Nova at
  a foe, **a dedicated walls segment (every school wall raised, struck and broken)**, caster view and foe 12 m view, a slow
  x0.5 replay of the best impacts) and ${SHOTS}/spell_look_before_after.png (per form, the audit's in-play before vs now).
- **Panel** (3 independent critics, <= 2 rounds, fix agent between): READ (foe at 12 m, greyscale, 3 colour-blind modes:
  every school and form told apart in 0.5 s by shape and motion; air vs TK side by side; thin lines; clutter); MOTION/TIMING
  (anticipation -> release -> impact -> dissipation, weight, punch, visual follows the physical contact, pops or empty
  frames); CRAFT/MATERIAL (rich layers/matter/secondaries, voxel-stepped, shaded not muddy additive, no plain
  ring/box/blob/puff, night academy contrast, Ward colour reserved).

### 4.3 The five upgrade groups - briefs copied verbatim-in-substance, status

None has started (no `vfx/spell-look-<group>` branch exists on origin). Audit item numbers in brackets.

1. **nova** - NOVA for every school: telekinesis [#9] a thick violet lens band with refraction wake, ripples, lifted
   pebbles; air [#12] three OPEN spiral arms, dust heaps, never a closed outline; earth [#13] floor slabs heave a row, gold
   seams, dust skirt; ice [#20] frost front of crisp shards in a crown; water [#24] a low wave that breaks and splashes,
   wet sheen; fire depth and embers. Also fix the lab aura capture and judge the nova aura. Update bible 4.6 (no plain ring).
   Critic rounds: 2. Status: NOT STARTED.
2. **beam** - earth beam [#10] dense pebble stream round a seam-gold core, grinding dust cone, stone sparks at contact; air
   beam [#19] refraction tube with two turning ribbons, dust stripping; ice beam [#21] facet segments with dark edges and
   glints, frost creep; and fix thin lines at 12 m for EVERY beam (fire, water, telekinesis too). Critic rounds: 2. NOT STARTED.
3. **walls** - **Guy asked for this specifically on 20 Dec: "improve the aesthetics of the (magic) walls".** Today: the water
   wall is a flat blue slab with white stripes, the air wall sparse dashes (rain), the telekinesis wall a picture frame, the
   fire wall a single-plane picket, earth/ice walls plain Breakable blocks. Give EVERY school wall (fire, water, earth, air,
   ice, telekinesis, blades) a rich, beautiful, unmistakable look through its whole life:
   - **RAISE**: grows out of the floor from the drawn line with anticipation: a ground crack/line of the school matter,
     then it rises row by row with a dust skirt.
   - **IDLE** per school: fire tongues that lean and curl, embers and smoke; water falling bands with a foam lip,
     refraction and a splash skirt; earth stacked stepped stone with seams, moss and chipped edges; air dense open streaks
     with refraction and hanging dust, never a closed shape; ice clear faceted crystal with dark edges, inner cracks, frost
     at the base and rim glints; telekinesis an irregular violet lens pane with a warped dark heart, floating pebbles and
     rim beads, never a rectangle; blades a turning hedge of upright blued-steel blades with edge glints.
   - **HIT REACTION**: each spell that strikes it shows where and how hard by the spell physics law: splash, scorch, crack
     and chip, ripple, deflect streaks, frost bloom, sparks off steel.
   - **DAMAGE STATES**: visibly weaker as durability drops.
   - **BREAK / EXPIRE**: earth and ice fall into real physical pieces; water collapses into a wash and puddle; fire
     gutters into smoke and embers; air disperses into dust; telekinesis drops what it held; blades fall and clatter -
     never a pop or an empty frame.
   - Size (small/medium/great) scales it; readable from both sides at 12 m; must not hide a wizard completely from the foe
     where DESIGN says the wall is see-through; within budgets. Wall lab rows for every school, the 2.3 gate, bible 4.4 updated.
   - Known lab bug to fix first: the wall lab crashes in the renderer when it respawns its dummy (tests/vfx_wall.gd:403).
   - Physics already there (from spell-physics merge `4dadab2`): earth/ice walls are WallFx segments that ARE Breakables
     (any break brings the wall down); fire/water/air/TK are media, dropped when it breaks; medium walls bend spells by momentum.
   Critic rounds: **3**. Status: NOT STARTED (the workflow was paused at 13:25, WIP commit `5f325c2`, to add this group, then resumed).
4. **boltburst** - earth bolt [#22] rough stacked stone with seams, 90 deg tumble, chip burst and dust, no wireframe-cube
   charge orb; water bolt [#26] sloshing slug, crest on the nose, splash sheet; water burst [#14] thick sheet tearing into
   drops at 60%; earth burst [#17] L chunks skidding, shaded cube dust, never a selection box; air burst [#18] three OPEN
   arcs that turn as they open (fix bible 4.2); ice burst [#27] 5-9 large faceted shards, frost fan decal; fire burst depth
   [#30]; cross-form: replace every soft round white puff blob after air/TK/earth/ice impacts with shaded dust cubes or the
   school's secondaries. Critic rounds: 2. NOT STARTED.
5. **blades** - THE BLADES LANGUAGE in the toolkit [#4]: palette in data/vfx.json (blued steel, a single white edge line,
   never close to Ward #f3ead2), thin S-voxel slats, spin and scything arcs, glints that hang 2 frames, hairline cuts;
   Bolt = spinning crescent of 3 slats; Burst = fan of 5-7 skimming blades; Beam = stream of edge flickers; Wall = turning
   hedge of upright blades; Nova = ring of scything blades thrown out (open arcs, not a plain ring); impacts slice (cut
   lines, not puffs). Add blades rows to every lab and to the 2.3 gate. (The blades RUNE sigil belongs to
   `vfx/rune-sigils`: do not touch rune_fx.gd.) Must also remove the `vfx.play.stand_in` blades -> ice entry and the
   TODO(blades group) in spell_presenter.gd. Critic rounds: 2. NOT STARTED.

### 4.4 DONE - the wiring (on `vfx/spell-look`, pushed)

| Commit | What |
| --- | --- |
| `4dadab2` | Merge origin/vfx/spell-physics. Conflicts kept both intents: tuning.json (runes + physics keys); knockback.md (fix round 2 = section 10, runes in play = section 11); grammar.gd (mark and tether keep their own speeds; mark lands with no push, mass_kg, momentum 0, carries weight against cover as extra.cover_momentum; other forms take physics C1 momentum `_form_k`); knockback.gd (guarded()/lying/ward keep-feet; rune_push uses guarded() and no longer re-fells a rising man); spell_hits.gd; courtyard.gd; spell_fx.gd (WallFx draws, physics rides it). GATE.min 727 + 27 = **754** |
| `62adf1d` | scripts/ordan/vfx/spell_presenter.gd (`SpellPresenter`): one presentation path. SpellFx learns at_release / strike / graze / spent and draw_only; BurstFx and WallFx skip their own physics when an executor owns the blow; a rune's RuneFx is made on release so an executor can trip/put it out before its first frame. data/vfx.json `vfx.play.*` |
| `eff6790` | Trials (creature_spells.gd): every cast through SpellPresenter (draw-only mode). Bolt rides the live shot, `strike()` at the sweep's contact (body, cover, floor, pool), `graze()` on a bounce, `spent()` out of range; Burst = BurstFx cone, strikes where it landed; Beam = BeamFx on the executor's sweep; curtain walls = WallFx (earth/ice stay Breakable panels); Nova = NovaFx wave then the school's aura while the field pulses; Rune = RuneFx tripped by the field; backfire at the wand. **Removed: `_missile_art`, `_sigil`, `_look`, the 7-spark flash, the two-box beam, the glass-stick fence.** |
| `5ea74bb` | Duel: scripts/spells/duel_spells.gd (`DuelSpells`, attached by scripts/main.gd and scripts/ordan/hub/academy_session.gd), physical mode: Bolt = SpellFx's live SolidPieces/EnergyBody piece; Burst and Nova = area blows through HitQueue (Knockback throws from the centre); Beam = SpellPhysics.beam_contact / beam_window; Wall = WallFx media + Breakables; Rune = carves its RuneTrap and attaches the RuneFx look |
| `663527d` | Gate test tests/test_spell_look_wired.gd (in GATE.txt): test_every_school_and_form_cast_in_the_trials_plays_its_fx, test_bolt_impact_plays_at_the_contact, test_forms_with_no_look_go_through_the_hooks, test_duel_casts_play_the_physical_spell, test_wired_looks_are_deterministic. Last measured: a 6-suite run (test_spell_look_wired, test_trial_spells, test_spell_wall, test_spell_through, test_spell_knock, test_air_tk_distinct) = 26 ok, 0 failed. The full gate has not been re-run since the wiring. |
| `130b22b` | Film probe tests/spell_look_wired_film.gd (lab stage, caster + foe views, every cast through DuelSpells); DuelSpells takes any duel stage that lists its wizards; audit doc section 6 "what is wired" |
| `5f325c2`, `e209cc6`, `1ba1973` | WIP at pause (walls group added); merge origin/main; hitches.txt ignored |

Temporary rules in code (to be replaced later):
- `vfx.play.stand_in` (data/vfx.json): a school with no look is drawn as the nearest MVP school's matter: blades -> ice
  shards (TODO(blades group)); every other school by its physics class: stone/metal/bone/organic/body/borrow -> earth,
  brittle/edge -> ice, liquid/shade -> water, plasma/light/electric -> fire, gust/wave/temporal/phantom -> air,
  field/force/mind -> telekinesis.
- `SpellPresenter.form_hooks[form] = Callable(d: VfxDirector, o: Dictionary) -> SpellFx` for Raise, Imbue, Mark, Tether,
  Orbit (TODO(new-forms VFX work)). Until then Imbue wears the school's NovaFx aura on the caster, Raise is its Breakable
  pillar, Mark/Tether/Orbit have no executor in play and draw nothing.
- Still in play and owned elsewhere: RuneTrap's lit glyph over the RuneFx until `vfx/rune-sigils` merges (the
  integration film shows the "old thin rune ring"); creature behaviour flashes (`beasts/bestiary`).

### 4.5 IN PROGRESS (stage `Wire`, 4th attempt after restarts)

Code is done. The interrupted run was rendering `spell_look_wired.mp4` per school with /tmp/claude-0/s/000975821764/scratchpad/wfilm/
(seg.sh, all.sh; schools fire water earth air ice telekinesis blades). Fire segment exists (2 casts logged, Godot was
OOM-killed with exit 137 at the end and retried). The film + sheet (spell_look_wired_sheet.png) are not done; then the
agent commits/pushes and the Wire check starts.

### 4.6 REMAINING for C (ordered, with acceptance)

1. Finish spell_look_wired.mp4 (~40 s; 7 MVP schools x Bolt, Burst, Beam, Wall, Nova; caster + foe 12 m views) and its
   sheet. Run import, pure suites and the FULL gate (batches of 8; GATE.min = measured, currently 754).
2. Wire check: VERIFIER (grep shows no `_missile_art|_make_placeholder|func _sigil|director.flash` in play paths; runtime
   probe every school x form in trials and duel plays the FX and frees it; budgets; a headless trial run
   `--fixed-fps 30 --quit-after 600` without errors) + IN-PLAY LOOK CRITIC (compare to shots/spell_look_audit/in_play.jpg;
   nothing still a box/ring/blob/recoloured copy; reads at 12 m; impacts at the physical contact). Fix, <= 2 rounds.
3. Upgrade groups (4.3), each on `vfx/spell-look-<group>` from the wired `vfx/spell-look`, with its own lab, film
   spell_look_<group>.mp4 + sheet (before tile beside after tile), and independent critic rounds (walls 3, others 2).
   Suggested priority given Guy's explicit request: **walls first**, then blades, boltburst, nova, beam.
4. Merge the five into `vfx/spell-look`, full gate, then merge current `combat/runes` (round 8) and `vfx/rune-sigils` (so
   the sigil replaces RuneTrap's lit glyph; watch rune_trap.gd / rune_fx.gd / vfx_rune.json conflicts) and the newest
   `vfx/spell-physics` (02 notes 9 newer physics commits missing).
5. Final in-play film spell_look.mp4 (60-75 s, real map or trial room, duel-like exchange, dedicated walls segment,
   caster + foe 12 m, x0.5 replay) and spell_look_before_after.png. Panel of 3 critics (READ, MOTION/TIMING, CRAFT),
   <= 2 fix rounds; report anything still open to Guy.
6. Then onto an integration run, then promote.

Known lab issues to expect: wall lab renderer crash on dummy respawn (vfx_wall.gd:403); nova lab aura capture empty;
trial room too heavy for a small machine (use the lab stage).

---

## 5. D - VFX for the 21 non-MVP schools (later; no workflow yet)

> **Chapter card**
>
> - **Goal:** From the lead's notes: the spell-physics sheet shows placeholder looks for most non-MVP schools. Every school must read as itself (bible).
> - **Branch / clone:** None yet. Start it from `vfx/spell-look` after that branch lands.
> - **Design docs:** `docs/style/spell_vfx_bible.md`, `data/vfx.json`, `data/schools.json` (the 21 schools with `mvp: false`).
> - **DONE:** Nothing.
> - **IN PROGRESS at handover (16:00 UTC):** Nothing.
> - **REMAINING:** A per-school workflow: Bolt first, then the other forms, each school with independent critics. See also Part 7.4.
> - **OPEN DEFECTS:** The placeholder list in this section. Arcane `#ffffff` and light `#fffbe0` must be checked against the Ward colour rule.
> - **Deliverables to show Guy:** A per-school film and sheet.

From the lead's notes, after spell-look lands: spell_physics_sheet.png (`vfx/spell-physics` deliverable) shows
placeholder looks for: telekinesis bolt (nothing visible on contact), sound (a plain dotted ring - forbidden), lightning
and arcane (white blobs), time, shadow, metal, nature, beasts, psychic, light. Plan: a per-school VFX workflow for the 21
non-MVP schools, **Bolt first, then the other forms**, each with independent critics, launched after `wf_25221d15-0fd` lands.
The 21 (data/schools.json, mvp false): lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane,
time (launch schools, `family` elements/forces/mind/life_death/meta) and gravity, space, alchemy, size, illusion, sound,
nature, light, animation, beasts, chaos (academy schools, `academy: true`). Today they are drawn through
`vfx.play.stand_in` by physics class (4.4) and, for runes, the old flat ring (RuneTrap keeps it for schools without a
sigil). Each needs: a palette + shape language entry in data/vfx.json and the bible (2.x), a sigil page in
rune_sigils.md, and the rune mechanics of 2.4 item 7. Note arcane's school colour is #ffffff and light's #fffbe0: both
must be checked against the Ward's #f3ead2 rule.

---

## 6. Deliverables index

| File | Where | State |
| --- | --- | --- |
| docs/style/rune_sigils.md | `vfx/rune-sigils` | done (sections 1-10) |
| shots/rune_sigils_concept.png, tools/rune_sigils_concept.py | `vfx/rune-sigils` | done (board not yet repainted to critic rules) |
| shots/rune_sigils_before_after.png | `vfx/rune-sigils` @ 270fc9e | done |
| shots/rune_sigils.mp4, shots/rune_sigils_sheet.png | `vfx/rune-sigils` | done at `b75c1cd` |
| docs/style/spell_look_audit.md, shots/spell_look_audit.png, shots/spell_look_audit/*.jpg | `vfx/spell-look-audit`, `vfx/spell-look` | done (section 6 only on spell-look) |
| runes_effects.mp4 / runes_effects_sheet.png | Claude's machine shots dir (not in git) | round 8 render interrupted |
| spell_look_wired.mp4 / _sheet.png | Claude's machine shots dir | interrupted |
| spell_look_<group>.mp4 / _sheet.png, spell_look.mp4, spell_look_before_after.png | Claude's machine shots dir | not started |
| docs/tech/knockback.md section 11 (runes in play, 11.x round 8) | `combat/runes` | done |

Renders that are not in git need to be recreated on your machine (they are outputs of the probes listed above).
