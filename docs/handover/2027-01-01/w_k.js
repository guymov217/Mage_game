export const meta = {
  name: 'ordan-spell-wave-2',
  description: 'Spell wave 2: 23 pairs rebuilt by three teams from finished designs, each with a film, each judged by an independent mute judge and repaired',
  phases: [{ title: 'Build' }, { title: 'Judge' }, { title: 'Repair' }],
}
const S = '/tmp/claude-0/s/000975821764/scratchpad'
const OUT = S + '/out/wave2'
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



const TEAMS = {
  a: { tree: 'friends', pairs: 'metal+space, blood+levitation, nature+space, levitation+life, blades+levitation, time+levitation, life+space, beasts+levitation' },
  b: { tree: 'basered', pairs: 'ice+nature, water+levitation, illusion+levitation, levitation+size, size+arcane, life+size, size+alchemy, fire+ice' },
  c: { tree: 'air', pairs: 'blood+psychic, alchemy+air, nature+levitation, lightning+levitation, nature+air, blades+animation, life+levitation' },
}
const where = k => `Your worktree: /home/user/work/${TEAMS[k].tree}, branch game/spell-wave2${k}-2027-01-02 (made from the third join, d8e59035: growing wizard, whole mover, friends' rooms and wave 1 are all in it; its last mending still goes on in /home/user/work/cont). Run "bash ${S}/imp.sh /home/user/work/${TEAMS[k].tree}" first. Disk: about 5 GB free for everybody.`
const LAW = `
GUY'S ORDER FOR THESE SPELLS: "As you are making very impressive spells now, from the last videos, that is how I want you to go at the rest of the spells that must be sharpened or rebuilt." Spells may be impressive, funny or entertaining, or a mix; an impressive one is never turned into slapstick. Every one has a reason to be used.
READ FIRST: ${S}/spec/bar.md (the bar, the ready blocks, and what the independent judge of wave 1 taught us), docs/tech/growing_wizard.md, docs/tech/whole_mover.md, docs/tech/friends_magic.md, and the wave 1 scripts named in bar.md. Your designs, one JSON line each, finished and criticised on paper: ${S}/spec/w2a.jsonl and w2b.jsonl (fields moment, what_is_there, change, counter, both_sides, forms, reuse, new_code, files, sound, bot, tests, film, risk). Follow the design; where the engine refuses it, keep its MOMENT and find another way, and say so.
LAWS OF THE GAME: bodies are never hollow and wizards never blocky; voxels are lost at the point of impact; knockback follows power; a raised Ward holds everything unless the design says otherwise; a dash, a shot or a step is an answer to every spell, and the foe sees from the thing itself what to do at least 0.4 s before it costs him; nobody is without control longer than 3.4 s from one cast, and no single cast kills a healthy man (try at least 17 casts with new seeds and places); nobody simply appears elsewhere; the man struck REACTS with hands, head and feet; air and telekinesis never look alike; no magic items, no killcam, no writing in the world; matter is lit by the hall, no neon, no dashed outlines or rings of dots; people stand, lie and ride ON things, never inside them. Size changes only through scripts/ordan/growing_wizard.gd, whole furniture only through scripts/duel/pairs/whole_mover.gd. If a place is not free: the other side, a higher place, then a small visible fizzle.
WHERE THEY RUN: School Lab, friends' rooms and bots, as the pairs already joined; ranked, exams, cup and campaign stay closed until Guy says yes. Host and guest must see the same thing: use the way friends' rooms carry the pairs already there, and prove it with the two-instance probe for your two riskiest pairs and by passing the data through in one process for the rest. All forms of a pair do something of the same idea, and none is a tinted copy.
WORK IN THIS ORDER: one pair after the other, each finished WHOLE before the next: code, its suite test_pairs_<name>, a look at it in stills at 6 a second, commit. Begin with the one that will make people laugh or gasp most. Six wholly good pairs are worth more than eight half ones; name what is left. Names and the one short line of description go through the translation files in all 16 languages (no Hebrew in the game).`

const build = k => `${RULES}
${where(k)}
${LAW}
YOUR PAIRS: ${TEAMS[k].pairs}.
FILM: ${OUT}/team_${k}.mp4, each pair 3 to 6 s with its English name, 1280x720, 24 fps, game sound. Another hall for each pair, bright ones above all; no prop or lamp that the film brought; camera near enough that the victim's face, hands and feet are seen; each piece ends on a consequence; nobody covers the victim. Look at it yourself as a stranger on mute, throw out what you would not show a friend, and film that piece again. Chapter: docs/tech/spell_wave2${k}.md. Commit everything.`

const judge = (k, r) => `${RULES}
You are the INDEPENDENT JUDGE of spell team ${k} (worktree /home/user/work/${TEAMS[k].tree}). Change nothing there and commit nothing.
(1) Before you read any design or report: watch ${OUT}/team_${k}.mp4 in dense sheets, as a stranger on mute. For every pair write what you understood, whether it is impressive, funny or entertaining, whether the struck man reacts, and name each ugly frame, hollow body, body inside solid matter, empty second, or pair that looks like another.
(2) Then read ${S}/spec/bar.md and the designs (${S}/spec/w2a.jsonl, w2b.jsonl) and say for each pair how far the film keeps its moment.
(3) In a copy under ${S}/recheck_w2${k} (deleted at the end) cast each pair in all its forms with new seeds and places in several halls, with and without a raised Ward, on a foe who stands, walks, dashes: deaths from one cast, time without control (limit 3.4 s), voxels at the point of impact, nothing that does nothing, nobody left large, small, stuck or held after it, halls cleaned for the next round, host and guest alike. Say how many casts.
Put the pair's name at the start of every "what". must_fix is what a player would notice or what breaks a law, should_fix what weakens the piece. Say also which pairs are excellent (as a note), so that nobody spoils them.
THE TEAM'S REPORT (read it after step 1): ${JSON.stringify(r).slice(0, 9000)}`

return await parallel(Object.keys(TEAMS).map(k => async () => {
  const built = await agent(build(k), { label: 'wave2' + k + ':build', phase: 'Build', schema: REPORT })
  if (!built) return { k, built }
  const check = await agent(judge(k, built), { label: 'wave2' + k + ':judge', phase: 'Judge', schema: CHECK })
  if (!check || !check.problems.some(p => p.severity !== 'note')) return { k, built, check }
  const repaired = await agent(`${RULES}
${where(k)}
${LAW}
YOUR PAIRS: ${TEAMS[k].pairs}. An independent judge looked at the finished piece. Repair every must_fix and should_fix or prove the judge wrong with a measurement; leave alone what was praised; film again only the pieces that changed for the eye and join them into ${OUT}/team_${k}.mp4; run the suites you touched, commit, report.
WHAT WAS REPORTED: ${JSON.stringify(built).slice(0, 8000)}
WHAT THE JUDGE FOUND: ${JSON.stringify(check).slice(0, 16000)}`, { label: 'wave2' + k + ':repair', phase: 'Repair', schema: REPORT })
  return { k, built, check, repaired }
}))
