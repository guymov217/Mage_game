export const meta = {
  name: 'ordan-integrate-all',
  description: 'Guy: merge every active branch together on a dated integration branch, gate it, play it, critics, fix cross-feature breaks',
  phases: [
    { title: 'Plan', detail: 'inventory, merge order, predicted conflicts' },
    { title: 'Merge', detail: 'group by group in one clone, resolve, import, pure suites' },
    { title: 'Gate', detail: 'full gate in chunks, fix' },
    { title: 'Play', detail: 'real duel, trials, combined clip' },
    { title: 'Critic', detail: 'independent review of resolutions and cross-feature behaviour' },
    { title: 'Fix', detail: 'fix loop on the integration branch' },
  ],
}

const A = args || {}
const BR = A.branch || 'integration/2026-12-19-a'
const CL = '/home/user/work/integ'
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const COMMON = `
Context: Ordan (Godot 4.7.2 GDScript, Jolt 120 Hz), repo https://github.com/guymov217/Mage_game.git. Read CLAUDE.md in the clone (the new rule "INTEGRATE OFTEN" is why this runs). Guy wants every branch merged together periodically to prove the features play together.
Integration clone: ${CL}, branch ${BR}, cut from origin/main. (If ${CL} does not exist, create it with: git clone -q /home/user/mage_game ${CL} && cd ${CL} && git remote set-url origin https://github.com/guymov217/Mage_game.git && git fetch -q origin. A direct GitHub clone fails with curl 18, so clone locally.) Always git fetch -q origin first; merge origin/<branch>, never a local branch.
Godot: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64. Import: $G --headless --path . --import. Pure suites: $G --headless --path . --script res://tests/run_suites.gd. Gate: sh tools/gate.sh <suite list> (at most 8 suites per run; the list is tests/GATE.txt, the floor tests/GATE.min). Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> ..., then ffmpeg to H.264 yuv420p.
The machine is shared and nearly out of RAM (about 15 GB, other workflows run Godot too). Run only ONE Godot process at a time, and before each launch wait until 'free -m' shows at least 2000 MB available (sleep 30 and recheck, up to 20 minutes). Never kill a process you did not start.
Do NOT touch the other work clones under /home/user/work (other agents use them) nor /home/user/guymov217/voxel_arena. Do not push to main or to any branch other than ${BR}. Commit messages end with the two lines:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push with git push -u origin ${BR} (retry up to 4 times with backoff on network errors). No model names in anything committed. No Hebrew in game text.
Conflict policy: understand both sides and keep BOTH intents; never resolve by dropping one side wholesale. tests/GATE.txt = union of the suite lines. tests/GATE.min = the ok count the combined gate actually measures (not a sum, duplicates count once). data/tuning.json and other JSON must stay valid (check with python3 -m json.tool). docs/DESIGN.md: keep both sections. Record every non-trivial resolution (file, both sides, what you kept).`

const GROUPS = A.groups || [
  { key: 'hit', branches: ['body/voxel-loss', 'body/sever-anything', 'combat/knockback', 'combat/runes', 'vfx/solid-matter'], note: 'The hit path. Order matters: voxel-loss, sever, knockback, runes (already contains knockback), solid-matter (contains vfx/language and vfx/form-burst, part of knockback and voxel-loss). All of them hook SpellHits / HitEvent / Fighter.apply_hit; make sure one HitEvent still does push + chips + sever exactly once each, in a sane order.' },
  { key: 'vfx', branches: ['vfx/language', 'vfx/form-burst', 'vfx/form-beam', 'vfx/form-wall', 'vfx/form-rune', 'vfx/form-nova', 'vfx/academy-ward'], note: 'Spell VFX toolkit and forms. They share scripts/ordan/vfx/spell_fx.gd and the lab tests/vfx_lab.gd; keep every form registered.' },
  { key: 'design', branches: ['design/combinations', 'design/new-forms', 'design/blades', 'design/blades-names'], note: 'Grammar, combos (rule 11 cost), new forms Mark/Tether/Orbit, blades school. data/schools, grammar.gd, DESIGN.md.' },
  { key: 'world', branches: ['maps/alive', 'maps/everything-breaks', 'body/clothes', 'look/wizard-detail', 'music/first-pass', 'sound/sfx-grounded', 'ui/hud-and-hub'], note: 'Maps, breakables, clothes, wizard look, music, sound, HUD. Some are older (2 days); merge them as they are.' },
  { key: 'beasts', branches: ['beasts/chapter1'], note: 'Third-party creature work (12 creatures + 7 bosses, --trials). It guards its changes to caster.gd, caster_input.gd, courtyard.gd, magister_cam.gd, wand_trace.gd, recognizer.gd, chunk.gd. Its creatures take hits through scripts/creatures/creature_spells.gd -> director.impact -> SpellHits.hit_dict -> Creature.apply_hit; after the hit-path merges SpellHits may have changed signature or keys: make it still compile and behave.' },
]

const PLAN_SCHEMA = { type: 'object', properties: {
  order: { type: 'array', items: { type: 'string' } },
  skip: { type: 'array', items: { type: 'object', properties: { branch: { type: 'string' }, reason: { type: 'string' } }, required: ['branch', 'reason'] } },
  predicted: { type: 'array', items: { type: 'object', properties: { branch: { type: 'string' }, files: { type: 'array', items: { type: 'string' } } }, required: ['branch', 'files'] } },
  extra_branches: { type: 'array', items: { type: 'string' } },
  notes: { type: 'string' } }, required: ['order', 'skip', 'predicted', 'notes'] }

const STEP_SCHEMA = { type: 'object', properties: {
  ok: { type: 'boolean' }, head: { type: 'string' },
  merged: { type: 'array', items: { type: 'string' } },
  not_merged: { type: 'array', items: { type: 'object', properties: { branch: { type: 'string' }, reason: { type: 'string' } }, required: ['branch', 'reason'] } },
  resolutions: { type: 'array', items: { type: 'object', properties: { file: { type: 'string' }, how: { type: 'string' } }, required: ['file', 'how'] } },
  tests: { type: 'string' }, problems: { type: 'array', items: { type: 'string' } }, summary: { type: 'string' } },
  required: ['ok', 'head', 'merged', 'resolutions', 'tests', 'problems', 'summary'] }

const ISSUES_SCHEMA = { type: 'object', properties: {
  pass: { type: 'boolean' }, summary: { type: 'string' },
  issues: { type: 'array', items: { type: 'object', properties: {
    severity: { type: 'string', enum: ['blocker', 'major', 'minor'] }, area: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['severity', 'area', 'problem', 'evidence', 'fix'] } } },
  required: ['pass', 'summary', 'issues'] }

phase('Plan')
const plan = await agent(`${COMMON}
Task: plan the integration. Do not merge anything into ${BR} yet (you may create the clone and branch).
1. git fetch -q origin; list every origin branch with commits not in origin/main (git rev-list --count origin/main..origin/X) and its last commit date. Proposed groups (in order): ${JSON.stringify(GROUPS.map(g => ({ key: g.key, branches: g.branches })))}. Flag any branch ahead of main that is missing from these groups (extra_branches) and any listed branch fully contained in another or superseded (skip, with reason; e.g. phase2/casting is 0 ahead).
2. Predict conflicts: in a scratch clone or with 'git merge-tree --write-tree' simulate merging the branches cumulatively in the proposed order onto origin/main, and list the conflicted files per branch.
3. Return the final flat merge order (branch names without origin/), the skips, the predicted conflicts, and notes on risky overlaps (especially the hit path: SpellHits, HitEvent, fighter.gd, hit_chips.gd, knockback.gd, rune_trap.gd, solid_pieces.gd, creature_spells.gd).`, { label: 'plan', phase: 'Plan', schema: PLAN_SCHEMA })

log(`plan: ${plan ? plan.order.length : 0} branches, ${plan ? plan.skip.length : 0} skipped`)
const skipSet = new Set(((plan && plan.skip) || []).map(s => s.branch))
const order = (plan && plan.order) || GROUPS.flatMap(g => g.branches)
const extras = ((plan && plan.extra_branches) || []).filter(b => !skipSet.has(b))

phase('Merge')
const steps = []
let prev = 'none yet'
for (const g of GROUPS) {
  const brs = order.filter(b => g.branches.includes(b) && !skipSet.has(b))
  if (!brs.length) continue
  const r = await agent(`${COMMON}
Merge step "${g.key}" on ${BR} in ${CL}. Previous steps: ${prev}
Planner notes: ${plan ? plan.notes : '(none)'}
Predicted conflicts for these branches: ${JSON.stringify(((plan && plan.predicted) || []).filter(p => brs.includes(p.branch)))}
Group note: ${g.note}
Do: make sure ${CL} is on ${BR} (create it from origin/main if this is the first step). For each of ${JSON.stringify(brs)} in that order: git merge --no-ff origin/<branch> -m "Integration: merge <branch>" + the two trailer lines; resolve conflicts per the policy; commit. Then run the import and the pure suites once for the group (one Godot at a time, RAM check). Fix compile/parse errors and suite failures that come from the COMBINATION (not ones a branch already had alone: check with git stash / the branch's own state if unsure, and list pre-existing failures as such). Commit the fixes as "Integration fix: ..." and push ${BR}.
Return what you merged, every resolution, the suite result line, and problems you could not fix.`, { label: `merge:${g.key}`, phase: 'Merge', schema: STEP_SCHEMA })
  steps.push({ group: g.key, r })
  prev = steps.map(s => `${s.group}: ${s.r ? s.r.summary.slice(0, 600) : 'FAILED'}`).join(' | ')
}
if (extras.length) {
  const r = await agent(`${COMMON}
Merge the extra branches the planner found: ${JSON.stringify(extras)} onto ${BR} in ${CL}, same policy. Previous steps: ${prev}. Import + pure suites, fix combination errors, commit, push.`, { label: 'merge:extra', phase: 'Merge', schema: STEP_SCHEMA })
  steps.push({ group: 'extra', r })
  prev = steps.map(s => `${s.group}: ${s.r ? s.r.summary.slice(0, 600) : 'FAILED'}`).join(' | ')
}

phase('Gate')
const gate = await agent(`${COMMON}
All merges are done on ${BR} (${prev}).
Run the FULL gate: every suite in tests/GATE.txt in chunks of at most 8 with sh tools/gate.sh, one chunk at a time (RAM check before each). For each failure decide: combination bug (fix it on ${BR}), or a failure the source branch already has alone (record it, do not paper over it). Never weaken or delete a test to pass. Re-run the failed chunks after fixes. Set tests/GATE.min to the unique ok count actually measured. Commit and push. Return per-chunk ok/fail counts, the total, fixes made and failures left.`, { label: 'gate', phase: 'Gate', schema: STEP_SCHEMA })

phase('Play')
const play = await agent(`${COMMON}
Gate result: ${gate ? gate.summary.slice(0, 1500) : 'gate agent failed'}
Now prove the features play TOGETHER in the real game on ${BR} (not only in unit suites):
1. Headless smoke runs (exit 0, no SCRIPT ERROR / push_error): the default duel (main scene) for 600 frames with --fixed-fps 30 --quit-after 600; every --trials <id> from data/creatures/encounters.json for 300 frames; the VFX lab probes and the knockback / sever / voxel-loss / runes / solid-matter probes or demo scenes that exist on the branch (find them in tests/ and the docs). Log each result.
2. Render ONE combined clip ${SH}/integration_play.mp4 (1600x900, H.264 yuv420p, 25-45 s, captioned) where the merged features meet in one scene, using the existing lab/demo scripts or a new tests/integration_show.gd probe: a wizard hit by a great earth/stone spell that pushes him (knockback), chips voxels at the impact (voxel loss) and leaves stone lodged in him (solid matter); a blade/ice cut that severs a limb; a rune (snare) triggered by a wizard stepping on it; one creature trial being hit by a spell. If a feature cannot be combined, show it separately and say why. Also make ${SH}/integration_sheet.png (a labelled frame grid of the clip). Wait for ffprobe to read the file before you finish.
3. Commit the new probe (if any) and push ${BR}.
Return: smoke results per run, what the clip shows with timestamps, every cross-feature bug seen (double push, chips missing on creatures, stone passing through, sever not firing, rune not pushing, errors), and problems.`, { label: 'play', phase: 'Play', schema: STEP_SCHEMA })

phase('Critic')
let critic = await agent(`${COMMON}
You are an INDEPENDENT critic of the integration branch ${BR}. Do not trust the summaries below; check the code, the diffs and the renders yourself. Do not commit.
Merge summaries: ${prev}
Gate: ${gate ? gate.summary.slice(0, 1500) : 'n/a'}
Play: ${play ? play.summary.slice(0, 2000) : 'n/a'}
Check:
(a) Every conflict resolution kept both intents: for each merged branch, diff origin/<branch> against ${BR} on the files that conflicted and look for lost hunks (a function, a rule, a tuning key, a test, a DESIGN section that vanished).
(b) Cross-feature behaviour on one hit: trace a HitEvent from a spell through SpellHits to the Fighter: is knockback applied once, are chips taken once, does sever still follow its two-stage / one-part-per-spell / traps-never-sever rules, does solid matter lodge instead of passing through, does a rune push by its own type, do creatures still take hits (creature_spells.gd) with the new keys.
(c) The renders ${SH}/integration_play.mp4 and integration_sheet.png: extract frames with ffmpeg and look at them. Does it actually show the features together? Any visual break (missing body parts, floating stones, z-fighting, black frames, wrong captions)?
(d) Gate floor and test integrity: no test weakened, GATE.min honest.
Return pass=true only if there is no blocker or major issue. Each issue: severity, area, the problem, concrete evidence (file:line, frame time, command output), the fix.`, { label: 'critic:r1', phase: 'Critic', schema: ISSUES_SCHEMA })

let round = 1
while (critic && !critic.pass && round <= 3) {
  phase('Fix')
  const todo = critic.issues.filter(i => i.severity !== 'minor')
  const fix = await agent(`${COMMON}
Fix round ${round} on ${BR}. Fix these blocker/major issues from the independent critic (fix the cause; do not weaken tests): ${JSON.stringify(todo)}
Minor ones if cheap: ${JSON.stringify(critic.issues.filter(i => i.severity === 'minor'))}
Re-run the affected gate chunks and the affected smoke runs; re-render ${SH}/integration_play.mp4 and integration_sheet.png if the visuals changed. Commit "Integration fix round ${round}: ..." and push. Report each issue as fixed / not fixed with evidence.`, { label: `fix:r${round}`, phase: 'Fix', schema: STEP_SCHEMA })
  critic = await agent(`${COMMON}
You are an INDEPENDENT re-checker of ${BR} after fix round ${round}. Do not commit. The issues were: ${JSON.stringify(todo)}. The fixer says: ${fix ? fix.summary.slice(0, 2000) : 'fixer failed'}.
Verify each claimed fix yourself (code, gate chunk runs, frames from ${SH}/integration_play.mp4), and look for regressions the fixes caused. Return pass=true only if no blocker or major issue remains.`, { label: `recheck:r${round}`, phase: 'Fix', schema: ISSUES_SCHEMA })
  round++
}

return { plan, steps, gate, play, critic, rounds: round - 1 }
