<!-- Ordan handover, part 5. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 5. Knockback, voxel loss, solid spell matter, spell physics, gore (sever / bisection)

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

> Original notes from 20 Dec 2026, ~15:45 UTC. The 16:35 UTC handover snapshot is in 00_START §0.6. All workflows stopped. Earlier journals, attempts and render paths below are historical. Cross-references "01..07" / "section 0N" mean Part 1..7 of this handover.

Snapshot: 20 Dec 2026, about 15:45 UTC. Repo: https://github.com/guymov217/Mage_game.git. Every branch named below is pushed to
`origin`. Commit hashes are the branch heads at the time of writing; run `git fetch origin` and compare before you continue.

This section covers five linked workstreams that make up "the hit path" (what happens when a spell meets a body or a thing):

| # | Workstream | Branch | Head | Claude workflow (runId) | State at snapshot |
|---|---|---|---|---|---|
| A | Knockback (every hit pushes, blasts throw) | `combat/knockback` | `09d5223` | wf_f9446fff-a72 | Fix round 2 code committed; the round-2 film re-render and the round-3 verify/critic never ran (usage limit). Paused. |
| B | Voxel loss (every hit takes voxels at the impact point) | `body/voxel-loss` | `01857da` | wf_f1d62d8a-583 | Fix round 1 committed plus later polish; verify/critic round 2 never ran (usage limit). Paused. |
| C | Solid spell matter (matter never passes through a body) | `vfx/solid-matter` | `7b85aa2` | wf_c5c9e6b9-e93 | Fix round 1 agent stopped (re-rendering the reel); critics round 2 not run yet. |
| D | Spell physics (every spell is physical) | `vfx/spell-physics` | `097fa9f` | wf_c3e5db93-792 | Build stage stopped (rendering the film); verify/critic rounds not started. |
| E | Gore showcase: sever any part, head, body cut in two, demo video | `body/sever-anything` | `45d8df4` (16:14, `Fx.ground_only`) | wf_6d699947-104 | Build stage stopped (rendering the gore video chapters); verify/critic rounds not started. |

Dependency order (each builds on the previous): A and B are merged into C, D and E. C is merged into D. Everything except D and
the newest C head is merged into `integration/2026-12-19-a` (details in section 7).

Ground rules for all five: CLAUDE.md on `main` (Part 1 §3 checklist, Part 0.5). In short: every spell is physical; spell matter is solid (energy bodies also stop at the first contact on `vfx/spell-physics`); every hit knocks back and takes voxels at the impact point; sever any part incl. the head, bisection, never hollow, traps never sever, one part per spell, two stages; no hitstop online; contracts only via the lead; no magic numbers; integrate often.

## 0. How to work on these branches (commands)

```
export G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64     # Godot 4.7.2 stable, Jolt physics at 120 Hz (or your own path)
export GODOT="$G"   # tools/gate.sh, check.sh and run_tests.sh read $GODOT; without it they fall back to /opt/godot/...
$G --headless --path . --import                          # once per fresh clone (no .godot folder yet)
$G --headless --path . --script res://tests/run_suites.gd   # the pure suites (tests/data/*), fast
sh tools/gate.sh test_a,test_b,...                        # the physics gate; AT MOST 8 suites per run, ONE Godot at a time
# full gate = every name in tests/GATE.txt, in runs of 8; the UNIQUE ok count (grep -hoE '^ok +[^ ]+' logs | sort -u | wc -l) must be >= tests/GATE.min (never lower GATE.min to hide a loss)
# renders (no GPU on the build machine: lavapipe + xvfb):
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 \
  --fixed-fps 30 --write-movie out.avi -- --probe <probe_name>
ffmpeg -i out.avi -c:v libx264 -pix_fmt yuv420p out.mp4
```
- The runner's suite filter is a SUBSTRING match (`tests/runner.gd`, `f.contains(o)`): count unique test names across chunks, never the sum.
- Memory on the build machine was ~15 GB shared by many agents: renders peaked at 2-2.6 GB and were often OOM-killed (exit 137).
  The probes support resuming a render from a time (RFROM for the gore probe; SEG for the spell physics film; ONLY for the solid lab).
- Claude's commit messages ended with two trailer lines (Co-Authored-By / Claude-Session); do not copy them (use your own
  attribution only if Guy wants one). No model names in repo files.
- Never push to `main` directly; promotion to main is a separate step (section 8).
- Deliverables (videos and contact sheets for Guy) were written to a scratch folder on Claude's machine, which ChatGPT will NOT have.
  Earlier copies were already sent to Guy. None of the mp4/png deliverables are in the repo: re-render them from the probes below.

---

## A. Knockback

> **Current chapter card, 20 Dec**
>
> - **DONE** · `combat/knockback-gpt` includes the original `09d5223` and the current main rules. `633a8ab8` preserves simultaneous bolt pushes and protects recovery across schools. `d014027` stabilizes one-voxel contact and bounds ordinary kick damage by measured momentum while retaining the shove.
> - **Verification** · 548 distinct physics checks and 109 pure checks passed. The old 555 included seven repeated wizard_look and three repeated wizard_inside checks. Three additional tests bring 545 to 548, with 558 raw lines. No threshold was relaxed.
> - **Integration** · `7d5ce64` includes the new pushes and a separate torso recovery case. Its original shoulder recovery scenario still gets full impulse. The added torso case checks tier, lift, speed cap and physical ability. See [PROGRESS.md](PROGRESS.md) for round 3 evidence and any remaining feel or visual review.
> - **NEXT** · Check the latest combined build against A.3 and A.4. Keep source branches and main unchanged.

### Original card for `combat/knockback` at `09d5223`

> **Chapter card**
>
> - **Goal:** CLAUDE.md (Guy): "EVERY HIT KNOCKS THE VICTIM BACK, BY THE SPELL'S POWER AND BY BLASTS". Real impulses on the ragdoll; tiers rock, stagger, knockdown and fly.
> - **Branch / clone:** `combat/knockback` @ `09d5223` (GATE.min 555). It is contained in the integration branch. Workflow `wf_f9446fff-a72`: QUEUED, not started again.
> - **Design docs:** `docs/tech/knockback.md` (§10.1 answers round 2; §9.7 and §10.6 are open).
> - **DONE:** A.1: the model, tiers, blasts, tests, and fix rounds 1-2 committed.
> - **IN PROGRESS at handover (16:00 UTC):** Nothing is running.
> - **REMAINING:** A.4: merge main, re-render the film, run the round-3 verifier and feel critic, then promote FIRST.
> - **OPEN DEFECTS:** A.3 (7 items), plus the round-2 verifier and critic lists in A.2.
> - **Deliverables to show Guy:** `knockback.mp4` (a 2×2 grid, 10 segments, with sound) and `knockback_sheet.png`.

Script: `ordan-knockback-wf_f9446fff-a72.js` (Design -> Build -> up to 3 rounds of [independent verifier + combat-feel critic in
parallel] -> Fix). Pass requires BOTH verifier and critic `pass: true`.

### A.1 DONE (committed on `combat/knockback`)
- `scripts/spells/knockback.gd` (`Knockback`, attached per map: `Knockback.attach(courtyard)`), `scripts/spells/knockback_model.gd`
  (`KnockbackModel`: pure maths, `tier_for`), hooks in `scripts/spells/hit_queue.gd` (`pJ`: point events' J kept apart; area events
  only via `HitQueue.push_area`), small hooks in `scripts/fighter/fighter.gd` OUTSIDE `apply_hit` (`keep_feet_t`, `legs_loose_t/k`,
  `reel(...)` two extra args), `scripts/ordan/wizard_hat.gd` (`hold_t`), `scripts/game/fx.gd` (`lit_dust`, kind `dust_lit`).
- Doc: `docs/tech/knockback.md` (sections 1-10; section 10 = fix round 2, 10.6 = open items). DESIGN.md has the Hebrew rule line
  ("כל פגיעה הודפת את הנפגע...").
- Model: J from the spell's momentum (mass x speed; size, charge, perfect raise it); tiers rock / stagger / knockdown / fly; blast =
  push away from centre with falloff + lift; airborne flies further; per-school push (air, water push more); TK grips then throws
  (never like air); Ward halves the push and keeps him on his feet; caps (`dv_soft` [5.5, 0.35, 7.0], `vy_max` 4.5); no juggling
  (`Knockback.guarded(f)`: down, rising, gripped, or within `cc_immunity_s` after standing => stagger at most).
- The school push does NOT use a contract field: `HitEvent.push` was withdrawn; it rides as `ev.set_meta("knock_push", k)`
  (`KnockbackModel.set_push`, `event_k`). `git diff main -- scripts/contracts/` is empty on this branch.
- Tests: `tests/test_ordan_knockback.gd` (13 tests: tiers, airborne, blast falloff, air/water/ward, off-centre turn, thrown into a
  breakable + caps, dead + TK grip, no juggling, one push per spell + ground blasts + determinism, ward keeps feet and hat, throw arc and
  skid, caps on result, medium bolts never knock down), `tests/data/test_knockback_math.gd`. Probes (not in gate):
  `tests/knockback_audit.gd`, `tests/knockback_film.gd`.
- Gate at 09d5223: run_suites 109/0 failed; full gate 545 unique ok, 0 failed; `GATE.min` 555 (main's 542 counted in 4 chunks + 13).
- Measured (knockback.md 10.3): small/medium/great bolt 0.08 m / 0.60 m (not down) / 3.95 m; medium standing vs in a jump 0.60 / 1.64 m;
  J 31 fire/air/water/warded 0.59/0.97/0.76/0.10 m; warded great bolt = stagger 2.60 m/s, standing at +1 s; TK J5 every 2.4 s for
  12 s -> standing 12.00 s; corpse TK vs air part-velocity deviation 0.19 vs 1.81 m/s; throw apex 0.24 m, tumble 113 deg, skid 0.58 m.

### A.2 Critic history
- Round 1 verifier + critic: failed; fixed in `b424db2`, `add98fd`, `174a1ff`.
- Round 2 (on `174a1ff`): verifier FAIL (TK tiny touch floors him forever; juggling while rising; bolt+blast double push; ground
  blast at feet no push; TK on corpse = air; HitEvent.push unapproved; main not merged). Critic FAIL (Ward did not keep him up;
  thrown body = rigid plank, stops dead; rock/stagger unreadable from caster cam; hitstop on empty frame; two wizards rise through
  each other; victim cam hidden by debris; hats confetti; glowing dust; weak body sounds; late shoulder turn).
  All 16 items have a code answer in knockback.md 10.1 (commit `7bf12be` "WIP saved when the usage limit stopped the agent" holds the
  bulk of it, then `3dd9edf` merge main, then `09d5223`).
- Round 3 verifier/critic: NEVER RAN (the fix-r2 agent was stopped three times by the usage limit while re-rendering the film).

### A.3 OPEN (knockback.md 10.6 and 9.7)
1. The film `knockback.mp4` (2x2 grid, duel/side/victim cameras, ten segments, sound) and `knockback_sheet.png` were NOT re-rendered
   after fix round 2. Probe: `--probe knockback_film` (tests/knockback_film.gd). FeelService hitstop/kick is film-only (it lives in
   the VFX branch build).
2. The rock tier does not reach the critic's "head moves >= 15 px at 960x540 within 0.1 s at 12 m": physics alone gives 0.08 m in
   0.1 s, peak 0.25 m at 0.3 s. Needs a presentation pose layer on top of the ragdoll (not built).
3. Mid-flight hip flex still small (23-33 deg).
4. Wrecksmith's own rise can stall after a great throw (stood bent until 10.6 s in one gate order). Owner: the Fighter, not knockback.
5. Severed pieces can fly through the perimeter wall/floor (collision mask / CCD of severed pieces): for sever/voxel-loss owners.
6. Question for Guy: can a wizard who is down (1.2-1.4 s + rise) raise the Ward or cast?
7. Runes: the per-rune knockback hook (`Knockback.rune_push`, `own_push`, `rune_ward_k`) lives on `combat/runes`; its "rising: fall
   again" branch must call `Knockback.guarded()` or juggling comes back.

### A.4 Original round 3 verification brief

The continuation branch has the new rules, fixes and measured gate. Preserve the criteria below for replaying the review. Step 4 is on hold.
1. Merge latest `origin/main` (4 CLAUDE.md commits ahead) into `combat/knockback`; re-gate in chunks; `GATE.min` = measured.
2. Re-render the knockback film + sheet on the head (probe above). Look at frames yourself.
3. Run an independent round-3 verifier (probes like the round-2 ones: TK J5 every 2.4 s for 12 s must stand >= most of the time;
   great bolt at each rise must not re-floor him; bolt+Burst same part same step P equal to bolt alone; Burst at his feet r 1 m pushes;
   TK on a corpse parts deviation << air) and a combat-feel critic (scores >= 4/5 on: power readable in 0.5 s, tiers distinct, throw
   weight, reaction at the hit point, landing/skid/get-up, hitstop/kick, fair, sound sync). Acceptance: both pass.
4. Then it is first in the promotion queue (section 8).

---

## B. Voxel loss (`body/voxel-loss`, head `01857da`)

> **Chapter card**
>
> **20 Dec continuation** · `7d5ce64` preserves the full impulse for the new recovery checks. Check voxel loss independently of knockback before accepting the old visual criteria.
>
> **Original branch record**
>
> - **Goal:** CLAUDE.md (Guy): "EVERY HIT TAKES VOXELS FROM THE BODY AT THE POINT OF IMPACT", each element its own way, and pieces fall as real chunks.
> - **Branch / clone:** `body/voxel-loss` @ `01857da` (GATE.min 546). It is contained in the integration branch. Workflow `wf_f1d62d8a-583`: QUEUED.
> - **Design docs:** The DESIGN.md rule lines (~60-64, and the clothes line ~118). The `chip.*` keys in `data/tuning.json` and the `chip` shapes in `data/schools.json`.
> - **DONE:** B.1: `HitChips` and 14 tests.
> - **IN PROGRESS at handover (16:00 UTC):** Nothing is running.
> - **REMAINING:** B.3: merge main; re-render `voxel_loss.mp4` WITH sound; run the round-2 verifier and effects critic; promote SECOND.
> - **OPEN DEFECTS:** B.2: the round-1 verifier and critic lists. Fix round 1 answered them (`2e6ae33`), but nobody has re-judged.
> - **Deliverables to show Guy:** `voxel_loss.mp4` and `voxel_loss_sheet.png`.

Script: `ordan-voxel-loss-every-hit-wf_f1d62d8a-583.js` (Audit -> Build -> up to 3 rounds [verifier + effects critic] -> Fix).

### B.1 DONE
- `scripts/fighter/hit_chips.gd` (`HitChips`, ~790 lines): a FLOOR under Wrecksmith's own wounds. Runs entirely from
  `SpellHits.apply` (`HitChips.before` / `HitChips.after` around `Fighter.apply_hit`); only blows carrying a `chip` block (set by
  `SpellHits.hit_dict`) are chipped, so Wrecksmith's own suites stay bit-identical. `fighter.gd` is untouched (main's).
  Other files: `scripts/spells/spell_hits.gd` (+5 lines), `scripts/spells/matter.gd`, `scripts/fighter/fine_body.gd`
  (`wound_color` reads `part.fine.tint`), `data/schools.json` (each element's `chip` shape), `data/tuning.json` (`chip.*`),
  DESIGN.md (Hebrew rule lines ~60-64 and the clothes line ~118).
- Per element shapes: char (fire), shatter (frost), pit entry+exit (lightning, always, pit min 2), sand (air: OPEN scatter of single
  pits along the gust), squeeze (telekinesis: CLOSED smooth oval dent, violet lip, pieces hang), crater (blunt), slice (edge), punch
  (point), erode (water/blood/alchemy/shadow), scorch (light), rot (necromancy), crumble (time), blow, chaos by seed.
- Rules: no double count (what the blow took within `chip.near_m` counts); a blow that severed takes no chips; an edge/point that opened
  its own wound takes none; chips never take a part below `chip.keep_share`; frozen parts never chipped; outside-in (never hollow;
  organs never chipped); every chip falls as a real `Chunk` piece (never vanishes); dim wound glow (`chip.wound_glow` 0.2,
  `chip.inner_flesh` 0.3); impact dust = the puff only (01857da).
- Clothes hook: `HitChips.cloth` Callable `(part, at, dir, J, school, kind) -> float` share reaching the body; called BEFORE the blow;
  empty today (the clothes layer, branch `body/clothes`, is not merged).
- Tests: `tests/test_ordan_voxel_loss.gd` (14 tests: every school and kind; more damage more/deeper; each element its own way; pieces
  capped and sleeping; burn/frost crumbs; blocked/harmless touch takes nothing; flesh and bone; Wrecksmith blow untouched; clothes hook;
  column and trap; determinism; a 20-hit flurry within a step (x1.46 cost); burn crumbs local; chips keep out of severing).
  `HitChips.reset()` before/after each test. Probes: `tests/voxel_loss_audit.gd`, `tests/voxel_loss_shots.gd` (video and sheet; `PART=slow|duel`,
  `FAR_ONLY`).
- `GATE.min` 546 on this branch.

### B.2 Critic history
- Round 1 (on `7e27d6c`): verifier FAIL (merge conflict with sever in `spell_hits.gd` breaking 3/6 sever tests; chips cost x3.6;
  order-sensitive gate; clothes hook too late; crumbs not local; frozen part voxels vanish; light hits sum to severing; blast-crater
  cap removed blast severing). Effects critic FAIL (nothing readable at 12 m; every school the same cream crater at medium/heavy; air
  and TK alike; wounds glow white; flat crater cap; fire/lightning/water not as labelled; falling pieces rarely seen or plastic red;
  silent audio; flat round impact discs).
- Fix round 1 = commit `2e6ae33` (its message lists the answer to each), then `e75f86b`, `0eab1ce`, `46b2e2d`, `01857da`.
- Verify/critic round 2: NEVER RAN (usage limit, 19 Dec 15:21 UTC).

### B.3 REMAINING
1. Merge latest `origin/main`; re-gate.
2. Re-render `voxel_loss.mp4` + `voxel_loss_sheet.png` (probe `voxel_loss_shots`), WITH sound this time (round-1 audio was silent).
3. Round-2 verifier (merge-with-sever scratch test still 0 failures in test_ordan_sever_any and test_ordan_bisect; flurry cost <= 2x;
   gate order-independent) + effects critic (readable at 12 m in 0.5 s; each element distinct at medium AND heavy; air vs TK distinct in
   greyscale; <= 5% pixels above L* 95 outside impact frames; pieces visible falling). Both must pass.
4. Open balance question for Guy/lead: light hits add up and can contribute to a limb coming off (chips never sever by themselves).

---

## C. Solid spell matter (`vfx/solid-matter`, head `7b85aa2`)

> **Chapter card**
>
> **20 Dec continuation** · `7d5ce64` takes both `faa3d87` and `7b85aa2`, keeps physics queries behind SolidLink and preserves the water sheet gap. The integrated video review covers a subset of the original solid-matter reel.
>
> **Original branch record**
>
> - **Goal:** Guy, 18 Dec 18:33: "The stone must not pass through the player but get stuck in him; it is a physical object; and so for every school of physical magic" (CLAUDE.md "SPELL MATTER IS SOLID").
> - **Branch / clone:** `vfx/solid-matter` at `7b85aa2` (GATE.min 568). Integration stops at `8a964ba`. Inspect `faa3d87` and `7b85aa2`. Workflow `wf_c5c9e6b9-e93`.
> - **Design docs:** DESIGN "חומר של קסם הוא מוצק" (commit `32a0973`) and `data/solid_matter.json`.
> - **DONE:** C.1-C.2: the design and the build. Fix round 1 commits answer the round-1 findings.
> - **PAUSED:** Re-render interrupted. WIP `7b85aa2` updates frost mist reach. Preserve SolidLink in the pure-test path (3A.7).
> - **REMAINING:** C.5: finish the reel; full gate (≥ 568); round-2 physics verifier and visual critic; merge into integration and spell-physics; promote THIRD.
> - **OPEN DEFECTS:** C.3: the round-1 verifier and critic findings, verbatim in substance.
> - **Deliverables to show Guy:** `solid_matter.mp4` and `solid_matter_sheet.png`.

Script: `ordan-solid-spell-matter-wf_c5c9e6b9-e93.js` (Audit -> Design -> Build -> up to 3 rounds [physics verifier + visual critic,
JSON schema {pass, summary, issues[]}] -> Fix). Clone dir on Claude's machine: /home/user/work/solid. Branch was cut from
`vfx/form-burst` at 62d3fc1 (VFX toolkit, lab, Burst form) and merges `vfx/language` (stone/ice Bolts), `combat/knockback`,
`body/voxel-loss`, and an older `main`.

### C.1 Design (committed 32a0973; DESIGN.md Hebrew "### חומר של קסם הוא מוצק", `data/solid_matter.json`)
- Blow: every contact goes HitQueue -> SpellHits -> Knockback + Fighter.apply_hit + HitChips at the REAL contact point, momentum =
  mass x relative speed (struck part's linear + angular velocity included) x outcome share; pieces of one cast hitting one fighter in
  one step merge into one blow, capped at the cast's momentum (`set_cast_cap`). Matter never severs by itself.
- Outcomes (`SolidMatter.resolve`, pure, `scripts/spells/solid_matter.gd`): lodge, snap (tip lodges), glance, deflect (blunt: stop
  dead, keep <= 30% speed, drop at feet; >= 6 cm become RUBBLE ammo), shatter, splash (fluids: 40% soaks the part + neighbours, drips
  3 s, pools), wrap (vines/roots/bone hands/frost), bump+latch (creature bodies), stick (Mark dart, no blow).
- Lodge test: E = 1/2 m v^2 >= target hardness + 0.3 (body 0.05; wood takes only ice/metal/blades; iron armour and the Ward take
  nothing), within angle, >= e_min, <= size_max (longer snaps). Depth capped by material max, the share that must stay outside
  (35-50%), and half the part thickness (never out the far side). A lodged piece takes the voxels of its hole.
- Per school (summary): Earth pebbles/shards lodge, chunks deflect -> rubble, >= 600 J shatters; Ice shards lodge 3-8 s and melt,
  lance snaps, chunk >= 40 J shatters, frost crust locks a joint 1 s; Water splash only (soak, drip, pool that conducts/freezes);
  Blood splash + crystals lodge 2-3 s; Metal needles lodge, ingots deflect, magnetism rips them out, conducts lightning x1.5;
  Blades point-first lodge (>= 20 J, <= 30 deg), edge-first cuts; Necromancy splinters lodge, bones bounce, hands wrap; Life thorns
  lodge 8-12 s and bleed, vines wrap 2.5 s; Nature stakes lodge/snap, logs deflect, roots wrap; Alchemy by made material; Animation
  objects bounce and come again; Beasts collide and latch 1 s, quills lodge; TK/gravity/levitation throw debris resolved by the
  piece's material; Size/space by material.
- Limits: 24 lodged per wizard (head 3, neck 1, trunk part 8, upper arm 3, forearm 3, hand 2, thigh 4, shin 4, foot 2); oldest falls
  out (deterministic by lodge tick then piece id); <2 cm lodge as one cluster; <= 96 drawn lodged pieces (MultiMesh on the part);
  deflected pieces count toward the 220 loose-piece cap. Severed part takes its pieces; voxels under a piece taken -> it falls out.
- Network: host sends contact tick, piece id, part, point, lodge transform in part space (1 mm, 2 deg), outcome, blow, order, fall-out
  tick, wraps, wet amount, rubble >= 6 cm; splashes/drips/grit are cosmetic per machine.

### C.2 DONE (built)
- `scripts/spells/solid_pieces.gd` (`SolidPieces`, ~1220 lines): every piece is swept every physics step against WORLD, BODY, CORPSE,
  DEBRIS, RUBBLE; at the first contact one blow through the real hit path, then lodge (re-parented to the part, rides ragdoll and
  sever), deflect, snap, glance, shatter, splash. `scripts/ordan/vfx/solid_draw.gd` draws them. Applied to the Burst form (Stone,
  Frost, Water) and the toolkit's stone and ice Bolts (`scripts/ordan/vfx/burst_fx.gd`, `spell_fx.gd`). The Burst's fixed-frame
  "struck once" lab hack is removed: pieces strike where they really are.
- Fix round 1 (all in response to the round-1 verifier and critic, see C.3):
  - `02ded8e` (20 Dec 08:10): overlap test BEFORE every sweep (Jolt's `cast_motion` returns [1,1] for a shape that starts overlapping,
    which let pieces pass through shins and sink through the floor); a body moving into a piece is met ahead of the step; push-out the
    shortest way (never across a body); rest rubble under a fallen wizard put out; released/snapped pieces leave from outside; pieces
    are boxes fitted to their drawing; a lodge needs flesh at the tip; a bolt that meets a wall/prop first never strikes the wizard.
    Look: rough dark tumbling stone chunks (no glowing slab), darker lodged stone, small riding stone impact, water bursts into spray,
    darkens the robe and drips, sheet stops short; chip dust = a few grains; closer clear 12 m foe view. Gate test: a watcher checks
    every free piece along its whole path; new tests for body moving into matter, released matter, matter starting inside, wall in
    the bolt's way.
  - `8106e98` (12:16) "fix round 2" inside the same agent: stones never carry on past him (`deflect.back_k`); a part moving away
    does not drag a loose piece; rubble under boots/sleeves put out (`loose.rest_voxel_m`); wedged grains ground away
    (`loose.wedged_contacts`); earth Bolt missile is a rough shaded stone (not a lit grate); dull trail; no glowing cracks on a robe
    (`body_hero_k`); ice frost spikes ride the part, short-lived (no "ice tree" hanging where he stood); ice shards ease out at most
    `reach_past_m`, hang `hang_s`; water sheet tears and falls when it stops short.
  - `8a964ba` (14:06): a light chip cannot fling a heavy stone (elastic knock by masses, `contact.carry_elastic_k`).
  - `faa3d87` (14:41): nothing left inside him or put out across him: pinned pieces are crushed (`loose.pinned_crush`); push-out never
    crosses a part; what a moving body gives a piece is capped (`contact.carry_max_mps`).
- Tests: `tests/test_solid_matter.gd` (10 tests: never pass through + each strikes once; blow pushes + takes voxels where it struck;
  lodged pieces ride + go with a severed part; big chunks stop/drop/rest; fluids splash never pass; bursts and bolts strike with their
  pieces; body moving into matter meets it; released matter leaves from outside; matter starting inside is put out; a stone bolt that
  meets a wall never strikes him), `tests/data/test_solid_matter_data.gd` (9). Reel probe: `tests/solid_matter_lab.gd`
  (`--probe solid_matter_lab`, `VFX_SCENE=solid_reel`, `ONLY=earth_rt,ice_slow,...`; rows earth, ice, water, earth_bolt, ice_bolt x
  `_rt`, `_slow` (x4), `_foe` (12 m)), edit tool `tools/solid_matter_edit.py <clips dir> <out.mp4> <sheet.png> <run>...`.
- Gate: `GATE.min` 568 on this branch (last full gate before the latest merges). Build-stage numbers: 105 single pieces, 0 inside
  unmet; 42 spell pieces through the director, 0 through.

### C.3 Round-1 findings (independent verifier and critic, round 1; the fix agent is answering them)
Verifier FAIL (756-piece probe, saved on Claude's machine only): Jolt cast_motion overlap hole (stone chunk through a shin at 6 m/s;
pieces sinking through the floor; pieces passing through a falling/knocked-down body; released/glanced pieces travelling inside parts;
rest rubble ending inside a wizard who lands on it); possible lodging where only robe is drawn; a matter Bolt meeting a wall still
fired `on_impact` on the dummy; the gate test only watched FLY pieces' centres. Critic FAIL (Hebrew report): Frost Burst shards drawn
through chest/head and 0.3-0.5 m past his back; lodged shards flat like tape (one across his face like a blindfold), lodged grit a red
box; Stone Burst chunks a near-white 4x4 slab stopping on an invisible plane; Stone Lance a flat "#" grate with a hovering debris cloud;
an "ice tree" left hanging in air; water a rigid blue plank, no splash/wet/drip, and water opened bleeding wounds; 12 m view unreadable
(foe ~180 px, half the frame black, a crate hiding the feet, wizards 1.2 m apart); bible violations (glowing earth, soft blob dust,
fire-orange flash on every stone hit). Commits in C.2 answer these; the critics have NOT re-judged yet.

### C.4 IN PROGRESS (at snapshot)
The fix-r1 agent (third restart after usage limits) has committed everything above and is re-rendering the reel clips one Godot at a
time (moments earth_rt, earth_slow, ice_rt, ice_slow, water_rt, water_slow, earth_bolt_rt/slow, ice_bolt_rt/slow, and the _foe ones),
then it will cut `solid_matter.mp4` + `solid_matter_sheet.png` with `tools/solid_matter_edit.py`, run the gate test and suites, and
return. The workflow then runs verify r2 + critic r2, and a fix r2 / round 3 if needed.

### C.5 REMAINING (ordered, with acceptance)
1. If the reel was not finished: render it (`ONLY=<moment>` per clip) and cut it. Deliverables: `solid_matter.mp4` (1600x900, H.264
   yuv420p, English captions: Stone/Frost/Water Burst, stone and ice Bolts, each real time then x4 slow from a side close-up, then the
   12 m duel view) and `solid_matter_sheet.png` (rows = school/form; columns before, contact, +6, +18 frames, end; labelled with first
   contact and counts).
2. Full gate in chunks of 8 on the head; set `GATE.min` to the measured count (>= 568).
3. Round-2 physics verifier: fire stone (pebble, flake, chunk), ice (2 shard sizes), water from >= 7 angles at 6/18/36 m/s at head,
   torso, forearm, upper arm, thigh, shin; plus stagger, knockdown, sever scenarios; log every piece every step (all states, whole
   path, against live voxels AND colliders). Fail on: any piece inside a part's voxels without a contact; passing beyond the body; more
   than one blow per piece; lodging in empty air; a lodged piece drifting > 1 mm or detaching from a moving/severed part; fluid passing;
   a bolt meeting a wall still striking the wizard.
4. Round-2 visual critic on the new reel/sheet: no frame where matter is seen through or past him; lodged pieces read as stuck
   (30-50% sunk, along the hit direction, material colour); chunks bounce and drop (no slab, no white); water sprays, wets and drips;
   readable at 12 m; voxel-crisp per `docs/style/spell_vfx_bible.md`.
5. Known gaps after this workflow (not in its scope, partly taken over by spell physics D): metal, blades, bone, thorns, etc. in the
   Burst form; Beam/Wall/Rune/Nova/Raise/Imbue/Mark/Tether/Orbit matter; water wet patch/drips may still be thin; grit lodged at 12 m
   is hard to see (the pile at his feet is the read).
6. Then: merge the new head into `integration/<date>` (integration currently has only `8a964ba`) and into `vfx/spell-physics`
   (which also has only `8a964ba`), keep both intents on conflicts.

---

## D. Spell physics (`vfx/spell-physics`, head `097fa9f`)

> **Chapter card**
>
> **20 Dec continuation** · The new combination includes `39490bb7` and reconciles contact direction with point share in `a1ce2db8`. `4885bcbf` counts a Ward interception once. Check the current combined gate in [PROGRESS.md](PROGRESS.md).
>
> **Original branch record**
>
> - **Goal:** Guy, 20 Dec 06:47: "I want all spells to be physically affected: by momentum and by the collision with the foe, e.g. knockback, scatter from the hit, etc." (CLAUDE.md "EVERY SPELL IS PHYSICAL").
> - **Branch / clone:** `vfx/spell-physics` @ **`097fa9f`** (GATE.min 606, 19 commits not in integration). Clone: `/home/user/work/physics`. Workflow `wf_c3e5db93-792`.
> - **Design docs:** `docs/tech/spell_physics.md` (804 lines; §14 is the authoritative built/not-built list; §12 holds the questions for Guy). `data/spell_physics.json` and 39 `spell_physics.*` tuning keys.
> - **DONE:** D.3 includes the Nova and rune fronts. `097fa9f` adds the SCHOOLS filter for the Nova segment.
> - **PAUSED:** Film render interrupted. Resume with the affected segments.
> - **REMAINING:** D.7: finish the film; verify r1 and visual critic r1; up to 3 fix rounds (each starting by merging `vfx/solid-matter`); then the D.5 build items in order; merge main; integrate.
> - **OPEN DEFECTS:** Not built yet: D.5. Open questions for Guy: D.6. Re-baselines owed: D.5 item 9.
> - **Deliverables to show Guy:** `spell_physics.mp4` and `spell_physics_sheet.png`. Older copies were sent to Guy at 13:22 and 11:11.

Script: `ordan-spell-physics-wf_c3e5db93-792.js` (Audit -> Design -> Design critic -> Design fix -> Build -> up to 3 rounds
[independent verifier "NO FAILURES" + visual critic "APPROVED"] -> Fix, each fix round starting with `git merge origin/vfx/solid-matter`).
Guy's words: "I want all spells to be physically affected: by momentum and by the collision with the foe, e.g. knockback, scatter from
the hit, etc." Branch cut from `vfx/solid-matter`, merged with main `5653bc4`.

### D.1 Audit findings (the "before" picture; full text in the workflow journal, summary here)
Before this branch no spell did anything physical in a real duel: `Caster.cast` (scripts/ordan/caster.gd) had no listener in the duel;
blows existed only in labs/probes. Energy bolts flew a closed-form line frozen at the cast and struck the aim point through cover and in
empty air with the same J 33.7 for every school; spells passed through each other; Breakables took 0 from solid pieces; scatter followed
the surface normal, not the mirror; momentum was not the school's (grammar p ranges 15.8-55.4); moving targets changed nothing; Burst
and Nova hit a caller list with no occlusion; 22 of 28 schools had no visuals; walls deflected by canned angles; beam never reflected;
Mark/Tether/Orbit grammar only; no `docs/tech/spell_physics.md`. Probe: `tests/spell_physics_audit.gd` (`--probe spell_physics_audit`,
`CASES=mass,cover,empty,cross,burst`).

### D.2 Design (docs/tech/spell_physics.md on the branch, 804 lines; data/spell_physics.json; 39 `spell_physics.*` tuning keys;
DESIGN.md Hebrew section "### כל קסם הוא פיזיקלי")
- Doc map: 0 the rule; 1 matter classes (20 classes: stone, brittle, liquid, plasma, light, electric, gust, field, organic, metal, bone,
  edge, wave, mind, shade, force, temporal, phantom, body, borrow) and 1.1 the 28 schools -> class; 2 momentum (2.1 every form); 3 the
  contact law and scatter; 4 props, walls, breakables, the Ward; 5 spell vs spell; 6 per form; 7 networking; 8 perf budget; 9 air vs TK;
  10 tests + deliverables; 11 build plan (file table and order); 12 open questions for Guy; 13 critic answers (C1-C5, H1-H11, M, L);
  14 build status.
- The law (`SpellContact.resolve`, one law for every school/form/surface): (1) momentum into the thing hit as a VECTOR (feeds
  Knockback / Breakable.struck / prop impulse / Ward); a wizard's part is immovable for the law (M = infinity), his response is
  Knockback's alone; (2) what the spell does (stop, lodge, wrap, grip, glance, splash, spread, reflect, arc, ripple), the school's own
  action takes its share of the INCOMING momentum first so it plays head-on; (3) the rest: incoming velocity relative to the struck
  point mirrored over the struck surface's SMOOTH normal (capsule stand-in per body part, box normals only for world), scaled by
  restitution/friction, slowed by momentum given away, cone widened by hardness, plus the struck point's velocity; spray count/speed
  from the incoming momentum and closing speed; (4) what stays behind.
- Key numbers: medium uncharged Bolt p 18.2 (energy) to 63.8 (earth) N s; Burst/Nova = mass x 22 m/s x form_k; Beam flux = mass x 22 x
  0.5 per s; Wall/Raise by rise speed; Mark 0.25x, Orbit 0.5x per body, Tether none. Head-on transfer: soft 1.00, hard 1.02-1.08,
  arcane 1.43 (bounces back ~8 m/s), air/sound 0.70, illusion 0. Graze 0.35-0.49 of head-on. No uncharged medium Bolt knocks him down
  (earth dv 3.27 < `hit_down_dv` 3.5). Ward: holder pushed by `ward_push` (0.5) x incoming NORMAL momentum, once, push-only (no
  apply_hit, no wound behind a Ward); durability from p over `ward_p_range` [18, 64] -> 25-40 per uncharged bolt, x charge^2 for
  charged (a full charge breaks it). Cast cap = (1 + e_max) x p. Clashes (medium Bolts head-on): fire vs fire both break; earth vs fire
  -> stone flies on 7.2 m/s; earth vs ice -> 3.8 m/s; water vs air -> 7.1 m/s. Predicted table generated, never typed:
  `tools/spell_physics_table.gd` -> `docs/tech/spell_physics_predicted.txt`.
- The design critic (adversarial) found 5 critical (C1 every form except Bolt/Raise had momentum 0 in grammar.gd; C2 momentum table
  did not match the grammar; C3 14 kg reduced mass double-counted body inertia and weakened charged spells; C4 scatter/class actions
  driven by the remainder ~0 head-on; C5 box-collider normals), 11 high (Ward push/cost, Ward coverage + rewind, ticks/rays under
  Breakable J_MIN 7, Burst rays too coarse -> 5-9 target rays per fighter, apply_hit budget 1 per wizard per step, J vector lost in
  HitQueue, Knockback flattening the vertical, caps vs conservation identity, two contact laws, graze tolerance, networking in flight),
  plus medium/low. All answered in doc section 13 (commit `a7a56e8`).

### D.3 DONE (built, committed; doc section 14 is the authoritative list)
- `scripts/spells/spell_contact.gd` (`SpellContact.resolve`, pure, pooled results): the law per class and surface, graze, class
  action shares, remainder by conservation, kinds (stop, crown, scatter, glance, reflect), smooth body normals, seeded scatter plan,
  Ward cost and push, clash law, counter_k and named reactions.
- `scripts/spells/spell_physics.gd` (`SpellPhysics`, ~980 lines): live spell bodies on top of SolidPieces; `energy_contact` class
  verbs (fire stops and spreads; light reflects live off shiny surfaces; lightning arcs to the nearest wet conductor in sight; air
  breaks round him into open streams; TK grips via Knockback's grip; sound ripples push-only; psychic echoes to another head; arcane
  bounces back as one live bead; time lands in two beats; illusion pushes nothing); a miss flies on to a real collider or fades
  (`miss_life_s`); `cap_bodies` (`bodies_max`); `blast` (Nova and rune boom fronts).
- `scripts/ordan/vfx/spray_draw.gd` (`SprayDraw`, CPU seeded plans): every contact's spray, class actions, reaction puffs, rings.
- `scripts/casting/grammar/grammar.gd`: every form's momentum (Burst, Nova, Mark `mass x v_ref x form_k`; Beam flux; Wall and Rune
  `mass x raise speed`; Orbit per body). Mark composes as a Burst until it lands on this branch.
- Bolt, all 27 schools: a live SolidPieces body; matter schools throw their material; energy schools are their class's energy body
  (placeholder voxel ball in the class colour where no VFX exists). Blow via HitQueue (one per cast per part per step, vector sum, the
  law's `way`) -> SpellHits -> Knockback + apply_hit + HitChips. The six VFX Bolts (fire, water, earth, air, ice, TK) draw their
  impact where their body meets him, along the law's axis.
- Burst: every Breakable in the cone struck once (summed); a wizard's push = unblocked share of target rays (H4).
- Beam: one law contact per `beam_agg_s` window at the ray's real hit; Breakables summed.
- Wall: solid schools' walls are Breakables the law strikes (they come down early when broken); fire, air, TK, water, shadow walls are
  analytic media (every crossing body loses stop and gains flow per metre: a light fire bolt bends far more than a stone through an
  air wall; fire in a water wall is steam).
- Ward: curved pane in front of a warded wizard (coverage = `Knockback.ward_check`), holder push, durability, matter drops, live
  energy reflects.
- Spell vs spell: sort-and-sweep of live bodies, closest approach in the tick; named reactions (Steam, Freezing, Mud, Firestorm) make
  one product with the merged momentum; otherwise the two-body clash.
- Nova (`a8211bb`): a front from the caster's centre of mass at `spell_physics.front_mps` 12 m/s to the SpellSpec radius; strikes each
  thing ONCE: a wizard one `HitQueue.push_area` (Knockback.on_blast) at p x unblocked ray share x class push share (air/sound 0.70,
  illusion 0, others 1; never bounces back as arcane's bead); a Breakable at p x (1 - d/R)^1.5 x share; a live spell of another cast
  bent outward by p x (1 - d/R)^1.5 x front thickness (`media.blast_front`); caster never struck. SpellFx form `nova` breaks the
  charged orb into the front.
- Rune boom: the VFX rune's boom (SpellFx form `rune`) is the same front from its glyph, rising, never severing. The rune's own push
  spec (data/runes.json, RuneTrap) lives on `combat/runes`.
- After merging solid-matter's fix rounds (`16ef9c5`): the law's body normal is read toward the piece's centre (a box-corner manifold
  point had leaned a head-on normal by 39 deg); a remainder the Ward turned is never a blow on its holder; a blunt chunk's way off a body
  is capped at its own restitution speed.
- Tests: pure (tests/data): `test_spell_physics_data` (also names every unread key and fails if one is read and not struck off),
  `test_grammar_form_momentum`, `test_spell_contact_law`, `test_spell_seed`. Gate (tests/GATE.txt lines 88-98): `test_solid_matter`,
  `test_spell_through` (every school strikes him and never passes; head-on blow is the law's; graze goes on along the mirror; VFX bolts
  strike where they meet him), `test_spell_cover` (every class stops at the screen; half-covered blast pushes with its share),
  `test_spell_empty`, `test_spell_knock` (push = the law's J on Knockback's record; two casts on one part stay two),
  `test_spell_vs_spell` (4 tests), `test_spell_ward` (3), `test_air_tk_distinct`, `test_spell_wall` (3), `test_spell_budget` (2),
  `test_spell_nova` (5: push share by class; each thrown once away from the caster; the front bends live bolts by momentum; the VFX
  Nova is the front; a rune boom lifts and never severs).
- Gate at `01f6936`: pure suites 166 tests, 0 failed; physics gate 96 suites in 12 runs of 8: 606 ok, 1 failed
  (`test_verify_p3_1` column-on-a-wizard, order-sensitive, passes alone 8/8, pre-existing). `GATE.min` 597 -> 606.
- Film/sheet probe: `tests/spell_physics_film.gd` (`--probe spell_physics_film`; `SEG=a,b,...` segments a..i; `SHEET=1` sheet run
  printing "SHEET row col frame label" 80 ms after each contact; `SHEET_DIR`, `SHEET_ONLY_COL`, `SHEET_FROM/TO`; `SCALE3D` default 0.5).
  Overlay: the struck surface's smooth normal (white), the law's mirror axis (yellow), the measured scatter axis (cyan), J and share.
- Earlier deliverables sent to Guy: `spell_physics.mp4` (13:22) and `spell_physics_sheet.png` (11:11), before the Nova work.

### D.4 IN PROGRESS (at snapshot)
- The Nova/rune fronts and the gate are committed. Resume rendering `SEG` h, i, a, b, c, d, e, f, g (h/i are the new Nova and rune segments). The Nova segment filter in `tests/spell_physics_film.gd` is on origin in WIP `097fa9f`. Edit `spell_physics.mp4` and the sheet and return the build report.
- After the build returns, the script runs verify r1 + visual critic r1 in parallel, then fix rounds (up to 3).

### D.5 NOT BUILT (doc section 14 "Not built yet"; these are the REMAINING build items)
1. Nova's matter rings (solid_matter `ring_cut`: stone heaving beneath his soles, ice) and the school looks of Nova (`vfx/form-nova`'s
   `nova_fx` / `aura_wrap` are on an old base): the ring is the physics layer's own drawing.
2. The Rune's own mechanics (RuneTrap, runes.json dirs and tiers, stepper contact scatter) are on `combat/runes`; only the VFX rune's
   boom is physical here.
3. The MOVING and TURNING target cases of `test_spell_through` (walking toward/away at 3 m/s, turning at 3 rad/s; the law handles the
   part velocity u but the suite shoots standing wizards). Acceptance: `through_frames` 0 and the CPU spray plan never starts inside a
   part, for every class.
4. Networking (doc 7): HitEvent optional contact fields `{kind, n, J (vector), v_out, live: [{id, m, v}]}` quantized by `net_quantize`;
   STATE entries for non-ballistic spell bodies at 30 Hz; beams at `net_beam_hz` 20; one message per Burst/Nova; guests draw spells and
   the remote foe on one interpolated time base with cosmetic-only sweeps. THIS IS A CONTRACT CHANGE (`scripts/contracts/hit_event.gd`,
   `net_msg.gd`) AND NEEDS THE LEAD'S (Guy's / project lead's) OK. Nothing in `scripts/contracts/` is changed on any of the five
   branches today (`git diff origin/main...origin/<branch> -- scripts/contracts` is empty for all). `net_beam_hz`, `net_quantize` unread.
5. Perf budget (doc 8): only `bodies_max` is enforced (`SpellPhysics.cap_bodies` retires the oldest body) and `test_spell_budget`
   counts it plus one apply_hit per wizard per step. Not enforced yet: secondary caps `live_max_*`, query counts per step,
   `cosmetic_max` (Steam Deck prefix).
6. Beam reflection and beam struggle; the counter-glyph deflect (the counter glyph is not in the game); `wrap_hull_m`.
7. GPU particles: scatter is CPU only (SprayDraw); GPU (VoxelEmitter) must stay cosmetic and never be compared.
8. Look follow-up from the lead (after the spell-look upgrade workflow wf_25221d15-0fd lands): the sheet shows placeholder looks for
   telekinesis bolt (nothing visible on contact), sound (a plain dotted ring: forbidden), lightning/arcane (white blobs), time, shadow,
   metal, nature, beasts, psychic, light. Plan: a per-school VFX workflow for the 21 non-MVP schools (bolt first, then forms) with
   critics.
9. Re-baselines owed (doc 10.1): SpellFx's flat J 33.7 -> grammar p (earth x1.9, energy x0.54) moves knockback, voxel loss, sever and
   Breakable numbers; element.mass targets change necromancy, life, blood, alchemy, animation, beasts; the Burst's 24 N s -> 22.8.
   Re-check Wrecksmith's 22 N s accumulated-stagger fall.

### D.6 Open questions for Guy (doc section 12; default in brackets is what is built)
1. Dodge (0.3 s "spells pass through you") vs "nothing passes through a body": [dodging body left out of sweeps, near-miss bend drawn].
2. Reflected light / arcane ricochets can hit their own caster after `caster_grace_s` [yes].
3. `counter_k` 1.5 decides ties in the air with no named reaction [keep].
4. Grazes push 0.35-0.49 of head-on [as designed].
5. Can a charging orb at the wand tip be shot? [no].
6. The Ward's drawn pane covers head/chest/forearms while `ward_check` stops everything from the front: grow it to the legs? [stay].
7. Every school's push changes with the real p (earth ~x1.9, energy ~x0.54) [make it, then a balance pass].
8. New effects with no DESIGN line: shadow pools slow [decal only]; psychic echo damage [push only]; time two-beat push [two beats, same
   total]; illusion push [none]; gravity wells pull loose things [off]; rune push scaled by stepper speed [off].

### D.7 REMAINING (ordered, with acceptance)
1. Finish the film parts and cut `spell_physics.mp4` + `spell_physics_sheet.png` (doc 10.2 lists the planned blocks: one 2x2 block per
   class (head-on, 70 deg graze, target walking across at 3 m/s, stone wall at 45 deg), real time then x4; the Ward; two spells
   meeting; walls; forms; the 12 m duel view with the foe >= 15% of screen height). Look at frames: impact readable, no blown-out white.
2. Review the saved film probe change at `097fa9f`.
3. Verify round 1 (independent, do not trust the report): import, pure suites, full gate in runs of 8; probe several schools and
   classes head-on, grazing, while the target moves and turns, at a wall, at the Ward, against another spell. Measure: nothing inside a
   body (through_frames 0); scatter within `mirror_deg` 10 deg of the model's mirror (3 deg for light on shiny and e = 1); push on
   Knockback's record within `transfer_pct` of gain_hit x |J| x school_k; same seed = identical CPU plan; frame cost. Output "NO
   FAILURES" or concrete failures.
4. Visual critic round 1 (in parallel): frames of the film and the sheet; every hit reads as physical; each school reads as itself;
   air vs TK distinct; nothing blown out, too small, hidden or passing through; foe >= 15% screen height at 12 m. Output "APPROVED" or
   ranked defects.
5. Fix rounds (up to 3), each starting with `git fetch origin && git merge origin/vfx/solid-matter` (both faa3d87 and 7b85aa2 are ahead).
6. Then build the D.5 items in order 3 (moving targets), 5 (perf caps), 6 (beam reflection/struggle), 1 (Nova matter rings), 4 (net
   fields, only after the lead's OK), 7.
7. Merge `origin/main` (3 CLAUDE.md commits ahead) and add the branch to the next integration branch.

---

## E. Gore showcase: severing, the head, the body cut in two, the demo video (`body/sever-anything`, head `45d8df4`)

> **Chapter card**
>
> **20 Dec continuation** · `b8cb614a` incorporates the saved floor-only decals. The accepted integration review does not cover all gore showcase acts. Retain the original criteria for that reel.
>
> **Original branch record**
>
> - **Goal:** CLAUDE.md (Guy): every part, the head included, can be severed from any angle; THE BODY CAN BE CUT IN TWO by a spell. The task: one demo video showing knockback, limbs, the head and the bisection.
> - **Branch / clone:** `body/sever-anything` @ `45d8df4` (GATE.min 581). The integration branch holds it up to `0bfa8c4` (1 commit missing). Clone: `/home/user/work/sever` (clean at 16:18). Workflow `wf_6d699947-104`. The earlier sever workflow was `wf_3306415e-e8d`.
> - **Design docs:** CLAUDE.md severing rules, and DESIGN's guards (two stages, one part per spell, traps never sever).
> - **DONE:** E.1 and E.2.
> - **IN PROGRESS at handover (16:00 UTC):** The build stage stopped while rendering the chapter clips and then `gore_showcase.mp4`. The saved Fx ground-layer fix (`45d8df4`) is described in E.3.
> - **REMAINING:** E.5: finish the renders; run the gate; run the verifier and gore critic for up to 3 rounds; settle the decisions for Guy; promote FOURTH.
> - **OPEN DEFECTS:** E.4 has the checklist. No independent gore critic has ever approved severing.
> - **Deliverables to show Guy:** `gore_showcase.mp4` (60-75 s), `gore_sheet.png`, and the re-rendered `sever_sheet.png`.

Script: `ordan-gore-showcase-wf_6d699947-104.js` (Build -> up to 3 rounds [verifier "NO FAILURES" + gore-readability critic "APPROVED"]
-> Fix). The earlier workflow `ordan-sever-anything-wf_3306415e-e8d.js` built severing (ended at `7c7b1b7`, fix round 2).

### E.1 DONE before this workflow (sever-anything, up to `7c7b1b7`)
- Every limb and the head come off along the real cut line at level, oblique and tilted planes; two stages (never on the first blow);
  one spell severs at most one part (`Fighter._sever_ok` true only while a player blow allowed to sever is handled inside `apply_hit`;
  `_check_joints`/`_drop_unheld`, `_torn_off`, `_tear_off` sever only under it); traps never sever (`nosever`; `_blast_spare` spares
  hand/foot layers, then bone, so a trap never ends a round by "hands"); `round_rules.gd` ends the round on decap or both hands off.
- Edge line carried in event meta (`SpellHits.set_edge` / `edge_of`), no contract change.
- Never hollow: `Fighter._neck_stump` bares the neck root; `FineBody.neck_spine` draws the spine top as bone; head has SPINE voxels;
  robe lining only on loose limb cloth (0.58); bone glow 0.22; thinner limb skin/fat (`tools/gen_wizard_body.py` ->
  `data/wizard_body.json`); `Fx.set_blood` rebuilds what `Fx.warm` cached (blood size settings reach rendered games).
- The "any angle" envelope (documented in DESIGN "כריתה דורשת שני שלבים" and `wizard.neck_tilt_max_deg`): up to ~70 deg from square,
  the neck ~65 deg slanting down; within ~20 deg of lengthwise a cut splits and takes a flap instead of severing. NEEDS GUY'S OK.
- Tests: `tests/test_ordan_sever_any.gd` (8: every part off at three angles onto flesh and bone; head off at any slant; head off is
  death and ends the round; one spell one part and one blow none; traps never sever; same blows same cuts; blood look reaches the
  drawing; cut faces flesh round bones). Probe `tests/ordan_sever_show.gd` (`MODE=sheet ANG=across|obl30 ONLY=<n> GROUPS=...
  SHOT_DIR=...`) for `sever_angles.mp4` and `sever_sheet.png` (sent to Guy earlier).

### E.2 DONE in this workflow (commits on `body/sever-anything`)
- `27d400e`, `981c221`: merged `combat/knockback` and `body/voxel-loss` for the showcase.
- `20fe95d`: a flown hat never props its wizard up once clear of his head (`wizard.hat_clear_s` 0.25); knockback's air-vs-fire check at
  1.25x.
- `037ed1c` THE BODY CUT IN TWO: a great cut through the trunk halves him along the cut (`Fighter._bisect`); two stages, never on the
  first blow; medium cuts hold (what they cut loose stays on him until a great blow); both faces bleed; death `bisect` ends the round;
  traps never; one spell one part. Tuning: `wizard.bisect_min_J` 50 N s (a large bolt is 60, a medium cut 30), `wizard.bisect_blast_min_J`
  150 (a great blast finishing a trunk already cut most of the way), `wizard.bisect_half_share` 0.25 (a trunk piece cut away with a limb
  is a bisection if it carries both legs or >= 25% of the trunk; less = a shoulder or hip lost, he lives), `wizard.bisect_soak_m` 0.09,
  `wizard.bisect_stream_s` 3.2. DESIGN.md line ~1005 (Hebrew "גוף נחתך לשניים"). Test `tests/test_ordan_bisect.gd`: cut in two level,
  slanted and from the front; never on the first blow nor by medium cuts; traps never cut him in two; one spell one part.
- `4750e6e`, later `969c314`: the old order-sensitive failure (test_skin_shells trapezius chop after test_blade_cuts) fixed: the
  runner empties `Fighter._listed` (the build cache) per SUITE (per test hung test_organs' sleeping guts); a first-stage blow that leaves
  a limb thin hangs it.
- `1585e5a`: halving finds both cut faces before the half's voxels leave the trunk (a clean-through cut got no face and NaN).
- `5770cc7`: a severed head leaves faster and higher (`wizard.sever_head_push_mps` 3.4, `wizard.sever_head_up` 0.8) so it no longer
  rolls against the shoulders hiding the stump (open item 2 of the old workflow).
- `2421931`, `b23db85`: the gore showcase probe `tests/ordan_gore_show.gd` (`--probe ordan_gore_show`; extends the sever probe):
  CHAPTER=1..4, CAM=duel (over the caster's shoulder, foe 12 m away) or CAM=close (render at --fixed-fps 90; every third frame = full
  speed, all frames at 30 fps = x3 slow motion); RFROM/RTO to redo a piece of a render (the fight is deterministic). Chapters:
  1 knockback (medium stagger, great charged throw, a blast throws two); 2 limbs (hand oblique, other forearm level, leg below the knee
  from behind, each two stages); 3 the head (slanted cut, head falls clear, stump with spine, round ends); 4 cut in two (great cuts at
  the waist, halves separate and fall, both faces, round ends). Spells are stand-ins (orb for a bolt, pale air blade); every hit goes the
  real way (HitEvent -> HitQueue/SpellHits.apply -> Knockback, HitChips, Fighter.apply_hit). Constants: CUT_SCHOOL "air", CUT_J 60,
  TRUNK_J 60, lanes z -6.4/-5.6, caster (-7, 0, -6.4), victim (5, 0, -6.4); close camera never behind a wall (CAM_WALL_M 0.25).
- `7dab9c8`: sever sheet stills put cloth near a stump out of the way (upper arm under the robe's shoulder, foot under the hem: open
  item 2).
- `33b64ec`: knockback caps test gives the courtyard walls a part's half-thickness.
- `0bfa8c4`: full gate in chunks of 8: 581 ok, 0 failed; `GATE.min` 581.

### E.3 IN PROGRESS (at snapshot)
- The build agent (third restart) is rendering the chapter close/duel clips into its scratch folder (chapter 4 close was being redone
  in pieces c4b, c4c, c4d from RFROM 7.70 / 8.50 / 9.14 because renders were OOM-killed with exit 137), then chapters 3, 2, 1 close,
  then the four duel views, then assembles `gore_showcase.mp4` (spec: 1.4 s opening card, per chapter a 1.3 s title card, close
  segments, slow-motion repeats, the 12 m duel window) and `gore_sheet.png` (4 rows of key frames, last of each row from the duel
  camera), then re-shoots the sever sheet stills (across and obl30), then the gate.
- Saved at `45d8df4`. `scripts/game/fx.gd` adds `GROUND_LAYER := 1 << 9` and `ground_only` to keep ground decals off bodies.
  `scripts/ordan/courtyard.gd` sets the mask on floor geometry and resets the flag on exit. The commit includes
  `tests/ordan_gore_show.gd.uid` and `tests/test_ordan_bisect.gd.uid`. Confirm with sever, bisect and voxel suites.

### E.4 Gore critic checklist (the script's acceptance)
Verifier: trunk can be split at several planes and blow strengths; never on the first blow; traps never split or sever; one spell severs
at most one part (Burst, Nova); halves are real bodies with bone and inner flesh; round ends on bisect/decap; no leaked static state
between suites. Gore critic: each event reads at full speed and slowed (the push, the limb leaving, the head leaving clear, the body in
two halves); flesh and bone at both ends, never hollow, never a flat red cap; blood sized to the voxel style (no giant cubes); cloth
reads as cloth; framing shows both ends; the 12 m duel view reads (foe >= 15% of screen height). No independent gore critic has
approved severing yet (the old workflow never ran one after fix round 2).

### E.5 REMAINING (ordered)
1. Finish the chapter renders, assemble `gore_showcase.mp4` (60-75 s, H.264) and `gore_sheet.png`; look at the frames (nothing hollow,
   nothing hidden by sleeves, no blown-out white, blood not giant cubes). Re-render `sever_sheet.png` stills.
2. DONE at 16:14: `45d8df4` "Marks on the ground project onto the courtyard's floor only (Fx.ground_only, GROUND_LAYER)"
   commits the Fx/courtyard change and the two `.uid` files (pushed; 1 commit not in integration). Still to do: run the
   import, pure suites and the full gate in chunks of 8 at `45d8df4` (UNIQUE ok count >= GATE.min 581).
3. Verify r1 + gore critic r1 in parallel; fix rounds up to 3.
4. Decisions for Guy: the lengthwise-cut envelope (E.1); whether 50 N s is right for bisection.
5. Known adjacent issues: severed pieces passing through walls/floor (knockback.md 9.7); the 12 m view must not be hidden by props.
6. Promote fourth after the gore showcase passes, before runes (section 8).

---

## 7. Original integration state for these branches (`integration/2026-12-19-a` @ `88ecebd`, GATE.min 765 committed, true unique count 754)
- Merged: `combat/knockback` (09d5223), `body/voxel-loss` (01857da), `body/sever-anything` (0bfa8c4; merges c36cf19, 0535b9f, bd1e87e),
  `vfx/solid-matter` up to `8a964ba` (merge 72d7b7a; fix rounds via 1f6ad51, 522e3c8; integration fix 6f87f43 kept the pure effect
  suites compiling, 88ecebd "a rune's chips fall its own way").
- At handover, integration lacked `45d8df4`, `faa3d87`, `7b85aa2` and the spell-physics work.
- The integration workflow (wf_a1910444-d29, another section) merges the hit path in this order: voxel-loss, sever-anything,
  knockback, runes, solid-matter ("order matters").
- `origin/main` is 4 commits ahead of all five branches (CLAUDE.md only: 5653bc4 every spell is physical, ac7e29d runes and spells look
  rich, 6c2e364 creatures react to every spell, 9814e7a Guy's duel decisions); spell-physics has 5653bc4 but not the other three.

## 8. Archived promotion plan, suspended (Guy, 20 Dec: "continue the rest of the plan and merge stage by stage")
- Duel priority (reconciled, Guy 20 Dec): 10:18 Guy: no downloadable build yet; 11:31 Guy: build the duel vs bot in parallel with the promotions (promotions first when they compete).
- When a branch's workflow + critics are done AND it is green on the latest integration run, merge it to `main` from the
  integration resolution, push, then the next.
- Order: knockback -> voxel-loss -> solid-matter -> sever (after the gore showcase) -> runes (after its follow-up) -> creatures
  chapter 1. Spell physics comes after solid-matter is on main and its own critics pass.

## 9. Where the evidence is (only on Claude's machine; summarised above so you do not need it)
- Workflow scripts: `/root/.claude/projects/-home-user/ba139d2d-dc60-57c8-ac78-ff84ba288c97/workflows/scripts/ordan-{knockback-wf_f9446fff-a72,voxel-loss-every-hit-wf_f1d62d8a-583,solid-spell-matter-wf_c5c9e6b9-e93,spell-physics-wf_c3e5db93-792,gore-showcase-wf_6d699947-104,sever-anything-wf_3306415e-e8d}.js`.
- Journals (each stage's returned report): `.../subagents/workflows/<runId>/journal.jsonl`.
- Critic evidence frames: scratchpad `solidcrit/` (solid r1), `crit2/` (knockback r2), `crit_vl/` (voxel loss r1), `critic2/` (sever r2),
  `verify/` (probe suites `test_zz_verify_solid.gd`, `test_zzv_kb.gd`, `test_zzw_kb.gd`).
- Render work folders: `spphys2/` (spell physics film), `sm5/` (solid reel), `gore2/` (gore chapters; `spec.json`, `assemble.py`,
  `sheet.py`, `q.sh` resume queue), `fix6/` (last sever_angles.mp4 / sever_sheet.png).
