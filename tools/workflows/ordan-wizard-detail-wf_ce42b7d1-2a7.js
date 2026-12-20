export const meta = {
  name: 'ordan-wizard-detail',
  description: 'Guy: raise the wizard\'s level of detail. Art director audit and detail plan with concepts, then build face, hands, robe (folds, trim, embroidery, layers, materials), hat, boots and accessories for every identity; lookbook before/after; independent critics loop',
  phases: [
    { title: 'Direct', detail: 'audit the current wizard, the detail plan, concept boards' },
    { title: 'Build', detail: 'generator, heads, hat, look: the detail pass for all identities' },
    { title: 'Critique', detail: 'art/taste, readability at 12 m and in fights, tech/perf/never hollow' },
  ],
}

const CTX = `
Project ORDAN: physics wizard duels in voxels (Godot 4.7.2, GDScript, Jolt 120 Hz) on WRECKSMITH's physics layer. Read CLAUDE.md in
/home/user/mage_game (main; read only) and docs/DESIGN.md (Hebrew) "מראה: קוסמים, לא גלדיאטורים" and "הגוף והבגדים", and the style guide
docs/style/style_guide.html.
GUY: "the wizard's level of detail also needs to improve". Today (see /home/user/mage_game/screens/stage1_wizard_closeup.png,
stage1_wizard_lookbook.png): a smooth FineBody wizard (half-size voxels) with a flat single-colour robe, a plain trim stripe, a simple
cone hat with a band, a simple face, plain boots. Code: tools/gen_wizard_body.py -> data/wizard_body.json (body + robe as fine cloth
voxels; palette kinds, P_* slots), tools/gen_wizard_head.py -> data/fine_head_wizard_<identity>.json, data/wizard_identities.json (the
adept, the scholar, the master), scripts/ordan/wizard_look.gd (the one place for the look), scripts/ordan/wizard_hat.gd, FineBody /
FineHead / FineSmooth in scripts/fighter/, shaders/voxel_body.gdshader, shaders/cloth.gdshader.
Rules: wizards are never blocky and never look like gladiators; everything here is DRAWING: the voxels, organs, bones and colliders
underneath stay Wrecksmith's (never hollow; a wound opens onto shirt/skin/fat/flesh/bone); no Harry Potter look or symbols (original
designs); the robe's colour stays the per-wizard variant; spell and combat visuals stay the top priority, so the wizard must not get
noisy or glittery in a way that competes with spells, and must read at 12 m (silhouette, hat, robe colour) and up close.
Another workflow is making CLOTHES BREAKABLE as their own layer (clone /home/user/work/clothes, branch body/clothes: cloth state per
cell, cut-off loose cloth pieces, burn-away, freeze, soak). Your detail must survive that: details live in the cloth/skin cells and their
paint/kind, so tearing and burning them still works; keep changes to fine_body.gd's damage code minimal and list every file you touch so
the merge is easy.
Work clone: /home/user/work/wizdetail on branch look/wizard-detail created from /home/user/work/p3's HEAD (git clone /home/user/work/p3
/home/user/work/wizdetail; git checkout -b look/wizard-detail; origin = p3's GitHub remote; git push -u origin look/wizard-detail).
Do NOT modify other clones. Godot: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; suites: $G --headless --path . --script
res://tests/run_suites.gd; physics gate: sh tools/gate.sh [list]; rendering: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s
"-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30. Machine is loaded; re-run single timing flakes.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`

phase('Direct')
const direction = await agent(CTX + `
TASK (character art director): audit the current wizard (render fresh lookbook shots yourself: front, back, 3/4, face close-up, at 12 m,
for all 3 identities) and write docs/style/wizard_detail.md: what is missing compared with high-quality stylized voxel character art
(principles only, no copying): face (eyes with whites and iris, brows, eyelids, nose and cheek planes, mouth, ears, beard/hair strands and
tufts, age marks per identity), hands (fingers, knuckles, nails, rings), robe (fold shading baked into the cloth cells' paint and a
cloth AO, seams, layered collar/mantle, inner lining visible at openings, hem wear, embroidered trim bands with an original academy motif
per house/rank, a sash with a knot and hanging tails, buttons/clasps, pockets/pouches, a book or scroll satchel, a wand holster), hat
(felt texture, a crease and a bent tip, a band with a buckle or charm, patches/stitches on the master), boots (folds, laces/straps, soles),
material variety by palette kind (wool, velvet, leather, brass, linen), per-identity silhouette and colour accents that stay readable.
Decide the voxel scale for each area (where finer cells are needed and affordable) and the performance budget. Make concept boards
(/tmp/claude-0/s/000975821764/scratchpad/shots/wizard_detail_concept.png: annotated paint-overs or quick generator mock-ups of the three
identities) and commit the doc. Return the plan summary.`, { label: 'direct:plan' })

const BUILD = `
TASK (character artist/engineer) in /home/user/work/wizdetail: implement docs/style/wizard_detail.md (plan: ${direction}) for all three
identities in the generators and the look code; regenerate the data files; keep every body/organ/bone suite and the skin tests green
(sh tools/gate.sh test_skin,test_inner_flesh,test_organs,test_brain,test_arm_cracks,test_torn_off,test_bleed_out plus any wizard/look
tests), keep frame cost within the plan's budget (measure: ms per wizard build and per frame with 4 wizards). Render for Guy:
 wizard_detail_before_after.png (the same 3/4 shot, old vs new, each identity),
 wizard_detail_lookbook.png (the three identities: front, back, 3/4),
 wizard_detail_face.png (face close-ups of the three),
 wizard_detail_12m.png (the duel view of the foe at 12 m, old vs new),
 wizard_detail_wounded.png (the new wizard with a cut and a burn: detail survives and wounds still read),
 wizard_detail_turn.mp4 (8-10 s turntable of the master in courtyard light, H.264).
All in /tmp/claude-0/s/000975821764/scratchpad/shots/. Commit and push. Return what changed (files touched), costs and test counts.`

phase('Build')
let built = await agent(CTX + BUILD, { label: 'build:detail' })
const CRIT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    issues: { type: 'array', items: { type: 'object', properties: {
      where: { type: 'string' }, problem: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } },
    summary: { type: 'string' },
  },
  required: ['pass', 'issues', 'summary'],
}
const LENSES = [
  'LENS: art and taste. Is the wizard now clearly more detailed and crafted (face, hands, robe, hat, boots, accessories), appealing, original (not a franchise or gladiator look), never blocky, coherent across the three identities?',
  'LENS: readability and gameplay. At 12 m and in motion: silhouette, hat and robe colour read instantly; detail does not compete with spells or hide wounds/cloth damage; colour-blind safe accents; the duel view is not noisier.',
  'LENS: tech. Run the listed gate tests and suites yourself (re-run single timing flakes); check never hollow (cut a robed part: cloth edge, shirt, skin, flesh, bone), the frame/build cost against the budget with 4 wizards, generator determinism, minimal touch of fine_body damage code (merge-friendliness with body/clothes).',
]
let round = 0, crit = []
while (round < 3) {
  round++
  phase('Critique')
  crit = (await parallel(LENSES.map((l, i) => () => agent(CTX + `
TASK (independent critic ${i + 1}, round ${round}; you did not build this). Judge /home/user/work/wizdetail and the wizard_detail_*
deliverables (extract frames from the mp4 with ffmpeg). Builder's report: ${built}
${l} Be concrete; pass only if Guy would see a real jump in quality.`, { label: `critic:${i + 1}:r${round}`, schema: CRIT })))).filter(Boolean)
  log(`round ${round}: ` + crit.map(c => c.pass ? 'pass' : 'fail').join(', '))
  if (crit.length === LENSES.length && crit.every(c => c.pass)) break
  if (round === 3) break
  phase('Build')
  built = await agent(CTX + BUILD + `
FIX ROUND: fix these independent critics' findings and re-render every deliverable: ${JSON.stringify(crit)}`, { label: `build:fix:r${round}` })
}
return { direction, built, rounds: round, critics: crit }
