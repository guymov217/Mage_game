export const meta = {
  name: 'ordan-voxel-loss-every-hit',
  description: 'Guy: every hit a wizard takes can knock voxels off his body at the point of impact, scaled by damage, each element its own way. Audit every hit path (all schools, kinds, energies, parts), build the chip floor and per-element loss, tests, deliverables; independent verifier and effects critic, fix loop',
  phases: [
    { title: 'Audit', detail: 'which hits today land damage but take no voxels, per school, kind, energy and part' },
    { title: 'Build', detail: 'damage-scaled voxel loss at the impact point for every hit, per element; tests; deliverables' },
    { title: 'Verify', detail: 'independent verifier + effects critic' },
    { title: 'Fix', detail: 'fix their findings' },
  ],
}
const W = '/home/user/work/voxloss'
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const CTX = `
Project ORDAN (Godot 4.7.2 physics wizard duels in voxels on WRECKSMITH's physics layer). Read CLAUDE.md first; the new rule from Guy
"EVERY HIT TAKES VOXELS FROM THE BODY AT THE POINT OF IMPACT" (his words: "חשוב שבכל מכה ששחקן ספג, הוא יכול לאבד VOXELS מהגוף שלו כתוצאה
מהנזק בנקודת הפגיעה"). Meaning: no harmful hit of any school, form, size or mix (missiles, areas/bursts, beams, runes, wall touches, falling
debris, map traps, element side effects) may land damage on a wizard and leave the body whole; the voxels go AT the impact point, scaled by the
damage (a light hit chips a few surface voxels, a heavy one craters into flesh and bone), each element its own way (fire chars and crumbles,
frost shatters to ice-chips, lightning pits entry and exit, air sand-blasts small chips, telekinesis squeezes them out, blunt craters, edge
slices, water erodes/blasts, light scorches, etc. per data/schools.json elements). Lost voxels fall as real pieces (Chunk.spawn / debris:
local, capped by the existing caps, sleeping), never vanish. Never hollow: what opens shows flesh, bone, blood (Wrecksmith's inside).
A zero-damage touch (a harmless brush, a Ward-blocked hit, a shield block) takes nothing. Cloth: the clothes layer is not on main yet; leave a
clear hook so that when it lands the robe holes first and the body loses voxels only when the damage reaches through (document the hook).
Sources: scripts/fighter/fighter.gd apply_hit (~line 9631: the remove set, the caps like the brain quarter, Chunk.spawn ~10229), _to_flesh,
crater/blunt/edge/point paths and their thresholds; scripts/spells/spell_hits.gd (hit_dict, area, apply, element_side), hit_queue.gd,
scripts/contracts/hit_event.gd (contracts change only with the lead's OK: if one must change, make the smallest change and say so clearly),
scripts/fighter/fire.gd (burn spots that char), stone.gd, scripts/voxel/voxel_part.gd remove_voxels, chunk.gd, Matter, data/schools.json,
data/tuning.json. Wrecksmith (read only, never modify): /home/user/guymov217/voxel_arena.
KEEP WRECKSMITH'S OWN SUITES PASSING: put the new behaviour behind an Ordan path (keys set by SpellHits / Ordan hit sources, e.g. a "chip"
block in the hit dictionary, and a small new script such as scripts/fighter/hit_chips.gd) with the smallest possible hook in apply_hit, because
another branch (body/sever-anything) is editing the sever side of apply_hit at the same time: keep your diff in fighter.gd small and local.
Work clone: ${W} on branch body/voxel-loss from main (git clone /home/user/mage_game ${W}; cd ${W}; git checkout -b body/voxel-loss; git remote
set-url origin https://github.com/guymov217/Mage_game.git; push with git push -u origin body/voxel-loss, retry on network errors).
Checks: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; $G --headless --path . --import; suites $G --headless --path . --script
res://tests/run_suites.gd; the physics gate sh tools/gate.sh <comma list>. MEMORY IS TIGHT (about 3 GB free; many other jobs run): run the gate
in chunks of at most 8 tests, one Godot process at a time, never in parallel; the runner's filter is a PREFIX match, so count unique test
names when you sum chunks. Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path .
--resolution 1600x900 --fixed-fps 30 [--write-movie x.avi], then ffmpeg H.264; keep renders short, one at a time. Tests cast by drawing strokes
when they test casting; hit-path tests may build HitEvents directly as the P3-1 suites do. Numbers go to data/tuning.json with a doc section
or impl:true (no magic numbers). Deterministic (seeded). Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy go to ${SH}/ .
`
phase('Audit')
const audit = await agent(CTX + `
TASK (auditor). Make the clone. Write a headless probe (tests/voxel_loss_audit.gd, not in the gate) on the WIZARD body: for EVERY school in
data/schools.json (all of them, with its element's hardness/sharpness/heat/wet/charge), for each hit kind the grammar can give it (stab, cut,
blunt, push, burn), at 3 energies (the smallest damaging hit, a medium bolt, a great charged one: take the values from tuning/DESIGN), as a
direct hit and as an area hit (Burst/Nova radius), on head, torso, upper arm, forearm, hand, thigh, shin, foot: measure the damage dealt
(wounds, bleed, bone, organ, stagger, res.dmg) and the voxels removed, and WHERE (distance of the removed set's centre from the impact point).
Also element-only effects (burn spots, frost, charge, wet) over time, falling debris and trap hits if they exist on main. List every case
where damage lands but zero voxels go, or where voxels go far from the impact point, or vanish without a piece. Commit the probe. Return a
compact table and a concrete build plan (files, functions, the per-element loss shapes, tuning keys, tests, how the clothes hook will work).`, { label: 'audit' })

phase('Build')
let build = await agent(CTX + `
AUDIT AND PLAN:
${audit}
TASK (builder) in ${W}. Implement it: every damaging hit takes voxels at the impact point, scaled by damage, each element its own shape and
its own pieces (char that crumbles, ice-chips, scorched pits, fine grit, squeezed-out flesh, crater, slice...), on top of Wrecksmith's own
wounds (never double-count a wound Wrecksmith already cut: the floor applies only where the blow took too few). Never hollow. Respect the
existing caps (brain quarter, chunk/debris caps, sleeping). A Ward/shield-blocked or zero-damage hit takes nothing. The clothes hook documented.
Update docs/DESIGN.md (Hebrew, the doc's voice) where injuries/damage are described: every hit takes voxels at the point of impact by its
damage, with "(החלטה של גיא)". Gate suite tests/test_ordan_voxel_loss.gd (every school x kind at the smallest damaging energy takes >= 1 voxel
within a tolerance of the point; more damage takes more; the pieces exist; blocked hits take none; flesh/bone exposed; deterministic) added to
GATE.txt, GATE.min raised; Wrecksmith's suites and the P3-1 suites still pass (gate in chunks). Deliverables: ${SH}/voxel_loss_sheet.png (a grid:
rows = schools (all, compact), columns = light / medium / heavy hit, each a close-up of the impact point after the hit on a wizard, labelled)
and ${SH}/voxel_loss.mp4 (about 20 s: slow-motion close hits of several elements - fire, frost, lightning, air, telekinesis, stone, water,
an edge - chips flying off at the point and falling as pieces, then the same at the duel camera in real time). Commit and push. Return what
changed, numbers, test results, deliverables, open issues.`, { label: 'build' })

const V = { type: 'object', properties: { pass: { type: 'boolean' }, findings: { type: 'array', items: { type: 'object', properties: {
  severity: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['severity', 'problem', 'fix'] } },
  summary: { type: 'string' } }, required: ['pass', 'findings', 'summary'] }
for (let round = 1; round <= 3; round++) {
  phase('Verify')
  const vs = (await parallel([
    () => agent(CTX + `TASK (independent verifier, round ${round}; you did not build this). Builder report: ${build}
Try to break it in ${W}: find a school, kind, energy, part or path (area share, element tick, debris, trap, missile) that still lands damage
with no voxel loss, loss far from the point, voxels that vanish without pieces, hollow openings, double wounds, blocked hits that still chip,
blown caps (debris count, brain), perf spikes from many small hits (measure frame cost of a 20-hit flurry), regressions in Wrecksmith's suites,
nondeterminism, a large or risky diff in apply_hit. Run the gate in chunks, one process at a time.`,
      { label: `verify:r${round}`, phase: 'Verify', schema: V }),
    () => agent(CTX + `TASK (independent effects critic, round ${round}; you did not build this). Judge ${SH}/voxel_loss_sheet.png and
${SH}/voxel_loss.mp4 (make frame sheets with ffmpeg) against docs/style/effects_bar.md and the VFX bible; re-render close-ups if needed: does
every hit visibly take voxels at the point, readable in 0.5 s at the duel camera and at 12 m, scaled with damage, each element's loss looks
like its element (and air vs telekinesis never alike), pieces fall believably and are not muddy confetti, what opens is flesh/bone/blood not a
hollow or a flat cap, nothing reads as noise that hides the wizard.`,
      { label: `critic:r${round}`, phase: 'Verify', schema: V }),
  ])).filter(Boolean)
  const issues = vs.flatMap(v => v.findings)
  log(`round ${round}: ${vs.map(v => v.pass ? 'pass' : 'fail').join(', ')}, ${issues.length} findings`)
  if (vs.length === 2 && vs.every(v => v.pass)) break
  if (round === 3) { log('round 3 not passed: remaining findings go to the report'); build += '\nUNRESOLVED AFTER 3 ROUNDS: ' + JSON.stringify(issues); break }
  phase('Fix')
  build = await agent(CTX + `TASK (builder, fix round ${round}) in ${W}. Fix these independent findings, re-run the tests (gate in chunks)
and re-render the deliverables to the same paths; commit and push. Findings: ${JSON.stringify(issues)}
Previous report: ${build}
Return the updated report (what changed, test results, deliverables, what you could not fix and why).`, { label: `fix:r${round}`, phase: 'Fix' })
}
return build
