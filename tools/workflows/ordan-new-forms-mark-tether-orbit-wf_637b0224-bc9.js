export const meta = {
  name: 'ordan-new-forms-mark-tether-orbit',
  description: 'Guy picked three new spell forms: Mark, Tether, Orbit. Design (DESIGN chapter, ending glyphs, per-school table for 28 schools, balance, counters, combos), recognizer + grammar + names in 16 languages + tests; then VFX lookdev for the 6 MVP schools in the lab with critics; stills and videos for Guy',
  phases: [
    { title: 'Design', detail: 'the three forms: rules, endings, per-school, balance' },
    { title: 'Critique design', detail: 'game-design and recognizer critics, fix' },
    { title: 'Build', detail: 'endings in the recognizer, grammar, names, tests' },
    { title: 'VFX', detail: 'lookdev per MVP school in the VFX lab' },
    { title: 'VFX critics', detail: 'effects critic incl. air vs telekinesis, fix' },
  ],
}
const DW = '/home/user/work/newforms'
const VW = '/home/user/work/vfxf_newforms'
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const CTX = `
Project ORDAN (Godot 4.7.2 physics wizard duels in voxels on Wrecksmith's physics layer). Read CLAUDE.md first (all rules bind: bodies never
hollow, every hit takes voxels at the point and knocks back by power, every part severable, air and telekinesis never alike, spell visuals top
priority, no Hebrew a player sees, translations in 16 languages in the same change, names from translated parts, no Harry Potter names/symbols,
numbers in data/tuning.json with doc or impl:true, bots/tests cast by DRAWING strokes).
GUY'S DECISION: add three new spell FORMS (endings) to the existing eight (Burst, Bolt, Beam, Wall, Nova, Rune, Raise, Imbue):
 - MARK: marks the foe (or an object) with the school's sigil, no damage; the next spell that hits the mark detonates it for extra power (about
   x2, capped by the x2 channel ceiling); the foe sees the mark and can clear it (how: e.g. the Ward, a cleansing school, rolling in water...).
   Rewards planning two moves.
 - TETHER: a cord of the school's matter linking two things (foe to a pillar, foe to foe, crate to foe, caster to a point) and pulling them
   together physically; breaks under strain or when cut; works with the physics and everything-breaks.
 - ORBIT: 3-5 bodies of the school circling the caster, intercepting missiles and striking whoever comes close; an active defence distinct
   from the Ward.
Each needs: an ENDING gesture the recognizer can tell apart from the eight (DESIGN "הסיומים": the last 20% of the stroke; the new gestures must
be learnable, not confusable with Nova's closed circle or Raise's flick, and readable by the foe), its behaviour for EVERY one of the 28 schools
(physics first: what an ice tether, a fire mark, a TK orbit do...), sizes/charge/copies/loops/polarity effects, cost and balance (DESIGN "מאנה,
ריכוז וסיכון", the channel ceiling x2, one seal per spell), counters, how it combines with the combination matrix (subject = body, payload =
contact), its VFX direction (bible style), its noun in the name system (e.g. "Fire Mark", "Frost Tether", "Stone Orbit") translated to all 16
languages, and the holes table (abuse cases: tether stun-locks, orbit turtling, mark stacking) with fixes.
Sources: docs/DESIGN.md (Hebrew; "מערכת ההטלה", "הסיומים", "דקדוק הקסמים", "מטריצת השילובים", "הגנה והתחמקות", the holes table), data/endings.json,
data/schools.json, data/interactions.json, data/glyphs.json, scripts/casting/recognizer/ (endings detection), scripts/casting/grammar/grammar.gd,
scripts/casting/names/spell_names.gd + data/spell_names.json + i18n/spells/*.json, tests/casting/*, docs/style/spell_vfx_bible.md (on the vfx branch).
Design clone: ${DW}, branch design/new-forms from origin/design/combinations (git clone https://github.com/guymov217/Mage_game.git ${DW} or clone
/home/user/work/combos and set-url origin to GitHub; git fetch; git checkout -b design/new-forms origin/design/combinations). Note: another
workflow is rewriting the combination matrix on design/combinations at the same time: keep your edits to data/interactions.json minimal
(a new "forms" section, not the matrix rows) and DESIGN edits in a NEW chapter plus small table rows, to merge cleanly.
Checks: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; $G --headless --path . --import; suites $G --headless --path . --script res://tests/run_suites.gd.
Memory is shared with several jobs: one Godot process at a time. Push with git push -u origin <branch> (retry on network errors).
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy go to ${SH}/ .
`
phase('Design')
let design = await agent(CTX + `
TASK (game designer). Make the clone. Write the new DESIGN chapter (Hebrew, the doc's voice, "(החלטה של גיא)") "שלוש צורות חדשות: סימן, קשירה,
מסלול" covering everything listed above, with a per-school table for all 28 schools per form (one line each, concrete and physical), and add the
three rows to the endings table. Write the data: data/endings.json entries (the gesture features the recognizer will use, thresholds), a
data/interactions.json "forms" section with the per-school behaviour, tuning keys. Draw the three ending gestures as a small PNG for Guy:
${SH}/new_forms_gestures.png (each new gesture next to the existing eight, as the stroke's last 20%, with arrows). Commit and push. Return a
summary, the gestures, the numbers, the holes and their fixes.`, { label: 'design' })

const V = { type: 'object', properties: { pass: { type: 'boolean' }, findings: { type: 'array', items: { type: 'object', properties: {
  severity: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['severity', 'problem', 'fix'] } },
  summary: { type: 'string' } }, required: ['pass', 'findings', 'summary'] }
for (let round = 1; round <= 2; round++) {
  phase('Critique design')
  const vs = (await parallel([
    () => agent(CTX + `TASK (independent game-design critic, round ${round}; you did not write it). Designer report: ${String(design).slice(0, 6000)}
Read the new chapter and data in ${DW}. Judge: fun and depth, clarity for players, balance against the eight forms and the Ward, abuse cases
(stun-locks, turtling, stacking, tether chains through the map), fairness in 1v1 and teams, readability for the foe, consistency with physics
and the combination rules, every school's line concrete and distinct (air vs TK!). pass = no findings of substance.`, { label: `critic:design:r${round}`, phase: 'Critique design', schema: V }),
    () => agent(CTX + `TASK (independent recognizer/input critic, round ${round}). Designer report: ${String(design).slice(0, 6000)}
Judge the three new ending gestures in ${DW}: can the recognizer tell them apart from the eight and from each other for an average mouse player
(DESIGN "כיול לשחקן הממוצע"), are they learnable and comfortable, left-handed and gamepad friendly, not confused with commas, dots, loops, charge
holds or the Echo tap; propose concrete feature thresholds. pass = no findings of substance.`, { label: `critic:input:r${round}`, phase: 'Critique design', schema: V }),
  ])).filter(Boolean)
  const issues = vs.flatMap(v => v.findings)
  log(`design round ${round}: ${vs.map(v => v.pass ? 'pass' : 'fail').join(', ')}, ${issues.length} findings`)
  if (vs.length === 2 && vs.every(v => v.pass)) break
  design = await agent(CTX + `TASK (game designer, fix round ${round}) in ${DW}. Apply these independent findings to the chapter, the data and the
gestures image; commit and push. Findings: ${JSON.stringify(issues)}
Previous report: ${String(design).slice(0, 6000)}
Return the updated summary.`, { label: `design:fix:r${round}`, phase: 'Critique design' })
}

phase('Build')
const build = await agent(CTX + `
DESIGN: ${String(design).slice(0, 8000)}
TASK (casting engineer) in ${DW}. Implement the three endings in the recognizer (scripts/casting/recognizer: the ending classifier), grammar
(intended_form mark / tether / orbit with their extras), spell names (the three nouns as name parts in i18n/spells/catalog.json and all 15 other
languages, with the per-language rules), and tests: a suite that DRAWS strokes for each new ending with every MVP school and checks the form,
confusion tests against the eight (a confusion matrix over a few hundred synthetic strokes with human-like noise: report it), names in 16
languages, determinism. Run all suites (one process). Commit and push. Return what changed, the confusion matrix and test results.`, { label: 'build' })

phase('VFX')
let vfx = await agent(CTX + `
DESIGN: ${String(design).slice(0, 8000)}
CASTING BUILD: ${String(build).slice(0, 3000)}
TASK (VFX artist). Clone the VFX lab: git clone /home/user/work/vfx ${VW} (branch vfx/language at its latest; then git checkout -b vfx/form-new;
set-url origin to GitHub). Read docs/style/spell_vfx_bible.md, the toolkit under scripts/ordan/vfx/, and how the burst/wall/beam forms were
built (branches vfx/form-burst, vfx/form-wall, vfx/form-beam on GitHub: fetch and read, do not merge). Add bible sections for Mark, Tether and
Orbit, and build them for the 6 MVP schools in the lab: Mark (the sigil landing on the foe, idling on him readable at 12 m, the detonation when a
second spell hits it, and clearing it), Tether (the cord shooting, latching, pulling a dummy wizard toward a pillar and a crate toward a wizard,
straining, snapping), Orbit (forming around the caster, circling, intercepting a Bolt, striking a dummy that walks in). Real physics in the lab
where it exists (pull with impulses, Breakables). Deliverables: ${SH}/spell_mark_matrix.png, ${SH}/spell_tether_matrix.png,
${SH}/spell_orbit_matrix.png (schools x beats), ${SH}/spell_new_forms.mp4 (about 40 s: each form for 3-4 schools, captioned with the game names).
Commit and push. Return files, budgets, honest judgement.`, { label: 'vfx' })

for (let round = 1; round <= 3; round++) {
  phase('VFX critics')
  const vs = (await parallel([
    () => agent(CTX + `TASK (independent effects critic, round ${round}; you did not build it). Judge ${SH}/spell_mark_matrix.png,
spell_tether_matrix.png, spell_orbit_matrix.png and frame sheets of spell_new_forms.mp4 (ffmpeg) against docs/style/effects_bar.md and the bible:
readable in 0.5 s and at 12 m, shape language per school, anticipation -> release -> impact -> dissipation, no muddy blobs, no placeholder look,
the foe can read a mark on himself and a tether on him; AIR VS TELEKINESIS side by side unlabelled in colour, greyscale and the three CVD modes.
Builder report: ${String(vfx).slice(0, 4000)}`, { label: `critic:vfx:r${round}`, phase: 'VFX critics', schema: V }),
    () => agent(CTX + `TASK (independent motion/feel critic, round ${round}). Watch spell_new_forms.mp4 at full rate and 4 fps frame sheets: does the
tether pull with weight (not floaty, not a canned slide), does the orbit intercept convincingly, does the mark's detonation feel like a payoff;
timing, hitstop, camera. Builder report: ${String(vfx).slice(0, 4000)}`, { label: `critic:motion:r${round}`, phase: 'VFX critics', schema: V }),
  ])).filter(Boolean)
  const issues = vs.flatMap(v => v.findings)
  log(`vfx round ${round}: ${vs.map(v => v.pass ? 'pass' : 'fail').join(', ')}, ${issues.length} findings`)
  if (vs.length === 2 && vs.every(v => v.pass)) break
  if (round === 3) { vfx += '\nUNRESOLVED AFTER 3 ROUNDS: ' + JSON.stringify(issues); break }
  vfx = await agent(CTX + `TASK (VFX artist, fix round ${round}) in ${VW}. Fix these independent findings, re-render the deliverables to the same
paths and look at them, commit and push. Findings: ${JSON.stringify(issues)}
Previous report: ${String(vfx).slice(0, 4000)}
Return the updated report.`, { label: `vfx:fix:r${round}`, phase: 'VFX critics' })
}
return { design, build, vfx }
