export const meta = {
  name: 'ordan-duel-core',
  description: 'Guy: run stage 2 in parallel - the playable duel vs a bot: draw-then-aim, combat systems (mana/focus/failure/stance/cancel/injuries), round controller, minimal HUD, a bot that draws; plan, build in packages, merge, play, critics',
  phases: [
    { title: 'Plan', detail: 'audit what exists, interfaces and file ownership per package, critic' },
    { title: 'Build', detail: '4 packages in worktrees' },
    { title: 'Merge', detail: 'merge, gate, bot-vs-bot and duel film' },
    { title: 'Verify', detail: 'rules verifier + game-feel critic + HUD critic, fix loop' },
  ],
}
const W = '/home/user/work/duel'
const SHOTS = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const COMMON = `
Project: Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz): physics wizard duels in voxels, the wand stroke is the spell. docs/DESIGN.md (Hebrew) is the source of truth; read CLAUDE.md first. Reply data only.
GOAL (Guy: "run stage 2 in parallel with what you do now"): the first PLAYABLE DUEL against a bot, offline: 1) DRAW-THEN-AIM (Guy's decision: the drawn spell charges at the wand tip, then free aim, click to fire, it fires by itself after 1.5 s; see DESIGN and the 18 Dec decisions); 2) COMBAT SYSTEMS (DESIGN: mana, focus, failure/miscast, stance, cancel, injuries that matter - a broken or severed arm, cut legs, etc. - and the Ward); 3) ROUND CONTROLLER (round start, win by severed head / both hands off / ring-out / the rest DESIGN lists, timeout, reset, best-of, round end beat; networked duels have NO hitstop) and the MINIMAL HUD (DESIGN "ממשק" and docs/style/hud_hub.md: no health bar, mana at the wand tip, only what the world cannot show; every player-visible text in all 16 languages via i18n, test_loc green); 4) A BOT that casts by DRAWING strokes through the recognizer (never building a SpellSpec), with difficulty tiers, aim error and reaction times, using the Ward and dodges, never reading the glyph faster than a human.
Base: ${W}, branch game/duel-core = integration/2026-12-19-a + main (every branch merged: knockback, voxel loss, solid matter, sever, runes, creatures, spell physics...). Other branches run in parallel and will merge later: vfx/spell-look (wires VfxDirector into play via DuelSpells / the trial executor - do NOT rebuild spell presentation; call its hooks), vfx/rune-sigils, beasts/bestiary, ui/title-and-maker (the player's wizard look). Merge origin/vfx/spell-look into your work if it has landed when you start, and keep your changes out of the VFX files.
Rules: no magic numbers (data/tuning.json with doc section); deterministic (seeded); contracts (scripts/contracts) change only with the lead's OK - if you need one, add it in a clearly separated commit titled "CONTRACT:" and list it in your report; no Hebrew in the game; no Harry Potter names.
Shared machine (~15 GB, ~10 workflows; the OOM killer has stopped heavy probes): ONE Godot at a time; before each launch run free -m and wait (sleep 60, up to 20 min) while 'available' < 2500 MB. Headless where possible. Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" <godot> --path . --resolution 1600x900 --fixed-fps 30 --write-movie x.avi ..., ffmpeg to mp4 (libx264 yuv420p crf 20), delete the .avi; df -h /.
Gate: sh tools/gate.sh <suites> (<= 8 suites per run), GATE.txt/GATE.min green; pure suites: $G --headless --path . --script res://tests/run_suites.gd.
Commits small, trailers:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push: git push origin HEAD (retry 4x). Never push to main. No model names in files.`

phase('Plan')
const plan0 = await agent(`${COMMON}
TASK: AUDIT AND PLAN. In ${W}: find what already exists for the duel loop (scripts/ordan/caster*.gd, caster_input, rune_crosshair, magister_cam, wizard.gd, scripts/game/round_rules.gd, bout_rules, arena, the duel scene/main.gd, any HUD, any bot or AI, mana/focus code, the injury effects on casting, the Ward) with file:line evidence, and read every DESIGN section for the four goals (quote the numbers). Write docs/tech/duel_core.md: what exists, what is missing, and a build plan in FOUR packages - A draw-then-aim + caster flow, B combat systems, C round controller + minimal HUD, D the bot - each with the exact interfaces between them (signals, method names, data keys), FILE OWNERSHIP per package (no two packages edit the same file; shared files get a tiny interface stub committed now by you), the tuning keys, the gate tests each must write, and the acceptance demo. Commit the doc and the stubs, push. Return the plan summary.`, { label: 'plan', phase: 'Plan' })
const pcrit = await agent(`${COMMON}
INDEPENDENT CRITIC of the plan docs/tech/duel_core.md on origin/game/duel-core (read only; you did not write it). Check against DESIGN: are all rules covered (draw-then-aim timings, mana/focus/failure/stance/cancel, injuries changing casting, the Ward, every win condition, round flow, HUD minimalism, the bot drawing through the recognizer at human speed)? Are the package boundaries real (no shared file edits, interfaces complete), is it testable, will it be FUN and readable (feel: charging, aim, firing, hits, round end)? Return ranked defects with fixes.`, { label: 'plan:critic', phase: 'Plan' })
const plan = await agent(`${COMMON}
Revise docs/tech/duel_core.md (and stubs) to answer every critic finding: ${pcrit}
Commit, push. Return the final plan summary with the package interfaces and file ownership (it is handed to the builders).`, { label: 'plan:revise', phase: 'Plan' })

phase('Build')
const PK = [
  { key: 'A', name: 'draw-then-aim + caster flow' },
  { key: 'B', name: 'combat systems (mana, focus, failure, stance, cancel, injuries on casting, Ward)' },
  { key: 'C', name: 'round controller + minimal HUD (16 languages)' },
  { key: 'D', name: 'the bot (draws through the recognizer, tiers)' },
]
const built = await pipeline(PK, p => agent(`${COMMON}
PLAN (final): ${plan}
TASK: BUILD PACKAGE ${p.key}: ${p.name}. You are in your own git worktree: git fetch; check out a new branch game/duel-core-${p.key} from origin/game/duel-core. Touch only the files the plan gives package ${p.key} (plus append-only shared lists). Implement it fully per DESIGN and the plan, with its tuning keys and its gate tests (headless where possible). For D: if A/B/C are not merged yet, code against the plan's interfaces and the stubs and test with fakes. Run import, pure suites and your gate suites. Render a short check clip for yourself if visual, look at it. Commit, push game/duel-core-${p.key}. Return what was built, tests, anything left for the merge.`, { label: `build:${p.key}`, phase: 'Build', isolation: 'worktree' }))

phase('Merge')
let merged = await agent(`${COMMON}
TASK: MERGE AND PLAY. In ${W}: git fetch; merge origin/game/duel-core-A, -B, -C, -D into game/duel-core (keep both intents); also merge origin/main and, if they exist with new commits, origin/vfx/spell-look (its wiring makes the casts look right). Wire the packages together for real (replace fakes and stubs). Import, pure suites, full gate (GATE.min = measured). Then PLAY: a bot-vs-bot duel headless for 5 rounds (two tiers), a player-vs-bot duel driven by a scripted human input that draws strokes with the mouse path; log every round's events and check there are no errors, every round ends by a DESIGN win condition, and the numbers make sense. Fix what breaks. Deliverables Guy will see: ${SHOTS}/duel_vs_bot.mp4 (~60-90 s in a real map - the courtyard or library, never the dark test room: a full round or two from the player's camera, drawing, the orb charging at the wand tip, aiming, firing, the bot answering with its own drawn spells and the Ward, hits that push and wound, an injury changing the casting, the round-end beat and the next round's start, the HUD as built) and ${SHOTS}/duel_vs_bot_sheet.png. Look at the frames. Commit, push. Return gate numbers, the play logs summary, deliverables, open items.
BUILD REPORTS: ${built.filter(Boolean).join('\n=====\n')}`, { label: 'merge+play', phase: 'Merge' })

const VS = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' }, issues: { type: 'array', items: { type: 'string' } } }, required: ['pass', 'summary', 'issues'] }
for (let r = 1; r <= 3; r++) {
  phase('Verify')
  const vs = (await parallel([
    () => agent(`${COMMON}
INDEPENDENT RULES VERIFIER (you did not build it). In ${W} at HEAD: import, pure suites, gate; write temporary probes (remove them) for: draw-then-aim timings and auto-fire at 1.5 s; mana/focus/failure/stance/cancel per DESIGN numbers; injuries changing casting; every win condition ends the round correctly; round reset; no hitstop flag in networked mode; the bot casts only by drawing strokes through the recognizer, at human speed, tiers differ; determinism (same seed, same duel). Do not commit. Return pass + issues with evidence.`, { label: `verify:rules:r${r}`, phase: 'Verify', schema: VS }),
    () => agent(`${COMMON}
INDEPENDENT GAME-FEEL CRITIC (you did not build it). Extract dense frames from ${SHOTS}/duel_vs_bot.mp4 and look at the sheet. Is it a fun, readable duel: does charging and aiming feel good, does firing read, do hits land with weight, does the bot feel like a wizard and not a turret, is the round end clear and satisfying, is the camera good? Do not render. Return pass + issues (second in the video, fix).`, { label: `verify:feel:r${r}`, phase: 'Verify', schema: VS }),
    () => agent(`${COMMON}
INDEPENDENT HUD CRITIC (you did not build it) against CLAUDE.md "HUD AND THE ACADEMY HUB" and docs/style/hud_hub.md: frames from ${SHOTS}/duel_vs_bot.mp4. Is there any display that is not needed? Is mana readable at the wand tip? Round state clear? Nothing covering the 12 m duel lane? Translations present (check i18n files and test_loc)? Return pass + issues.`, { label: `verify:hud:r${r}`, phase: 'Verify', schema: VS }),
  ])).filter(Boolean)
  log(`verify round ${r}: ${vs.filter(v => v.pass).length}/${vs.length} pass`)
  if (vs.length === 3 && vs.every(v => v.pass)) break
  merged = await agent(`${COMMON}
In ${W} (game/duel-core): fix round ${r}. Fix every issue: ${JSON.stringify(vs, null, 1)}
Re-run suites and gate, replay bot-vs-bot, re-render ${SHOTS}/duel_vs_bot.mp4 and its sheet, commit, push. Return what changed and anything still open.`, { label: `fix:r${r}`, phase: 'Verify' })
}
return { plan: String(plan).slice(0, 3000), merged: String(merged).slice(0, 5000) }