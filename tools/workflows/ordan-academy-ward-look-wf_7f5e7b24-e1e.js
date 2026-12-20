export const meta = {
  name: 'ordan-academy-ward-look',
  description: 'Guy: replace the academy ward\'s honeycomb with something that looks like wizards\' magic, with more texture and depth. Three concept directions rendered, critic panel picks, the winner built fully (approach shimmer, hit ripple, posts), critic loop, deliverables',
  phases: [
    { title: 'Concepts', detail: 'three wizardly directions rendered as stills in the test room' },
    { title: 'Pick', detail: 'independent panel ranks the concepts' },
    { title: 'Build', detail: 'the winner in full: idle, approach, hit, blast, posts; performance' },
    { title: 'Critique', detail: 'look/texture/depth, readability and gameplay, craft and performance' },
  ],
}

const CTX = `
Project ORDAN (Godot 4.7.2, GDScript; wizard duels in voxels, night academy). Read CLAUDE.md in /home/user/mage_game (read only).
THE OBJECT: the ACADEMY WARD = the arena's bound (never the player's Ward spell). Built in branch maps/everything-breaks at commit 0282414:
scripts/destruction/academy_ward.gd (planes with a ShaderMaterial; params plane_n, axis_u, axis_v, show_m, near_alpha, ripple_mps, ripple_s,
ripple_alpha, ward_color; carved posts with a faint inlaid glow), shaders/academy_ward.gdshader, numbers in data/tuning.json (ward.*),
the destruction test room scripts/ordan/destruction_room.gd and its probe: --probe destruction_room with DR_SCENE=ward (see the probe for how
shots are rendered; lavapipe render: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24"
/opt/godot/Godot_v4.7.2-stable_linux.x86_64 --path . ...). Docs: docs/tech/destruction.md section 9.
Current look: a flat hexagonal HONEYCOMB lattice that fades in near a wizard and ripples on hits. Guy said: "replace the honeycomb with
something that looks more fitting for wizards, with more texture and depth".
The VFX bible (docs/style/spell_vfx_bible.md in /home/user/work/vfx, branch vfx/language; read it, especially section 6.5 Ward and the
palette/shape language) says the arena ward must never be confused with the player's Ward (a pane of light tiles in front of the camera).
Spell and combat visuals are the top priority of the project, and they must stay readable: the ward is a quiet background object that
appears only near wizards or when hit; it must never outshine spells or clutter the duel.
WORK: a NEW clone /home/user/work/award (git clone /home/user/work/breaks /home/user/work/award; git checkout -b vfx/academy-ward 0282414;
set origin to the same GitHub remote as /home/user/work/breaks; push with git push -u origin vfx/academy-ward). Do NOT touch
/home/user/work/breaks (another workflow is working there). Change only the ward's look: the shader(s), academy_ward.gd's drawing parts,
ward.* numbers in data/tuning.json (with doc refs or impl: true), textures you generate (procedural or our own generated art; no external
art unless CC0 and credited in art/CREDITS.md). Collision, layers and behaviour stay. Keep the gate tests that touch the ward passing
(tests/destruction, tests/test_ds_room.gd: run them with sh tools/gate.sh test_ds_room and the suites runner; see CLAUDE.md "Checks").
Performance: the ward planes can be 40+ m wide; the shader must stay cheap (no raymarch loops over many steps; layered parallax with a few
samples is fine), and costs nothing visible when nobody is near.
Deliverables go to /tmp/claude-0/s/000975821764/scratchpad/shots/ . Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files.
`

phase('Concepts')
const concepts = await agent(CTX + `
TASK (VFX artist): build THREE distinct concept looks for the academy ward, each as a switchable shader variant (e.g. a uniform/define
'style' 0/1/2) so all three can be rendered in the same shots. Directions (refine them, keep them original, no franchise look):
 1. WOVEN LIGHT: a loose tapestry of glowing threads, warp and weft, with small hand-carved rune knots at the crossings; two or three
    layers at different depths (parallax) so it reads as a woven veil with thickness; threads shimmer and drift slowly.
 2. RUNE-STAINED GLASS / LEADED VEIL: large irregular panes like a faint leaded-glass window of the academy, each pane holding a slowly
    turning engraved sigil; depth from inner refraction/parallax layers, edges catch light; cracks of light run along the leading when hit.
 3. AURORA SCRIPT: a vertical aurora-like curtain of soft light folds with flowing lines of an original magical script drifting upward
    inside it at two depths, motes rising; a hit makes the script flare and scatter.
Each must have texture (grain, irregularity, hand-made quality, voxel-friendly where it helps) and real DEPTH (parallax layers, fresnel,
inner glow falloff), appear only near wizards (proximity) and on hits (ripple from the hit point), and use the academy's palette.
Render for each concept the same 4 stills: wide (the ward line across the room, someone 1 m from it), close (a wizard touching it, like the
current break_room_ward.png), a spell hitting it (the ripple at its peak), and an oblique view along the ward (depth check). Save as
/tmp/claude-0/s/000975821764/scratchpad/shots/ward_concept_{1,2,3}.png (a 2x2 grid per concept, labelled) and a side-by-side
ward_concepts_compare.png (the close shot of all three). Commit and push. Return a description of each concept and its cost in ms.`,
  { label: 'concepts:build' })

phase('Pick')
const PICK = {
  type: 'object',
  properties: {
    ranking: { type: 'array', items: { type: 'object', properties: {
      concept: { type: 'number' }, score: { type: 'number' }, strengths: { type: 'string' }, weaknesses: { type: 'string' } }, required: ['concept', 'score'] } },
    winner: { type: 'number' },
    improvements: { type: 'string' },
  },
  required: ['ranking', 'winner', 'improvements'],
}
const PANEL = [
  'LENS: wizardly identity and taste: does it look like an academy of wizards built it (crafted, arcane, original), not sci-fi, not generic fantasy, not a franchise? Texture and depth as Guy asked.',
  'LENS: gameplay readability: the bound reads instantly as a wall you cannot pass, never confused with the player\'s Ward pane, never competing with spells (value/colour contrast, it stays quiet), clean at 12 m and close, colour-blind safe.',
  'LENS: craft and tech: shader quality (aliasing, shimmering at distance, banding, seams on big planes, parallax swimming), animation feel, cost on a 40 m plane.',
]
const picks = (await parallel(PANEL.map((p, i) => () => agent(CTX + `
TASK (independent critic; you did not make this). Look at /tmp/claude-0/s/000975821764/scratchpad/shots/ward_concept_{1,2,3}.png and
ward_concepts_compare.png, and the shader code in /home/user/work/award. Artist's notes: ${concepts}
${p} Rank the three concepts, pick a winner, and list the improvements the winner needs (graft good ideas from the others).`,
  { label: `pick:${i}`, schema: PICK })))).filter(Boolean)
const votes = {}
picks.forEach(p => { votes[p.winner] = (votes[p.winner] || 0) + 1 })
const totals = {}
picks.forEach(p => (p.ranking || []).forEach(r => { totals[r.concept] = (totals[r.concept] || 0) + (r.score || 0) }))
let winner = Object.keys(votes).sort((a, b) => (votes[b] - votes[a]) || ((totals[b] || 0) - (totals[a] || 0)))[0]
log(`panel votes ${JSON.stringify(votes)}, score totals ${JSON.stringify(totals)}; winner concept ${winner}`)

const BUILD = `
TASK (VFX artist, build): make concept ${winner} THE academy ward look, in full, with the panel's improvements:
${JSON.stringify(picks.map(p => ({ winner: p.winner, improvements: p.improvements, ranking: p.ranking })))}
Remove the other variants' code (keep the concept stills as history only). Full behaviour: idle (invisible or a whisper far away),
approach (fades in around the wizard within show_m, strongest at 0.5 m), touch, spell hit (ripple from the hit point, flare by power),
big blast (wider flare, settles in ~1 s), the carved posts' inlay matching the new look, several hits at once. Tune numbers in
data/tuning.json. Keep tests green. Deliver:
 /tmp/claude-0/s/000975821764/scratchpad/shots/ward_final_stills.png (2x2: wide, close touch, spell hit at peak, oblique depth view)
 /tmp/claude-0/s/000975821764/scratchpad/shots/ward_final.mp4 (8-12 s, H.264: a wizard walks up, touches, two spells hit it, a blast)
 and a before/after still ward_before_after.png (the honeycomb close shot vs the new one).
Report the measured cost (ms per frame at 1600x900 with a wizard near a 40 m plane). Commit and push.`

phase('Build')
let built = await agent(CTX + BUILD, { label: 'build:winner' })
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
let round = 0, crit = []
while (round < 3) {
  round++
  crit = (await parallel(PANEL.map((p, i) => () => agent(CTX + `
TASK (independent critic, round ${round}; you did not make this). Judge the final ward: ward_final_stills.png, ward_before_after.png and
frame sheets you extract yourself from ward_final.mp4 (ffmpeg), and the code in /home/user/work/award. Artist's report: ${built}
${p} Pass only if Guy would see a clearly wizardly ward with texture and depth that never gets in the way of the duel.`,
    { label: `critic:${i}:r${round}`, phase: 'Critique', schema: CRIT })))).filter(Boolean)
  log(`round ${round}: ` + crit.map(c => c.pass ? 'pass' : 'fail').join(', '))
  if (crit.length === PANEL.length && crit.every(c => c.pass)) break
  if (round === 3) break
  built = await agent(CTX + BUILD + `
FIX ROUND: the current build exists; fix these independent critics' findings and re-render every deliverable:
${JSON.stringify(crit.map(c => ({ summary: c.summary, issues: c.issues })))}`, { label: `build:fix:r${round}`, phase: 'Build' })
}
return { concepts, picks, winner, built, rounds: round, critics: crit }
