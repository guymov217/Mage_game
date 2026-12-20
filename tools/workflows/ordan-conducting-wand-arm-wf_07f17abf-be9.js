export const meta = {
  name: 'ordan-conducting-wand-arm',
  description: 'The wand hand moves a little with the drawing (conducting the glyph) through the physical arm, with a light thread from the wand tip to the pen; verify and fix',
  phases: [
    { title: 'Build', detail: 'conducting wand arm + light thread + tests + video' },
    { title: 'Verify', detail: 'independent check' },
    { title: 'Fix', detail: 'fix the findings' },
  ],
}

const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const DIR = '/home/user/work/arm'
const BR = 'look/conducting-arm'
const SCR = '/home/user/mage_game/screens'

const COMMON = `
PROJECT: ORDAN (Godot 4.7.2 physics wizard duels in voxels). Design doc: docs/DESIGN.md (Hebrew, the source of truth). Read CLAUDE.md first: its Rules are binding: bodies never hollow; NO HEBREW anywhere a player can see; wizards never blocky / never gladiator-like (Physique "human" only); numbers in data/tuning.json with doc section or impl:true; contracts in scripts/contracts/ fixed; deterministic; bots/tests draw strokes through the real input code.
STATE: main has phase 1: the ported Wrecksmith physics layer (gate: \`sh tools/gate.sh\`, 466 tests, ~20 min; GATE.txt/GATE.min), the wizard (scripts/ordan/wizard.gd: stance_input, drive_input, wand_mark(at, side) puts the wand hand on the line shoulder->locked point; tip(), wand_side(), held_wand()), the magister camera (magister_cam.gd), aim-lock-draw-release (caster_input.gd), and the glyph in the world (wand_trace.gd: a plane ~trace.distance_m in front of the wand tip fixed at begin(), world_of(p) maps a pen screen point onto the glyph in the world, mirrored so the FOE reads it the right way; sparks at the pen; set_trace_color hook; grey cancel fade). Probes: scripts/main.gd \`-- --probe <name>\`, see tests/ordan_magister.gd (synthetic M + flick through the real input code; LEFTY=1; SHOT_DIR; MOVIE=1).
PARALLEL WORK: another team is building phase 2 (casting hookup, mana, failure, cancel, trace colour) on branch phase2/casting in /home/user/work/phase2, touching caster_input.gd, wand_trace.gd (colour), new caster scripts. To keep the later merge easy: put your logic in a NEW file (e.g. scripts/ordan/wand_conduct.gd) and keep edits to wizard.gd / wand_trace.gd / caster_input.gd small and local (a few hook lines). Do not touch /home/user/work/phase2.
WORKSPACE: \`git clone -q /home/user/mage_game ${DIR} 2>/dev/null || true; cd ${DIR}; git checkout -B ${BR} 2>/dev/null || git checkout ${BR}\` (if ${DIR} exists, cd in, stay on ${BR}, read git log/status and continue). Work ONLY in ${DIR}; NEVER modify /home/user/guymov217/voxel_arena or /home/user/mage_game, EXCEPT writing final PNG/MP4 deliverables into ${SCR}/. Commit on ${BR} with messages ending:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
GODOT: ${G}. Import after adding class_name scripts: \`$G --headless --path . --import\`. Ordan logic runner: \`$G --headless --path . --script res://tests/run_suites.gd\`.
RENDERING: \`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 ...\` at --fixed-fps 30 (120 too slow under lavapipe), timeout 1500+. VIDEO: \`--write-movie out.avi --fixed-fps 30\` then \`ffmpeg -y -loglevel error -i out.avi -c:v libx264 -pix_fmt yuv420p -crf 20 out.mp4\`. The machine is shared with another heavy workflow: be patient with timeouts. LOOK AT every image/frame you produce (Read PNGs; extract MP4 frames with ffmpeg) and judge it honestly. Captions in images: English only.
`

const TASK = `
THE OWNER'S DECISION (new, in his words): "the hand with the wand should move a little together with the casting and the drawing of the symbol". Today the wand arm rises to point at the locked point when the stroke starts and then stays FROZEN while the glyph grows by itself ~1 m in front of it; sparks sit at the pen point on the glyph, not at the wand. Make the wand CONDUCT the glyph:
1. While a stroke is drawn, the wand hand's target = the aim mark that points the wand at the locked point (wand_mark) PLUS a small offset that follows the pen: map the pen's current point on the glyph in the WORLD (WandTrace.world_of(p), relative to the glyph's centre/box so far) scaled down (tuning, impl: e.g. aim.conduct_scale so the tip traces a figure of roughly 15-20 cm for a quarter-screen glyph; clamp the amplitude). Because it uses world_of, the wand draws the glyph the same way round the foe reads it. Smooth it (a short low-pass / max speed, tuning) so it reads as a calm wrist-and-forearm motion, never jitter, never a flail. The wand must keep roughly pointing at the locked point (the doc's cue "the wand itself points at the locked point", chapter "היריב עדיין קורא את הקסם"): keep the angle between the wand and the line to the lock within a tuned bound.
2. It goes THROUGH THE PHYSICAL ARM (Fighter.control's hand marks / hand_target_local, the same path wand_mark uses), never by moving meshes or teleporting: so a broken or cracked arm, a hit, or a severed forearm affect it naturally (doc: "יד שבורה מרעידה את קו ההנפה" — the recognizer-side tremor is phase 2's job; here only make sure the visible arm motion stays sane with a cracked/broken arm and stops if the forearm is severed). If Fighter's hand marks cannot follow a 15-20 cm figure at drawing speed, find out why (gains, the mark's range, the arm controller) and fix it within the wizard (tuning), reporting what you measured.
3. A thin LIGHT THREAD from the wand tip to the pen's current point on the glyph while drawing (same colour as the trace; follows set_trace_color; unshaded/additive like the trace; fades with the trace on release; grey on cancel), plus a small glow at the wand tip, so it reads that the wand is drawing the glyph. Visible in the world (the foe sees it).
4. Nothing about recognition changes: the Stroke samples, times and the glyph's placement are exactly as before (test it: same stroke md5 as before for the ordan_magister probe's STROKE lines). Release/cancel: the arm returns to the calm stance (within ~0.5 s). Left-handed works the same (mirrored hand). Bots (no mouse) get the same motion from their stroke samples.
5. DOC: add to docs/DESIGN.md, in the section that says "גם השרביט עצמו מצביע לנקודה הנעולה" (chapter about the opponent still reading the spell), one Hebrew sentence right after it, exactly: "בזמן הציור יד השרביט זזה מעט יחד עם הסמל, כמו מנצח: קצה השרביט מצייר את הסמל בקטן וחוט אור דק מחבר אותו לקו, והשרביט ממשיך להצביע בערך לנקודה הנעולה (החלטה של גיא)." (The doc is Hebrew; that is fine. The game itself stays Hebrew-free.) Numbers in data/tuning.json point to this section.
6. TESTS (a new suite in the gate, add to GATE.txt and raise GATE.min): during the probe's M stroke the wand tip's path, projected on the glyph plane, follows the pen's path (normalized correlation of x and y separately >= 0.8 after removing the mean; amplitude within the tuned range); the wand stays within the bound of the lock direction throughout; the arm is back in stance 0.5 s after release; the thread exists while drawing and is gone after the fade; left-handed; with the wand forearm cracked the motion stays bounded; with it severed mid-stroke the stroke cancels (existing behaviour) and nothing errors; determinism (two runs identical); the old STROKE md5 is unchanged. Run the full physics gate and the Ordan suites.
DELIVERABLES into ${SCR}/ (LOOK at each): stage2b_conducting.mp4 (6-10 s, a camera from the side-front (about 3-4 m away, roughly where a foe at an angle stands, high enough to see the arm clearly) while he draws the M and the flick: the wand tip visibly tracing the glyph small, the thread to the glowing line, then release and the arm settling), stage2b_conducting_strip.png (5-6 frames side by side from that video with English time captions, showing the wand at different points of the M), and stage2b_magister_conducting.png (the player's own magister view mid-stroke: the arm motion visible from behind, not ugly).
Return: files, measured numbers (amplitude, correlation, max angle off the lock, settle time), gate counts, your honest judgement of each deliverable, what you tuned and why, and merge notes for the phase-2 branch (which lines in shared files you touched).`

const FINDINGS = {
  type: 'object',
  properties: {
    tests_run: { type: 'string' },
    images_reviewed: { type: 'string' },
    findings: { type: 'array', items: { type: 'object', properties: {
      severity: { type: 'string', enum: ['blocker', 'major', 'minor', 'cosmetic'] },
      title: { type: 'string' }, evidence: { type: 'string' }, doc_section: { type: 'string' } }, required: ['severity', 'title', 'evidence'] } },
  },
  required: ['tests_run', 'images_reviewed', 'findings'],
}

phase('Build')
const b = await agent(COMMON + TASK, { label: 'build:conducting-arm', phase: 'Build' })
phase('Verify')
const v = await agent(`${COMMON}
YOU ARE AN INDEPENDENT VERIFIER of the conducting wand arm, built on branch ${BR} in ${DIR} (cd there; do not change system code; you MAY add tests/test_verify_conduct*.gd and commit them).
What was asked:
${TASK}
The builder's report (claims to check, not trust):
${String(b).slice(0, 7000)}
Check: run the full physics gate and the Ordan suites yourself; read the code; draw your OWN strokes through the input code (a circle, a Z, a fast sloppy M, a tiny glyph, a huge one, left-handed, while walking) and measure the tip path vs the pen path, the angle to the lock, jitter (tip speed spikes), the settle time; check it goes through the physical arm (no mesh/teleport hacks) and that the stroke samples are unchanged; try a cracked and a severed forearm mid-stroke, a cancel mid-stroke, a release in the same frame as the press; NEVER-HOLLOW / NEVER-BLOCKY / NO HEBREW in game files still hold. Look at every deliverable (Read PNGs; extract MP4 frames) and judge: does it read as a wizard conducting the glyph with his wand — calm, elegant, not a flail, not frozen?
Return findings with severity and evidence.`, { label: 'verify:conducting-arm', phase: 'Verify', schema: FINDINGS })
phase('Fix')
const real = (v && v.findings || []).filter(f => f.severity !== 'cosmetic')
const f = await agent(`${COMMON}
You are the BUILDER of the conducting wand arm on branch ${BR} in ${DIR} (cd there). An independent verifier reported the findings below. Reproduce each; fix it if right (re-render affected deliverables in ${SCR}/ and LOOK at them), or dispute with evidence. Cosmetic: fix if cheap. Keep the verifier's tests (add them to GATE.txt). Run the full physics gate and the Ordan suites, commit.
VERIFIER: tests=${v ? v.tests_run : 'none'}
IMAGES: ${v ? v.images_reviewed : 'none'}
FINDINGS: ${JSON.stringify(real)}
COSMETIC: ${JSON.stringify((v && v.findings || []).filter(x => x.severity === 'cosmetic'))}
Return: each finding -> fixed/disputed, final measured numbers, final gate counts, the final deliverables with one honest line each, remaining gaps, and merge notes for the phase-2 branch.`, { label: 'fix:conducting-arm', phase: 'Fix' })
return { build: b, verify: v, fix: f }
