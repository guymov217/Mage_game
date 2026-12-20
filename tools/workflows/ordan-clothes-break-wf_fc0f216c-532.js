export const meta = {
  name: 'ordan-clothes-break',
  description: 'Guy: clothes can be cut and destroyed in general, not only the body: robe, sleeves, skirt, sash, hat and boots tear, slit, burn away, freeze and shatter, soak, and pieces fall off; design, tech plan, build on the hit path, tests, probe deliverables, critic loop',
  phases: [
    { title: 'Design', detail: 'DESIGN.md: what each element and damage type does to cloth, hat, boots; readability' },
    { title: 'Plan', detail: 'how cloth cells, loose cloth, hat plates and debris work today; the tech plan and budget' },
    { title: 'Build', detail: 'cloth damage layer, detached cloth pieces, burn-away, freeze/shatter, soak, hat damage; tests' },
    { title: 'Verify', detail: 'independent critics: look/craft, readability/gameplay, tech/perf/net/tests; fix loop' },
  ],
}

const CTX = `
Project ORDAN: physics wizard duels in voxels (Godot 4.7.2, GDScript, Jolt 120 Hz) on WRECKSMITH's physics layer. Read CLAUDE.md in
/home/user/mage_game (main; read only) and docs/DESIGN.md (Hebrew; source of truth; see "הגוף והבגדים", the robe as armour, wounds read on
the clothes, no health bar).
GUY'S ORDER: "make the clothes able to be cut and destroyed in general, not only the player's body". Today the wizard's robe is cloth
voxels drawn over the body's outermost voxels (tools/gen_wizard_body.py, scripts/fighter/fine_body.gd, scripts/ordan/wizard_look.gd,
scripts/ordan/wizard_hat.gd): a cut that takes a body voxel takes the robe cell above it, and fire chars the robe then flesh
(scripts/spells/matter.gd, spell_hits.gd, Fire.tick). Loose cloth (wide sleeves, the skirt over the legs) is "not shelled"; the hat is a
plate that flies off on a hard blow. What is missing: the CLOTHES as their own breakable layer:
 - a light or glancing hit (any school: blade, fire, ice shard, earth chips, air gust, a fall, a column) can tear, slit or hole the robe
   WITHOUT wounding the flesh under it; a hit on loose cloth (sleeve bell, skirt, hem, sash tails, hat brim/tip) cuts it off cleanly with
   no wound at all;
 - cut-off cloth pieces fall as light cloth debris (drag-dominated, flutter, settle, sleep, merge; cosmetic/local unless gameplay-sized);
 - torn flaps hang from the robe and move with the body; slits open and show the shirt/skin under them;
 - fire burns the robe away from the contact point (glowing char edge that creeps, embers, holes that grow, the burnt part falls off as
   ash/char bits), before it reaches the skin, and a wet robe resists it (design: a wet robe is heavier and does not burn);
 - ice freezes cloth stiff (frost on it, it stops swaying) and a blunt hit shatters frozen cloth into pieces;
 - water soaks and darkens it and makes it hang heavier;
 - the hat can be slit, holed, burned, its tip cut off, knocked off (already), and the boots can be scuffed/cut/burned;
 - rune-stitched robes keep the design's hidden ward plates (they break and fall, as Wrecksmith armour).
Never hollow: wherever cloth goes, what shows is the shirt, then skin, flesh and bone (existing sub cells). Wizards are never blocky.
Readability: torn cloth must never be mistaken for a wound (wounds read red/flesh; cloth damage reads as cloth edges/char), and it must not
clutter the duel or hide spells.
Other workflows run in /home/user/work/{phase2,p3,vfx,breaks,award,music,sfxgr,sound,env,library,hub,blades,bladecut,vfxblade}: do NOT
modify those clones. Your clone: /home/user/work/clothes on branch body/clothes created from /home/user/work/p3's current HEAD (branch
phase3/foundations has the spell hit path): git clone /home/user/work/p3 /home/user/work/clothes; git checkout -b body/clothes; set origin
to p3's GitHub remote; push with git push -u origin body/clothes.
Godot: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; suites: $G --headless --path . --script res://tests/run_suites.gd; physics gate:
sh tools/gate.sh [comma list] (reads GATE.txt/GATE.min); rendering: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s
"-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 [--write-movie x.avi]. The machine is loaded: timing tests can
flake; re-run a single timing failure before calling it real.
Rules: no magic numbers (data/tuning.json with doc refs or impl: true); deterministic; tests hit by real hits, not by editing state;
the body suites (test_inner_flesh, test_organs, test_brain, test_arm_cracks, test_torn_off, test_bleed_out, test_skin) stay green.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`

phase('Design')
const design = await agent(CTX + `
TASK (game designer, in /home/user/work/clothes): write the clothes-break rules into docs/DESIGN.md (Hebrew, the doc's voice), in "הגוף
והבגדים" and wherever else it belongs (decision table row for Guy's order, physics/destruction decisions, wounds/readability, the elements
table's effect on cloth, holes table if relevant): per damage type and element what happens to robe, loose cloth, hat, boots; thresholds
in words (cloth gives way before flesh); what is cosmetic vs gameplay (e.g. a burnt-away robe loses its hidden ward plates; a soaked robe is
heavier; a lost hat changes nothing but the read); performance rule (cloth debris is local and capped). Commit and push. Return a summary.`,
  { label: 'design:clothes' })

phase('Plan')
const plan = await agent(CTX + `
TASK (tech lead, read-only investigation then a written plan committed as docs/tech/clothes.md in /home/user/work/clothes):
Read the code paths: how robe cells are stored (FineBody, the generator's palette/kind 8, shelled vs loose cloth, sub cells), how a hit
removes voxels (Wrecksmith damage per voxel: cut/stab/blunt thresholds), Fire.tick and char, Matter, WizardHat plates, Wrecksmith's armour
plates, the debris/Breakable CAP and sleeping. Design: ${design}
Write a concrete plan: data model for a cloth layer (per-cell cloth hp/state: intact, torn, charred, burning, frozen, soaked, gone) that
does not change body voxels or organs; how a hit's energy is split between cloth and flesh (cloth first, thresholds); loose-cloth cut-off
into a detached ClothPiece (a thin voxel slab, drag and flutter, cheap, capped, sleeps); torn flaps (a hinged sub-piece or a vertex
shader sway, cheapest believable option); burn-away spreading on cloth cells with char edge and ember; frozen cloth state and shatter;
soak darkening; hat/boot damage; networking (host decides, compact events); budget (µs per hit and per frame, piece cap). List the
tests to write. Return the plan summary.`, { label: 'plan:clothes' })

phase('Build')
const BUILD = `
TASK (engineer) in /home/user/work/clothes: implement docs/tech/clothes.md. Plan summary: ${plan}
Wire it into the real hit path (spell_hits / HitQueue / Fire / Matter) so EVERY school's hit and falls/columns affect clothes; tune numbers
in data/tuning.json. Write the tests from the plan (light hit tears cloth without a wound; loose cloth cut off with no wound; fire burns the
robe away before skin, wet robe resists; frozen cloth shatters on a blunt hit; hat tip cut; caps and sleeping; determinism) and add them to
GATE.txt (raise GATE.min accordingly). Keep every body suite green. Build a probe (--probe clothes) and render for Guy:
 /tmp/claude-0/s/000975821764/scratchpad/shots/clothes_damage_sheet.png : a labelled grid: robe slit by a glancing blade (no wound),
   sleeve bell cut off (falling piece), hem shredded, robe burning away (char edge, embers) then burnt through, frozen robe shattered,
   soaked robe, hat with its tip cut off and a burnt hole, a deep cut through robe into flesh for contrast;
 /tmp/claude-0/s/000975821764/scratchpad/shots/clothes_damage.mp4 : 10-15 s, H.264: a wizard takes a sequence of hits (blade slits, fire
   burns away a sleeve, an ice shard then a blunt hit shatters frozen cloth, a sleeve cut off falls and settles), from a 3/4 view.
Run the suites and the gate (full gate once at the end; report counts). Commit and push. Return what you built, measured costs and test counts.`

let built = await agent(CTX + BUILD, { label: 'build:clothes' })

phase('Verify')
const CRIT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    issues: { type: 'array', items: { type: 'object', properties: {
      problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } },
    summary: { type: 'string' },
  },
  required: ['pass', 'issues', 'summary'],
}
const LENSES = [
  { key: 'look', p: 'LENS: look and craft. From the deliverables (extract frame sheets from the mp4 with ffmpeg) and the code: does cloth damage look like real cloth on a smooth (never blocky) wizard: clean slit edges, believable char edge and burn creep, flutter of falling pieces, frozen frost, soaked darkening; never hollow (shirt/skin/flesh under); no placeholder look.' },
  { key: 'read', p: 'LENS: readability and gameplay. Is cloth damage clearly distinct from wounds at duel distance (12 m) and close; does it tell the story of the fight without clutter; does it never hide spells or the body read; does it follow the new DESIGN.md text and the existing rules (wet robe does not burn, rune-stitched ward plates)?' },
  { key: 'tech', p: 'LENS: tech. Run the suites and the gate tests yourself (re-run single timing flakes). Check determinism, networking (host-authoritative, compact), caps and sleeping of cloth pieces, the cost per hit and per frame under 4 wizards and many hits, no change to body voxels/organs semantics, no magic numbers, tests that hit by real hits.' },
]
let round = 0, crit = []
while (round < 3) {
  round++
  crit = (await parallel(LENSES.map(l => () => agent(CTX + `
TASK (independent critic, round ${round}; you did not build this). Judge /home/user/work/clothes (branch body/clothes) and the deliverables
clothes_damage_sheet.png / clothes_damage.mp4. Engineer's report: ${built}
${l.p} Be concrete (file, frame, measurement, fix). Pass only if Guy would be happy.`, { label: `critic:${l.key}:r${round}`, phase: 'Verify', schema: CRIT })))).filter(Boolean)
  log(`round ${round}: ` + crit.map((c, i) => `${LENSES[i].key}=${c.pass ? 'pass' : 'fail'}`).join(' '))
  if (crit.length === LENSES.length && crit.every(c => c.pass)) break
  if (round === 3) break
  built = await agent(CTX + BUILD + `
FIX ROUND: the build exists; fix these independent critics' findings, re-run tests, re-render the deliverables:
${JSON.stringify(crit.map(c => ({ summary: c.summary, issues: c.issues })))}`, { label: `build:fix:r${round}`, phase: 'Build' })
}
return { design, plan, built, rounds: round, critics: crit }
