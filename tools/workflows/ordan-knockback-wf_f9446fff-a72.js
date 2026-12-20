export const meta = {
  name: 'ordan-knockback',
  description: 'Guy: hits knock the victim back, by the spell power and by blasts. Audit today (no body push from spells on main), design the knockback model (momentum, size/charge/perfect, blast radial falloff, rock/stagger/knockdown/fly tiers, school push factors, Ward half, airborne), build on the ragdoll, tests, deliverables; independent verifier, combat-feel critic, fix loop',
  phases: [
    { title: 'Design', detail: 'audit + knockback model and numbers grounded in DESIGN' },
    { title: 'Build', detail: 'impulses on the ragdoll per hit and per blast; tiers; tests; deliverables' },
    { title: 'Verify', detail: 'independent verifier + combat-feel critic' },
    { title: 'Fix', detail: 'fix their findings' },
  ],
}
const W = '/home/user/work/knock'
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const CTX = `
Project ORDAN (Godot 4.7.2 physics wizard duels in voxels on WRECKSMITH's physics layer). Read CLAUDE.md first; the new rule from Guy
"EVERY HIT KNOCKS THE VICTIM BACK, BY THE SPELL'S POWER AND BY BLASTS" (his words: "פגיעות בשחקן אמורות לגרום להדף בנפגע. תלוי בעוצמת הקסם,
ובפיצוץ"). Today on main a spell hit (scripts/spells/spell_hits.gd SpellHits.apply / area, hit_queue.gd) hands Fighter.apply_hit a blow and
Fighter.blast_shock a shock, but applies NO impulse to the wizard's body: he is not pushed. Missiles (Weapons, Combat) push by real
contact. Build real knockback: impulses on the ragdoll parts (RigidBody parts of Wrecksmith's Fighter; see how Fighter pushes torso/parts
with apply_central_impulse / apply_impulse, balance, stagger, stumble, fall, get-up, and how Throwables.blast handles thunder pots in
Wrecksmith), never a teleport or canned animation.
Model: J from the spell's momentum (HitEvent.momentum(): mass x speed; size, charge and a perfect cast raise it); a blast (ev.radius_m > 0:
Burst, Nova, an exploding payload, a mixture's blast wave, DESIGN "אש ואז אוויר = כדור אש שמתפוצץ לגל הדף") pushes every body in its radius
away from its centre with falloff (as SpellHits.area's share) and some lift; tiers: a small hit rocks him, a medium one staggers him a step,
a great hit or a close blast knocks him down and sends him flying; airborne he flies further (DESIGN "קפיצה": "Bolt שפוגע בך באוויר מעיף אותך
רחוק יותר"); direction and point matter (a high shoulder hit turns him); pushing schools (air, water, an air payload: DESIGN element table
"הדף") push more than their damage, per school factor in data (schools.json element or tuning); telekinesis grips and throws on its own terms
(do not make it look or act like air: CLAUDE.md air vs telekinesis rule); the Ward lets half through (tuning defense.ward_push); a severed
or dead body is pushed as a ragdoll. Thrown wizards collide with walls, props and each other and break what they hit (everything breaks),
take fall/impact damage through Wrecksmith's existing paths. Deterministic; knockback is gameplay (server-authoritative in the net model:
note what goes over the wire in docs, no net code needed if the net layer is not on main). Caps so nobody is launched out of the map absurdly
(the arena ward bound stops him).
Sources: docs/DESIGN.md (Hebrew: element table ~line 245, "הדף", the Ward row ~1001, the jump row ~1004, "פיזיקה", injuries), data/tuning.json,
data/schools.json, scripts/contracts/hit_event.gd (contracts change only with the lead's OK; if one must change, make the smallest change and
say so clearly), scripts/fighter/fighter.gd (apply_hit ~9631, blast_shock ~11395, stagger, balance, jump), scripts/game/throwables.gd (blast),
Wrecksmith read only: /home/user/guymov217/voxel_arena.
OTHER BRANCHES ARE EDITING NEAR YOU: body/sever-anything (sever side of apply_hit) and body/voxel-loss (a chip block in SpellHits.hit_dict and
apply_hit). Put your behaviour in a new script (e.g. scripts/spells/knockback.gd) with the smallest hooks in SpellHits.apply / HitQueue and
nothing in apply_hit if you can avoid it.
Work clone: ${W} on branch combat/knockback from main (git clone /home/user/mage_game ${W}; cd ${W}; git checkout -b combat/knockback; git remote
set-url origin https://github.com/guymov217/Mage_game.git; push with git push -u origin combat/knockback, retry on network errors).
Checks: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; $G --headless --path . --import; suites $G --headless --path . --script
res://tests/run_suites.gd; the physics gate sh tools/gate.sh <comma list>. MEMORY IS TIGHT (about 3-4 GB free; many other jobs run): gate in
chunks of at most 8 tests, ONE Godot process at a time; the runner's filter is a PREFIX match, so count unique test names when you sum chunks.
Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30
[--write-movie x.avi], then ffmpeg H.264; short, one at a time. Hit-path tests may build HitEvents directly as the P3-1 suites do. Numbers go to
data/tuning.json with a doc section or impl:true. Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy go to ${SH}/ .
`
phase('Design')
const design = await agent(CTX + `
TASK (designer-auditor). Make the clone. Measure today with a headless probe (tests/knockback_audit.gd, not in the gate): for a small bolt, a
medium bolt, a great charged one, and a Burst at 0.5 m / 1.5 m / 3 m from a wizard (and a wizard in the air), how far and how fast he moves,
whether he staggers or falls. Then write docs/tech/knockback.md: the model (formula from momentum, size/charge/perfect, blast falloff and lift,
tier thresholds rock/stagger/knockdown/fly with target distances and times, per-school push factors, TK's own behaviour, Ward half, airborne
factor, caps, collisions and damage when thrown, determinism, net note), every number with its DESIGN section or impl:true, and the plan
(files, hooks, tests). Commit and push. Return the doc's summary and the plan.`, { label: 'design' })

phase('Build')
let build = await agent(CTX + `
DESIGN AND PLAN:
${design}
TASK (builder) in ${W}. Implement docs/tech/knockback.md. Update docs/DESIGN.md (Hebrew, the doc's voice) where hits/blasts are described:
every hit pushes by the spell's power, blasts throw away from the centre, with "(החלטה של גיא)". Gate suite tests/test_ordan_knockback.gd
(push grows with momentum; size/charge/perfect raise it; blast pushes away from centre with falloff; tiers hit their target distances within a
tolerance; air/water push more than their damage; Ward halves it; airborne flies further; direction/turn from an off-centre hit; caps hold;
thrown into a breakable breaks it; deterministic) added to GATE.txt, GATE.min raised; existing suites pass (gate in chunks). Deliverables:
${SH}/knockback.mp4 (about 25 s at the duel camera and a side camera: a small bolt rocks him, a medium staggers, a great charged one sends him
flying into a crate or column that breaks, a Burst between two wizards throws both apart, a hit in mid-air flies further, the Ward halves it;
labelled) and ${SH}/knockback_sheet.png (frame strips of each tier). Commit and push. Return what changed, numbers, tests, deliverables, open issues.`, { label: 'build' })

const V = { type: 'object', properties: { pass: { type: 'boolean' }, findings: { type: 'array', items: { type: 'object', properties: {
  severity: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['severity', 'problem', 'fix'] } },
  summary: { type: 'string' } }, required: ['pass', 'findings', 'summary'] }
for (let round = 1; round <= 3; round++) {
  phase('Verify')
  const vs = (await parallel([
    () => agent(CTX + `TASK (independent verifier, round ${round}; you did not build this). Builder report: ${build}
Try to break it in ${W}: hits that do not push, pushes against the hit's direction, absurd launches (out of the arena, through walls, tunnelling
at 120 Hz), jitter or explosions in the ragdoll, a Ward that does not halve, airborne not further, blast pushing toward the centre, TK acting
like air, double pushes from HitQueue merges, a dead/severed body misbehaving, nondeterminism, regressions (gate in chunks, one process at a
time), a contract change or a large diff in fighter.gd.`, { label: `verify:r${round}`, phase: 'Verify', schema: V }),
    () => agent(CTX + `TASK (independent combat-feel critic, round ${round}; you did not build this). Judge ${SH}/knockback.mp4 (frame sheets
with ffmpeg) and ${SH}/knockback_sheet.png against docs/style/effects_bar.md and the VFX bible's combat feel (hitstop, camera kick): does the
push read as the spell's power in 0.5 s, are the tiers clearly different, is the blast's throw convincing and weighty (not floaty, not
paper-doll, not a canned slide), does the body react at the hit point, does landing/sliding/getting up look right, does it sit well with the
hitstop and camera kick, is it fun and fair (not stun-lock, not launched every hit).`, { label: `critic:r${round}`, phase: 'Verify', schema: V }),
  ])).filter(Boolean)
  const issues = vs.flatMap(v => v.findings)
  log(`round ${round}: ${vs.map(v => v.pass ? 'pass' : 'fail').join(', ')}, ${issues.length} findings`)
  if (vs.length === 2 && vs.every(v => v.pass)) break
  if (round === 3) { log('round 3 not passed: remaining findings go to the report'); build += '\nUNRESOLVED AFTER 3 ROUNDS: ' + JSON.stringify(issues); break }
  phase('Fix')
  build = await agent(CTX + `TASK (builder, fix round ${round}) in ${W}. Fix these independent findings, re-run tests (gate in chunks) and
re-render the deliverables to the same paths; commit and push. Findings: ${JSON.stringify(issues)}
Previous report: ${build}
Return the updated report (what changed, tests, deliverables, what you could not fix and why).`, { label: `fix:r${round}`, phase: 'Fix' })
}
return build
