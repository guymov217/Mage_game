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
