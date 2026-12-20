export const meta = {
  name: 'ordan-p3-1-foundations',
  description: 'Phase 3 task 1: cover that topples, burning switched on in Ordan, the spell hit path into the Wrecksmith body, test art (wood screen, spell walls); verify and fix',
  phases: [
    { title: 'Build', detail: 'P3-1 per the lead plan' },
    { title: 'Verify', detail: 'independent check' },
    { title: 'Fix', detail: 'fix the findings' },
  ],
}

const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const DIR = '/home/user/work/p3'
const BR = 'phase3/foundations'
const SCR = '/home/user/mage_game/screens'
const PLAN = '/tmp/claude-0/s/000975821764/scratchpad/phase3_plan.json'

const COMMON = `
PROJECT: ORDAN (Godot 4.7.2 physics wizard duels in voxels on Wrecksmith's ported physics layer). Design doc docs/DESIGN.md (Hebrew, source of truth). Read CLAUDE.md first: its Rules are binding: bodies never hollow; NO HEBREW anywhere a player can see; wizards never blocky / never gladiator-like; numbers in data/tuning.json with doc section or impl:true; contracts in scripts/contracts/ fixed (if one must change, stop and report); deterministic; tests that cast draw strokes through the recognizer.
THE PLAN: the lead architect's phase-3 plan is ${PLAN} (also .md next to it): read ALL of it (endings, materials_and_interactions, feel, column_topple, tests, deliverables, risks, verified_refs) and do its task "P3-1 Foundations" now. Where the plan is wrong, fix and say so.
PARALLEL WORK (do not touch): phase 2 casting on branch phase2/casting in /home/user/work/phase2 (Caster, mana, failure, cancel; touches caster_input.gd, wand_trace.gd, scripts/ordan/caster*.gd) and the conducting wand arm in /home/user/work/arm (wand_conduct.gd, wizard.gd hooks). Your base is MAIN, not phase2. So in this task SKIP Courtyard.arm_caster(slot) (it needs phase 2's Caster; it moves to task P3-2) and keep away from caster/trace/conduct files. Keep your edits to shared files (courtyard.gd, fighter.gd, breakable.gd, tuning.json, schools.json) small and local so the later merge is easy; prefer new files under scripts/spells/.
WORKSPACE: \`git clone -q /home/user/mage_game ${DIR} 2>/dev/null || true; cd ${DIR}; git checkout -B ${BR} 2>/dev/null || git checkout ${BR}\` (if ${DIR} exists, cd in, stay on ${BR}, read git log/status and continue). Work ONLY in ${DIR}; NEVER modify /home/user/guymov217/voxel_arena or /home/user/mage_game, EXCEPT writing final PNG/MP4 deliverables into ${SCR}/. Put DRAFT renders in /tmp/claude-0/s/000975821764/scratchpad/shots/ named stage3_*_draft.png (the lead forwards drafts to the owner as they appear). Commit on ${BR} with messages ending:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
GODOT: ${G}. Import after adding class_name scripts: \`$G --headless --path . --import\`. Physics gate \`sh tools/gate.sh\` (~20+ min; add suites to tests/GATE.txt, raise GATE.min). Ordan logic runner \`$G --headless --path . --script res://tests/run_suites.gd\`. Probes via scripts/main.gd \`-- --probe <name>\`.
RENDERING: \`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 ...\` at --fixed-fps 30, timeout 1500+. VIDEO: \`--write-movie out.avi --fixed-fps 30\` then \`ffmpeg -y -loglevel error -i out.avi -c:v libx264 -pix_fmt yuv420p -crf 20 out.mp4\`, 6-12 s. The machine is shared with two other heavy workflows: be patient. LOOK AT every image/frame you produce and judge it honestly (style: docs/style/style_guide.html: night blue, stone, candle light; readable in 0.5 s). Captions in images: English only.
`

const TASK = `
YOUR TASK: P3-1 FOUNDATIONS from the plan, minus Courtyard.arm_caster:
- Cover that TOPPLES: Breakable topple flag + FallingShaft compound body that tips over as a whole and breaks into 2-4 band pieces on landing, a capped crush hit on what it lands on; static solid_rubble (pieces exist headless, Fx-free) with Breakable.warm run headless at build (the plan measured _assemble 622 ms cold vs 3.7 ms warm); new KIND ice; public burn_away(i). Courtyard columns and low walls use it: a fallen column lies on the floor as solid cover a wizard can hide behind.
- Fighter.apply_hit 'nosever' key.
- scripts/spells/: matter.gd skeleton that calls Fire.tick and Stone.tick for every wizard and prop in a fixed order (burning is switched ON in Ordan: today it only runs inside Wrecksmith's Match), spell_hits.gd (HitEvent -> Wrecksmith hit dict per the plan's SpellHits.apply, element side effects: burn/cold/wet/heat/charge), hit_queue.gd (max one apply_hit per fighter per tick). LAYER_SPELL 64.
- data/materials.json: ember, water, air, mind; schools.json element hardness/sharpness; tuning keys cover.topple_*, matter.*, spell hardness with doc sections.
- tools/gen_ordan_art.py: ac_wood_screen (+ chunks; a wooden practice screen/target in the academy style), sp_wall_stone (+chunks), sp_wall_ice (+chunks). A training variant of the courtyard with the wood screen.
- Tests (gate): test_column_topple (a strong hit topples a column as one body that falls over, lands, splits into 2-4 pieces that stay as solid cover; a wizard behind it is shielded from a ray; deterministic), test_spell_hits (each element side effect lands on the Wrecksmith body via the real systems), test_spell_never_hollow (a fire spot chars the robe through to flesh and bone, in the courtyard, with Fire.tick running from Matter).
DELIVERABLES into ${SCR}/ (LOOK at each): stage3_column_topple.mp4 (6-10 s: a column struck, it tips over as a whole, lands, breaks into big pieces; camera from the side), stage3_column_cover.png (a wizard crouched/standing behind the fallen column), stage3_wood_screen.png (the wooden practice screen in the courtyard, plus the stone and ice spell-wall segments side by side), stage3_fire_chars_robe.png (a fire spot burning through a wizard's robe into the flesh; never hollow).
Return: files, measured numbers (topple timing, warm-up ms, Matter tick ms), gate counts, your honest judgement of each deliverable, plan corrections, merge notes (shared files you touched).`

const FINDINGS = {
  type: 'object',
  properties: {
    tests_run: { type: 'string' }, images_reviewed: { type: 'string' },
    findings: { type: 'array', items: { type: 'object', properties: {
      severity: { type: 'string', enum: ['blocker', 'major', 'minor', 'cosmetic'] },
      title: { type: 'string' }, evidence: { type: 'string' }, doc_section: { type: 'string' } }, required: ['severity', 'title', 'evidence'] } },
  },
  required: ['tests_run', 'images_reviewed', 'findings'],
}

phase('Build')
const b = await agent(COMMON + TASK, { label: 'build:p3-1', phase: 'Build' })
phase('Verify')
const v = await agent(`${COMMON}
YOU ARE AN INDEPENDENT VERIFIER of P3-1 on branch ${BR} in ${DIR} (cd there; do not change system code; you MAY add tests/test_verify_p3_1*.gd and commit them).
What was asked:
${TASK}
Builder's report (claims to check, not trust):
${String(b).slice(0, 7000)}
Check: full physics gate and Ordan suites yourself; read the code against the plan and the doc; topple from different hit directions and strengths, on the low wall too, a column falling onto a wizard (crush capped, never instant-kills through a Ward-less full-hp body unless the doc says so), pieces stay solid and do not jitter or sink, determinism; burning: a fire spot spreads and chars per Wrecksmith, Matter does not double-tick, no Match needed; spell_hits for each element on each body part; NEVER-HOLLOW / NEVER-BLOCKY / NO HEBREW still hold; performance of Matter and warm-up. Look at every deliverable (Read PNGs; extract MP4 frames).
Return findings with severity and evidence.`, { label: 'verify:p3-1', phase: 'Verify', schema: FINDINGS })
phase('Fix')
const real = (v && v.findings || []).filter(f => f.severity !== 'cosmetic')
const f = await agent(`${COMMON}
You are the BUILDER of P3-1 on branch ${BR} in ${DIR} (cd there). An independent verifier reported the findings below. Reproduce each; fix if right (re-render affected deliverables in ${SCR}/ and LOOK at them) or dispute with evidence. Cosmetic: fix if cheap. Keep the verifier's tests (add to GATE.txt). Run the full physics gate and the Ordan suites, commit.
VERIFIER: tests=${v ? v.tests_run : 'none'}
IMAGES: ${v ? v.images_reviewed : 'none'}
FINDINGS: ${JSON.stringify(real)}
COSMETIC: ${JSON.stringify((v && v.findings || []).filter(x => x.severity === 'cosmetic'))}
Return: each finding -> fixed/disputed, final numbers, final gate counts, final deliverables (one honest line each), remaining gaps, merge notes.`, { label: 'fix:p3-1', phase: 'Fix' })
return { build: b, verify: v, fix: f }
