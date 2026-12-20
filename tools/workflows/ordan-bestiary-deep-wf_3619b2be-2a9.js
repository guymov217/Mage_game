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
