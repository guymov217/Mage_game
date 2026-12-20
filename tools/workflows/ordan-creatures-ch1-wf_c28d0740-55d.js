export const meta = {
  name: 'ordan-creatures-ch1',
  description: 'Guy: start the creatures in parallel. Chapter 1 of the academy trials: Ink Drops and the Folding (origami) creature, original, voxel-physical, each disrupting a different part of casting; audit beast tech, design, build in a creature lab, AI, spell interactions, video; independent design, visual and gameplay critics; fix loop',
  phases: [
    { title: 'Audit', detail: 'what the Wrecksmith beast layer gives us' },
    { title: 'Design', detail: 'both creatures: body, motion, disruption, counters, numbers' },
    { title: 'Critique design', detail: 'originality, readability, fun' },
    { title: 'Build', detail: 'creature base, Ink Drops, Folding, lab, tests' },
    { title: 'Verify', detail: 'tests, visual critic, gameplay critic' },
    { title: 'Fix', detail: 'loop until pass' },
  ],
}

const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const CTX = `Project Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz), repo https://github.com/guymov217/Mage_game.git.
Work clone: /home/user/work/creatures, branch beasts/chapter1 (from main at 9909b1f: phase 2 casting is in, the Wrecksmith physics layer, scripts/beast/ from Wrecksmith). Commit there and push with git push -u origin beasts/chapter1 (retry network errors up to 4 times with backoff).
GUY'S REQUEST: start the creatures now, in parallel to the other work. DESIGN.md (Hebrew, source of truth) "הבסטיארי הקסום": 12 original creatures and 7 bosses, born of the academy's own magic (ink that escaped books, echoes of unfinished spells, lab experiments); never a Wrecksmith monster in a new skin, never mythology; only the systems come from Wrecksmith (physics, voxels, joints, damage, severing). Each creature disrupts a different part of casting. Academy trials chapter 1 teaches fire, earth, Bolt, Burst and uses "טיפות דיו" (Ink Drops: a swarm of ink drops escaped from books that merge into one big drop; a splash on the wand dirties the light line and lowers accuracy by 0.1 for 5 s; water washes them, fire dries them to crumbs, scatter them before they merge) and "קיפולית" (the Folding: a paper creature that folds into shapes: a crane that flies, a frog that hops, a box that defends; the shape decides what works on it; air unfolds it into a big vulnerable sheet; fire). These two are this task.
Standing rules that apply (CLAUDE.md): bodies are never hollow (a creature has an inside: the ink drop is ink all through, the paper creature has folded layers and a core); voxel style, crisp, readable from the duel camera; spell matter is solid (stone/ice pieces hit and lodge or bounce, never pass through); every hit takes voxels at the point of impact and knocks back by the knockback model; everything breaks; all player text through the 16-language i18n (no Hebrew in the game); SFX style L1 "game-crisp" (if sound is added, synth or CC0 only, no ElevenLabs); effects are judged by independent critics. Read docs/style/ (the style guide and spell VFX bible) before designing the look.
Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie ..., then ffmpeg (H.264 yuv420p). The machine (15 GB) is shared with six other workflows: run ONE Godot process at a time and keep each under about 2.5 GB. Gate: sh tools/gate.sh <test names, at most 8 per run>; suites: $G --headless --path . --script res://tests/run_suites.gd.
Commit messages end with the two lines:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in the repo.`

phase('Audit')
const audit = await agent(CTX + `
TASK: audit what exists for creatures. Read scripts/beast/ (beast.gd, beast_style.gd) and how Wrecksmith used it (read-only reference: /home/user/guymov217/voxel_arena if present; never modify it), the fighter/voxel body layer (scripts/fighter, scripts/voxel), the hit path (SpellHits, HitQueue), how casting exposes the wand line and accuracy (scripts/ordan/caster.gd, cast_event, the recognizer's confidence and the trail), the VFX toolkit if on main, test conventions (tests/, GATE.txt, run_suites), and any creature or AI code. Return: what a creature can reuse (body, joints, ragdoll, damage, severing, AI hooks), what is missing (swarms, merging, soft bodies, paper folding, liquid splash), where casting can be disrupted from (the API to lower accuracy, dirty the trail), and a recommended architecture with file names.`, { label: 'audit', phase: 'Audit' })

phase('Design')
let design = await agent(CTX + `
AUDIT:
${audit}

TASK: design the two chapter-1 creatures in full and write it into DESIGN.md (Hebrew) under "הבסטיארי הקסום" as a new subsection per creature, plus data/creatures/ink_drops.json and data/creatures/folding.json and tests/data/test_creatures_data.gd. For each: the look (voxel size, palette, silhouette readable at 12 m, an original look that does not resemble any existing game's creature), the body (never hollow: what is inside), motion and states (ink: drops crawl/hop, splash, merge into a big drop, split when hit; folding: crane flies, frog hops, box defends, unfolds into a sheet under air, folds again), the AI (what it wants, how it approaches a wizard, timings, telegraphs the player can read before each attack), exactly how it disrupts casting (ink: the splash on the wand dirties the light line and -0.1 accuracy for 5 s, readable on the trail; folding: what each shape does to the player), how every MVP school (fire, water, earth, air, ice, telekinesis) and each form (Bolt, Burst, Wall, Beam, Rune) interacts with it physically (water washes ink off and dilutes drops, fire dries them to crumbs, fire burns paper with a spreading char edge, air unfolds paper, ice freezes a drop solid so it shatters, earth crushes, stone pieces lodge in paper, telekinesis crumples the paper into a ball), damage and voxel loss, death (what is left behind), numbers (hp, speeds, counts, cooldowns), its sounds (described), and the 16-language name keys. Keep the PvP balance rules in mind for when the Beasts school summons them (cap 6 per wizard). Run the suites, commit, push. Return the design summary.`, { label: 'design', phase: 'Design' })

phase('Critique design')
const DCRIT = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' }, issues: { type: 'array', items: { type: 'object', properties: { problem: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } } }, required: ['pass', 'summary', 'issues'] }
for (let r = 1; r <= 2; r++) {
  const c = await agent(CTX + `
You are an INDEPENDENT creature-design critic (originality, readability, fun, fit with Ordan). Read the design in /home/user/work/creatures (DESIGN.md bestiary subsections, data/creatures/*.json). Design summary:
${design}

Judge: are both creatures original (not resembling any existing game's creatures or mythology), readable at 12 m in a duel camera, clearly telegraphed, physically grounded in the voxel engine, distinct from each other, teaching the chapter-1 lesson (fire, earth, Bolt, Burst), fun to fight more than once, and does each disrupt casting in a clear, fair way the player understands? Are the numbers sane? Is any part hollow or vague? Return pass/fail with concrete issues and fixes.`, { label: `design-critic:r${r}`, phase: 'Critique design', schema: DCRIT })
  if (c && c.pass) { log(`design passed at round ${r}`); break }
  design = await agent(CTX + `Fix every issue in the creature design (DESIGN.md, data, data tests), run the suites, commit, push. Return the updated design summary.
CRITIC: ${JSON.stringify(c)}
PREVIOUS SUMMARY: ${design}`, { label: `design-fix:r${r}`, phase: 'Critique design' })
}

phase('Build')
let build = await agent(CTX + `
DESIGN:
${design}

TASK: build both creatures. 1) A creature base on top of scripts/beast and the voxel body (never hollow), with AI states, telegraphs, and the hit path (spell hits take voxels, knock back, can sever where the design says). 2) Ink Drops (swarm, merge, split, splash on the wand that really lowers the caster's accuracy by 0.1 for 5 s and dirties the light line through the casting API) and the Folding (crane, frog, box, sheet under air, folding back), with the spell interactions from the design for every MVP school. 3) A creature lab scene/probe (tests/creature_lab.gd, --probe creature_lab with scenes) in the courtyard: a wizard vs each creature, and scripted spells of each school hitting them. 4) Gate tests tests/test_creatures_ch1.gd (merge and split counts, the accuracy penalty and its duration, water/fire/air/ice interactions, death leaves the right remains, no hollow body, performance under the cap), added to tests/GATE.txt with GATE.min raised. 5) Deliverables: ${SP}/shots/creatures_ch1.mp4 (1600x900, H.264 yuv420p, captioned in English): each creature introduced (idle, moving, its forms), its attack on a wizard (the ink splash on the wand and the dirty trail; each Folding shape), and how each school beats it (water washes the ink, fire dries it to crumbs, air unfolds the paper, fire burns it with a char edge, stone lodges in paper, ice shatters a frozen drop), some from the duel camera; and ${SP}/shots/creatures_ch1_sheet.png (labelled grid of the creatures, their forms and the counters). Check the frames yourself. Commit and push. Return files, test results, measured numbers and gaps.`, { label: 'build', phase: 'Build' })

const VER = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' }, issues: { type: 'array', items: { type: 'object', properties: { problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } } }, required: ['pass', 'summary', 'issues'] }
let unresolved = []
for (let r = 1; r <= 3; r++) {
  const res = await parallel([
    () => agent(CTX + `You are an INDEPENDENT verifier. Do not trust the report; run the gate tests and the suites in /home/user/work/creatures, read the code, and check the design against the build: hollow bodies, the real accuracy penalty through the casting API, each school's interaction, AI telegraphs, performance, contracts untouched (or flagged). Builder report:
${build}
Return pass/fail with evidence.`, { label: `verify:r${r}`, phase: 'Verify', schema: VER }),
    () => agent(CTX + `You are an INDEPENDENT visual critic for Guy (he wants beautiful, detailed, readable voxel art; never blocky placeholder art). Extract frames from ${SP}/shots/creatures_ch1.mp4 (ffmpeg) and read ${SP}/shots/creatures_ch1_sheet.png. Judge craft (voxel crisp, detailed, original look, not hollow when broken), readability at 12 m, the telegraphs, the ink on the wand and the dirty trail, the paper folding, every counter's look. Put evidence frames in ${SP}/creaturecrit/. Builder report:
${build}
Return pass/fail with issues and fixes.`, { label: `visual:r${r}`, phase: 'Verify', schema: VER }),
    () => agent(CTX + `You are an INDEPENDENT gameplay critic. Play the creature lab headless with scripted inputs (or read the AI and numbers if no input path exists) and judge: is each creature fair, readable, fun, does it teach the chapter-1 lesson, can a player understand what it did to their casting, are counters satisfying, any degenerate strategy (cheese), any softlock or stuck AI? Builder report:
${build}
Return pass/fail with issues and fixes.`, { label: `gameplay:r${r}`, phase: 'Verify', schema: VER }),
  ])
  const [v, vis, g] = res
  if (v && v.pass && vis && vis.pass && g && g.pass) { unresolved = []; log(`round ${r}: all passed`); break }
  unresolved = [v, vis, g].filter(Boolean).flatMap(x => x.issues || [])
  log(`round ${r}: ${unresolved.length} issues`)
  if (r === 3) break
  build = await agent(CTX + `Fix every issue below in /home/user/work/creatures, re-render the deliverables (${SP}/shots/creatures_ch1.mp4 and creatures_ch1_sheet.png), re-run the gate tests and suites, commit and push. Return what changed.
VERIFIER: ${JSON.stringify(v)}
VISUAL: ${JSON.stringify(vis)}
GAMEPLAY: ${JSON.stringify(g)}`, { label: `fix:r${r}`, phase: 'Fix' })
}
return { audit, design, build, unresolved }
