export const meta = {
  name: 'ordan-solid-spell-matter',
  description: 'Guy: stone (and every physical school) must not pass through a wizard but hit and lodge in him, as a physical object. Audit every form/branch, design per-school behaviour, build the shared mechanic, apply to Burst and Bolts, video, independent physics + visual critics, fix loop',
  phases: [
    { title: 'Audit', detail: 'every place spell matter can pass through a body' },
    { title: 'Design', detail: 'per-school solid behaviour: hit, push, chip, lodge or bounce' },
    { title: 'Build', detail: 'shared SolidMatter mechanic, Burst + Bolts, tests, video' },
    { title: 'Verify', detail: 'penetration probe + visual critic' },
    { title: 'Fix', detail: 'loop until both pass' },
  ],
}

const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const CTX = `Project Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz), repo https://github.com/guymov217/Mage_game.git.
Work clone: /home/user/work/solid, branch vfx/solid-matter (made from origin/vfx/form-burst at 62d3fc1, which has the VFX toolkit, the lab, the Burst form). Commit there and push with git push -u origin vfx/solid-matter (retry network errors up to 4 times).
GUY'S ORDER (now a rule in CLAUDE.md on main, "SPELL MATTER IS SOLID"): in the Stone Burst video the stone chunks flew THROUGH the dummy wizard. Guy: "the stone must not pass through the player but get stuck in him, because it is a physical object" and "the same for every school of physical magic". Physical schools: earth (stone), ice (shards), metal/magnetism, blades, necromancy (bone), life and nature (thorns, wood, vines/roots wrap), alchemy (whatever matter it became), animation (objects), beasts (creature bodies), debris thrown by gravity/telekinesis. Fluids (water, blood) never pass through either: they splash, soak the robe, drip. Only pure energy (fire, light, air gust, TK field, lightning, sound, psychic, shadow, arcane) may pass or wrap a body.
Related systems on other branches (read them, do not edit those clones): knockback model (origin/combat/knockback: scripts/spells/knockback*.gd, docs/tech/knockback.md), voxel loss on every hit (origin/body/voxel-loss), sever (origin/body/sever-anything; traps never sever), runes (origin/combat/runes), the other VFX forms (origin/vfx/form-beam, form-wall, form-rune, form-nova, vfx/language = toolkit + 6 MVP bolts), the bible docs/style/spell_vfx_bible.md. A matter hit must go through the same hit path (HitQueue / SpellHits / Fighter.apply_hit) so it pushes, chips voxels and can wound; it must never sever unless the form's design says so.
Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie ..., then ffmpeg (H.264 yuv420p). The machine (15 GB) is shared with other workflows: run ONE Godot process at a time, and nothing over about 2.5 GB. Gate: sh tools/gate.sh <test names, at most 8 per run>; suites: $G --headless --path . --script res://tests/run_suites.gd.
Commit messages end with the two lines:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in the repo. All player-facing text goes through the 16-language i18n (no Hebrew in the game). DESIGN.md is in Hebrew and is the design source of truth.`

phase('Audit')
const audit = await agent(CTX + `
TASK: audit. Find EVERY place where physical spell matter exists today and say whether it collides with a wizard body (and props, walls) or passes through. Look across all branches listed above (use git worktree or git show origin/<branch>:<path> from /home/user/work/solid; do not edit other clones) and the game code on main: Burst chunks and shards (scripts/ordan/vfx/burst_fx.gd), the 6 MVP bolts in the toolkit (vfx/language), Beam contact debris, Wall break chunks, Rune bursts (earth spikes, ice bloom), Nova, any P3 spell code, blades lookdev if it exists, SpellHits / HitQueue paths. For each: file:line, what the matter is (VFX particle only, a Chunk/RigidBody, a raycast hit), does it test against fighter part colliders, does it hit only once at a fixed frame regardless of where the piece is (like the Burst lab's "struck once within 8 frames"), and what Guy would see (passes through / stops / sticks). Run a quick probe or render if needed to confirm the Stone Burst pass-through and find its cause. Return a precise table plus root causes.`, { label: 'audit', phase: 'Audit' })

phase('Design')
const design = await agent(CTX + `
AUDIT:
${audit}

TASK: design the solid-matter behaviour for EVERY physical school (all of them, not only the six MVP schools), in every form (Bolt, Burst, Beam, Wall, Rune, Nova, Raise, Imbue, Mark, Tether, Orbit where they throw matter). For each school/material: what happens at contact — hit (impulse through the knockback model), chip (voxel loss at the contact point, scaled by the piece's energy), then LODGE (stuck in the part it hit, carried with that part, at the contact point and angle; sharp shards and small stones; how deep; how long it stays; what it does while stuck: e.g. ice chills/melts out leaving a wet mark, metal can be yanked back out by magnetism, thorns bleed, bone splinters can be raised by necromancy, stone just sits and falls out on the next hard knock) or DEFLECT (large blunt chunks: stop dead against the body, bounce and drop at his feet, become debris/ammunition), or for fluids SPLASH (spread over the body surface, soak the robe, drip; never pass through). Include energy-vs-size thresholds (when a chunk lodges vs bounces), limits (max lodged pieces per wizard and per part for the frame budget; what happens to lodged pieces when a part is severed: they go with the part), network determinism (which parts are authoritative vs cosmetic), and readability from the foe's 12 m view. Write it as a new DESIGN.md subsection in Hebrew under the physics/destruction or elements chapter ("חומר של קסם הוא מוצק"), a data file data/solid_matter.json (one entry per material/school with the numbers), and tests/data/test_solid_matter_data.gd (every physical school covered, every entry valid, energy schools absent, fluids splash only). Run the suites, commit, push. Return the design summary with the per-school table.`, { label: 'design', phase: 'Design' })

const BUILD = `
DESIGN:
${design}

TASK: build it. 1) A shared mechanic in the VFX toolkit/game layer (e.g. scripts/ordan/vfx/solid_matter.gd and a gameplay side if needed): every physical piece is swept against fighter part colliders (and props and walls) every physics step (continuous, no tunnelling at bolt speeds); at the first contact it stops, sends ONE hit through the real hit path (impulse via the knockback model, voxel loss at that point), and then lodges (re-parented to the hit part's body node at the contact point, oriented along its travel, partly sunk in) or deflects (reflect with restitution and friction, fall, rest as debris) or splashes, per data/solid_matter.json. Lodged pieces ride the part through ragdoll and severing and leave per the design. 2) Apply it to the Burst form (Stone Burst chunks and grit, Frost Burst shards, and water as a splash) and to the toolkit's stone and ice Bolts (merge origin/vfx/language if the bolts are not on this branch). Remove any fixed-frame "struck once" lab hack that ignores where the pieces are. 3) Gate tests: a new tests/test_solid_matter.gd that fires stone and ice pieces at a wizard from several angles and speeds and asserts: no piece ends inside or beyond the body without a contact, every piece makes exactly one hit, lodged pieces stay attached to the part as it moves and go with it when severed, big chunks bounce and rest, fluids never pass through. Add it to tests/GATE.txt and raise GATE.min. 4) Deliverables: ${SP}/shots/solid_matter.mp4 (1600x900, H.264 yuv420p): Stone Burst at a dummy wizard in real time and at x4 slow motion from a side close-up (stones hit, small ones lodge in the robe and body, big chunks bounce and drop at his feet), Frost Burst shards sticking in him, a stone Bolt and an ice Bolt lodging, the wizard staggering away with the stones still stuck in him; then the same from the foe's 12 m duel view. Captions in English. And ${SP}/shots/solid_matter_sheet.png: a labelled grid of the contact frames per school. 5) Check the frames yourself before finishing. Commit and push. Return: what changed (files), test results (suites and gate), measured numbers (pieces, lodged count, any tunnelling), and any gaps.`

let build = await agent(CTX + BUILD, { label: 'build', phase: 'Build' })

const VER = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' }, issues: { type: 'array', items: { type: 'object', properties: { problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } } }, required: ['pass', 'summary', 'issues'] }

let unresolved = []
for (let r = 1; r <= 3; r++) {
  const [ver, crit] = await parallel([
    () => agent(CTX + `
You are an INDEPENDENT physics verifier. Do not trust the builder's report; measure. Builder report:
${build}

Write and run your own probe (do not commit it unless it is a proper gate test): fire stone, ice and water pieces at a wizard from at least 6 angles and 3 speeds (including the fastest bolt), at the head, torso, arms, legs; log every piece each step; fail if any piece ends inside a part's voxels without a contact, passes beyond the body, hits more than once, lodges in empty air, detaches from a moving or severed part, or a fluid passes through. Also run the gate test and the suites. Check the code for fixed-frame hacks and for matter that bypasses the hit path. Return pass/fail with concrete evidence.`, { label: `verify:r${r}`, phase: 'Verify', schema: VER }),
    () => agent(CTX + `
You are an INDEPENDENT visual and combat-feel critic for Guy, who said the stone passed through the dummy and must instead get stuck in him. Builder report:
${build}

Extract frames from ${SP}/shots/solid_matter.mp4 at 30 fps around every contact (ffmpeg), and look at ${SP}/shots/solid_matter_sheet.png. Judge: does every stone and shard visibly stop at the body (no frame where it is seen through or past him)? Do lodged pieces read as stuck in him (sunk at the right depth and angle, moving with the limb when he staggers)? Do big chunks bounce and drop believably? Does water splash on him, not through? Is it readable from the 12 m view? Is it voxel-crisp per the bible? Would Guy be satisfied? Put evidence frames in ${SP}/solidcrit/. Return pass/fail and issues with fixes.`, { label: `critic:r${r}`, phase: 'Verify', schema: VER }),
  ])
  const issues = [...((ver && ver.issues) || []), ...((crit && crit.issues) || [])]
  if (ver && ver.pass && crit && crit.pass) { unresolved = []; log(`round ${r}: both passed`); break }
  unresolved = issues
  log(`round ${r}: ${issues.length} issues`)
  if (r === 3) break
  build = await agent(CTX + `
Fix every issue below on branch vfx/solid-matter in /home/user/work/solid, re-render the deliverables (${SP}/shots/solid_matter.mp4 and solid_matter_sheet.png), re-run the gate test and suites, commit and push.
VERIFIER: ${JSON.stringify(ver)}
CRITIC: ${JSON.stringify(crit)}
Return what changed and the new measurements.`, { label: `fix:r${r}`, phase: 'Fix' })
}
return { audit, design, build, unresolved }
