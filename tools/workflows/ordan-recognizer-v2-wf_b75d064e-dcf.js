export const meta = {
  name: 'ordan-recognizer-v2',
  description: 'Close the recognizer gaps (spiral vs eye, confident misreads, 1 ms budget) and verify on a brand-new independent hand model',
  phases: [
    { title: 'Build', detail: 'spiral/eye, confidence calibration, speed' },
    { title: 'Verify', detail: 'fresh hand model, never seen in tuning' },
    { title: 'Fix', detail: 'answer the verifier' },
  ],
}
const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const DIR = '/home/user/work/recognizer2'
const BR = 'casting/recognizer-v2'
const COMMON = `
PROJECT: ORDAN (Godot 4.7.2 wizard duels; the wand stroke is the spell). Read CLAUDE.md (binding rules: no magic numbers -> data/tuning.json with doc section or impl:true; contracts in scripts/contracts/ are fixed; deterministic, seeded; no Hebrew anywhere in code strings or UI (Hebrew only exists in docs/DESIGN.md, the design doc you read); bots/tests cast by drawing strokes). Design doc: docs/DESIGN.md (Hebrew), sections "איך מזהים סמל: החלטה טכנית", "אנטומיה של משיכה", "כשל הטלה", "MVP, ורטיקל סלייס וסדר בנייה" (stage 3: 6 MVP symbols recognized at 95% of 100 drawings).
WORKSPACE: \`git clone -q /home/user/mage_game ${DIR} 2>/dev/null || true; cd ${DIR}; git checkout -B ${BR} 2>/dev/null || git checkout ${BR}\`. Work ONLY in ${DIR}. Never modify /home/user/mage_game or other clones. Commit on ${BR}, messages ending with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
GODOT: ${G}. \`$G --headless --path . --import\` after adding class_name scripts; suites: \`$G --headless --path . --script res://tests/run_suites.gd [-- filter]\`; the previous independent verification: \`$G --headless --path . --script res://tests/casting/verify_recognizer_run.gd\` (its hand model was used as a DEV SET while tuning, so it is no longer independent).
CODE: scripts/casting/recognizer/ (recognizer.gd, qpoint.gd, stroke_features.gd, glyph_bank.gd, endings), tools/gen_glyphs.gd -> data/glyphs.json, tests/casting/.
STATE AFTER ROUND 1 (from the round-1 fixer): on the old verifier hand: M 96, wave 99, square 98, spiral 83 (read as eye x15), triangle 97, C 97; all 16: 94.7% (hourglass 80% read as Z, omega 85, spiral 90); misread MVP drawings still come out CLEAN 53% of the time; a plain circle CLEAN 15/30 at 0.80; recognize() mean ~4.2 ms vs the doc's 1 ms budget (3.2 $Q searches x ~1.2 ms in GDScript); live() 0.84 ms; a 0.22 s dot inside a 5 s glyph read 62%.`
const BUILD = `
YOUR TASK (builder, round 2): 
1. SPIRAL vs EYE and HOURGLASS vs Z, OMEGA vs HORSESHOE: add structural features beyond $Q's point cloud (e.g. a spiral's radius changes monotonically around its centre and turns > 540 deg in one direction; an eye has a closed almond plus an inner loop; an hourglass crosses itself; omega has the out-turned feet), used as a re-ranking check among the top candidates, all thresholds in tuning (impl). Target on your own dev hand AND a hand model you write now: every MVP symbol >= 95%, all 16 >= 95%.
2. CONFIDENCE THAT MEANS SOMETHING: a reading far from every template (a plain circle, a scribble) must not be CLEAN; a misread should mostly land below CLEAN (mixture/crumble per "כשל הטלה") while correct readings stay CLEAN >= 90%. Calibrate on held-out strokes; report the reliability (confidence bins -> observed accuracy).
3. SPEED: recognize() mean <= 1.5 ms and p95 <= 3 ms on this machine (report load average); the doc's 1 ms if you can. In GDScript first: a coarse 16-point $Q pass that prunes to the top-k templates before the 32-point match, early abandoning with lower bounds, PackedFloat32Array math, caching normalized clouds, fewer cut/ending candidates. Only if GDScript cannot get there: propose (do not build) a native matcher.
4. Keep every existing suite green (run_suites.gd) and the round-1 verifier runner no worse. Add suites for each fix. Re-render the glyph lab shots only if numbers on them change (scenes/tools/glyph_lab.tscn -- --demo M bolt --seed 3 --shot res://screens/stage3_glyph_lab_fire_bolt.png; same with "wave,Z wall" -> stage3_glyph_lab_chain.png; under VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900).
Return: before/after tables (per symbol, endings, confidence reliability, timing with load), files, tuning keys added, what is still short.`
const FINDINGS = { type: 'object', properties: {
  hand_model: { type: 'string' }, rates: { type: 'string' }, timing: { type: 'string' },
  findings: { type: 'array', items: { type: 'object', properties: { severity: { type: 'string', enum: ['blocker', 'major', 'minor', 'cosmetic'] }, title: { type: 'string' }, evidence: { type: 'string' } }, required: ['severity', 'title', 'evidence'] } } },
  required: ['hand_model', 'rates', 'timing', 'findings'] }
phase('Build')
const b = await agent(COMMON + BUILD, { label: 'build:recognizer-v2', phase: 'Build' })
phase('Verify')
const v = await agent(COMMON + `
YOU ARE AN INDEPENDENT VERIFIER of round 2 on ${BR} in ${DIR} (cd there; do not change recognizer code; you may add tests/casting/verify2_*.gd and commit them).
WRITE A BRAND-NEW HAND MODEL from scratch, different in construction from tests/casting/verify_recognizer_suite.gd and from StrokeSynth/GlyphShapes and from anything the builder wrote (do not read their hand-model code before writing yours): e.g. a pen driven by a damped spring toward sequential targets (motor-control style) with velocity-dependent noise, per-writer style parameters (slant, size, roundness, speed, corner sloppiness) sampled per "person", 20 simulated people, sample at 60/144 Hz and motion-only. Draw each symbol as a person would (sketch the shapes from the symbol names and data/glyphs.json pictures only). Seeds you pick now.
Measure: the 6 MVP symbols x 100 drawings top-1 (target 95% each), all 16 symbols, every MVP ending, comma chains, dots, charge, beam hold, a plain circle and 30 scribbles (must not be CLEAN), confidence reliability (bins), recognize() timing (mean/median/p95 with load average), determinism (run twice). Also LOOK at PNG grids of the misreads (draw them with Image) to check your hand model produces legible symbols; discard illegible ones from the rate and say how many.
The builder's report (claims to check):
${String(b).slice(0, 7000)}
Report only what you reproduced, with commands and numbers.`, { label: 'verify:recognizer-v2', phase: 'Verify', schema: FINDINGS })
phase('Fix')
const f = await agent(COMMON + `
You are the BUILDER of round 2 on ${BR} in ${DIR} (cd there). An independent verifier with a brand-new hand model reported below. Reproduce each finding; fix or dispute with evidence. Do NOT tune on the verifier's seeds (use your own seeds of its hand model as a dev set and say so). Keep its tests. Run all suites, commit.
HAND MODEL: ${v ? v.hand_model : 'none'}
RATES: ${v ? v.rates : 'none'}
TIMING: ${v ? v.timing : 'none'}
FINDINGS: ${JSON.stringify(v ? v.findings : [])}
Return: each finding fixed/disputed, the final tables on the verifier's own seeds, timing, what is still short, and the exact branch head commit.`, { label: 'fix:recognizer-v2', phase: 'Fix' })
return { build: b, verify: v, fix: f }