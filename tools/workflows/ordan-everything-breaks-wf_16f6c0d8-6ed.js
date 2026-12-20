export const meta = {
  name: 'ordan-everything-breaks',
  description: 'Guy: everything in a map breaks. Design and build the destruction system for structure (masonry walls, columns, arches, stairs, statues, fountains, floor craters, the academy ward bound, cross-piece support, sleeping cost) in a destruction test room; verify, effects critic, fix',
  phases: [
    { title: 'Design', detail: 'tech spec + cost measurement' },
    { title: 'Build', detail: 'system, art, tests, test room, videos' },
    { title: 'Verify', detail: 'independent code/test/perf check + effects critic' },
    { title: 'Fix', detail: 'fix and re-judge, up to 2 rounds' },
  ],
}

const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const WT = '/home/user/work/breaks'
const BR = 'maps/everything-breaks'
const COMMON = `
CONTEXT (Ordan, Godot 4.7.2 GDScript, Jolt 120 Hz; repo https://github.com/guymov217/Mage_game, main checkout /home/user/mage_game is READ-ONLY for you).
Guy's new standing order (read it in /home/user/mage_game/CLAUDE.md "EVERYTHING IN A MAP BREAKS" and docs/DESIGN.md section "החלטות על פיזיקה והרס" plus "כללי בניית מפות ל-PvP", commit 6ab56e3 on main):
everything in a map breaks. Props/furniture are Breakables; walls, columns, arches, stairs, balustrades, statues and fountains are built of masonry
pieces (each its own Breakable, chunked by material); unsupported pieces fall (a support graph ACROSS Breakables, not only inside one); outer walls
break onto more structure behind them; the arena bound is the academy's ward (transparent barrier that shimmers when approached or hit; spells stop
on it; never an invisible wall); the floor's top layer cracks into shallow craters over unbreakable bedrock (marked layers - ice, wooden bridge,
wooden gallery floor - break through); everything sleeps (StaticBody, zero solver cost) until hit; Breakable.CAP 220 pieces and debris
sleeping/merging hold; only gameplay-sized pieces are networked (doc's network holes table).
The existing class: scripts/game/breakable.gd (Breakable extends StaticBody3D; pieces from art/voxel/<model>_chunks.glb made by tools; in-prop
support by node names cNN_lLL_gG_nA-B-C). Phase-3 foundations live on branch phase3/foundations (/home/user/work/p3, HEAD a5921a1+):
toppling cover, Matter/Fire tick, spell hit path into bodies and Breakables, hit queue, stone/ice wall segments: BUILD ON THEM, do not duplicate.
Two map workflows are running in parallel and own these files - DO NOT EDIT them: scripts/ordan/courtyard.gd, scripts/ordan/maps/*,
docs/maps/*, tools/gen_ordan_art.py's existing courtyard/library models. Your work is a reusable system plus a separate DESTRUCTION TEST ROOM map;
converting the courtyard and the library comes in a later task after they merge (write the conversion plan for both in the spec).
Rules from CLAUDE.md that bite here: no magic numbers (data/tuning.json {value, doc|impl}); deterministic (seeded); bodies never hollow;
effects are first-class (dust, chips, collapse read against docs/style/effects_bar.md; sound: voxel style, many small tuned chunk clicks by
material per docs/style/sound_style.md if present on any branch, else use the existing break sounds and note it); no Hebrew in the game;
player-readable text translated to all 16 languages (probably none here).
Tools: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; logic suites: $G --headless --path . --script res://tests/run_suites.gd; physics gate
sh tools/gate.sh (~20+ min; you may run targeted test files); rendering: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 [--write-movie x.avi], then ffmpeg to H.264 mp4 (with audio: -c:a aac). The machine is loaded: keep renders short (<= 12 s) and low count.
Work tree: ${WT} on branch ${BR}. Commit with messages ending:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push the branch (git push -u origin ${BR}, retry network errors up to 4 times). No model names in the repo. Never touch main.`

const SPEC_SCHEMA = { type: 'object', properties: {
  spec_path: { type: 'string' }, summary: { type: 'string' },
  measured_costs: { type: 'string' }, risks: { type: 'array', items: { type: 'string' } } },
  required: ['spec_path', 'summary', 'measured_costs'] }
const BUILD_SCHEMA = { type: 'object', properties: {
  commits: { type: 'array', items: { type: 'string' } }, what_built: { type: 'string' },
  tests: { type: 'string' }, perf: { type: 'string' },
  deliverables: { type: 'array', items: { type: 'string' } }, open_issues: { type: 'array', items: { type: 'string' } } },
  required: ['commits', 'what_built', 'tests', 'deliverables'] }
const VERDICT_SCHEMA = { type: 'object', properties: {
  pass: { type: 'boolean' },
  findings: { type: 'array', items: { type: 'object', properties: {
    priority: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } },
    required: ['priority', 'problem', 'evidence', 'fix'] } },
  scores: { type: 'string' }, images: { type: 'array', items: { type: 'string' } } },
  required: ['pass', 'findings'] }

phase('Design')
const spec = await agent(`${COMMON}

YOUR JOB (design lead, do not build the system yet): set up the work tree, then write the technical spec.
1. git -C /home/user/work/p3 fetch is not needed; create the work tree: git clone /home/user/work/p3 ${WT} (or git worktree) and check out a new branch ${BR} from phase3/foundations HEAD; set the remote origin to https://github.com/guymov217/Mage_game.git (copy the p3 clone's origin URL/credentials config). Run the importer once ($G --headless --path . --import).
2. Read breakable.gd fully, the P3-1 foundations (topple, hit queue, spell_hits, matter, wall segments), Wrecksmith-derived physics bits, and the two map plans on their branches (read-only: /home/user/work/env docs/maps/courtyard_dressing.md, /home/user/work/library docs/maps/great_library.md) to know what must later be converted.
3. MEASURE before deciding (write a tiny headless probe under tools/, keep it): the physics tick cost (mean/p99 over 600 ticks) of N sleeping Breakables (N = 200, 800, 2000 blocks of 0.5-1.0 m) and of waking/collapsing a wall of 60 blocks; memory; scene build time. Report numbers.
4. Write docs/tech/destruction.md (English) on the branch: the Masonry/Structure system (how a wall/column/arch/stair/statue/fountain is described as blocks, block sizes per material, chunk models per block family generated by a tool, sleeping), the CROSS-BREAKABLE SUPPORT GRAPH (who rests on whom, what falls when a support goes, chain-collapse budget per tick, determinism), FLOOR (top-layer tiles that crater over bedrock; marked through-layers), THE WARD BOUND (placement behind outer walls, shimmer shader, spells and pieces stop on it, wizard collision, readability rule), BEHIND-THE-WALL structure, PERFORMANCE budgets (sleeping count, wake budget, CAP 220 + merge/sleep of old debris, LOD of far debris), NETWORK (what is synced), EFFECTS (dust, chips, collapse beats per effects_bar; voxel sound recipe per material), TESTS (list), the DESTRUCTION TEST ROOM layout (a 14x10 m room: a load-bearing wall with a window and an arch, two columns holding a lintel, a balustraded stair, a statue on a plinth, a small fountain, floor tiles, a wooden gallery floor segment, an outer wall with the ward behind), and CONVERSION PLANS for the courtyard (base + dressing) and the Great Library listing every object and how it becomes breakable.
Commit the spec + probe and push. Return the spec path (absolute), a summary, the measured costs and risks.`, { label: 'design: destruction spec', phase: 'Design', schema: SPEC_SCHEMA, effort: 'high' })
log('Spec: ' + (spec ? spec.summary.slice(0, 300) : 'none'))

phase('Build')
const build = await agent(`${COMMON}

YOUR JOB (builder): implement the spec ${spec ? spec.spec_path : WT + '/docs/tech/destruction.md'} in ${WT} on ${BR} (read the spec fully first; its measured costs: ${spec ? spec.measured_costs : 'see spec'}).
Build: the reusable structure system (masonry blocks as sleeping Breakables, cross-Breakable support graph with deterministic chain collapse and a per-tick budget, floor craters over bedrock + marked through-layers, the academy ward bound with its shimmer shader, debris cap/merge), the art tool for block/chunk families per material (stone, marble, wood, glass, cloth/banner if in spec), tuning entries, and the DESTRUCTION TEST ROOM map with a probe (scripts/main.gd -- --probe destruction_room) that scripts spell-like blows (through the real hit path / hit queue, never by deleting nodes) to: breach the load-bearing wall so the arch above collapses, knock a column so the lintel falls, break the stair balustrade, shatter the statue, crack the fountain so water spills if the water system allows, crater the floor, break through the wooden gallery floor, blast the outer wall to reveal structure behind and the ward shimmering when a piece and a blow hit it.
Tests (headless, deterministic, add to the suites/gate lists the repo uses): support graph (remove support -> exactly the unsupported set falls), chain budget, sleeping cost (N sleeping blocks within the spec budget), CAP holds, floor never opens over bedrock but through-layers do, ward stops pieces, spells and wizards, determinism (same seed same broken set), no regressions in Breakable / P3-1 tests and the Ordan suites (run them).
Deliverables (render, then copy to ${SP}/shots/ with these names): break_room_overview.png (the intact room, well lit, readable), break_room_breach.mp4 (<= 12 s, with audio, the wall breach + arch collapse, framed so the collapse reads), break_room_all.mp4 (<= 12 s montage of the other breaks), break_room_after.png (the room after everything, debris as cover), break_room_ward.png (the ward shimmering). Also copy them to ${WT}/screens/. Commit and push. Report measured perf in the test room (tick mean/p99 intact, during the breach, after), commits, open issues.`, { label: 'build: structure system + test room', phase: 'Build', schema: BUILD_SCHEMA, effort: 'high' })

async function judge(round, b) {
  const ver = agent(`${COMMON}

YOUR JOB (independent verifier, round ${round}; you did not build this): check ${WT} branch ${BR} against the spec ${spec ? spec.spec_path : WT + '/docs/tech/destruction.md'} and Guy's order. Builder's report: ${JSON.stringify(b).slice(0, 3000)}
Run the tests yourself (Ordan suites, the new destruction tests, Breakable / P3-1 tests, targeted gate files; the full gate if time allows), re-measure perf in the test room, and try to break the rules: a piece left floating with nothing under it, a hole through bedrock, a spell or wizard passing the ward, non-determinism, a whole wall waking at once, CAP exceeded, anything static and unbreakable left in the test room, magic numbers, P3-1 duplicated. Fix nothing; return pass/fail and findings with evidence and concrete fixes.`, { label: `verify r${round}`, phase: 'Verify', schema: VERDICT_SCHEMA, effort: 'high' })
  const crit = agent(`${COMMON}

YOUR JOB (independent EFFECTS critic, round ${round}; you never built any of it): judge the destruction's look, motion and sound against docs/style/effects_bar.md (on main: /home/user/mage_game/docs/style/effects_bar.md) and the voxel sound rule. Deliverables: ${JSON.stringify((b && b.deliverables) || [])} (also in ${SP}/shots/break_room_*). Make frame sheets (ffmpeg, 10-15 fps around each break) and a spectrogram of the audio; render extra angles if needed (short). Judge: the breach reads in 0.5 s; anticipation (cracks, dust puffs) -> release -> collapse -> settle; chunks look like the material (stone blocks vs marble shards vs wood splinters vs glass), not uniform cubes; dust is lit by the scene (not self-lit white), short and directional; debris weight and timing; the ward's shimmer is readable and not muddy; craters read; sound in sync within 1-2 frames, crunchy made-of-pieces, by material. Score 1-5 per axis (readability, material identity, shape/motion, timing, contrast, polish, sound sync); anything under 4 is a finding with a concrete fix. Save evidence images under ${SP}/breakcrit_r${round}/ and list them.`, { label: `effects critic r${round}`, phase: 'Verify', schema: VERDICT_SCHEMA, effort: 'high' })
  return await parallel([() => ver, () => crit])
}

let last = build
let verdicts = await judge(1, build)
for (let round = 1; round <= 2; round++) {
  const [v, c] = verdicts
  const pass = v && v.pass && c && c.pass
  if (pass) { log('Passed at round ' + round); break }
  phase('Fix')
  last = await agent(`${COMMON}

YOUR JOB (fixer, round ${round}): fix every finding below in ${WT} on ${BR}, P1 first. Verifier: ${JSON.stringify(v).slice(0, 9000)}
Effects critic: ${JSON.stringify(c).slice(0, 9000)}
Re-run the tests, re-render the deliverables with the same names (copy to ${SP}/shots/ and ${WT}/screens/), commit and push. Report what you fixed and what you could not.`, { label: `fix r${round}`, phase: 'Fix', schema: BUILD_SCHEMA, effort: 'high' })
  verdicts = await judge(round + 1, last)
}
return { spec, build, last, verdicts }