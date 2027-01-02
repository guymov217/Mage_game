export const meta = {
  name: 'ordan-third-join',
  description: 'Third join: the seven finished pieces into one game, checked and repaired; beside it the hunt for a rare engine crash and the slow cloth step',
  phases: [{ title: 'Join' }, { title: 'Crash' }, { title: 'Check' }, { title: 'Repair' }],
}
const S = '/tmp/claude-0/s/000975821764/scratchpad'
const OUT = S + '/out/join3'
const RULES = `
You work on "Ordan", a voxel wizard duel in Godot 4.7.2 (GDScript, Jolt, 120 Hz). Lead: Claude; owner: Guy. Guy's standing orders are in CLAUDE.md of /home/user/work/cont. Guy's newest words: "continue and send products", and on the spellbook "the most important part is the aesthetics, the fit to the character of the game, and how clear the spells are". His words on the rest before that: "build more things in parallel, by the plan", "yes, let it break a leg. Continue and send products", "throw them even harder into things", "some tombs with skeletons or bodies and some without", "the portal must look more impressive, and it must hurt".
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


const J = `Your worktree: /home/user/work/cont, branch integration/2026-12-30-cc (76a46cf0). Disk: about 5 GB free for everybody, keep nothing large.`
const C = `Your worktree: /home/user/work/stylec, branch game/engine-crash-2027-01-02 (made from game/whole-mover-2027-01-01, 06436830). Disk: about 5 GB free for everybody, keep nothing large.`

const joinTask = `${RULES}
${J}
THE THIRD JOIN, FIRST HALF. Seven pieces are finished, checked and repaired, each on its own branch in this same repository (local refs exist). Merge them one at a time with real merge commits, in this order, and after each one import, compile and run the suites that piece names in its docs/tech chapter plus the suites of the files you had to resolve by hand:
 1. game/growing-wizard-2027-01-01 (8165434f)
 2. game/whole-mover-2027-01-01 (06436830)
 3. game/lab-to-friends-2026-12-31 (2c59819a)
 4. game/spell-wave1a-2026-12-31 (51c9ae92)
 5. game/spell-wave1b-2026-12-31 (a4f42cb2)
 6. game/spell-wave1c-2026-12-31 (e72f3a73)
 7. game/bots-throw-2027-01-01 (c563c510)
An independent judge looks at the wave 1 films right now and a repair may add commits to 4, 5 and 6 later: they are merged in the second half, with the pieces still in work (cactus, ice, heave, get-up, the book). Do not merge those now and do not wait for them.
RULES OF THE JOIN: read both sides of every conflict and keep what both wanted; never take one side of a file blindly. tests/GATE.txt: both. tests/GATE.min: ours + theirs - base. ".uid" add/add: HEAD's. data/interactions.json, pairs.json, tuning.json by hand, and prove with a small script that every key of every parent is there. docs/handover/2027-01-01/STREAMS.md: every chapter stays. DuelArenas.VERSION and the duel protocol VERSION end above every parent's (the book's branch carries protocol 19, so end at 20 or higher). Crash wounds and hit chips were touched by several (integration's "one bill of wounds per throw", the mover's optional keys, the grower's size): all three must live together.
Then the lead's list (each a commit of its own):
 a. Sundial moves from scripts/duel/pairs/grown_body.gd (drawn only) onto the true growing wizard (scripts/ordan/growing_wizard.gd); grown_body.gd goes, with its suites moved over.
 b. test_glass_cut needs commit 7e440121 from game/base-red-2026-12-31: take it (cherry-pick).
 c. The sign for a man hitting masonry (class Stars in scripts/duel/party_throw.gd: violet ball, yellow and purple crosses) was understood by none of four viewers. Make it what every cartoon does: three to five small plain yellow five-pointed stars circling his head for about 0.8 s, big enough to read at 8 m, lit and voxel-made like the rest, only when the head or the upper body hit; otherwise nothing. Show it in one film of two or three throws: ${OUT}/stars.mp4 (1280x720, with sound).
 d. Broken ice in its new look seen once in the dark library (one picture, ${OUT}/ice_library.png).
 e. test_duel_bot run again on the joined tree; if red, find why and mend.
 f. Balance of the glass boots, measured in a run of bot matches with and without (numbers in the report); over 55 percent wins: weaken them.
 g. Face prints in the market bell became rarer with the lighter grip (5 of 16, 10 of 16 before). It is one of the best jokes of the game: bring it back to about 9 of 16 without more wounds.
Old red tests known before the join are not yours: name them, do not hide them. No full gate now. Write the chapter "join3, first half" in docs/handover/2027-01-01/STREAMS.md and commit. Run ${S}/imp.sh after merges that bring new files.`

const crashTask = `${RULES}
${C}
TWO PIECES OF HARD GROUND, one after the other.
1. A RARE NATIVE CRASH. test_pairs_lane_spinner.test_in_every_hall sometimes dies while going through the eight halls in one process: signal 11, a corrupted heap, or a hang; once in a memory-checked run it died on a worker thread with no script in the trace. test_duel_full_replay once died the same way at its start on game/growing-wizard-2027-01-01, its log showed a call from a wrong thread before any test began. test_pairs_lens_parade hung once on game/spell-wave1b-2026-12-31. A player meets this as the game vanishing between two rounds, so it matters more than any spell. Find out: is it one cause? What runs on worker threads in this game (map building, chunk meshing, WorkerThreadPool tasks, threaded loading, our native extension, physics on a thread) and who frees a node, mesh, body or RID while a task still holds it, above all when a hall is torn down and the next one is built? Read first, then make it likely: a small loop that builds and tears down halls as fast as it can, with and without each suspect, under gdb (and with MALLOC_PERTURB_ and MALLOC_CHECK_ or valgrind only if short). Use your turns in the queue well: several short loops in one turn. Mend the cause, not the symptom (wait for tasks before freeing, copy data into the task, call_deferred to the main thread). Prove it: the loop that failed n times in N before passes at least 3N times after. If you cannot make it fail in a fair number of tries, say so plainly, list every unsafe hand-over you found and mended by reading, and leave the loop as a tool under tools/ or tests/ for the full gate.
2. THE SLOW CLOTH STEP. test_cloth_budget has been red for long: a blow's cloth step has a median of about 3100 to 3500 us on this machine against a budget of 300. A player feels that as a hitch at each hit. Profile what the time goes to, make it really faster without any visible change in the cloth (pictures before and after, and the cloth suites test_cloth_* green, determinism above all: host and guest and replay must agree), by doing less, sharing, spreading over frames in a deterministic way, or moving the hot loop into the native extension where one exists already. The budget number itself is changed only if you prove that it was never meant for this kind of machine, and then the lead must be told.
Chapter: docs/tech/engine_crash.md. Commit each piece when it is proven.`

const fixText = (who, r, c) => `${RULES}
${who}
An independent checker looked at the finished piece. Repair every must_fix and should_fix, or prove the checker wrong with a measurement; then run the suites that touch your repairs, commit, and report.
WHAT WAS REPORTED: ${JSON.stringify(r).slice(0, 9000)}
WHAT THE CHECKER FOUND: ${JSON.stringify(c).slice(0, 14000)}`

const needs = c => c && c.problems.some(p => p.severity !== 'note')

const line = async (key, phaseName, where, task, doubt) => {
  const built = await agent(task, { label: key + ':build', phase: phaseName, schema: REPORT })
  if (!built) return { key, built }
  const check = await agent(`${RULES}
${where}
You are an INDEPENDENT CHECKER. Change no game code and commit nothing; your probes live in ${S}/check_${key}/ and are deleted at the end. Do not trust the report, try to refute it. ${doubt}
Name only what you have evidence for; must_fix is what a player would notice or what is wrong, should_fix what weakens the piece.
THE REPORT: ${JSON.stringify(built).slice(0, 12000)}`, { label: key + ':check', phase: 'Check', schema: CHECK })
  if (!needs(check)) return { key, built, check }
  const repaired = await agent(fixText(where, built, check), { label: key + ':repair', phase: 'Repair', schema: REPORT })
  return { key, built, check, repaired }
}

return await parallel([
  () => line('join3', 'Join', J, joinTask, `Compare every file changed on both sides with all its parents and name behaviour that vanished or came in twice (a script over the functions and JSON keys first, then by reading). Play in ONE process, by bots, one short full match on each of the seven social maps with every merged spell cast at least once, throws into the special object, a giant thrown, a table moved by the mover and broken, rounds ended in the middle of each: no script errors, nobody without control over 3.5 s, nobody left large or small, furniture where it belongs in the next round. Host and guest agree on sizes, tables and new spells. An ordinary ranked duel without new spells is unchanged against 76a46cf0 by trace for one seed, except where a branch says so. Look at stars.mp4 on mute and say what you understood.`),
  () => line('crash', 'Crash', C, crashTask, `Is the named cause really the cause? Put the old lines back in a copy and run the same loop: does it fail as often as claimed? Look for the same kind of hand-over elsewhere in the code that was not mended. Is the cloth the same to the eye and to the bit where it must be (host, guest, replay), and is the time really saved and not moved to a worse place? Measure one step of a hard blow, the worst one and not only the median.`),
])
