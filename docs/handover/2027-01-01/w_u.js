export const meta = {
  name: 'ordan-get-up',
  description: 'A felled wizard gets up like a person instead of floating face down: drawing and critic first, then built, filmed, checked, repaired',
  phases: [{ title: 'Draw' }, { title: 'Build' }, { title: 'Check' }, { title: 'Repair' }],
}
const S = '/tmp/claude-0/s/000975821764/scratchpad'
const OUT = S + '/out/getup'
const RULES = `
You work on "Ordan", a voxel wizard duel in Godot 4.7.2 (GDScript, Jolt, 120 Hz). Lead: Claude; owner: Guy. Guy's standing orders are in CLAUDE.md of /home/user/work/cont. Guy's newest words: "excellent, keep going and send products", and on the books "the symbols are completely clear, but the style does not fit the style of the game at all; run several rounds of improvements with agents who criticise your work". His words on the rest before that: "build more things in parallel, by the plan", "yes, let it break a leg. Continue and send products", "throw them even harder into things", "some tombs with skeletons or bodies and some without", "the portal must look more impressive, and it must hurt".
Machine: 4 cores shared with about seven other agents, about 5 GB of disk. EVERY engine run goes through the queue: "bash ${S}/slot.sh <command>"; the queue is the bottleneck, so run what you need and not more, and put several suites of yours into one turn. Scene suites: "bash ${S}/t2.sh <tag> test_a test_b" from the worktree (logs in ${S}/t2-<tag>/). Pure suites only with "godot --headless --path . -s tests/run_suites.gd". Import: "bash ${S}/imp.sh <worktree>". Godot: /opt/godot/Godot_v4.7.2-stable_linux.x86_64. Foreground commands under ten minutes; start long ones in the background and wait for them. Films: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 WxHx24" <godot> --path . --resolution WxH --fixed-fps 24 --quit-after N --write-movie x.avi -- --probe <name>, then ffmpeg libx264 crf 21 yuv420p with sound; delete AVIs, raw frames and your own copies as soon as you are done. Look at your own pictures in dense sheets before you call anything good.
${S}/lead_notes.txt is how the lead reaches you: read its last 60 lines at the start and its end now and then.
Never bare "git stash". Do not push, do not touch other worktrees, stop only processes you started, delete only what you made. Do not commit docs/handover import litter (ordered_pairs.*); DO commit the .uid files of new scripts. No model names in the repository. End commit messages with:
Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01L62WZU55ki5hLCGynBFgUN
Report plainly what was measured and what was not; a failing test is reported as failing. Commit in small finished steps, so that a cut costs little.`
const REPORT = { type: 'object', required: ['summary', 'tests', 'open', 'files'], properties: {
  summary: { type: 'string' }, tests: { type: 'array', items: { type: 'string' } }, open: { type: 'array', items: { type: 'string' } }, files: { type: 'array', items: { type: 'string' } } } }
const CHECK = { type: 'object', required: ['problems'], properties: { problems: { type: 'array', items: { type: 'object', required: ['severity', 'what', 'evidence'], properties: {
  severity: { type: 'string', enum: ['must_fix', 'should_fix', 'note'] }, what: { type: 'string' }, evidence: { type: 'string' } } } } } }

const T = `Your worktree: /home/user/work/check, branch game/get-up-2027-01-02 (made from the joined game, integration/2026-12-30-cc; run "bash ${S}/imp.sh /home/user/work/check" first). Disk: about 4.5 GB free for everybody, keep nothing large.`
const WHY = `
WHY: every film of the game has the same ugly second in it. A man who was thrown gets up by floating: 0.8 s face down at hip height, legs unseen, two empty sleeve mouths toward the lens, his shadow far below him, then he tilts upright like a plank (scripts/fighter/fighter.gd, state "rising", rise_t, about lines 4931 to 5068; also _ground_ride, _leg_end, the air body AirBody and BrokenLeg, who each have a say). Look at it yourself first: ${S}/out/mover/spinner.mp4 at 3.6 to 4.4 s, ${S}/out/wave1/team_b.mp4, ${S}/out/heave/*.mp4. Guy judges films; he refuses stiffness, floating and hollow clothes, and loves physical, silly, human moments.
WANTED: he gets up like a person. From his face: hands under the chest, push, one knee under him, the foot planted, the hand on the knee, up, a small stagger, the hat straightened if he has it. From his back: roll to the side over an elbow, then the same. From sitting against a thing: a hand on the thing. With one arm gone, one leg gone or broken: his own honest and funny way, and never a way that needs the missing limb. Something of him touches the floor the whole time and carries him (hand, knee, foot), the robe hangs from him, boots and hands are seen. The first thing a viewer sees must be a man and not a robe.
LIMITS: the time on the floor and the time until he can act stay as they are (nobody without control over 3.4 s, ordinary rises as short as now, so the motion must read in about 0.7 to 0.9 s: find the two or three poses that carry it); who is pushed while rising falls again physically; the same duel gives the same result on host and guest; ranked rules, hit shapes, damage and balance unchanged (say so with numbers; if the body lies elsewhere during the rise than today, measure what that does to shots that hit a rising man); also bots and creatures' victims, the academy's people only if they use the same code. Put the new piece in its own file (scripts/fighter/get_up.gd or beside AirBody, by the repository's habits) with few lines in fighter.gd, because the branches game/growing-wizard-2027-01-01 and game/heave-2027-01-01 change fighter.gd too and all are joined soon.`
const VERDICT = { type: 'object', required: ['good', 'remarks'], properties: { good: { type: 'boolean' }, remarks: { type: 'array', items: { type: 'string' } } } }

phase('Draw')
const draw = (extra, label) => agent(`${RULES}
${T}
${WHY}
THIS STEP: one drawing only, no finished code. Make ${OUT}/drawing.png (about 1920x1080 or taller, sharp): strips of real game frames of our own wizard, posed with a throwaway probe in the real engine in a lit hall, large enough that hands, knees and boots are seen. Row 1: how it is now (honest). Row 2: from his face. Row 3: from his back. Row 4: with one leg that will not carry him, the funny one. Under each picture a time in seconds. Short English words only, in the game's own lettering, nothing else on it. Also write ${OUT}/plan.md: which joint does what when, what carries him at each moment, where in the code it goes, what may break. ${extra}`, { label, phase: 'Draw', schema: REPORT })
let drawn = await draw('', 'getup:draw')
if (!drawn) return null
for (let i = 1; i <= 2; i++) {
  const v = await agent(`${RULES}
You are a strict animator and a stranger to this project. Look at ${OUT}/drawing.png (and its parts enlarged) and read ${OUT}/plan.md. Change nothing. Would a viewer on mute say "a man gets up" at each row but the first? Is he carried by something on the floor in each picture, is his weight above what carries him, are hands, knees and boots seen, does anything float, bend the wrong way, go through the floor or look hollow? Is the one-legged row funny without being cruel? Does the plan reach those poses with the game's own joints within its time? good=true only if you would show it to the owner as it is.`, { label: `getup:critic${i}`, phase: 'Draw', schema: VERDICT })
  if (!v || v.good) break
  drawn = (await draw(`A strict animator refused the last version; mend what is right in this: ${JSON.stringify(v.remarks)}`, `getup:draw${i + 1}`)) || drawn
}
phase('Build')
const built = await agent(`${RULES}
${T}
${WHY}
The drawing and plan are ready: ${OUT}/drawing.png, ${OUT}/plan.md. BUILD IT, to that drawing. Tests in the gate (what carries him at every step; nothing under the floor; no joint torn; time to act not longer than before, over at least 60 throws in the seven social maps; pushed while rising; each missing or broken limb; host and guest equal; the same seed twice equal). Run the suites that touch standing, falling, air body, broken leg, knockback, party throws, freefall, duel pose and the ward. Film ${OUT}/get_up.mp4 (1280x720, 24 fps, 10 to 15 s, game sound, ordinary game camera distance and then once near): four rises after real throws, in two lit halls, each a different one. Look at it at six frames a second as a stranger before you call it good. Write docs/tech/get_up.md. Commit.
DRAWING'S REPORT: ${JSON.stringify(drawn)}`, { label: 'getup:build', phase: 'Build', schema: REPORT })
if (!built) return { drawn }
const check = await agent(`${RULES}
${WHY}
Worktree /home/user/work/check, branch game/get-up-2027-01-02. You are the independent checker: try to refute this report on your own copy under ${S}/recheck_getup (delete it at the end; change nothing in the worktree). New seeds, slopes, steps, edges, water, lying on furniture, under furniture, two men on one heap, every missing limb, a robe mostly torn off, pushed while rising, the round ending while rising; time to act and hits on a rising man compared with the base. Watch the film in dense sheets, on mute, as Guy would. Name every ugly frame.
REPORT: ${JSON.stringify(built)}`, { label: 'getup:check', phase: 'Check', schema: CHECK })
const wrong = check ? check.problems.filter(p => p.severity !== 'note') : []
const repair = wrong.length ? await agent(`${RULES}
${T}
${WHY}
An independent checker found problems. Verify each, repair what is right, must_fix first, run the touched suites, film again if what is seen changed, commit.
PROBLEMS: ${JSON.stringify(wrong)}
REPORT SO FAR: ${JSON.stringify(built)}`, { label: 'getup:repair', phase: 'Repair', schema: REPORT }) : null
return { drawn, built, check, repair }
