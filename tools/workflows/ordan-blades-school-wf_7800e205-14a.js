export const meta = {
  name: 'ordan-blades-school',
  description: 'Guy: a new MVP school, Blades: spells that cut the foe\'s body on hit. Design in DESIGN.md, data + glyph + recognizer + translations, a body-cut probe on the wizard, VFX lookdev with the critic panel; verify and fix',
  phases: [
    { title: 'Design', detail: 'DESIGN.md: the school, symbol, forms, sizes, wounds, interactions, counters, counts' },
    { title: 'Data', detail: 'schools/glyphs/interactions data, recognizer template and eval, 16-language names, tests' },
    { title: 'Cuts', detail: 'probe: blade hits open cuts on the wizard body (flesh, bone, sever)' },
    { title: 'Look', detail: 'VFX bible entry and lab lookdev for the Blades Bolt/Beam/Wall/Rune and the wounds' },
    { title: 'Verify', detail: 'independent critics: design, recognizer/data, cuts realism, VFX panel; fix loop' },
  ],
}

const CTX = `
Project ORDAN: physics wizard duels in voxels (Godot 4.7.2, GDScript, Jolt 120 Hz) on WRECKSMITH's physics layer. Read CLAUDE.md in
/home/user/mage_game (main; read only for you) and docs/DESIGN.md (Hebrew; source of truth).
GUY'S DECISION (asked and answered): add a NEW SCHOOL, "Blades" (להבים), in the MVP (launch, first version): conjured crescent blades of
force, half-transparent, whose main damage is CUTTING the foe's body on hit. Small = shallow cuts and bleeding; great = a deep cut to the
bone, and on a limb a sever is possible. It works with all forms (Bolt = a thrown spinning blade, Beam = a cutting beam, Wall = a barrier
of spinning blades, Rune = a blade trap, plus Burst/Nova/Imbue/summon as the design's forms define them) and mixes (fire + blade =
a cauterized burning cut, ice + blade = a frozen cut, etc.). Today DESIGN.md has cutting only as a secondary damage type (air blade cuts a
little, ice shard stabs); damage is by momentum per voxel exactly like Wrecksmith weapons (cut / stab / blunt; bones crack and break; limbs
sever; bleeding and organs). Bodies are never hollow: a cut opens onto flesh and bone.
Standing rules that apply: no Harry Potter names/symbols (all original); symbols are single-stroke and must be very different from the
other schools' symbols (the recognizer must not confuse them); spell names are built from translated parts (school adjective + form noun,
size word included, e.g. "Great Fire Lance") in ALL 16 languages (en, zh_CN, ru, es, es_419, pt_BR, de, ja, fr, pl, ko, zh_TW, tr, it, uk, th);
no Hebrew in the game; no magic numbers (data/tuning.json with doc refs); bots/tests cast by DRAWING; spell and combat visuals are the top
priority (VFX bible docs/style/spell_vfx_bible.md on branch vfx/language, clone /home/user/work/vfx: read only for you).
Other workflows are running in /home/user/work/{phase2,p3,vfx,breaks,award,music,sfxgr,sound,env,library,hub}: do NOT modify those clones.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/ .
Godot: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; suites: $G --headless --path . --script res://tests/run_suites.gd; after adding
class_name scripts: $G --headless --path . --import; rendering: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s
"-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 [--write-movie x.avi].
`
const DESIGN_CLONE = `Your clone: /home/user/work/blades on branch design/blades (create it if missing: git clone /home/user/mage_game /home/user/work/blades;
cd there; git checkout -b design/blades; set origin to the GitHub URL of /home/user/mage_game's origin; push with git push -u origin design/blades).`

phase('Design')
const design = await agent(CTX + DESIGN_CLONE + `
TASK (game designer): write the Blades school into docs/DESIGN.md (Hebrew, matching the document's voice and tables), everywhere it
belongs: the decision row/table of Guy's decisions, the school list (now 7 MVP schools; launch count and total count updated: 17 launch,
28 total - check how the doc counts), the element table (its physical nature, what it does, damage type: cut), the interactions/pair
tables (blade with each MVP school in both orders, and key academy schools), counters (what stops it: Ward, earth wall, ice; robe cloth
slows a shallow cut; armour-like hats), the form-by-form behaviour, sizes (small/medium/great: cut depth by momentum, sever only at great on
a limb, bleed rates), its readability for the foe (telegraph: a thin whistle and a visible bright edge), balance against the others
(it must not be the obvious best: it does little to structure and cover - blades cut wood and cloth but chip stone; low push), the
combination count formula and every number in the doc that depends on the school count (e.g. 27 -> 28; recompute ~2.9 million and the named
spell counts; MVP counts). Propose an ORIGINAL single-stroke symbol for it (not used by any other school; check data/schools.json and
data/glyphs.json; describe it precisely so a template can be drawn) and say why the recognizer will not confuse it.
Commit "Design: the Blades school (Guy's decision)" and push. Return a summary with the symbol, the numbers you chose, and the list of
doc sections changed.`, { label: 'design:blades' })

phase('Data')
const data = await agent(CTX + DESIGN_CLONE + `
TASK (data + recognizer + translations), in /home/user/work/blades after the designer's commit. Designer's summary: ${design}
- data/schools.json: the blades school (id "blades", element vector, mvp true, symbol), data/interactions.json (pairs, order rules, name
  parts), data/glyphs.json (recognizer templates for the new symbol, generated the same way as the others: see tools/gen_glyphs.gd),
  data/tuning.json (cut-related numbers with doc refs).
- Recognizer: run tools/recognizer_eval.gd (and recognizer_far.gd) before and after; the new symbol must be recognized at the same
  accuracy bar as the others and must not raise any confusion pair above the existing worst. If it does, iterate on the symbol shape with
  the designer's intent and update DESIGN.md's symbol description to match.
- Grammar: blades as carrier and as payload produce correct SpellSpecs (cut damage type) and names; add grammar unit tests and a
  drawn-stroke test (bots cast by drawing).
- i18n: the school adjective and every new name part in all 16 languages (i18n/catalog.json + i18n/<code>.json), test_loc green.
- Run the suites (all green) and the relevant gate tests; report counts. Commit and push. Return what changed and the eval numbers.`,
  { label: 'data:blades' })

phase('Cuts')
const cuts = await agent(CTX + `
TASK (body-cut probe). Clone /home/user/work/p3 (branch phase3/foundations, which has the spell hit path into the Wrecksmith body) into a
NEW clone /home/user/work/bladecut (git clone /home/user/work/p3 /home/user/work/bladecut; git checkout -b probe/blade-cuts; origin = same
GitHub remote; push). Build a probe (--probe blade_cuts) that sends CUT hits of the Blades school through the real hit path into a wizard
body at three sizes (small, medium, great) and on torso, arm and leg, using the cut damage per momentum exactly as Wrecksmith weapons do:
show the robe slit, the cut opening onto flesh and bone, bleeding, a bone crack at great size, and a limb sever by a great blade.
Read the design numbers from the designer: ${design}
(put any new numbers in data/tuning.json with doc refs or impl: true). Render stills and a short clip for Guy:
/tmp/claude-0/s/000975821764/scratchpad/shots/blade_cuts_sizes.png (small/medium/great on the torso), blade_cuts_limbs.png (arm cut,
leg cut, arm severed), blade_cuts.mp4 (8-12 s, H.264; blades hitting a standing wizard). Keep the inner-flesh/organ/bone tests green
(sh tools/gate.sh test_inner_flesh,test_organs,test_arm_cracks,test_torn_off,test_bleed_out). The blade's visual here can be a simple
placeholder (a thin bright crescent): the real look comes from the VFX lookdev. Commit and push. Return what you saw and measured.`,
  { label: 'cuts:probe' })

phase('Look')
const look = await agent(CTX + `
TASK (VFX artist). Clone /home/user/work/vfx (branch vfx/language) into a NEW clone /home/user/work/vfxblade (git checkout -b vfx/blades;
origin = same GitHub remote; push). Add the Blades school to the VFX bible (docs/style/spell_vfx_bible.md) in the same depth as the other
schools: shape language (crescents, thin bright edges, half-transparent force body, motion signature: fast spin, clean arcs, no gravity),
palette slot that stays distinct from the other six schools incl. under colour-blindness (check the bible's palette rules), the
charged orb at the wand tip (draw then aim), travel, impact on stone (chips, sparks, a shallow gouge), on wood (a clean cut, splinters),
on cloth (a slit), on a body (a thin red line that opens, a spray of droplets, never cartoon), the Beam, Wall and Rune of blades, its
interaction looks (fire + blade, ice + blade), and its read from the foe at 12 m. Then prototype it in the VFX lab (--probe vfx_lab) with
the existing toolkit: render /tmp/claude-0/s/000975821764/scratchpad/shots/blade_vfx_lineup.png (orb, flight, impacts on stone/wood/body),
blade_vfx_foe12m.png (as the foe sees it at 12 m, plus a colour-blind simulation strip), blade_vfx.mp4 (8-12 s). Designer's summary:
${design}
Commit and push. Return what you built and how it reads.`, { label: 'look:blades' })

phase('Verify')
const CRIT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    issues: { type: 'array', items: { type: 'object', properties: {
      area: { type: 'string', enum: ['design', 'data', 'cuts', 'look'] }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } },
      required: ['area', 'problem', 'fix'] } },
    summary: { type: 'string' },
  },
  required: ['pass', 'issues', 'summary'],
}
const CRITICS = [
  { key: 'design', p: `Area: DESIGN (/home/user/work/blades docs/DESIGN.md diff vs main). Is Blades original, fun, readable for the foe, balanced (not the obvious best; clear counters), consistent with every other section (counts, formula, tables, MVP list, academy, tutorial, holes table), and faithful to Guy's decision?` },
  { key: 'data', p: `Area: DATA and RECOGNIZER (/home/user/work/blades). Re-run tools/recognizer_eval.gd and recognizer_far.gd yourself; check the symbol's accuracy and confusion pairs, the grammar and names (incl. size word), the 16-language strings (no missing keys, plausible translations, no Hebrew), the suites (run them), no magic numbers.` },
  { key: 'cuts', p: `Area: CUTS (/home/user/work/bladecut and the blade_cuts_* deliverables). Does a blade hit open a believable cut onto flesh and bone, scaled by size and momentum, with bleeding, bone crack and sever only where the design says; never hollow; never cartoon; consistent with Wrecksmith's weapon cuts? Run the listed gate tests.` },
  { key: 'look', p: `Area: LOOK (/home/user/work/vfxblade and blade_vfx_* deliverables). Judge as the VFX panel does: read from the foe at 12 m and colour-blind, distinct from the six other schools, anticipation/release/impact/dissipation timing, craft and material (no muddy blobs, no placeholder look).` },
]
let reports = { design, data, cuts, look }
let round = 0, crit = []
while (round < 3) {
  round++
  crit = (await parallel(CRITICS.map(c => () => agent(CTX + `
TASK (independent critic, round ${round}; you did not build this). ${c.p}
Builders' reports: ${JSON.stringify(reports).slice(0, 12000)}
Be concrete; pass only if Guy would be happy with this area.`, { label: `critic:${c.key}:r${round}`, phase: 'Verify', schema: CRIT })))).filter(Boolean)
  const issues = crit.flatMap(c => c.issues || [])
  log(`round ${round}: ` + crit.map((c, i) => `${CRITICS[i].key}=${c.pass ? 'pass' : 'fail'}`).join(' ') + `; ${issues.length} issues`)
  if (crit.length === CRITICS.length && crit.every(c => c.pass)) break
  if (round === 3) break
  const byArea = a => issues.filter(i => i.area === a)
  const fixes = []
  if (byArea('design').length || byArea('data').length) fixes.push(() => agent(CTX + DESIGN_CLONE + `
FIX ROUND (design + data, /home/user/work/blades): fix these independent critics' findings, keep everything consistent, run the suites and
the recognizer eval, commit and push: ${JSON.stringify(byArea('design').concat(byArea('data')))}`, { label: `fix:design-data:r${round}`, phase: 'Verify' })
    .then(r => { reports.data = r }))
  if (byArea('cuts').length) fixes.push(() => agent(CTX + `
FIX ROUND (cuts probe, /home/user/work/bladecut, branch probe/blade-cuts): fix these findings, re-render the blade_cuts_* deliverables,
keep the gate tests green, commit and push: ${JSON.stringify(byArea('cuts'))}`, { label: `fix:cuts:r${round}`, phase: 'Verify' })
    .then(r => { reports.cuts = r }))
  if (byArea('look').length) fixes.push(() => agent(CTX + `
FIX ROUND (VFX, /home/user/work/vfxblade, branch vfx/blades): fix these findings, re-render the blade_vfx_* deliverables, commit and
push: ${JSON.stringify(byArea('look'))}`, { label: `fix:look:r${round}`, phase: 'Verify' })
    .then(r => { reports.look = r }))
  await parallel(fixes)
}
return { reports, rounds: round, critics: crit }
