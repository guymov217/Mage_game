export const meta = {
  name: 'ordan-wounds-and-cloth',
  description: 'Every kind of blow leaves its own wound and its own tear in the clothes (Guy): look at today, plan with drawing and critic, two build teams, one film, mute judge, repair; the cost of a blow taken down first',
  phases: [{ title: 'Look' }, { title: 'Plan' }, { title: 'Build' }, { title: 'Join' }, { title: 'Judge' }, { title: 'Repair' }],
}
const S = '/tmp/claude-0/s/000975821764/scratchpad'
const OUT = S + '/out/wounds'
const RULES = `
You work on "Ordan", a voxel wizard duel in Godot 4.7.2 (GDScript, Jolt, 120 Hz). Lead: Claude; owner: Guy. Guy's standing orders are in CLAUDE.md of /home/user/work/cont. Guy's newest words (2 Jan): "and improve the damage, the hit and the tearing of the clothes from different blows". On the spellbook "the most important part is the aesthetics, the fit to the character of the game, and how clear the spells are". His words on the rest before that: "build more things in parallel, by the plan", "yes, let it break a leg. Continue and send products", "throw them even harder into things", "some tombs with skeletons or bodies and some without", "the portal must look more impressive, and it must hurt".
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




const CLOTH = '/home/user/work/booksk', FLESH = '/home/user/work/portal'
const LAW = `
THE ORDER: every kind of blow is told by what it leaves behind: on the clothes, on the body, in the moment of the hit, and in how the man takes it. A stranger on mute who sees only the man AFTER the blow says "a blade", "fire", "he was thrown into a wall", "ice", "lightning", "acid", "gravel".
SOURCE OF TRUTH: docs/DESIGN.md "### הגוף והבגדים" (the table of damage kinds against tight cloth, loose cloth, hat, boots; fire, water, ice, flaps, falling pieces), the wound chapters near it, docs/tech/clothes.md, docs/tech/knockback.md, docs/tech/spell_physics.md. CODE: Fighter.apply_hit, scripts/body/cloth_*.gd, scripts/fighter/hit_chips.gd, fine_body.gd, scripts/spells/spell_hits.gd, scripts/spells/crash_wounds.gd, scripts/fighter/fire.gd, shaders/voxel_body.gdshader, tuning keys cloth.*, chip.*, knockback.crash.
LAWS: voxels go at the very point of impact, by the power of the blow; cloth gives first and wider than the wound, linen shows under the robe, then skin, fat, flesh, bone: never hollow, never blocky steps, never neon; torn cloth is not read as a wound and a wound is never hidden under whole cloth; loose pieces really fall and lie down, nothing hangs in the air without support longer than 1 s; frayed edges are soft lines of small voxels; blood belongs to flesh only, in small amounts that fit this game's look: painted voxels, funny and physical, not a horror film. A face stays a face: eyes, nose and beard stay after a blow that does not take the head off. Who wins does not change: damage, mana, severing rules and the outcome of a fight stay as they are, to the same numbers; only what is seen, heard and how the cloth and the voxels give. Host, guest and replay show the same wound (seeded by the blow, no global randf). Every look works on all robes and colours of the wardrobe and on a wizard grown large or small. Cost: a blow may not cost more than it does now after the cost piece; loose bits are capped and sleep.
Another team (getting up from the floor, worktree check) works in fighter.gd round _leg_end and the trunk servo; the third join mends pieces hanging in the air and the torn face after a wall throw in /home/user/work/cont (read lead_notes: stars.mp4). Do not solve those twice: merge their commits when they stand.`

phase('Look')
const both = await parallel([
  () => agent(`${RULES}
${LAW}
Your worktree: ${CLOTH}, branch game/wounds-and-cloth-2027-01-02 (third join so far plus the engine crash repair). Run "bash ${S}/imp.sh ${CLOTH}" first.
LOOK AT TODAY, change no game code. Build one probe (scripts or tests, as the project does for films; it stays in the repository and serves the later films too) that puts a healthy wizard in bright light and gives him REAL blows through the real way of the game: blade cut (light, heavy, across a sleeve, skirt, hat), pierce (ice shard, thorn), blunt (stone fist, Arcane, falling column), crash into wall, table and glass, gravel, scrape along the floor, air gust, fire, magma, lightning, frost then blow, water, acid, psychic and blood if they wound. Each light and heavy. Take the moment of the hit, 0.3 s later and 2 s later, close enough to see the weave, and from duelling distance (8 to 12 m).
Then judge as a stranger: a table by kind: what the design promises, what is really seen, from near and from 10 m, which two kinds look the same, what is ugly (holes that look like pixels missing, hard steps, flat red, wood coloured splinters in flesh, hanging pieces, cloth that stays whole over a wound), what the hit itself lacks (give, ripple of the cloth, burst of the right matter, sound, the man's own reaction), and what is already good and must stay. Find the cause of each fault in the code with file and line. Sheets: ${OUT}/today_near.jpg, ${OUT}/today_far.jpg (no more than about 2000 px wide each, labelled in English). Commit the probe; report with the ten most valuable improvements in order.`, { label: 'wounds:look', phase: 'Look', schema: REPORT }),
  () => agent(`${RULES}
${LAW}
Your worktree: ${FLESH}, branch game/blow-cost-2027-01-02 (third join so far plus the engine crash repair, whose tools/profile work and docs/tech/engine_crash.md describe the measurement). Run "bash ${S}/imp.sh ${FLESH}" first.
ONE PIECE, soon done: a wounding blow costs 6 to 46 ms in Fighter.apply_hit; 68 percent of it is the block under "if not remove.is_empty():" (voxels out, the falling piece, the search for what came loose), 10 percent HitChips._take, 8 percent cloth. A frame has 16 ms. Measure first by parts, then take the cost down without changing anything that is seen or decided: the same wounds to the voxel, same severed parts, same numbers, same replay hash (compare 60 or more seeded blows before and after). Ways: narrow the search to the neighbourhood of what went, caches, no second walk over the whole body, work that is only for the eye carried into the next frames under a budget. Aim: median under 4 ms, worst under 12 ms on this machine. Suites: voxel loss, sever, cloth, full_replay, duel_match. Chapter docs/tech/blow_cost.md. Commit, report numbers before and after.`, { label: 'wounds:cost', phase: 'Look', schema: REPORT }),
])
const look = both[0], cost = both[1]

phase('Plan')
const plan = await agent(`${RULES}
${LAW}
You are the DESIGNER. Worktree for reading and for the drawing: ${CLOTH}. Another agent filmed today's blows: ${OUT}/today_near.jpg, today_far.jpg and this report: ${JSON.stringify(look).slice(0, 12000)}
Write docs/tech/wounds_and_tears.md: for every kind of blow (light, heavy) exactly what the cloth does (shape of the opening, edge, what hangs, what falls, colour), what the body does (shape of the crater or cut, depth, colours inside, what flies), the 0.3 s of the hit (cloth rippling away from the point, a slit that opens, burst of cloth shreds or splinters or sparks, hit sound of the right matter from what exists), how the man takes it (hand to the place, looks at the hole in his robe, pulls up what hangs: small, physical, sometimes funny, never longer out of control), and what remains for the rest of the round. Also how several blows add up to a ragged man at the end of the fight whom one can read like a diary. Give room to the funny: a robe cut off at the knees, trousers of linen, a hat with a hole through which hair looks out, a belt that gives way; decent always, nobody is naked. Each kind unmistakable from 10 m by shape first, colour second.
Split the work so that two teams never write the same functions: CLOTH team (cloth_*.gd, hat, boots, cloth in the shader, falling cloth) and FLESH team (hit_chips, fine_body wounds, spell_hits, crash_wounds, fire on skin, what flies, reaction of the man). Name the contract between them, files, functions, tuning keys, tests, and the order by value.
Then ONE drawing for Guy: ${OUT}/drawing.png (1920 wide, English labels, large and clear): eight kinds of blow, each with today on the left and your aim on the right, made from real game pictures with the aim painted or mocked up in voxels in the engine, same light, same man. Look at it yourself at half size. Commit the chapter (not the picture).`, { label: 'wounds:plan', phase: 'Plan', schema: REPORT })
const critic = await agent(`${RULES}
${LAW}
You are an INDEPENDENT CRITIC; you change only docs/tech/wounds_and_tears.md by a chapter "What the critic ordered". Look first at ${OUT}/drawing.png and the sheets today_near.jpg, today_far.jpg with the labels covered in your mind: can you tell the eight kinds apart, from near and at a quarter of the size? Does it look like THIS game (soft fine voxels, lamp light, wool), is it impressive or funny, is it grim anywhere? Then read the chapter in ${CLOTH}/docs/tech/wounds_and_tears.md and check it against the code: what will not work, what is missing (wet, frozen and burning cloth, grown wizards, dark robes where a black scorch is not seen, bots, creatures that are hit by the same spells, guest and replay, cost), what the two teams will both touch. Cut what is not worth it. Commit.
REPORT OF THE DESIGNER: ${JSON.stringify(plan).slice(0, 7000)}`, { label: 'wounds:critic', phase: 'Plan', schema: CHECK })

phase('Build')
const brief = `THE PLAN: docs/tech/wounds_and_tears.md on branch game/wounds-and-cloth-2027-01-02, with the critic's orders in it. CRITIC: ${JSON.stringify(critic).slice(0, 9000)}
Work in order of value, each kind of blow finished whole (code, test, looked at near and from 10 m in two robes, light and dark) and committed before the next. Use the probe of the first agent for the pictures. An honest "this kind is still weak" is worth more than a claim.`
const built = await parallel([
  () => agent(`${RULES}
${LAW}
You are the CLOTH team. Worktree ${CLOTH}, branch game/wounds-and-cloth-2027-01-02; merge game/blow-cost-2027-01-02 first. ${brief}
Suites: all cloth ones, clothes, wardrobe, book in the hand, test_cloth_budget. Sheets before and after: ${OUT}/cloth_kinds.jpg.`, { label: 'wounds:cloth', phase: 'Build', schema: REPORT }),
  () => agent(`${RULES}
${LAW}
You are the FLESH AND BLOW team. Worktree ${FLESH}: make branch game/wounds-flesh-2027-01-02 from game/blow-cost-2027-01-02 and merge game/wounds-and-cloth-2027-01-02 as it stands now (plan and probe). ${brief}
Suites: voxel loss, sever, crash_wounds, knockback, spell_hits, fire, full_replay, duel_match, party_smash. Sheets before and after: ${OUT}/flesh_kinds.jpg.
THE COST PIECE BEFORE YOU: ${JSON.stringify(cost).slice(0, 3000)}`, { label: 'wounds:flesh', phase: 'Build', schema: REPORT }),
])

phase('Join')
const joined = await agent(`${RULES}
${LAW}
JOIN AND FILM. Worktree ${CLOTH}, branch game/wounds-and-cloth-2027-01-02: merge game/wounds-flesh-2027-01-02 into it. See that cloth and wound sit together at every kind of blow (the opening wider than the wound, linen round it, pieces falling), mend what only shows together, run the suites of both teams and the cost measurement again.
FILM ${OUT}/wounds.mp4, 1280x720, 24 fps, game sound, 40 to 60 s: real duels between two wizards in bright halls, ten kinds of blow, each 3 to 5 s with a small English name of the kind: blow in full, then the camera goes near enough to see cloth, wound, hand and face. Last, one man after a whole fight, slowly seen from head to foot, his robe telling every blow. No film lamp, no props of the film. Look at it as a stranger on mute, film the weak pieces again. Also ${OUT}/before_after.jpg (eight kinds, before and after, same light).
REPORTS: ${JSON.stringify(built).slice(0, 14000)}`, { label: 'wounds:join', phase: 'Join', schema: REPORT })

phase('Judge')
const check = await agent(`${RULES}
${LAW}
You are the INDEPENDENT JUDGE. Change nothing, commit nothing. (1) Before reading any report: watch ${OUT}/wounds.mp4 in dense sheets with the names covered and write for each piece which kind of blow it was, by the cloth and wound alone; then compare. Name every ugly, grim, blocky, hollow or hanging thing, and what is excellent. (2) In a copy ${S}/recheck_wounds (deleted at the end) give at least 120 seeded blows of all kinds in new halls, on other robes, on a large and a small man, on a wet, frozen and burning one, and on two creatures: same outcome of the fight as before the branch (damage, severing, who wins), host and guest the same wound, a voxel always lost at the point of impact of a harmful blow, pieces at rest after 3 s, the cost in ms, no errors in the log. Say how many. must_fix is what a player would notice or breaks a law.
REPORTS: ${JSON.stringify(joined).slice(0, 9000)}`, { label: 'wounds:judge', phase: 'Judge', schema: CHECK })
if (!check || !check.problems.some(p => p.severity !== 'note')) return { look, cost, plan, critic, built, joined, check }

phase('Repair')
const repaired = await agent(`${RULES}
${LAW}
Worktree ${CLOTH}, branch game/wounds-and-cloth-2027-01-02. An independent judge looked at the finished piece. Repair every must_fix and should_fix or prove the judge wrong with a measurement; leave what was praised; film again what changed for the eye and join it into ${OUT}/wounds.mp4; run the suites you touched; commit; report.
REPORT: ${JSON.stringify(joined).slice(0, 7000)}
JUDGE: ${JSON.stringify(check).slice(0, 16000)}`, { label: 'wounds:repair', phase: 'Repair', schema: REPORT })
return { look, cost, plan, critic, built, joined, check, repaired }
