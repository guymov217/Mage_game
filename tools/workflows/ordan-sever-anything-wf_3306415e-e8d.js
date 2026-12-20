export const meta = {
  name: 'ordan-sever-anything',
  description: 'Guy: every body part, the head included, can be cut and severed from any angle as in Wrecksmith. Audit the wizard body and the spell hit path, make every part severable along the real cut line (two-stage, one part per spell, traps never sever), head off = death, DESIGN text, gate tests, deliverables; independent verify and gore-readability critic, fix',
  phases: [
    { title: 'Audit', detail: 'what severs today on the wizard, from which angles and hits, and what forbids it' },
    { title: 'Build', detail: 'every part severable along the cut line, head included; tests; deliverables' },
    { title: 'Verify', detail: 'independent verifier + effects critic' },
    { title: 'Fix', detail: 'fix their findings' },
  ],
}
const W = '/home/user/work/sever'
const CTX = `
Project ORDAN (Godot 4.7.2 physics wizard duels in voxels on WRECKSMITH's physics layer). Read CLAUDE.md first; the new rule from Guy:
"EVERY BODY PART CAN BE CUT AND SEVERED, HEAD INCLUDED, FROM ANY ANGLE" (his words: "בעקרון כן, כמו שהיה ב-wrecksmith, כל חלק בגוף יכול
להקטע ולהחתך מכל זווית שהיא, כולל הראש"). Bodies are never hollow: stumps open onto flesh, bone and blood at both ends. DESIGN's guards stay:
two stages (broken or deep-cut first, then off), one spell severs at most one part, map traps break but never sever; a severed head is death
(the round ends). No school or form may forbid a part from coming off.
Sources: docs/DESIGN.md (Hebrew; "פציעות משנות את ההטלה", the injuries table, the section with "כריתה דורשת שני שלבים" around line 988, the
holes table rows about arm hunting / both hands / traps, game modes' round-end rules); scripts/fighter/fighter.gd (Wrecksmith's apply_hit,
break_loose, _hold_on and the Ordan "nosever" path, LIMB_BLOW, decap causes), scripts/contracts/hit_event.gd (can_sever: "one spell severs at
most one arm" - the contract changes only with the lead's OK: if it must change, make the smallest change, say so clearly in your report),
scripts/spells/spell_hits.gd and hit_queue.gd, the wizard body (FineBody / fine_head, data/wizard_body.json, tools/gen_wizard_body.py), the
suites test_torn_off, test_torn_ends, test_torn_crush, test_inner_flesh, test_organs, test_brain, test_bleed_out. Wrecksmith itself (read only,
never modify): /home/user/guymov217/voxel_arena - how it severs limbs and heads at any angle (the cut plane follows the blade).
Work clone: ${W} on branch body/sever-anything from main (git clone /home/user/mage_game ${W}; git checkout -b body/sever-anything; set origin
to https://github.com/guymov217/Mage_game.git; push with git push -u origin body/sever-anything, retry on network errors).
Checks: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; $G --headless --path . --import; suites $G --headless --path . --script
res://tests/run_suites.gd; the physics gate sh tools/gate.sh <comma list> (run the full GATE.txt list in several smaller fresh-process chunks:
memory is limited; the runner's filter is a PREFIX match, so count unique test names when you sum chunks). Renders: VK_ICD_FILENAMES=
/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 [--write-movie x.avi],
then ffmpeg H.264; keep renders short (memory). Numbers go to data/tuning.json with a doc section or impl:true. Every player-visible text in
16 languages. Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`
phase('Audit')
const audit = await agent(CTX + `
TASK (auditor). Make the clone. Measure on the WIZARD body, headless, with a probe you write (tests/sever_audit.gd, run with --probe or as a
suite you do not add to the gate): for each part - head/neck, upper arm, forearm, hand, thigh, shin, foot (both sides) - and for cut angles
(across, oblique 30 and 60 degrees, along from above/below, from behind) and hit kinds (a blade-like cut through SpellHits with the Blades school
if present else an air-blade/ice-shard cut, a heavy blunt crush, a frozen limb shattered by blunt): how many hits of what strength take it off,
whether the cut plane follows the hit's direction, whether both ends open onto flesh and bone, what blocks it (nosever, can_sever, the one-arm
rule, head/neck special cases, FineBody limits), whether a head off kills and ends the round, whether legs off drop him. Compare with what
Wrecksmith does for its gladiators. Commit the probe. Return a table of findings and a concrete build plan (files, functions, tests).`, { label: 'audit' })

phase('Build')
let build = await agent(CTX + `
AUDIT AND PLAN:
${audit}
TASK (builder) in ${W}. Implement the plan so every part, the head included, can be severed from any angle along the real cut line, with the
DESIGN guards (two stages; one part per spell - generalize the "one arm" rule to one part; traps never sever); a severed head is death and
ends the round; legs off drop him. Never hollow. Update docs/DESIGN.md (Hebrew, the doc's voice) where it says only arms/hands are severed so it
says every part including the head (keep the guards), and mention Guy's decision inline "(החלטה של גיא)". Gate suite tests/test_ordan_sever_any.gd
(every part off by its stages at 3+ angles, the cut plane follows the blow within a tolerance, flesh and bone at both ends, one part per spell,
traps never sever, head off = death, determinism) added to GATE.txt and GATE.min raised; the Wrecksmith torn/inner/organ/brain/bleed suites still
pass. Deliverables: sever_sheet.png (each part severed on a wizard at two angles, both ends visible, labelled) and sever_angles.mp4 (about 20 s:
cuts at different angles taking off a hand, a forearm, a leg and the head, with flesh and bone; slow enough to read). Commit and push. Return
what changed, numbers, test results, deliverables, open issues.`, { label: 'build' })

const V = { type: 'object', properties: { pass: { type: 'boolean' }, findings: { type: 'array', items: { type: 'object', properties: {
  severity: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['severity', 'problem', 'fix'] } },
  summary: { type: 'string' } }, required: ['pass', 'findings', 'summary'] }
for (let round = 1; round <= 2; round++) {
  phase('Verify')
  const vs = (await parallel([
    () => agent(CTX + `TASK (independent verifier, round ${round}; you did not build this). Builder report: ${build}
Try to break it in ${W}: parts that still cannot come off at some angle, cut planes that ignore the blow, hollow stumps, two parts off from one
spell, traps that sever, head off without death, regressions in Wrecksmith's suites, nondeterminism, contract changes. Run the gate in chunks.`,
      { label: `verify:r${round}`, phase: 'Verify', schema: V }),
    () => agent(CTX + `TASK (independent effects critic, round ${round}; you did not build this). Judge sever_sheet.png and sever_angles.mp4 (frame
sheets) and re-render close-ups if needed: is the cut line clear and at the blow's angle, both ends flesh and bone (never hollow, never a flat
cap), blood reads, the severed part falls believably, readable at the duel camera and at 12 m, not muddy; cloth around the cut reads as cloth.`,
      { label: `critic:r${round}`, phase: 'Verify', schema: V }),
  ])).filter(Boolean)
  const issues = vs.flatMap(v => v.findings)
  log(`round ${round}: ${vs.map(v => v.pass ? 'pass' : 'fail').join(', ')}, ${issues.length} findings`)
  if (vs.length === 2 && vs.every(v => v.pass)) break
  phase('Fix')
  build = await agent(CTX + `TASK (builder, fix round ${round}) in ${W}. Fix these independent findings, re-run tests and re-render the
deliverables, commit and push: ${JSON.stringify(vs)}`, { label: `fix:r${round}`, phase: 'Fix' })
}
return { audit, build }
