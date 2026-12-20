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
