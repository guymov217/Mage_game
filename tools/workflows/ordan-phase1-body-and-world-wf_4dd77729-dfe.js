export const meta = {
  name: 'ordan-phase1-body-and-world',
  description: 'Port the Wrecksmith physics layer, build a new smooth (non-blocky) wizard character, the Duel Courtyard, the magister camera and the world trail; verify and fix each step',
  phases: [
    { title: 'Step1', detail: 'port + courtyard + falling column' },
    { title: 'Wizard', detail: 'a new smooth wizard character on the detailed-gladiator tech' },
    { title: 'Verify1', detail: 'independent check of step 1' },
    { title: 'Fix1', detail: 'fix step 1 findings' },
    { title: 'Step2', detail: 'magister camera, lock, world trail' },
    { title: 'Verify2', detail: 'independent check of step 2' },
    { title: 'Fix2', detail: 'fix step 2 findings' },
  ],
}

const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const DIR = '/home/user/work/phase1'
const BR = 'phase1/body-and-world'
const PLAN = '/tmp/claude-0/s/000975821764/scratchpad/port_plan.json'
const PROTO = '/tmp/claude-0/s/000975821764/scratchpad/proto'
const SCR = '/home/user/mage_game/screens'

const COMMON = `
PROJECT: ORDAN (Godot 4.7.2 physics wizard duels in voxels). Design doc: docs/DESIGN.md (Hebrew, the source of truth). Read CLAUDE.md first: its Rules are binding, especially
 (a) BODIES ARE NEVER HOLLOW (owner's standing order): wizards keep Wrecksmith's full inside, flesh, bones that crack/break/sever, organs (brain, heart, lungs, spine, guts, arteries); a cut/burn/shatter opens onto flesh and bone;
 (b) NO HEBREW anywhere in the game (owner's order): player-visible text is English in code and goes through Wrecksmith's i18n (Loc / i18n/<code>.json) in Steam's 16 languages; avoid adding player-visible text in this phase if you can (a crosshair needs none);
 (c) no Wrecksmith gladiator/Greek/beast content visible to the player;
 (c2) WIZARDS ARE NEVER BLOCKY AND NEVER LOOK LIKE GLADIATORS (owner's standing order, newest; it OVERRIDES the architect plan's Physique.forced = "classic"): no classic/strong cube men anywhere, not even as a low-graphics fallback. Wizards are drawn with the tech of Wrecksmith's new detailed gladiator (Physique "human": scripts/fighter/fine_body.gd, fine_head.gd, fine_smooth.gd, fine_armor.gd, tools/gen_fine_body.py, tools/gen_fine_head.py, data/fine_body.json, data/fine_head.json; see Wrecksmith's store/02_your_gladiator.png or wherever its screenshots are) but as an ENTIRELY NEW character that does not resemble a gladiator; (d) numbers in data/tuning.json with doc section or impl:true; (e) contracts in scripts/contracts/ are fixed.
WORKSPACE: a private clone. (A stopped earlier attempt may have left UNCOMMITTED port work in ${DIR}: keep and reuse what is good; then bring in main's newest rules: \`git stash -u && git pull -q /home/user/mage_game main && git stash pop\`, resolving any conflict by keeping both.) First: \`git clone -q /home/user/mage_game ${DIR} 2>/dev/null || true; cd ${DIR}; git checkout -B ${BR} 2>/dev/null || git checkout ${BR}\` (if ${DIR} exists, just cd in and stay on ${BR}). Work ONLY in ${DIR}; NEVER modify /home/user/guymov217/voxel_arena (read-only source) or /home/user/mage_game, EXCEPT writing final PNG/MP4 deliverables into ${SCR}/ (mkdir -p). Commit on ${BR} with messages ending:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
THE PLAN: the architect's porting plan is ${PLAN} (JSON: strategy, copy_list, stubs_needed, spawn_body_recipe, spell_api, courtyard_recipe, test_harness_recipe, screenshot_recipe, first_steps, open_risks); its working prototype is in ${PROTO} (ordan_court.gd, ordan_shell.gd, gen_ordan_art.py, court_1/2.png) and a proven quarantine copy in /tmp/claude-0/s/000975821764/scratchpad/ws3 (GATE.txt lists may be there; find it). Follow the plan; where it is wrong, fix and say so. The art venv with numba/scipy may already exist under /tmp/claude-0/s/000975821764/scratchpad (pylib); reuse it.
GODOT: ${G}. Import after adding class_name scripts: \`$G --headless --path . --import\`. The Wrecksmith physics gate: tests/runner.gd via \`-- --test <comma list>\` with --fixed-fps 120 and an override.cfg [threading] worker_pool/max_threads=1 (run_tests.sh does it). The quick gate (5 suites, ~42 s): test_arm_cracks,test_breakable,test_destructible,test_inner_flesh,test_torn_off. Ordan's pure-logic runner: \`$G --headless --path . --script res://tests/run_suites.gd\`.
RENDERING (screenshots and video): software Vulkan works here and is closer to the shipping renderer: \`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 ...\` (Forward+ on llvmpipe; ~8 s boot for a tiny scene). Fallback: --rendering-driver opengl3. VIDEO: Godot Movie Maker: add \`--write-movie /path/out.avi --fixed-fps 30\` (records every rendered frame; quit the scene by itself when done), then \`ffmpeg -y -loglevel error -i out.avi -c:v libx264 -pix_fmt yuv420p -crf 20 out.mp4\`. Keep videos 5-12 s. LOOK AT every image you produce (Read the PNG) and judge it honestly before you deliver it: night academy mood per docs/style/style_guide.html (night blue, stone, candle light; magic the only saturated thing), wizard readable in 0.5 s.
`

const STEP1 = `
YOUR TASK: BUILD-ORDER STEP 1 (doc "סדר בנייה" row 1, phase "1. גוף ועולם"): "a robed wizard stands in the courtyard, and a click knocks down a column", with the physics layer ported and its tests green.
1. Do the plan's first_steps 0a-0e (port by quarantine copy into your clone, new scripts/main.gd that quits non-zero on a failed probe load, merged project.godot keeping Ordan's name and run/main_scene to the courtyard, tests/GATE.txt, tools/gate.sh that FAILS when the ok-count is short or a suite is missing, the art generator for ac_column / ac_low_wall / ac_fountain, test_breakable rewritten on ac_* models). Note 0a is obsolete: the canonical repo is now /home/user/mage_game (you cloned it). Physics gate must be fully green (411/411 or whatever the full count is; report it). Keep Ordan's existing tests/run_suites.gd suites green too.
2. scripts/ordan/wizard.gd (class_name Wizard, spawn per the plan's spawn_body_recipe) as a WORKING BODY ONLY in this step: it spawns, stands, takes hits and has the full Wrecksmith inside; it must NOT use Physique "classic"/"strong" (if a previous attempt forced "classic", remove that). A separate agent after you builds the wizard's new look on it; keep the look code in one place (e.g. scripts/ordan/wizard_look.gd stub) so it can. Add tests/test_ordan_wizard.gd to the gate: stands 6 s; organs and bones are present in torso and head (count them); a cut on an arm opens onto flesh/bone; a heart stab kills like in Wrecksmith; a broken arm can be severed in a second stage.
3. scripts/ordan/courtyard.gd per the courtyard_recipe: night lighting, unbreakable floor (flagstone look) and perimeter, a fountain in the centre with water (group "water_source"), 4 marble columns and 2 low stone walls (Breakable, each falls in two strong hits), spawns 12 m apart facing each other (duel.spawn_distance_m). Make it the default scene. Add warm candle/torch lights so it reads as the academy at night, not a grey box. Tests: test_ordan_courtyard (layout, spawn distance 12 m, cover counts, 2 strong hits fell a column, fountain present) and test_ordan_no_wrecksmith (the default scene creates no Arena, Match, Hud, Menu, Beast, crowd; no Greek art loaded).
4. Click to fell: the left mouse on a column raycasts and strikes it (Breakable.struck with tuning debug.click_J, impl). This is a debug hook for step 1 only.
5. A deterministic probe (tests/ordan_court.gd via main.gd --probe) that sets the scene, two wizards (12 m apart, different robes), strikes a column at t=2 s and again at 3 s, and saves PNGs; with --write-movie it makes the video.
DELIVERABLES: none yet for the public screens (the wizard look comes next); keep your probe ready to render them (the wizard agent will). Render a draft to /tmp/claude-0/s/000975821764/scratchpad/step1_draft_*.png and LOOK at them to judge the courtyard and the falling column.
Return: files, gate result counts, your own judgement of each image (what is good, what is weak), deviations from the plan, risks.`

const STEP1B = `
YOUR TASK: THE WIZARD CHARACTER (doc "מראה: קוסמים, לא גלדיאטורים", especially the new paragraph "לא מרובעים, ולא גלדיאטורים"; CLAUDE.md rule "Wizards are never blocky..."). The owner said, in order: "the players must not be blocky at all", "take the new gladiator's figure, not the squares", "but adapt it into an entirely new wizard character that does not look like the gladiator". Step 1 (port, courtyard, falling column, scripts/ordan/wizard.gd as a working body) is done in this branch: read its commits and its report below.
Build the wizard's look ON THE DETAILED-GLADIATOR TECH (Physique "human": FineBody/FineHead/FineSmooth/FineArmor and their generators), never on the classic cubes:
1. STUDY first how Wrecksmith's fine look works (scripts/fighter/physique.gd, fine_body.gd, fine_head.gd, fine_smooth.gd, fine_armor.gd, armor_style.gd, the cape/hat pieces in data/armor.json and fighter.gd, tools/gen_fine_body.py BUILDS incl. the giants' mantle/cloth options, tools/gen_fine_head.py incl. head kinds). Render Wrecksmith's own detailed gladiator once (a probe in your clone) as the reference of what NOT to look like.
2. A NEW WIZARD BODY: Ordan's own generator(s) (tools/gen_wizard_body.py / gen_wizard_head.py, ported/derived from Wrecksmith's, writing data/wizard_body.json, data/wizard_head_*.json) with wizard builds of their own: slender and long-limbed, narrow shoulders, no visible muscle definition, no bare chest, no sandals, no loincloth, soft boots. At least 3 builds/identities that read differently (e.g. a young lean adept, a middle-aged scholar, an old master), with ORIGINAL heads and faces (age, nose, brows, hair, beards of different shapes) that are not the gladiator's head and not any famous fictional wizard's look.
3. THE ROBE: real cloth that falls loose from the shoulders to the shins with wide sleeves (drawn as fine voxels like Wrecksmith's cape/mantle/FineArmor shell, flaring below the waist), not paint on skin. Muted colours from docs/style/style_guide.html; trim/hem details. Per the doc the robe is the armour: tie it to the plate system (data/armor.json-like pieces for Ordan) so it can tear, burn and fly; at least a cut through the robe shows the cut in the cloth and then skin, fat, flesh, bone (never hollow).
4. THE HAT: a tall pointed hat that reads from 20 m (fine-voxel shell like FineArmor's hats; a plate that flies off on a hard blow). The wand in the hand, glowing at its tip.
5. Physique for wizards is ALWAYS the fine look (no classic/strong fallback; if a low-graphics fallback is needed, a cheaper version of the same smooth wizard). Drawing only: every voxel, organ, bone, collider, mass and hp is the body's; the gate stays green, incl. test_inner_flesh, test_organs, test_brain, test_arm_cracks, test_torn_off, test_bleed_out run ON THE WIZARD (add Ordan suites that do).
6. Tests (in the gate): tests/test_ordan_wizard_look.gd: Physique.current() for a wizard is the fine look; no "classic"/"strong"; the robe exists and reaches below the knees; the hat exists and is the tallest point; a cut through the robe bares skin/flesh/bone cells (count them by kind, not the robe colour); 3 identities build without errors; deterministic (same seed -> same body numbers).
7. LOOK STUDY: render a lookbook and iterate until it is honestly good: each identity front / 3-4 / side, in the courtyard's night light, plus side by side with Wrecksmith's detailed gladiator. Iterate at least twice: LOOK at each render (Read the PNG), write what is weak (does it read as a wizard in 0.5 s from 12-20 m? smooth, not blocky anywhere? not gladiator-like?), fix, re-render.
DELIVERABLES into ${SCR}/ (mkdir -p): stage1_wizard_lookbook.png (the identities, front/3-4/side), stage1_wizard_vs_gladiator.png (ours beside Wrecksmith's detailed gladiator: how different they are), stage1_courtyard.png (two wizards 12 m apart, the fountain, columns; beautiful), stage1_column_down.png (a column fallen into rubble with the wizards in frame), stage1_wizard_closeup.png (face, robe, hat, wand), stage1_cut_open.png (a wizard after a heavy cut on the trunk or an arm, the camera close enough to SEE the robe cut, then skin, flesh, bone and organs: the proof that bodies are not hollow), stage1_column_falls.mp4 (6-10 s: camera slowly orbiting, a column struck twice and coming down, the wizards standing).
Return: files, gate counts, your honest judgement of each image, what you could not make good yet, risks (performance of the fine look with two wizards; the fine look's triangle cost).`

const STEP2 = `
YOUR TASK: BUILD-ORDER STEP 2 (doc "סדר בנייה" row 2, and chapter "כיוון, מצלמה וידיים", sections "מצלמת המגיסטר", "כוון, ואז צייר", "היריב עדיין קורא את הקסם"): "both wizards in frame, and the line is drawn and disappears on release". Step 1 is done in this branch already (read its commits).
1. scripts/ordan/magister_cam.gd: free camera behind and ABOVE the wizard (higher than a shoulder cam; the wizard sits in the lower third with both hands visible), mouse-captured yaw/pitch, never inside walls or bodies (SpringArm or the CameraRig occlusion helpers), a small RUNE-shaped crosshair in the centre (a Control drawing lines, no text). No lock-on. WASD moves the wizard relative to the camera; numbers (distance, height, pitch, sensitivity) in tuning (impl).
2. Aim-lock-draw-release (scripts/ordan/caster_input.gd or similar): holding the wand-hand button (left mouse = left hand, right mouse = right hand; the wand hand by default right... the doc: left button = left hand, right button = right hand; a wizard holding the wand in the right hand draws with the RIGHT button; make the dominant hand and button swap a setting) LOCKS the direction on the world point under the crosshair (raycast LAYER_WORLD|LAYER_BODY), shows a small caster-only rune there, freezes the camera, shows the cursor and records pointer samples into the Stroke contract (scripts/contracts/stroke.gd: add(p,t), screen_size, crosshair, caster_screen, hand, released_at). Walking slows to casting.walk_speed_while_drawing while drawing. Release ends the stroke (emit a signal with the Stroke; the recognizer lives on another branch: do not depend on it), unlocks the camera. The wand arm points at the locked point while drawing if feasible with the arm targets (best effort; report).
3. The trace in the world: a glowing line drawn on a plane about 1 m in front of the wand tip, facing the locked point, mirrored so a foe standing in front reads the glyph the right way round (doc "היריב עדיין קורא את הקסם"). It grows while drawing, unshaded/additive, white-gold until a colour is known (a hook set_trace_color(color) for later), sparks at the tip, and fades in ~0.4 s after release. It must be visible to the OTHER wizard's camera too (it lives in the world).
4. Tests: lock point does not move while drawing; camera does not rotate while drawing; stroke points/timestamps recorded and released_at set; walk speed 0.7 while drawing; trace mesh exists while drawing and is gone 0.5 s after release; trace faces the locked point and is mirrored for the foe; the physics gate stays green.
5. A deterministic probe that drives a synthetic mouse path (an M glyph, then a flick) through the real input code (Input.parse_input_event of InputEventMouseButton/Motion), screenshots and a video.
DELIVERABLES into ${SCR}/: stage2_magister_view.png (the magister view: our wizard in the lower third, the foe 12 m away in frame, the rune crosshair), stage2_drawing.png (mid-stroke: the glowing M trace in front of the wand, the locked rune visible), stage2_foe_view.png (the SAME moment from the foe's side: he reads the M correctly), stage2_draw_and_release.mp4 (6-10 s: aim, lock, draw an M and a flick, release, the trace fades).
Return: files, gate counts, your judgement of each image, deviations, what the next steps (recognizer hookup) need from this code.`

const FINDINGS = {
  type: 'object',
  properties: {
    tests_run: { type: 'string' },
    images_reviewed: { type: 'string', description: 'for each deliverable image/video: what it shows and whether it meets the step and the style guide' },
    findings: { type: 'array', items: { type: 'object', properties: {
      severity: { type: 'string', enum: ['blocker', 'major', 'minor', 'cosmetic'] },
      title: { type: 'string' }, evidence: { type: 'string' }, doc_section: { type: 'string' } }, required: ['severity', 'title', 'evidence'] } },
  },
  required: ['tests_run', 'images_reviewed', 'findings'],
}

function verify(stepName, stepText, built) {
  return `${COMMON}
YOU ARE AN INDEPENDENT VERIFIER of ${stepName}, built on branch ${BR} in ${DIR} (cd there, do not clone again, do not change system code; you MAY add test files named tests/test_verify_*.gd and commit them).
What was asked:
${stepText}
The builder's report (claims to check, not trust):
${String(built).slice(0, 7000)}
Check: run the full physics gate yourself and the Ordan suites; read the code against the doc sections and CLAUDE.md rules; NEVER-HOLLOW: prove with your own test that a wizard's torso/head/arms contain organs and bone and that a cut opens onto flesh (not robe colour); NO HEBREW: grep the new code, scenes and i18n for Hebrew characters ([\\u0590-\\u05FF]) and report any; NEVER-BLOCKY / NOT-A-GLADIATOR: grep for Physique.forced = "classic"/"strong" and any classic fallback; look at every wizard image: is anything on the wizard blocky/cubic (a square head, square limbs, stair-stepped robe edges)? does it look like a gladiator (bare muscled chest, sandals, loincloth, the gladiator's head)? does it read as a wizard in 0.5 s?; no Wrecksmith content visible (gladiator look, Greek art, crowd, beasts, melee HUD, gladiator voices on hits); Read every deliverable PNG in ${SCR}/ and extract a few frames of each MP4 with ffmpeg (ffmpeg -i x.mp4 -vf fps=1 /tmp/claude-0/s/000975821764/scratchpad/v_%02d.png) and LOOK at them: does each image actually show what it claims, is it readable and attractive per docs/style/style_guide.html? Try to break it (edge cases, determinism: run a probe twice and compare). Report only what you reproduced, with evidence.`
}

function fix(stepName, verdict) {
  const real = (verdict && verdict.findings || []).filter(f => f.severity !== 'cosmetic')
  return `${COMMON}
You are the BUILDER of ${stepName} on branch ${BR} in ${DIR} (cd there; do not clone again). An independent verifier reported the findings below. Reproduce each; fix it if right (re-render any affected deliverable in ${SCR}/ and LOOK at it), or dispute with evidence. Cosmetic findings: fix if cheap. Keep the verifier's tests. Run the full physics gate and the Ordan suites, commit.
VERIFIER: tests=${verdict ? verdict.tests_run : 'none'}
IMAGES: ${verdict ? verdict.images_reviewed : 'none'}
FINDINGS: ${JSON.stringify(real)}
COSMETIC: ${JSON.stringify((verdict && verdict.findings || []).filter(f => f.severity === 'cosmetic'))}
Return: each finding -> fixed/disputed, final gate counts, the final list of deliverables with one honest line each about what it shows, remaining known gaps.`
}

phase('Step1')
const b1a = await agent(COMMON + STEP1, { label: 'build:step1', phase: 'Step1' })
phase('Wizard')
const b1w = await agent(COMMON + STEP1B + `\nStep-1 builder's report:\n${String(b1a).slice(0, 5000)}`, { label: 'build:wizard', phase: 'Wizard' })
const b1 = `PORT/COURTYARD REPORT:\n${String(b1a).slice(0, 3500)}\n\nWIZARD LOOK REPORT:\n${String(b1w).slice(0, 4500)}`
phase('Verify1')
const v1 = await agent(verify('BUILD STEP 1 (port, courtyard, column, and the new wizard character)', STEP1 + STEP1B, b1), { label: 'verify:step1', phase: 'Verify1', schema: FINDINGS })
phase('Fix1')
const LEAD_NOTES = `
LEAD'S OWN REVIEW OF THE WIZARD (same priority as the verifier's majors):
1. POSE: both wizards stand in Wrecksmith's boxing guard (fists raised at the chest, elbows out). That is the single most gladiator-like thing left. A wizard idles upright and calm: wand arm forward and low with the wand pointing ahead, off hand OPEN (palm and fingers, not a fist) at the side or slightly raised. No fists anywhere at rest.
2. WAND: it is as thick as a club/staff and held like a bat. A wand is slim (about 1.5-2 cm across, ~35 cm long), held in the fingers like a conductor's baton, tapering to a glowing tip that is the brightest point on the wizard. If physics needs a heavier collider, keep the collider and draw the wand slim and smooth (not a square voxel rod).
3. ARMS/SHOULDERS: square shoulder corners and pipe-straight arms read boxy; round the shoulders under the robe and let WIDE sleeves hang and flare from the elbow.
4. FACES: flat and low-res; give them depth (nose, brow ridge, eye sockets, cheekbones) at the fine head's resolution; the old master's beard a real shape, not a noise pattern. Hands with fingers, not mittens.
5. SHOTS: stage1_courtyard and stage1_column_down show both wizards large enough to read (one seen from the front); stage1_cut_open unmistakable: the robe cut, then skin, fat, red flesh, white bone and an organ.
NOTE: an earlier fix attempt was stopped mid-way; it may have left commits or uncommitted work in ${DIR}. Read \`git log\` and \`git status\` first and continue from what is good there.`
const f1 = await agent(fix('BUILD STEP 1', v1) + LEAD_NOTES, { label: 'fix:step1', phase: 'Fix1' })
phase('Step2')
const b2 = await agent(COMMON + STEP2 + `\nStep-1 final report from its builder:\n${String(f1).slice(0, 5000)}`, { label: 'build:step2', phase: 'Step2' })
phase('Verify2')
const v2 = await agent(verify('BUILD STEP 2', STEP2, b2), { label: 'verify:step2', phase: 'Verify2', schema: FINDINGS })
phase('Fix2')
const f2 = await agent(fix('BUILD STEP 2', v2), { label: 'fix:step2', phase: 'Fix2' })
return { step1: { build: b1a, wizard: b1w, verify: v1, fix: f1 }, step2: { build: b2, verify: v2, fix: f2 } }
