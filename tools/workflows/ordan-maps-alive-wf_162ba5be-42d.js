export const meta = {
  name: 'ordan-maps-alive',
  description: 'Guy: maps feel more alive, beautiful and detailed. Consolidate the courtyard dressing, the Great Library and the everything-breaks system; an art director writes the alive/detail/light plan per map; build both maps in parallel; independent environment critic and alive-motion critic loop; before/after stills and alive videos',
  phases: [
    { title: 'Base', detail: 'consolidate env/courtyard, maps/library and the breaks system on one branch' },
    { title: 'Direct', detail: 'alive, detail and light plan per map' },
    { title: 'Build', detail: 'courtyard and library, in parallel' },
    { title: 'Critique', detail: 'environment critic + alive critic, fix loop' },
  ],
}
const W = '/home/user/work/alive'
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const CTX = `
Project ORDAN (Godot 4.7.2 physics wizard duels in voxels on Wrecksmith's physics layer). Read CLAUDE.md first; Guy's new order
"MAPS FEEL ALIVE, BEAUTIFUL AND DETAILED" (his words: "אני רוצה שהמפות ירגישו יותר חיות, יפות ועם יותר פרטים"), and the binding ones:
EVERYTHING IN A MAP BREAKS, effects bar, wizards never blocky, no Hebrew a player can see, numbers in data/tuning.json (doc or impl:true),
deterministic, original academy (never evoke a famous fictional wizard school: no house colours, crests or names), no generative-AI art.
Gameplay guards: no clutter in the 12 m duel lane at chest height, nothing hides a wizard but intended cover, no light blinds a camera, wizards
separate from the background by VALUE (measure), ambient life never reads as a spell or an enemy, it is pooled / LOD'd / sleeps off-screen,
and frame time stays within docs/style/environment_bar.md's budget (measure on lavapipe and report).
Existing work to build on: /home/user/work/env branch env/courtyard (docs/style/environment_bar.md, the courtyard dressing plan, Great Library
plan; UNCOMMITTED courtyard dressing in its working tree: art/voxel/ac_*.glb, data/tuning.json, scripts/ordan/courtyard.gd - inspect it with git
diff, salvage what is good); /home/user/work/library branch maps/library (5a6b9c7: the Great Library, critic round 1 fixed); /home/user/work/breaks
branch breaks/... (f676ea8: the structure/masonry system, the academy ward, the destruction test room; docs/tech/destruction.md). Read the remote
branch names with git -C <dir> branch -vv. Do not edit those clones; fetch from them.
Work clone: ${W} on branch maps/alive from main (git clone /home/user/mage_game ${W}; cd ${W}; git checkout -b maps/alive; git remote set-url origin
https://github.com/guymov217/Mage_game.git; push with git push -u origin maps/alive, retry on network errors).
Checks: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; $G --headless --path . --import; suites $G --headless --path . --script res://tests/run_suites.gd;
physics gate sh tools/gate.sh <comma list>. MEMORY IS TIGHT (many jobs share the machine): gate in chunks of at most 8 tests, ONE Godot process at a
time; the runner's filter is a PREFIX match, so count unique test names when summing. Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run
-a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 [--write-movie x.avi] then ffmpeg H.264; one render at a time, short.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy go to ${SH}/ .
`
phase('Base')
const base = await agent(CTX + `
TASK (integrator). Make the clone. Bring in, in this order, resolving conflicts carefully and keeping every rule: the breaks branch (structure
system, masonry, ward, test room), maps/library, and env/courtyard (first commit its good uncommitted courtyard dressing into a commit in YOUR clone:
copy the files over, not in the env clone). Courtyard and library must be built of Breakables / masonry per the breaks system (convert what is
static). Render BEFORE stills for Guy now: ${SH}/maps_before_courtyard.png and ${SH}/maps_before_library.png (duel camera + a wide view each,
side by side). Run suites and the gate in chunks; fix what the merge broke. Commit and push. Return the state of both maps, what is static still,
frame times, test results.`, { label: 'base' })

phase('Direct')
const plan = await agent(CTX + `
Integrator report: ${base}
TASK (art director; build nothing). Study ${SH}/maps_before_*.png, the maps' code and docs/style/environment_bar.md. Write docs/style/maps_alive.md
(commit and push in ${W}) with, per map (courtyard, library): (1) LIFE: every ambient motion layer with where, how many, its motion, speed, timing
variety, its pool/LOD/sleep budget, and what it does when the fight reaches it (birds scatter at a blast, banners burn, candles gust out, dust
falls from a cracked ceiling, water spills from a broken fountain); the academy's own small magic, original; (2) DETAIL: a density plan (hero
pieces, trim, wear, cracks, moss, ivy, puddles with reflections, rugs, books, lived-in clutter outside the lane), each item breakable; (3) LIGHT:
composition, moon key, warm/cool pools, depth fog, sky (stars, moon, moving clouds, distant academy silhouette with lit windows), grading, and the
value separation targets for wizards; (4) a shot list for the deliverables: stills from the duel camera and two beauty angles, and a 25 s ALIVE
video per map (slow camera, nothing fighting first, then a short duel moment that disturbs the life). Return the doc in full.`, { label: 'art-director' })

const MAPS = ['courtyard', 'library']
const V = { type: 'object', properties: { scores: { type: 'object' }, pass: { type: 'boolean' }, findings: { type: 'array', items: { type: 'object', properties: {
  priority: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['priority', 'problem', 'fix'] } },
  summary: { type: 'string' } }, required: ['pass', 'findings', 'summary'] }
const results = await pipeline(MAPS,
  (m) => agent(CTX + `
ART DIRECTION (docs/style/maps_alive.md, verbatim): ${String(plan).slice(0, 16000)}
TASK (builder of the ${m}). In ${W} (the other map's builder works in the same clone: touch only your map's files, its art generator and its
tuning keys under a "${m}." prefix; shared systems (an ambient-life pool, sky, fog) go in new files that you create only if they do not exist yet:
check git log first and reuse). Build the plan for the ${m}: life, detail, light, all breakable, within budget. Tests: a suite
tests/test_${m}_alive.gd (ambient pools capped, sleep off-screen, nothing alive in the lane, wizard/background value separation above the
target, determinism, everything in the map is breakable) added to GATE.txt, GATE.min raised. Deliverables: ${SH}/maps_after_${m}.png (same
views as before), ${SH}/maps_alive_${m}.mp4 (25 s per the shot list), ${SH}/maps_beforeafter_${m}.png (before | after). Commit and push (pull
--rebase first: the other builder pushes too). Return files, frame times, value-separation numbers, tests, honest judgement.`, { label: `build:${m}`, phase: 'Build' }),
  async (built, m) => {
    let report = built
    for (let round = 1; round <= 3; round++) {
      const vs = (await parallel([
        () => agent(CTX + `TASK (independent environment critic, round ${round}, ${m}; build nothing). Judge ${SH}/maps_after_${m}.png,
${SH}/maps_beforeafter_${m}.png and frame sheets of ${SH}/maps_alive_${m}.mp4 against docs/style/environment_bar.md and maps_alive.md: beauty
(composition, light, colour, sky, depth), detail density and craft (no flat placeholder look, no repetition seams), readability of wizards (measure
value separation in the duel view), lane clear, everything breakable (check the code), budget. Scores 1-5 per criterion; pass only if all >= 4.
Builder report: ${String(report).slice(0, 5000)}`, { label: `critic:env:${m}:r${round}`, phase: 'Critique', schema: V }),
        () => agent(CTX + `TASK (independent "alive" critic, round ${round}, ${m}; build nothing). Watch frame sheets of ${SH}/maps_alive_${m}.mp4
at 4 fps and a few full-rate clips: does the place feel alive (enough layers, varied timing, no lockstep loops, no popping, believable motion
speeds), does the life react to the fight, is anything distracting or reading as a spell/enemy, does it stay within budget. pass only if it truly
feels like a living academy at night. Builder report: ${String(report).slice(0, 5000)}`, { label: `critic:alive:${m}:r${round}`, phase: 'Critique', schema: V }),
      ])).filter(Boolean)
      const issues = vs.flatMap(v => v.findings)
      log(`${m} round ${round}: ${vs.map(v => v.pass ? 'pass' : 'fail').join(', ')}, ${issues.length} findings`)
      if (vs.length === 2 && vs.every(v => v.pass)) break
      if (round === 3) { report += '\nUNRESOLVED AFTER 3 ROUNDS: ' + JSON.stringify(issues); break }
      report = await agent(CTX + `TASK (builder of the ${m}, fix round ${round}) in ${W}. Fix these independent findings (P1 and P2 all, P3 if cheap),
re-render the ${m} deliverables to the same paths and look at them, run the tests (gate in chunks), pull --rebase, commit, push.
Findings: ${JSON.stringify(issues)}
Previous report: ${String(report).slice(0, 5000)}
Return the updated report.`, { label: `fix:${m}:r${round}`, phase: 'Critique' })
    }
    return report
  })
return results
