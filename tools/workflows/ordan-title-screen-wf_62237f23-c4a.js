export const meta = {
  name: 'ordan-title-screen',
  description: 'Guy chose: a title screen (Ordan logo over the night academy, main theme; Continue/Settings/Quit) that leads into the walkable academy hub. Design, build, tests, renders, independent UI + i18n critics and verifier, fix loop',
  phases: [
    { title: 'Design', detail: 'read the hub/HUD docs and branches, write the title screen spec' },
    { title: 'Build', detail: 'title scene, boot flow into the hub, settings, i18n, tests, renders' },
    { title: 'Review', detail: 'independent verifier, UI/look critic, i18n critic' },
    { title: 'Fix', detail: 'fix loop' },
  ],
}

const CL = '/home/user/work/title'
const BR = 'ui/title-screen'
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const COMMON = `
Context: Ordan (Godot 4.7.2 GDScript), repo https://github.com/guymov217/Mage_game.git. Read CLAUDE.md in the clone first (standing orders: no Hebrew in the game, all player text in the 16 Steam languages, HUD and hub are a real investment and never cluttered, no extra displays, music is the main theme).
Guy asked whether the game has a main menu. DESIGN.md says the academy IS the menu (you walk to the great hall to find a duel). He chose: "a title screen, then the academy": a short title screen with the Ordan logo over the live night academy and the main theme; from it Continue (or Start on first run), Settings, Quit; right after it the player stands in the academy court and walks from there. The menu stays the academy, as DESIGN says.
Work clone: ${CL}, branch ${BR}. If ${CL} does not exist: git clone -q /home/user/mage_game ${CL} && cd ${CL} && git remote set-url origin https://github.com/guymov217/Mage_game.git && git fetch -q origin && git checkout -q -b ${BR} origin/ui/hud-and-hub && git merge --no-ff origin/main (resolve keeping both sides). The academy hub (scripts/ordan/maps/academy_hub.gd, tests/academy_hub.gd, the pause overlay with settings, i18n) lives on ui/hud-and-hub; the style doc is docs/style/hud_hub.md (PART B: the academy hub, B8 the pause overlay, A11 settings). Music: art/audio/music/menu.ogg / menu2.ogg on main; the newer main theme candidates are on origin/music/first-pass (check docs there for which theme Guy approved; if none is approved, use the current main-theme track and say so).
Godot: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64. Import: $G --headless --path . --import. Pure suites: $G --headless --path . --script res://tests/run_suites.gd. Gate: sh tools/gate.sh <suites> (max 8 per run; list tests/GATE.txt; floor tests/GATE.min). Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> ..., then ffmpeg to H.264 yuv420p (wait for ffprobe to read the final file). Stills for people at 1600x900 or larger.
The machine is shared and short of RAM: ONE Godot process at a time, and before each launch wait until free -m shows at least 2000 MB available (sleep 30, recheck, up to 20 min). Never kill processes you did not start. Do not touch other clones under /home/user/work or /home/user/guymov217/voxel_arena. Push only ${BR} (git push -u origin ${BR}, retry 4x with backoff). Commit messages end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in anything committed.`

const ISSUES = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' },
  issues: { type: 'array', items: { type: 'object', properties: { severity: { type: 'string', enum: ['blocker', 'major', 'minor'] }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['severity', 'problem', 'evidence', 'fix'] } } },
  required: ['pass', 'summary', 'issues'] }

phase('Design')
const spec = await agent(`${COMMON}
Task: write the title screen spec as docs/style/title_screen.md (English) and add a short Hebrew paragraph to docs/DESIGN.md under the academy-as-menu section ("האקדמיה כתפריט") saying the game opens on a short title screen and then the court. Commit and push. Do not build the scene yet.
The spec must settle, concretely and with numbers:
- Boot flow: splash (if any, at most 2 s, skippable) -> title -> court spawn (Continue/Start) ; first run asks the language once (16 languages, each in its own name) before the title; the duel after a match returns to the hub, not the title; Esc in the hub opens the pause overlay (B8), whose Quit to title returns here. Keep the dev entry points working: the current direct duel (add --duel if the default changes), --trials [id], --probe.
- The picture: the real academy scene at night as a slow camera move (which shots, how long, how it loops), the Ordan logo (voxel or carved-light lettering in the academy's style; never a plain system font), where it sits, how the main theme starts (fade-in, volume, loop) and how it hands over to the hub ambience.
- The menu itself: at most 3-4 items (Continue/Start, Settings, Quit; Credits only if licences require attributions), placement, typography from the style guide, focus look, hover/confirm sounds (L1 game-crisp), keyboard / gamepad / mouse, the "press any key" step (only if it earns its place), no version clutter (a tiny build tag in one corner at most), safe areas, 16:9 and 16:10 and ultrawide.
- Settings: reuse the pause overlay's settings panel (one implementation, not two).
- Save: what Continue resumes (last place in the academy, settings, language) using the existing save.gd.
- Tests the build must pass and the renders to deliver.
Return the spec text summary (what you decided and why).`, { label: 'spec', phase: 'Design' })

phase('Build')
let build = await agent(`${COMMON}
Spec (also in docs/style/title_screen.md on ${BR}): ${spec}
Task: build it on ${BR}.
1. The title scene and the boot flow into the academy hub, the language pick on first run, Continue/Start/Settings/Quit, the shared settings panel, the music fade, save/resume, quit-to-title from the pause overlay, the dev flags still working.
2. Every player string through the i18n tables in all 16 languages (no Hebrew in the game). Check the longest translations fit (German, Russian, Portuguese) and CJK renders with a font that has the glyphs.
3. Tests: a new suite tests/test_title_screen.gd in the gate (boot builds the title; each item focusable and reachable by keyboard and gamepad; Continue lands in the court; Quit to title works; first-run language pick shows once; dev flags reach their scenes; no missing translation key in any language). Run the import, the pure suites, the new suite and the gate chunk(s) touching main.gd / the hub; set GATE.min honestly. Fix what breaks.
4. Renders (deliverables): ${SH}/title_screen.png (1600x900 still of the title in English), ${SH}/title_languages.png (a labelled grid of the title menu in 8 representative languages incl. German, Russian, Japanese, Chinese, Korean, Arabic is NOT in the 16 unless the list says so; use the project's actual 16), ${SH}/title_flow.mp4 (25-40 s: first-run language pick, the title with its camera move and music, Continue, the walk-in to the court, Esc pause, Quit to title; with audio).
Commit and push. Return what you built, file list, test results, and the deliverable paths.`, { label: 'build', phase: 'Build' })

let round = 0
while (round < 3) {
  phase('Review')
  const reviews = await parallel([
    () => agent(`${COMMON}
You are an INDEPENDENT verifier of ${BR}. Do not commit. Builder's report: ${String(build).slice(0, 3000)}
Check yourself: run the import, the pure suites, tests/test_title_screen.gd and the gate chunks touching main.gd / the hub / i18n; run the game headless through the boot flow (default boot for 600 frames, --duel, --trials ink_drops, --probe of the hub) and look for SCRIPT ERROR / push_error; read the code for: settings implemented twice, dev flags broken, save corruption on first run, keyboard/gamepad focus traps, the duel no longer reachable, any hard-coded player string, any Hebrew in game text, magic numbers that belong in data/tuning.json. pass=true only with no blocker/major.`, { label: `verify:r${round}`, phase: 'Review', schema: ISSUES }),
    () => agent(`${COMMON}
You are an INDEPENDENT look-and-feel critic for Guy, who wants the hub and menus to be a real investment and never cluttered. Do not commit. Extract frames from ${SH}/title_flow.mp4 with ffmpeg and look at them, plus ${SH}/title_screen.png and ${SH}/title_languages.png. Judge against docs/style/hud_hub.md and docs/style/title_screen.md: does the logo look like Ordan (voxel / carved light, not a system font), is the academy shot beautiful and alive, is the menu calm and readable at 1080p and on a TV, focus state obvious, nothing extra on screen, text fits in every language, transitions without pops or black frames, music start and handover feel right (listen via ffmpeg volumedetect / astats on the audio track), the walk-in to the court is seamless. Name each problem with a timestamp/frame and a concrete fix. pass=true only if Guy would be impressed and there is no blocker/major.`, { label: `look:r${round}`, phase: 'Review', schema: ISSUES }),
  ])
  const all = reviews.filter(Boolean).flatMap(r => r.issues.map(i => ({ ...i })))
  const bad = all.filter(i => i.severity !== 'minor')
  log(`review round ${round}: ${bad.length} blocker/major, ${all.length - bad.length} minor`)
  if (reviews.filter(Boolean).length === 2 && bad.length === 0) { build = { done: true, reviews }; break }
  phase('Fix')
  build = await agent(`${COMMON}
Fix round ${round + 1} on ${BR}. Fix every blocker/major issue (the cause, never by weakening tests), and the minor ones if cheap: ${JSON.stringify(all)}
Re-run the affected tests and re-render the deliverables (${SH}/title_screen.png, title_languages.png, title_flow.mp4) if the visuals changed. Commit and push. Report each issue fixed / not fixed with evidence.`, { label: `fix:r${round + 1}`, phase: 'Fix' })
  round++
}
return { spec, build, rounds: round }
