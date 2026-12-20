export const meta = {
  name: 'ordan-environment-and-maps',
  description: 'Environment art: an art director sets the environment bar; the Duel Courtyard gets a full set-dressing and lighting pass, and the second map (the Great Library) is built as a playable lookdev map; each goes through an independent environment critic loop until it passes',
  phases: [
    { title: 'Direct', detail: 'environment bar + dressing plans' },
    { title: 'Build', detail: 'courtyard pass and the Great Library, in parallel' },
    { title: 'Critique', detail: 'independent critic -> fix loop per map (max 3 rounds)' },
  ],
}

const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const SCR = '/home/user/mage_game/screens'
const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const COMMON = `
PROJECT: ORDAN (Godot 4.7.2 physics wizard duels in voxels; Wrecksmith's ported physics layer). Read /home/user/mage_game/CLAUDE.md first; binding: wizards never blocky, bodies never hollow, no Hebrew a player can see, numbers in data/tuning.json (doc section or impl:true), deterministic, NO generative-AI assets (all art is our own generators/code), effects/visuals judged by an independent critic. Design doc docs/DESIGN.md (Hebrew): chapters "האקדמיה והמפות הקסומות" (the academy, "כללי בניית מפות ל-PvP": a water source, 3+ cover pieces each falling in two strong hits, unbreakable floor except marked layers, symmetric spawns 12 m apart, every hazard marked in colour and sound for both players; "המפות": the Duel Courtyard first, the Great Library second: wooden shelves and paper that burn fast, balconies and ladders, books that can be animated), "מראה" and "קריאוּת לפני יופי" (readability before beauty). Style: docs/style/style_guide.html (night blue, stone, candle light, magic the only saturated thing) and docs/style/effects_bar.md. Existing: scripts/ordan/courtyard.gd (layout, lights, Breakable cover, fountain), tools/gen_ordan_art.py -> art/voxel/ac_* (columns, low walls, fountain, floor, walls, torches, tower, hall), Breakable (Wrecksmith's destructible props), the magister camera and probes (tests/ordan_court.gd, tests/ordan_magister.gd: SHOT_DIR, MOVIE=1).
ORIGINALITY: an original academy of our own; never copy or evoke any famous fictional wizard school's look, crests, house colours or names.
PARALLEL WORK (keep conflicts tiny): phase 2 casting (/home/user/work/phase2), the conducting arm (/home/user/work/arm), phase 3 foundations (/home/user/work/p3: edits courtyard.gd for toppling cover and a training variant, adds ac_wood_screen/sp_wall_* to gen_ordan_art.py), sound (/home/user/work/sound). So: put your work in NEW files (e.g. scripts/ordan/maps/courtyard_dressing.gd called from Courtyard by ONE hook line; scripts/ordan/maps/library.gd; tools/gen_env_art.py writing art/voxel/env_* and lib_*), and keep courtyard.gd / gen_ordan_art.py edits to a few lines listed in your merge notes.
GAMEPLAY GUARDS: the dressing must never block the duel: no clutter in the 12 m lane at chest height, no props that hide a wizard except the intended cover, no lights that blind the foe camera, wizards must separate from the background by VALUE (measure luminance of the wizard vs. the wall behind him in renders), props that are not cover are either decoration out of the lane or destructible and harmless. PERFORMANCE: the physics tick budget is 8.33 ms with two fine-look wizards already using ~5-6 ms: decoration is static (merged meshes, no physics bodies unless destructible), lights bounded (report count; prefer baked-looking fills, a few shadowed lights), measure frame time in a headless probe and in a lavapipe render (report).
RENDERING: \`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" ${G} --path . --resolution 1600x900 --fixed-fps 30 ...\`; timeout 2400 (the machine is shared by several heavy workflows: be patient; render only what you need). VIDEO: \`--write-movie out.avi\` then \`ffmpeg -y -loglevel error -i out.avi -c:v libx264 -pix_fmt yuv420p -crf 20 out.mp4\`. LOOK at every image (Read) and judge honestly. Captions English only. Drafts go to ${SP}/shots/ named env_*_draft.png (the lead forwards them to the owner); finals to ${SCR}/.
GATE: \`sh tools/gate.sh\` (physics, ~25 min; add new suites to tests/GATE.txt and raise GATE.min) and \`${G} --headless --path . --script res://tests/run_suites.gd\`. Commit messages end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
NEVER modify /home/user/guymov217/voxel_arena or /home/user/mage_game except writing deliverables into ${SCR}/.`

phase('Direct')
const direction = await agent(COMMON + `
YOU ARE THE ART DIRECTOR (you build nothing). Study the doc chapters, the style guide, the current renders (${SCR}/stage1_courtyard.png, stage1_column_down.png, stage2_*.png, stage3_cast_names.png, and ${SP}/shots/*.png) and the courtyard code. Then:
1. Write docs/style/environment_bar.md (English) in /home/user/work/env (clone: \`git clone -q /home/user/mage_game /home/user/work/env 2>/dev/null || true; cd /home/user/work/env; git checkout -B env/courtyard 2>/dev/null || git checkout env/courtyard\`; commit it there): the bar an environment critic judges against: mood (night academy: moonlit stone, warm candle/torch pools, deep blue shadows), value structure (wizards and magic read first; background mid-dark; light pools guide the eye to the lane), detail density (rich at the edges, calm in the lane; no noise), storytelling (an academy that is lived in: scholars, study, ritual duels), material language (stone, marble, wood, iron, brass, cloth, paper, water, plants), silhouette and skyline, scale (doors, steps, railings at human scale), gameplay clarity (cover reads as cover; spawns; hazards marked), originality, performance. Scores 1-5 per criterion.
2. A COURTYARD DRESSING PLAN: what to add and where (e.g. the arcade's depth with lit doorways and window glow, iron lanterns and braziers, worn flagstones with cracks, moss and puddles near the fountain, an inlaid duelling circle/lines on the floor, banners in MUTED academy colours, statues of original founders in niches, benches, scroll and book stacks, a notice board, ivy on the walls, a moonlit sky with stars and soft clouds, distant towers and roofs with lit windows, gentle fog/haze and moon shafts, drifting dust or moths in the torch light, the fountain's water with a soft glow), with sketches of the layout as coordinates, what is destructible, what must stay out of the lane, the light list, and the shots that prove it.
3. A GREAT LIBRARY PLAN (the doc's second map): a playable PvP map following every map rule: a central reading hall with tall wooden shelves (Breakable, wood/paper that burns fast), balconies with ladders/stairs, reading tables, candles and chandeliers, a water source (a basin/cistern or a fountain fed from a rainwater channel), 3+ cover pieces, symmetric spawns 12 m apart, the floor unbreakable; books that can later be animated (marked, not implemented); its mood distinct from the courtyard (warm wood and parchment, candle light, dust in the air, moonlight through tall windows).
Return both plans in full (they go to the builders verbatim).`, { label: 'art-director', phase: 'Direct' })

const MAPS = [
  { k: 'courtyard', dir: '/home/user/work/env', br: 'env/courtyard', task: `YOUR TASK: THE DUEL COURTYARD SET-DRESSING AND LIGHTING PASS per the art director's courtyard plan and docs/style/environment_bar.md (already committed in this branch). New art via tools/gen_env_art.py (art/voxel/env_*), placement in scripts/ordan/maps/courtyard_dressing.gd (one hook in Courtyard). Keep every gameplay rule and test green; add tests/test_env_courtyard.gd (lane clear at chest height between spawns, cover count/positions unchanged, no new physics bodies except intended destructibles, light count within budget, deterministic). DELIVERABLES into ${SCR}/: env_courtyard_wide.png (establishing shot), env_courtyard_duel.png (the duel view with both wizards), env_courtyard_details.png (a 2x2 of detail crops: fountain, arcade, statue niche, floor), env_courtyard_before_after.png (the same view before and after, side by side, with English labels), env_courtyard_flythrough.mp4 (10-15 s slow camera move through the courtyard at night, both wizards standing).` },
  { k: 'library', dir: '/home/user/work/library', br: 'maps/library', task: `WORKSPACE: \`git clone -q /home/user/mage_game /home/user/work/library 2>/dev/null || true; cd /home/user/work/library; git checkout -B maps/library 2>/dev/null || git checkout maps/library\`. Copy docs/style/environment_bar.md from /home/user/work/env (branch env/courtyard) into this branch.
YOUR TASK: THE GREAT LIBRARY, the second map, per the art director's library plan: art via tools/gen_library_art.py (art/voxel/lib_*: shelves with book rows and their break chunks, tables, ladders, balcony rails, chandeliers, candles, tall windows, a cistern/basin), the map in scripts/ordan/maps/library.gd (class like Courtyard: build(), spawns, lights, Breakable cover in wood/paper that burns per Wrecksmith's materials), selectable by a probe flag (MAP=library) and a scene, never replacing the courtyard as default. Tests tests/test_map_library.gd enforcing EVERY map rule from the doc (water source, 3+ cover falling in two strong hits, unbreakable floor, symmetric spawns 12 m apart, lane clear), determinism, and that wood shelves are flammable material. DELIVERABLES into ${SCR}/: map_library_wide.png, map_library_duel.png (both wizards, the duel view), map_library_details.png (2x2 crops), map_library_flythrough.mp4 (10-15 s).` },
]

const CRIT = { type: 'object', properties: {
  scores: { type: 'object', description: 'criterion -> 1-5' },
  passed: { type: 'boolean', description: 'true only if every criterion is 4 or more' },
  findings: { type: 'array', items: { type: 'object', properties: {
    priority: { type: 'string', enum: ['P1', 'P2', 'P3'] }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['priority', 'problem', 'evidence', 'fix'] } },
  summary: { type: 'string' },
}, required: ['scores', 'passed', 'findings', 'summary'] }

phase('Build')
const results = await pipeline(MAPS,
  m => agent(COMMON + `\nART DIRECTION (verbatim):\n${String(direction).slice(0, 14000)}\n` + (m.k === 'courtyard' ? `WORKSPACE: cd ${m.dir} (branch ${m.br}, already cloned by the art director; stay on it).\n` : '') + m.task + `\nRun the gate and suites, commit. Return: files, light count, frame-time numbers, your honest judgement of each deliverable, merge notes.`, { label: 'build:' + m.k, phase: 'Build' }),
  async (built, m) => {
    let report = built, verdict = null
    for (let round = 1; round <= 3; round++) {
      verdict = await agent(COMMON + `
YOU ARE AN INDEPENDENT ENVIRONMENT CRITIC (round ${round}) for the ${m.k} map on branch ${m.br} in ${m.dir} (cd there; do not edit code). Judge against docs/style/environment_bar.md and the doc's map rules. Look at every deliverable in ${SCR}/ for this map (Read PNGs; extract MP4 frames at 2-5 fps into ${SP}/envcrit_${m.k}_${round}/ and LOOK), crop at 2x, measure the value contrast of the wizards against what is behind them (python on the PNGs), check the lane is clear, check cover reads as cover, check the tests and the frame-time numbers. You may render ONE extra view if a needed angle is missing (the foe's camera). Be demanding: the owner asked for real investment in maps and scenery.
Builder's latest report: ${String(report).slice(0, 6000)}
Return scores, passed (only if every criterion >= 4), and findings with concrete fixes.`, { label: `critic:${m.k}:r${round}`, phase: 'Critique', schema: CRIT })
      if (!verdict || verdict.passed) break
      report = await agent(COMMON + `
You are the BUILDER of the ${m.k} map on branch ${m.br} in ${m.dir} (cd there). The independent environment critic (round ${round}) reported below. Fix every P1 and P2 (and P3 if cheap), re-render the affected deliverables in ${SCR}/ and LOOK at them, run the gate and suites, commit.
SCORES: ${JSON.stringify(verdict.scores)}
FINDINGS: ${JSON.stringify(verdict.findings)}
Return: each finding -> fixed/disputed with evidence, updated deliverables (one honest line each), merge notes.`, { label: `fix:${m.k}:r${round}`, phase: 'Critique' })
    }
    return { map: m.k, built, final_report: report, final_verdict: verdict }
  })
return { direction, results }
