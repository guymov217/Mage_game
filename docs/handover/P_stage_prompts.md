# Appendix P. Stage prompts of three Claude workflows (verbatim)

Several REMAINING steps say "run the X prompt of workflow Y". Claude ran these as JavaScript workflow scripts on its own
machine; ChatGPT cannot run the scripts, but it can use the prompts. Below is the full text of each script, unchanged
except one redaction: the model name and session link in the commit-trailer lines are replaced by `<model>` and
`<session link>` (no AI model names in committed files, `00_START.md` §0.5 rule 12).

**Where a prompt contains the `Co-Authored-By:` / `Claude-Session:` trailer lines, drop them** (and "ending with the two
trailer lines"): they were Claude's attribution. Use your own attribution line only if Guy wants one
(`01_orientation.md` 6.1 on commits). Never sign a commit as a Claude model.

How to read them:
- Each `agent(\`...\`, { label: 'x', phase: 'Y' })` call is one stage; the template string is the prompt that agent got.
  The `label` is the stage name the parts refer to (e.g. `recheck:r${r}` = recheck round r).
- `${...}` are script variables. `${SP}` / `${SH}` = Claude's scratch and shots folders: use your own deliverables folder.
  `${RULES}` / `${BASE}` / `${CTX}`-style constants are defined at the top of the same script: prepend their text.
  `${JSON.stringify(fails)}` = the findings of the previous stage, as JSON.
- Paths under `/home/user/work/...` are Claude's clones: use your own clone of the named branch. `/opt/godot/...` and
  `/opt/lavapipe/...` are Claude's install paths: use your own `$G` and `export GODOT="$G"` (`00_START.md` §0.4.0).
- `schema: REP` asks for a structured report: return ok/fail plus a list of issues with evidence.
- When you run a critic or verifier stage yourself, run it as a separate conversation that did not build the work and
  does not trust the builder's report (Part 1 §7, Part 8).

The other workflow scripts are on branch `chore/workflow-scripts`, `tools/workflows/<script>.js`, if the lead pushed it
(`00_START.md` §0.6). Their briefs and acceptance criteria are also summarised in the parts.

## P.1 ordan-creatures-verify (branch `beasts/chapter1`; stages used: Critique `critic`, Fix `fix:r${r}` and `recheck:r${r}`; Part 6A.5)

File: `ordan-creatures-verify-wf_7f5a3b7f-861.js`

```js
export const meta = {
  name: 'ordan-creatures-verify',
  description: 'Guy had ChatGPT implement the creatures on beasts/chapter1 (12 creatures + 7 bosses, academy trials). Verify it works: full tests, real renders of every creature and boss, rules/code review, visual critic; fix real failures; deliver images and a video',
  phases: [
    { title: 'Check', detail: 'tests, rules and code review, renders' },
    { title: 'Critique', detail: 'visual and gameplay critic on the renders' },
    { title: 'Fix', detail: 'fix confirmed failures, re-check' },
  ],
}

const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const CTX = `Project Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz), repo https://github.com/guymov217/Mage_game.git.
Work clone: /home/user/work/creatures, branch beasts/chapter1 at 0ea8317 (fast-forwarded from origin). Guy had ANOTHER AI (ChatGPT) implement the creatures there: 12 academy creatures and 7 bosses as playable single-player "academy trials" (docs/CREATURE_TRIALS.md, scripts/creatures/*, art/creatures/* GLB + VOX models built by art/creatures/source/*.py, data/creatures/*, i18n/creatures/*, tests/test_trial_*.gd, tests/ordan_trials.gd; it also touched scripts/main.gd (--trials [id], B toggles), scripts/ordan/caster.gd, caster_input.gd, courtyard.gd, magister_cam.gd, wand_trace.gd, scripts/casting/recognizer/recognizer.gd, scripts/voxel/chunk.gd, scripts/game/voxel_art.gd, tests/GATE.txt / GATE.min 613). Guy asks: "check that it works and send pictures". Treat the code as unreviewed work by a third party: verify, do not assume. Before it, the branch had our own design commit bad1fd9 (DESIGN.md bestiary subsections + data/creatures/ink_drops.json, folding.json).
Project rules that apply (CLAUDE.md on main): bodies are never hollow; everything in a map breaks; spell matter is solid (stone/ice hit and lodge or bounce, never pass through a body); every hit takes voxels at the impact point and knocks back; creatures are original (DESIGN "הבסטיארי הקסום": only Wrecksmith's systems are reused, never its monsters; tests/test_ordan_no_wrecksmith.gd); all player text in the 16 languages with no Hebrew in the game; sound: no ElevenLabs, synthesized magic sounds must be organic and never chip/beep/bitcrush-like; contracts in scripts/contracts change only with the lead's OK; no magic numbers outside data/tuning.json; draw-then-aim; deterministic seeded RNG.
Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie ..., or screenshots from a probe scene; then ffmpeg (H.264 yuv420p). The machine (15 GB) is shared with six other workflows: ONE Godot process at a time per agent, each under about 2.5 GB. Gate: sh tools/gate.sh <test names, at most 8 per run>; suites: $G --headless --path . --script res://tests/run_suites.gd. Run $G --headless --path . --import first.
Commit fixes on beasts/chapter1 with messages ending in the two lines:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push with git push -u origin beasts/chapter1 (retry network errors up to 4 times). No model names in the repo.`

const REP = { type: 'object', properties: { ok: { type: 'boolean' }, summary: { type: 'string' }, failures: { type: 'array', items: { type: 'object', properties: { what: { type: 'string' }, evidence: { type: 'string' }, severity: { type: 'string', enum: ['blocker', 'major', 'minor'] }, fix: { type: 'string' } }, required: ['what', 'severity', 'fix'] } } }, required: ['ok', 'summary', 'failures'] }

phase('Check')
const [tests, review, shots] = await parallel([
  () => agent(CTX + `
TASK (tests): run everything and report exact numbers. 1) --import. 2) the pure suites (run_suites.gd). 3) the whole gate (tests/GATE.txt, in chunks of at most 8 with tools/gate.sh), and compare the ok count with tests/GATE.min (613). 4) launch the game headless with -- --trials <id> for EVERY encounter id in data/creatures/encounters.json for ~10 s each and collect any SCRIPT ERROR / push_error / crash. 5) run tests/test_ordan_no_wrecksmith.gd. Do NOT fix anything. Return every failure with the exact output.`, { label: 'tests', phase: 'Check', schema: REP }),
  () => agent(CTX + `
TASK (rules and code review): read the diff bad1fd9..HEAD (git diff, skip binary models) and judge it against the project rules above and the DESIGN bestiary (12 creatures, 7 bosses: each disrupts a different part of casting; counters per school). Check: are creatures real physical voxel bodies that spells hit through the real hit path (SpellHits/HitQueue/Fighter or an equivalent), take voxels at the hit point, can be pushed, break apart, never hollow (look at the VOX/catalog: solid insides)? Or are they rendered GLB meshes with fake hit boxes? Do changes to main.gd, caster.gd, caster_input.gd, courtyard.gd, magister_cam.gd, wand_trace.gd, recognizer.gd, chunk.gd break the duel/casting behaviour (read each hunk and say what it changes)? Any contract change? Magic numbers? i18n complete in all 16 languages, any Hebrew in player text? Audio: how is it made (tools/build_trial_audio.py), does it break the sound rules? Determinism? Will it conflict with our in-flight branches (origin/body/sever-anything, origin/body/voxel-loss, origin/combat/knockback, origin/combat/runes, origin/vfx/solid-matter, origin/design/combinations) — try git merge --no-commit --no-ff in a throwaway worktree for each and list conflicts, then abort. Do NOT fix anything. Return findings with file:line evidence.`, { label: 'review', phase: 'Check', schema: REP }),
  () => agent(CTX + `
TASK (renders for Guy): produce real in-engine images of the creatures. Use the existing trials entry (--trials <id>) or a probe scene (tests/ordan_trials.gd if it has shot modes; else write tests/creature_shots.gd as a --probe) to capture: 1) ${SP}/shots/creatures_lineup.png: a labelled grid of all 12 creatures (each in its main form; the Foldling's 4 forms: crane, frog, box, sheet) in the academy courtyard lighting, well framed, with their English names; 2) ${SP}/shots/creatures_bosses.png: the 7 bosses, labelled; 3) ${SP}/shots/creatures_action.png: in-action frames: ink drops splashing a wizard's wand and the dirty trail, drops merging, a spell hitting a creature and voxels flying, the Foldling unfolding under air and burning under fire, a boss weak point being hit; 4) ${SP}/shots/creatures_trials.mp4 (about 40-60 s, 1600x900, H.264 yuv420p, English captions): a tour of the encounters in play (wizard vs creature, spells landing, counters), chapter 1 first. Check every frame yourself; if something renders wrong (missing model, T-pose, floating, black), note it precisely. Do not change game code (only the probe/shot script, which you may commit). Return what you produced and every visual problem you saw.`, { label: 'renders', phase: 'Check', schema: REP }),
])

phase('Critique')
const critic = await agent(CTX + `
You are an INDEPENDENT visual and gameplay critic for Guy (he wants beautiful, detailed, original voxel creatures, readable from the duel camera, never placeholder-looking). Look at ${SP}/shots/creatures_lineup.png, creatures_bosses.png, creatures_action.png and frames of creatures_trials.mp4 (extract with ffmpeg). Renderer's report: ${JSON.stringify(shots)}
Judge each creature and boss: original look (not resembling any existing game's creature), detail and craft, readable silhouette, does it look like the DESIGN describes, does the action read (what it does to the caster, how the counter works), any visual bug. Put evidence frames in ${SP}/creaturecrit2/. Return ok/fail and issues.`, { label: 'critic', phase: 'Critique', schema: REP })

let all = [tests, review, shots, critic].filter(Boolean)
let fails = all.flatMap(r => (r.failures || []).filter(f => f.severity !== 'minor'))
log(`check: ${fails.length} blocker/major findings`)
let fixRep = null, recheck = null
for (let r = 1; r <= 2 && fails.length; r++) {
  phase('Fix')
  fixRep = await agent(CTX + `
Fix every confirmed blocker and major finding below on beasts/chapter1 (first reproduce each; if a finding is wrong, say so and skip it). Keep the third party's design intent; do not rewrite systems that work. Re-run the affected tests and the gate chunks, re-render the deliverables in ${SP}/shots/ if visuals changed, commit and push. Return what you fixed, what you rejected and why, and the test numbers.
FINDINGS: ${JSON.stringify(fails)}`, { label: `fix:r${r}`, phase: 'Fix' })
  recheck = await agent(CTX + `
INDEPENDENT re-check after a fix round. Fix report: ${fixRep}
Previous findings: ${JSON.stringify(fails)}
Re-run the gate in chunks and every trial id headless; check each previous finding is really fixed (evidence), and look at the re-rendered images in ${SP}/shots/creatures_*.png. Return ok/fail with remaining failures.`, { label: `recheck:r${r}`, phase: 'Fix', schema: REP })
  fails = (recheck && recheck.failures || []).filter(f => f.severity !== 'minor')
}
return { tests, review, shots, critic, fixRep, recheck, remaining: fails }

```

## P.2 ordan-bestiary-deep (branch `beasts/bestiary`; stages used: Build groups, MERGE, verify, critic, fix; Part 6B.8)

File: `ordan-bestiary-deep-wf_3619b2be-2a9.js`

```js
export const meta = {
  name: 'ordan-bestiary-deep',
  description: 'Guy: animations, mechanics, attacks and a detailed design for every monster (12 creatures + 7 bosses, PvE waves, summons). Audit, per-group design, critics, shared animation framework, per-group build, merge, verify + animation/combat critics, fix',
  phases: [
    { title: 'Audit' }, { title: 'Design' }, { title: 'Design critic' }, { title: 'Reactions', detail: 'Guy: creatures must react to every spell' }, { title: 'Framework' },
    { title: 'Build groups' }, { title: 'Merge' }, { title: 'Verify' }, { title: 'Fix' },
  ],
}

const CTX = `Project Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz). Clone: /home/user/work/bestiary, branch beasts/bestiary (pushed), cut from origin/beasts/chapter1 (ChatGPT's first implementation of the bestiary: 12 creatures and 7 bosses in the academy trials, scripts/creatures/*, data/creatures/*, docs/CREATURE_TRIALS.md, docs/CREATURE_IDEAS.md, DESIGN.md section "יצורים"/"בוסים"/"כללים לכל היצורים"). Another workflow is still fixing beasts/chapter1; before you build and before every fix round run "git fetch origin && git merge origin/beasts/chapter1" (keep both intents).
Read CLAUDE.md first. Rules that matter here: bodies are never hollow (each creature is its own matter to the core); every spell is physical (momentum, push, scatter) and spell matter is solid; knockback by spell power and blasts; voxel loss on every hit; every part can be severed (on creatures: what their body allows); everything breaks; spell and combat visuals are the top priority; 16 Steam languages, no Hebrew in the game; human voices only from real CC0 recordings (creatures make non-human sounds: CC0 recordings or our own synthesis, L1 "game-crisp" style; ElevenLabs is not available); creatures are original, born of the academy's magic, never mythology and never a Wrecksmith beast in new skin; every attack is telegraphed at least 0.3 s and readable from the 12 m duel camera; deterministic (seeded) for replays and network.
Guy's words (Hebrew): "It's also important that you create animations, mechanics, attacks and meticulous planning for all the monsters in the game."
Machine rules: shared machine (about 15 GB RAM, several agents). At most ONE Godot process at a time and check free -m first (wait if under 2000 MB available); check df -h / and keep renders small (delete your intermediate .avi once the mp4 is made). Gate: sh tools/gate.sh <suites>, at most 8 suites per run; pure suites: $G --headless --path . --script res://tests/run_suites.gd. Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> -- <args>, then ffmpeg to H.264 yuv420p mp4. Deliverables go to /tmp/claude-0/s/000975821764/scratchpad/shots/.
Git: small commits with clear messages ending with the two trailer lines
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
and push (retry on network errors). Never push to main. Contracts (scripts/contracts) change only with the lead's OK. Do not modify /home/user/guymov217/voxel_arena.`

const GROUPS = [
  { key: 'small_a', names: 'Ink Drops, Foldling (crane / frog / box / sheet), Root Lurker, Mirror Shard, Rune Snake, Star Grain' },
  { key: 'small_b', names: 'Mana Leech, Lantern Eater, Glyph Moth, Wandering Echo, Alchemy Toad, Living Bell' },
  { key: 'boss_a', names: 'Heart of the Pot, Devouring Cloud, The Open Tome, Ink Whale' },
  { key: 'boss_b', names: 'Mother of Moths, Mirror Double, Forgotten Lecturer (and the academy head duel at the end of the trials, a wizard: only its encounter design)' },
]

phase('Audit')
const audit = await agent(`${CTX}

TASK: AUDIT (read and probe; change no game code). For every creature and boss on beasts/chapter1, report what exists today: body and rig (parts, joints, matter inside), locomotion (how it moves: procedural, physics, tween), animation states that actually exist (idle, move, turn, telegraph, attack, recover, hurt flinch, stagger, knockdown and get-up, death, special forms), every attack (what it does, telegraph length, range, damage and push, which system delivers it), AI states and decision logic, phases for bosses, reactions per school, sounds, what severs or breaks. Also check DESIGN for every place creatures are used: academy trials, the players-vs-bots waves mode (10 waves, a boss every 5th wave, 3 difficulties), the deathmatch's creature every 60 s, the beasts school summons (glyph moths, foldlings, rune snake), and boss cores (wand cores). Render a quick still or two if you need to see something. Return a precise per-creature report with file:line evidence and a ranked list of what is missing for "detailed animations, mechanics, attacks and design".`, { label: 'audit', phase: 'Audit' })

phase('Design')
const designs = await pipeline(GROUPS,
  g => agent(`${CTX}

AUDIT:
${audit}

TASK: DETAILED DESIGN for this group: ${g.names}. For each one write docs/bestiary/<id>.md (English, precise, buildable) and its data in data/creatures/bestiary/<id>.json (every number in data, nothing magic in code):
1. Concept and silhouette, size, matter (inside to the core), readability at 12 m (contrast, accent), colour rules (school colours and the Ward #f3ead2 are reserved).
2. Body plan and rig: parts, joints, mass, what can be severed or broken, what it leaves when it dies.
3. Animation set, each with its frames/timing and how it is driven (keyed poses plus procedural secondary motion; IK feet where it has feet; squash and stretch for ink; folding for paper; glass cracks for mirrors): idle (with variation), locomotion (each gait and its speed), turn, alert/notice, every attack's anticipation, active and recovery, hurt flinch (by hit direction and strength), stagger, knockdown and get-up (driven by the knockback model), the special state of each mechanic, death (physical, by how it died: burned, frozen, cut, shattered).
4. Attacks: a full move list per creature, each with telegraph (at least 0.3 s, what the player reads), range, area, timing, damage, push tier through the knockback model, what spell or move counters it, cooldown, and how it interacts with draw-then-aim (it may disrupt the drawing, never read the glyph faster than a human).
5. Mechanic: what part of the casting it disrupts and how the player beats it; reactions to every one of the 28 schools that matter (wet, burning, frozen, charged, gripped, cut...).
6. AI: a state machine with conditions, spacing, target choice, how it uses cover and the map's breakables, how it behaves in a group, difficulty tiers (trials, and players-vs-bots easy/normal/hard), and for bosses: phases, the puzzle, enrage or end conditions, the core it drops.
7. Where it appears: trials order and lesson, the waves of the players-vs-bots mode, the deathmatch spawn, as a summon of the beasts school (for the summonable ones: how it differs when a wizard summons it).
8. Sound cues (non-human; CC0 or synth, L1 style) and VFX cues.
9. Tests that prove it (gate suites with measurable checks) and the shots the renders must show.
Also write a Hebrew summary paragraph for each into docs/DESIGN.md under the creature section, replacing nothing that Guy decided. Commit and push (pull --rebase before push; the other groups commit to the same branch, so touch only your own files plus your own paragraphs in DESIGN.md). Return the group design summary and the commit ids.`, { label: `design:${g.key}`, phase: 'Design' }),
  (d, g) => agent(`${CTX}

DESIGN FOR GROUP ${g.names}:
${d}

TASK: INDEPENDENT ADVERSARIAL CRITIC of this group's design (docs/bestiary/*.md on origin/beasts/bestiary). Three lenses: (a) combat feel and fairness (telegraphs, readability at 12 m, counters, difficulty, does it create interesting choices in the drawing duel); (b) animation craft (does every action have anticipation, follow-through and weight; are the creatures distinct from each other in motion; is it buildable on voxel parts and joints); (c) consistency with Guy's rules in CLAUDE.md and with the other creatures. Do not edit. Return concrete defects ranked by severity with the fix you want.`, { label: `critic:${g.key}`, phase: 'Design critic' }),
  (c, g) => agent(`${CTX}

CRITIC FINDINGS FOR GROUP ${g.names}:
${c}

TASK: Revise this group's design docs and data to answer every finding (or say briefly why not in the doc). git pull --rebase, commit and push. Return the revised summary.`, { label: `design fix:${g.key}`, phase: 'Design critic' }),
)

phase('Reactions')
const RX = `Guy's new order (20 Dec, Hebrew): "it does not look like the monsters are affected by or react to the spells that hit them". Now in CLAUDE.md "CREATURES REACT TO EVERY SPELL": every creature and boss is hit by spells exactly as a wizard is, through the same path (SpellHits / HitQueue / Knockback / HitChips / solid matter): pushed by the spell's momentum (light ones flinch, heavy ones stagger, small ones fly), voxels lost at the impact point in the element's own way, solid matter lodges, parts sever where the body allows, and a visible answer at once: a hurt flinch from the hit's direction, its own cry, and the school's status on its OWN matter (paper burns and curls, ink splashes, glass cracks, wax melts, a bell rings, frozen, soaked, gripped, cut). A hit interrupts or delays its attack as its design says; bosses resist by phase but never ignore. Nothing absorbs a spell without a visible answer.`
const rxProbe = await agent(`${CTX}

${RX}

TASK: PROBE AND DESIGN THE SPELL REACTIONS. First prove the problem: on the head of beasts/bestiary (git pull) write a temporary probe that fires the 7 MVP schools' Bolt and a Burst at 4 creatures of different matter (e.g. a Foldling, an Ink Drop, a Mirror Shard, the Living Bell) and one boss, and measure per hit: the push actually applied (centre-of-mass speed change), voxels lost, any flinch/animation state change, any status set, whether its attack was interrupted. Render one short clip for yourself and LOOK. Write the numbers into docs/bestiary/REACTIONS.md section 1 (today) and remove the probe.
Then write the design in docs/bestiary/REACTIONS.md: (2) the shared reaction layer (how a creature receives a HitEvent: push through Knockback with its own mass and tier thresholds per size class, HitChips by its matter, solid-matter lodging, severable parts per creature, an additive hurt flinch by hit direction and strength, stagger/knockdown/fly and get-up, interrupt rules, a hurt cry, the hit flash and dust by the school, deaths by how it died); (3) a MATTER x SCHOOL table: for every creature matter (paper, ink, glass/mirror, wax/lantern, bronze/bell, stone, root/wood, flesh/leech, light/star, cloud, book, and each boss's) what each of the 7 MVP schools and blades does to it visibly and mechanically (e.g. fire: paper catches and curls, wax melts and drips, ink boils; water: paper goes limp and heavy, ink runs and spreads; ice: glass frosts and becomes brittle; earth: stone chips; air: paper and moths are blown far; telekinesis: gripped and crushed; blades: paper sliced in two), plus the rule for the other 21 schools; (4) per creature and boss: its mass, size class, tier thresholds, which parts sever, its interrupt rule, its signature reaction; (5) the gate tests that prove it (every school x every creature: push > 0 and its tier is right, voxels lost > 0, a reaction state set within 1 frame, status set where the table says, no hit passes through). Also add a short Hebrew paragraph to docs/DESIGN.md's creature section. git pull --rebase, commit and push (touch only REACTIONS.md and your DESIGN paragraph). Return the measured problem and the design summary.`, { label: 'reactions:probe+design', phase: 'Reactions' })
const rxCrit = await agent(`${CTX}

${RX}

TASK: INDEPENDENT CRITIC of docs/bestiary/REACTIONS.md on origin/beasts/bestiary (git pull in a read-only way; do not edit). Is every creature's answer to every school visible within 0.1 s and readable at 12 m? Distinct per matter (not a recoloured flash)? Physical (push by momentum, voxels lost, lodging, severing) through the real hit path, not canned? Fair (interrupt rules, bosses resist but never ignore)? Testable? Return ranked defects with the fix you want.`, { label: 'reactions:critic', phase: 'Reactions' })
const reactions = await agent(`${CTX}

${RX}

CRITIC FINDINGS:
${rxCrit}

TASK: revise docs/bestiary/REACTIONS.md to answer every finding (or say why not in the doc). git pull --rebase, commit and push. Return the final design summary (it is handed to the framework and group builders).`, { label: 'reactions:revise', phase: 'Reactions' })

phase('Framework')
const framework = await agent(`${CTX}

AUDIT:
${audit}

GROUP DESIGNS (final):
${designs.filter(Boolean).join('\n\n=====\n\n')}

SPELL REACTIONS DESIGN (Guy's order, must be built into the framework, see docs/bestiary/REACTIONS.md):
${reactions}

TASK: BUILD THE SHARED ANIMATION AND COMBAT FRAMEWORK every creature will use, so the per-group builders only write per-creature files: a creature animation player on voxel parts and joints (keyed poses with easing, layered procedural secondary motion, IK feet, squash/stretch, additive hit reactions driven by the knockback model, physical deaths), a move/attack system (telegraph, active, recovery, hit volumes through the real HitQueue, push through Knockback, voxel loss through HitChips), the AI state machine base with difficulty tiers, and the data loading from data/creatures/bestiary/<id>.json. First merge origin/beasts/chapter1. Reuse Fighter, VoxelPart, CreatureDirector, Knockback, HitChips; do not fork them. The framework MUST include the shared spell-reaction layer of docs/bestiary/REACTIONS.md (every spell reaches every creature through SpellHits/HitQueue/Knockback/HitChips/solid matter, flinch by direction, tiers, interrupts, cries, the matter x school status visuals) with its gate tests. Write its gate tests. Also write docs/bestiary/FRAMEWORK.md describing exactly how a creature plugs in (the per-group builders will read it). Run import, pure suites, the affected gate suites; commit and push. Return what was built and the plug-in instructions.`, { label: 'framework', phase: 'Framework' })

phase('Build groups')
const builds = await pipeline(GROUPS, g => agent(`${CTX}

FRAMEWORK REPORT:
${framework}

TASK: BUILD group ${g.names} exactly as designed in docs/bestiary/<id>.md on the framework (docs/bestiary/FRAMEWORK.md). Work in your own git worktree (you are already isolated); start from origin/beasts/bestiary (git fetch, then reset your worktree branch to it), create branch beasts/bestiary-${g.key}, touch only this group's per-creature files (scripts/creatures/bestiary/<id>*.gd, data, tests) and only append to shared lists. Implement every animation, attack, mechanic, AI state, difficulty tier and boss phase in the design, and every creature's spell reactions from docs/bestiary/REACTIONS.md (its matter x school row, mass, tiers, severable parts, interrupt rule, signature reaction) with the gate tests; write the gate tests from the design; run import, pure suites and your gate suites (one Godot at a time; check free memory). Render a short check video per creature for yourself and LOOK at the frames (anticipation, follow-through, weight, readability at 12 m, distinct motion). Then render the group's deliverables: /tmp/claude-0/s/000975821764/scratchpad/shots/bestiary_${g.key}.mp4 (every creature: idle, move, each attack with its telegraph in real time and slowed x2, a hurt, a knockdown and get-up, a death; one 12 m duel-view shot each) and bestiary_${g.key}_sheet.png. Commit, push beasts/bestiary-${g.key}. Return what was built, test numbers, deliverables, and what is still missing.`, { label: `build:${g.key}`, phase: 'Build groups', isolation: 'worktree' }))

phase('Merge')
let last = await agent(`${CTX}

GROUP BUILD REPORTS:
${builds.filter(Boolean).join('\n\n=====\n\n')}

TASK: MERGE. In /home/user/work/bestiary: git fetch; merge origin/beasts/chapter1 and the four branches beasts/bestiary-small_a, -small_b, -boss_a, -boss_b into beasts/bestiary (keep both intents on conflicts). Run the import, pure suites and the full gate (runs of at most 8 suites; GATE.min = measured count). Play all trials headless (--trials <id>, --fixed-fps 30 --quit-after 600) and check for errors. Render the combined reel /tmp/claude-0/s/000975821764/scratchpad/shots/bestiary_reel.mp4 (about 90 s: every creature's best attack and its counter, every boss's phase change) and bestiary_sheet.png, and /tmp/claude-0/s/000975821764/scratchpad/shots/bestiary_reactions.mp4 (about 60 s: each of the 7 MVP schools and blades hitting creatures of different matter and two bosses, real time then x0.4, the push, the voxels, the flinch and the matter's status reading clearly) with bestiary_reactions_sheet.png. Commit and push. Return gate numbers, errors found and fixed, deliverables, open items.`, { label: 'merge', phase: 'Merge' })

for (let r = 1; r <= 3; r++) {
  const [ver, look] = await parallel([
    () => agent(`${CTX}

LATEST REPORT:
${last}

TASK: INDEPENDENT VERIFY (round ${r}). Do not trust the report. At the head of beasts/bestiary run the import, the pure suites and the full gate; play every trial headless and one players-vs-bots wave set if it exists; probe: every attack is telegraphed at least 0.3 s; every attack's damage and push go through HitQueue and Knockback; spells hit creatures physically (push, voxel loss, solid matter, sever where allowed) and every creature reacts visibly to every school as docs/bestiary/REACTIONS.md says (probe each school x each creature: push, voxels, reaction state within 1 frame, status); determinism (same seed, same fight); data drives the numbers; difficulty tiers differ as designed; boss phases trigger. Do not fix. Return concrete failures with evidence, or "NO FAILURES".`, { label: `verify:r${r}`, phase: 'Verify' }),
    () => agent(`${CTX}

LATEST REPORT:
${last}

TASK: INDEPENDENT ANIMATION AND COMBAT CRITIC (round ${r}). Extract frames from the bestiary_*.mp4 reels in /tmp/claude-0/s/000975821764/scratchpad/shots/ (ffmpeg, dense around each attack) and look at the sheets. Judge every creature and boss: anticipation, follow-through, weight and timing; is each one distinct in silhouette and motion; does each attack read from the 12 m duel view before it lands; are hurt, knockdown and death physical and readable; does anything look stiff, floaty, sliding, clipping, hollow, or blown out; is it fun to fight. Do not edit. Return concrete defects ranked by severity (name the creature and the second in the video), or "APPROVED".`, { label: `anim critic:r${r}`, phase: 'Verify' }),
  ])
  if (String(ver).includes('NO FAILURES') && String(look).includes('APPROVED')) { log(`round ${r}: clean`); break }
  last = await agent(`${CTX}

VERIFIER:
${ver}

ANIMATION AND COMBAT CRITIC:
${look}

TASK: FIX round ${r} on beasts/bestiary (merge origin/beasts/chapter1 first). Fix every real failure and defect (say briefly why for any you reject), re-run the affected suites and the full gate, re-render the affected reels, look at your frames, commit and push. Return what changed, gate numbers, deliverable paths, anything still open.`, { label: `fix:r${r}`, phase: 'Fix' })
}
return { audit, designs, framework, builds, last }

```

## P.3 ordan-title-and-wizard-maker (branch `ui/title-and-maker`; stages used: Review `verify` and `look`, Fix; Part 6C.5)

File: `ordan-title-and-wizard-maker-wf_a18322d3-081.js`

```js
export const meta = {
  name: 'ordan-title-and-wizard-maker',
  description: 'Guy: title screen over the night academy, then on FIRST run the player designs his wizard (face, body, hair, robe, hat...), then the court; the look can be changed any time in the academy (lobby). Design, build, tests, renders, independent verifier + look critic, fix loop',
  phases: [
    { title: 'Design', detail: 'title + first-run wizard maker + lobby change place: spec' },
    { title: 'Build', detail: 'title scene, wizard maker, the lobby place, save + net sync, i18n, tests, renders' },
    { title: 'Review', detail: 'independent verifier, look-and-feel critic' },
    { title: 'Fix', detail: 'fix loop' },
  ],
}

const CL = '/home/user/work/title'
const BR = 'ui/title-and-maker'
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const COMMON = `
Context: Ordan (Godot 4.7.2 GDScript), physics wizard duels in voxels. Repo https://github.com/guymov217/Mage_game.git. Read CLAUDE.md in the clone first. Standing orders that apply here: no Hebrew in the game; all player text in the 16 Steam languages; the HUD and the academy hub are a real investment and never cluttered (no extra displays); wizards are NEVER blocky: detailed, a new wizard character (docs/style/wizard_detail.md), bodies never hollow (organs, flesh, bones), clothes are their own breakable layer (docs/tech/clothes.md); human voices only real CC0 mumbles; SFX style L1 game-crisp.
Guy's decisions:
1. The game opens on a short TITLE SCREEN: the Ordan logo over the live night academy with the main theme; items Continue (Start on first run), Settings, Quit. After it the player stands in the academy court; the academy itself stays the menu (DESIGN.md "האקדמיה כתפריט").
2. NEW: on the FIRST run the player DESIGNS HIS WIZARD before entering the academy (a wizard maker / character creator). "Of course he can change his look later in the lobby": inside the academy there is a place where the look can be changed at any time (a robing room / mirror / tailor in the hub, designed as a place, not a flat menu, but with a clear panel for the choices).
Work clone: ${CL}, branch ${BR}. If ${CL} does not exist: git clone -q /home/user/mage_game ${CL} && cd ${CL} && git remote set-url origin https://github.com/guymov217/Mage_game.git && git fetch -q origin && git checkout -q -b ${BR} origin/ui/hud-and-hub && git merge --no-ff origin/main && git merge --no-ff origin/body/clothes && git merge --no-ff origin/look/wizard-detail (resolve conflicts keeping BOTH sides' intent; commit each merge). If it exists, git fetch and continue on ${BR}.
What exists to build on: the academy hub on ui/hud-and-hub (scripts/ordan/maps/academy_hub.gd, tests/academy_hub.gd, the pause overlay with settings B8, i18n; style doc docs/style/hud_hub.md: PART B the academy hub, A11 settings); the wizard's look code scripts/ordan/wizard_look.gd, scripts/voxel/skin.gd, shaders/cloth.gdshader, tests/test_ordan_wizard_look.gd and the detail plan docs/style/wizard_detail.md; the clothes layer scripts/body/cloth_*.gd, docs/tech/clothes.md, tools/gen_wizard_body.py; the save system scripts/autoload/save.gd; the network layer scripts/net (the foe must see your look in an online duel). Music: art/audio/music/menu.ogg / menu2.ogg; newer main-theme candidates on origin/music/first-pass (use the one its docs say Guy approved; if none, the current main theme, and say so).
Godot: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64. Import: $G --headless --path . --import. Pure suites: $G --headless --path . --script res://tests/run_suites.gd. Gate: sh tools/gate.sh <suites> (max 8 per run; list tests/GATE.txt; floor tests/GATE.min). Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> ..., then ffmpeg to H.264 yuv420p (wait until ffprobe reads the final file).
The machine is shared and short of RAM: ONE Godot process at a time, and before each launch wait until free -m shows at least 2000 MB available (sleep 30, recheck, up to 20 min). Never kill processes you did not start. Do not touch other clones under /home/user/work or /home/user/guymov217/voxel_arena. Push only ${BR} (git push -u origin ${BR}, retry 4x with backoff). Commit messages end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in anything committed.`

const ISSUES = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' },
  issues: { type: 'array', items: { type: 'object', properties: { severity: { type: 'string', enum: ['blocker', 'major', 'minor'] }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['severity', 'problem', 'evidence', 'fix'] } } },
  required: ['pass', 'summary', 'issues'] }

phase('Design')
const spec = await agent(`${COMMON}
Task: write the spec docs/style/title_and_maker.md (English) and add a short Hebrew paragraph to docs/DESIGN.md under "האקדמיה כתפריט" (the game opens on a title screen; on the first run the player designs his wizard; the look can be changed any time in the academy's robing room). Commit and push. Do not build yet.
The spec must settle, concretely and with numbers:
A. Boot flow: first run = language pick (16 languages, each in its own name) -> title -> wizard maker -> arrival in the court; later runs = title -> Continue -> the last place in the academy. Duel end returns to the hub. Esc in the hub = pause overlay, whose Quit returns to the title. Dev entry points keep working: the direct duel (add --duel if the default changes), --trials [id], --probe, --hub.
B. Title: the real academy scene as a slow camera move (shots, timing, loop), the Ordan logo (voxel or carved-light lettering, never a system font), menu of 3-4 items, focus look, L1 sounds, keyboard / gamepad / mouse, music fade-in and handover to the hub ambience, no clutter, safe areas, 16:9 / 16:10 / ultrawide.
C. The wizard maker: what the player can choose, grounded in what wizard_look.gd, skin.gd, the clothes layer and wizard_detail.md can really drive (no option the body/clothes system cannot render or break): e.g. body build and height within the physics limits (the voxel body must still fit the hit/sever/knockback tuning: say which ranges are safe), face (shape, nose, brows, eyes), skin tone, hair and beard (style, colour, grey), robe cut and colours (main, trim, lining), hat (style, colour, droop), boots, sash, accessories (belt pouch, amulet, spectacles), wand (wood, tip), a name. Presets plus a Randomise button. A live 3D preview of HIS wizard (turntable, zoom to face, a test wand flourish that shows the conducting arm), lit like the academy. Defaults that already look good. Every choice keeps the "never blocky" rule and the foe's readability rules (the glyph view, the school colours must stay readable against any robe colour: forbid or adjust robe colours that clash with school accents or the Ward #f3ead2; say how). Clothes still tear and burn; colours carry into the inner cloth faces.
D. The robing room in the academy (where the look can be changed later): which room or corner in academy_hub.gd (e.g. a tailor's alcove with a tall mirror in the wand house or beside the great hall), how the player enters it (walk up, prompt), the same maker panel reused (one implementation), Cancel/Apply, cost-free.
E. Save and network: the look as a compact versioned dictionary in save.gd; sent to the foe at duel start (net) and validated (clamped ranges, no crash on unknown keys); old saves without a look get the default.
F. Tests the build must pass and the renders to deliver.
Return a summary of what you decided and why.`, { label: 'spec', phase: 'Design' })

phase('Build')
let build = await agent(`${COMMON}
Spec (also in docs/style/title_and_maker.md on ${BR}): ${spec}
Task: build all of it on ${BR}.
1. Title scene and boot flow; first-run language pick; Continue/Start/Settings/Quit; the shared settings panel; music fade; quit-to-title; dev flags.
2. The wizard maker with the live preview, presets, Randomise, name; it drives the real wizard body/look/clothes (wizard_look.gd, skin.gd, cloth layer) so the duel wizard is exactly what was designed; colour guards for readability.
3. The robing room in the academy hub reusing the same maker panel; Apply/Cancel.
4. Save (versioned look dict, default for old saves) and net sync with validation.
5. Every player string in all 16 languages (check German/Russian/Portuguese lengths, CJK font glyphs).
6. Tests: tests/test_title_screen.gd and tests/test_wizard_maker.gd in the gate (boot builds the title; menu reachable by keyboard and gamepad; first run goes language -> title -> maker -> court; later runs skip the maker; every option changes the built wizard and survives save/load; Randomise always yields a valid look; network round-trip of a look and rejection of bad values; the robing room opens the maker and Apply changes the wizard in the hub; a designed wizard still takes hits, chips, tears cloth and severs like the default; no missing i18n key). Run the import, the pure suites, the new suites and the gate chunks touching main.gd / hub / wizard / cloth; set GATE.min honestly; fix what breaks.
7. Renders (deliverables):
 - ${SH}/title_screen.png (1600x900, English);
 - ${SH}/wizard_maker.png (the maker panel with the live preview);
 - ${SH}/wizard_variety.png (a labelled grid of 12 distinct wizards made with the maker, full body, academy light; show they are detailed, not blocky);
 - ${SH}/title_languages.png (the title menu and the maker panel in 6 languages incl. German, Russian, Japanese, Chinese);
 - ${SH}/title_and_maker.mp4 (40-60 s with audio: first-run language pick, title with camera move and music, Start, designing a wizard step by step with the preview, Randomise twice, entering the court, walking to the robing room, changing the robe and hat, Apply, Esc pause, Quit to title).
Commit and push. Return what you built, files, test results and deliverable paths.`, { label: 'build', phase: 'Build' })

let round = 0
while (round < 3) {
  phase('Review')
  const reviews = await parallel([
    () => agent(`${COMMON}
You are an INDEPENDENT verifier of ${BR}. Do not commit. Builder's report: ${String(build).slice(0, 3000)}
Check yourself: run the import, the pure suites, tests/test_title_screen.gd, tests/test_wizard_maker.gd and the gate chunks touching main.gd / hub / wizard / cloth / net; run the game headless through the boot flow (first run with an empty user dir, a later run, --duel, --trials ink_drops, --hub) for 600 frames each and look for SCRIPT ERROR / push_error; read the code for: two implementations of the maker or the settings, a look option the body/clothes cannot render, a look that changes hit/sever/knockback balance (heights or masses outside the safe ranges), save corruption, unvalidated net input, focus traps, hard-coded player strings, Hebrew in game text, magic numbers that belong in data/tuning.json. pass=true only with no blocker/major.`, { label: `verify:r${round}`, phase: 'Review', schema: ISSUES }),
    () => agent(`${COMMON}
You are an INDEPENDENT look-and-feel critic for Guy (he wants the hub and menus to be a real investment, never cluttered, and wizards detailed, never blocky). Do not commit. Extract frames from ${SH}/title_and_maker.mp4 with ffmpeg and look at them, plus ${SH}/title_screen.png, wizard_maker.png, wizard_variety.png, title_languages.png. Judge against docs/style/hud_hub.md, docs/style/wizard_detail.md and docs/style/title_and_maker.md: is the logo Ordan's own (not a system font), is the academy shot beautiful and alive, is the maker inviting and easy (clear categories, the preview big and well lit, no wall of sliders), are the 12 wizards really distinct and detailed and still Ordan wizards, do school colours stay readable against them, is text fitting in every language, are there pops/black frames, does the music start and hand over well (check the audio with ffmpeg volumedetect/astats), is the robing room a place in the academy rather than a pasted menu. Name each problem with a timestamp/frame and a concrete fix. pass=true only if Guy would be impressed and there is no blocker/major.`, { label: `look:r${round}`, phase: 'Review', schema: ISSUES }),
  ])
  const ok = reviews.filter(Boolean)
  const all = ok.flatMap(r => r.issues)
  const bad = all.filter(i => i.severity !== 'minor')
  log(`review round ${round}: ${bad.length} blocker/major, ${all.length - bad.length} minor`)
  if (ok.length === 2 && bad.length === 0) break
  phase('Fix')
  build = await agent(`${COMMON}
Fix round ${round + 1} on ${BR}. Fix every blocker/major issue (the cause, never by weakening tests), and minor ones if cheap: ${JSON.stringify(all)}
Re-run the affected tests and re-render the deliverables in ${SH} if the visuals changed. Commit and push. Report each issue fixed / not fixed with evidence.`, { label: `fix:r${round + 1}`, phase: 'Fix' })
  round++
}
return { spec, build, rounds: round }

```

