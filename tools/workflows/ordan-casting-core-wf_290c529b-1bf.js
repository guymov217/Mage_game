export const meta = {
  name: 'ordan-casting-core',
  description: 'Build the Ordan $Q recognizer + stroke features and the spell grammar + mana, each independently verified and fixed',
  phases: [
    { title: 'Build', detail: 'recognizer and grammar builders, each in its own clone' },
    { title: 'Verify', detail: 'independent adversarial verifier per system' },
    { title: 'Fix', detail: 'builder fixes confirmed findings and re-runs every suite' },
  ],
}

const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const SHOT_ENV = 'VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24"'

const COMMON = (dir, branch) => `
PROJECT: ORDAN, a Godot 4.7.2 physics wizard-duel game. The source of truth is the design doc docs/DESIGN.md (Hebrew). Read CLAUDE.md first, then the doc sections named below.
The wand stroke IS the spell: the player holds a mouse button, draws a one-stroke symbol (glyph) plus an ending flick, releases; the recognizer reads it; the grammar turns it into a spell.
YOUR WORKSPACE: a private clone. First run: \`git clone -q /home/user/ordan ${dir} 2>/dev/null || true; cd ${dir}; git checkout -B ${branch}\` (if ${dir} exists already, just cd into it and stay on ${branch}).
Work ONLY inside ${dir}. Never touch /home/user/ordan or /home/user/guymov217. Commit your work on branch ${branch} in ${dir} (git add -A; git commit) with messages ending in:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
CONTRACTS in scripts/contracts/ (Stroke, RecognitionResult, SpellSpec, HitEvent, NetMsg, Tuning) are FIXED: read them, use them, do not edit them. If a contract truly blocks you, work around it and REPORT the needed change.
NUMBERS: every gameplay number comes from data/tuning.json via Tuning.f("key"). Do not change existing entries. You may ADD new keys, each with "impl": true and a "doc" section name. Same for data/schools.json, data/endings.json, data/interactions.json: read them; add fields only if needed and report it.
GODOT: ${G}. After adding a class_name script run \`${G} --headless --path . --import\` (needed for the global class cache). Run suites: \`${G} --headless --path . --script res://tests/run_suites.gd [-- filter]\` (suites extend OrdanTest in tests/ordan_test.gd; put yours under tests/casting/). GDScript rules: ':=' cannot infer from Variant, give the type; avoid names that shadow native properties.
SCREENSHOTS (software Vulkan works here): \`cd ${dir} && ${SHOT_ENV} ${G} --path . --resolution 1600x900 <res://scene.tscn> -- <your args>\`; inside the scene save with get_viewport().get_texture().get_image().save_png(path) after ~10 frames, then get_tree().quit().
Deterministic: seeded RandomNumberGenerator everywhere in tests and generators.
`

const RECOGNIZER = `
YOUR SYSTEM: THE GESTURE RECOGNIZER (doc sections: "מערכת ההטלה: ההנפה היא הקלט" incl. "מהלך הטלה", "פרמטרי התנועה ומה כל אחד קובע", "כיול לשחקן הממוצע", "הסיומים: צורת הקסם", "מהירות בלי לאבד את הקסם" (Echo), "כשל הטלה", "איך מזהים סמל: החלטה טכנית", "מה עובר ברשת", "כיול", "בדיקת חורים / קלט וזיהוי"). Build-order step 3: "6 symbols recognized at 95% of 100 recorded drawings".
Deliver, in this order, committing after each milestone:
1. scripts/casting/recognizer/qpoint.gd (class_name QPointRecognizer): the $Q point-cloud recognizer (Vatavu, Anthony, Wobbrock 2018): resample to n=32, translate to centroid, scale, greedy cloud matching with early abandoning (the lower-bound/LUT speedups are welcome). Must be invariant to drawing direction and start point (the doc wants "M drawn from the left or the right" to match). Map distances to a 0..1 score (document the mapping; 1 = identical) used as the "accuracy".
2. data/glyphs.json + a generator (tools/gen_glyphs.gd run headless, or code in the recognizer that builds templates from parametric definitions): 5-10 templates per symbol for ALL 16 launch symbols in data/schools.json (M, wave, square, spiral, triangle, Z, C, omega, horseshoe, eye, crescent, star, heart, drop, infinity, hourglass) and, if cheap, the 11 academy ones (X, two_bars, S, less_than, question, three_arcs, Y, plus, T, claws, three_loops). One-stroke shapes only. Each symbol also records its canonical winding (for polarity).
3. scripts/casting/recognizer/stroke_synth.gd (class_name StrokeSynth): makes human-like Stroke objects for (symbol(s), ending, size, speed, dots, comma-chain, charge hold, beam hold, loops, polarity, hand) with seeded noise: varied proportions, rotation +-12 deg, jitter, speed variation, start-direction reversal, overshoot. Bots and tests draw with it ("הבוט מצייר כמו שחקן").
4. scripts/casting/recognizer/stroke_features.gd + scripts/casting/recognizer/recognizer.gd (class_name Recognizer, func recognize(stroke: Stroke, opts: Dictionary = {}) -> RecognitionResult). STROKE ANATOMY (canonical order): glyph1 [dots inside it] [comma glyph2] [loops] [charge hold] [ending tail] [beam hold] release. Rules:
   - stopped = pen speed below casting.pause_speed_px_frac screen heights/s. A stop of casting.dot_pause_min_s..casting.dot_pause_max_s inside a glyph = a dot (copies 1+dots, max casting.max_copies). A stop >= casting.comma_pause_s followed by more drawing that is not just an ending tail = a comma: the next part is the next glyph (glyph 2 = payload). Max 2 glyphs in MVP (a third is allowed by the contract; report what you do with it).
   - The ending is read from the last casting.ending_tail_fraction (20%) of the final drawn part BEFORE running $Q on the glyph, so the flick does not spoil the shape (doc). Decide "is there an ending" robustly (straightness, a speed jump or a corner, and whether removing the tail makes the glyph match better). Classify: burst (no ending), bolt (straight fast flick toward the crosshair; any straight flick that is not wall/rune/raise), beam (a bolt flick then holding still >= casting.beam_hold_s before release: use stroke.end_hold() and trailing stationary samples), wall (wide horizontal line, |angle| < 20 deg, length >= 0.6 x glyph width), rune (stab down within 30 deg), raise (lift up within 30 deg), nova (a closed loop around the glyph), imbue (a hook turning back >= 120 deg toward stroke.caster_screen). Screen y grows downward. MVP endings must be solid: burst, bolt, beam, wall, rune; raise/nova/imbue best effort.
   - charge = a stop just before the ending (or at the very end for a burst), capped at casting.full_charge_s. size_ratio = bbox diagonal of the glyph part(s) / screen height -> size_class by casting.size_small_max / casting.size_medium_max. speed = mean moving speed in screen heights/s -> speed_class (add impl thresholds). arc = released above the crosshair. echo = press and release having moved less than casting.echo_move_max_frac of the screen height (no glyphs).
   - polarity: REVERSED when the glyph is drawn with the opposite winding to the player's habit (opts.habit_winding per symbol, default = the template's canonical winding); MIRRORED when the mirrored template matches clearly better (asymmetric glyphs). Loops = closed loops between the glyph and the ending only (doc hole fix), best effort.
   - quality from the subject confidence: >= quality.clean_min CLEAN; quality.mixture_min..clean_min with a runner-up within quality.mixture_close_gap = MIXTURE (else CRUMBLE); quality.crumble_min..mixture_min CRUMBLE; below BACKFIRE. perfect = confidence >= quality.perfect_min (opts.ranked -> quality.perfect_min_ranked). opts.off_hand lowers accuracy by casting.offhand_accuracy_penalty; opts.head_hit makes it less forgiving; opts.accessibility lowers thresholds (doc). Never return "nothing" for a real drawing: a crooked drawing gives a mixture or a crumble/backfire, never empty (doc).
   - The host re-runs recognition on Stroke.from_net(stroke.to_net()): results must match (same symbol/ending/size class; confidence within 0.03).
   - Speed budget: < 1 ms per recognize for 16 symbols on this machine after warm-up (measure and report; GDScript).
5. A recording tool + drawing bank: scenes/tools/glyph_lab.tscn (+ script) = the recognizer test screen: draw with the left mouse button; the trail turns the school colour (data/schools.json color) once the live confidence passes casting.color_confidence; a side panel shows symbol, confidence, runner-up, ending, size, speed, charge, copies, polarity, quality, perfect; a key toggles RECORD mode that saves strokes as JSON (Stroke.to_dict) under user://strokes/<symbol>/ for building a real bank later; a faint guide sheet of all 16 glyphs. Support \`-- --demo <symbol> <ending> --shot <png>\`: it injects a synthetic stroke (StrokeSynth) as if drawn, shows the result, saves a 1600x900 screenshot and quits. Make it look good: dark night-blue background, glowing trail.
6. tests/casting/test_recognizer.gd (+ more files if you like): (a) each of the 6 MVP symbols (M, wave, square, spiral, triangle, C) >= 95% top-1 on 100 synthetic drawings each (FAIL below), report per-symbol rates for all 16; (b) pairwise: for each pair of symbols the mean score gap on 100 drawings, the doc demands >= quality.symbol_pair_gap (0.15): FAIL for MVP pairs, REPORT the others (this tells Guy which symbols to redesign); (c) endings: burst/bolt/beam/wall/rune each >= 90% on synthetic, report raise/nova/imbue; (d) dots -> copies, comma -> two glyphs in order, charge, size classes, arc, echo; (e) net round trip; (f) timing.
Finally save screenshots: /home/user/ordan/screens/stage3_glyph_lab_fire_bolt.png (M + bolt) and /home/user/ordan/screens/stage3_glyph_lab_chain.png (wave , Z + wall or another chain) -- writing these PNGs into /home/user/ordan/screens/ is the ONE exception to "never touch /home/user/ordan" (mkdir -p it).
Return: what you built (files), test results with the measured numbers (per-symbol rates, worst pairs with gaps, ending rates, ms per recognition), design ambiguities you resolved and how, contract changes you need, and anything in the doc that does not work as written.`

const GRAMMAR = `
YOUR SYSTEM: THE SPELL GRAMMAR AND THE CASTER'S RESOURCES (doc sections: "דקדוק הקסמים" (all of it: "הסדר קובע", "החשבון של מיליונים", "כל אלמנט הוא תכונה פיזיקלית", "אינטראקציות בין אלמנטים", "דוגמאות לקסמים משולבים"), "האסכולות", "מאנה, ריכוז וסיכון" (all of it), "כשל הטלה", "פציעות משנות את ההטלה", "החלטות על הערוצים" (power cap x2), "הטלה מעבר לשרביט" (stance channel), "קסמים עוקבים", "בדיקת חורים" (repeat tax, walls cap, etc.)). Build-order steps 4 and 7 ("unit test produces the 12 example spells from the doc"; "mana, focus, cast failure, stance and cancel").
Deliver, committing after each milestone:
1. scripts/casting/grammar/cast_context.gd (class_name CastContext): what the grammar needs beyond the stroke: mana, focus, stance ("standing","running","crouching","airborne","in_water"), caster velocity, ranked, final_test, burning, bleeding, head_hit, recent casts (school+form+time for the repeat tax and rhythm), hand/dominant, homing seal flag, wand placeholder (body material, core, tip: just fields for later), now (time).
2. scripts/casting/grammar/grammar.gd (class_name Grammar): static func compose(r: RecognitionResult, ctx: CastContext) -> SpellSpec. Subject = glyph 1's school (body and motion), payload = glyph 2's school (what happens on contact): ORDER MATTERS (air then fire = a wide fire cone that also pushes; fire then air = a fireball that explodes into a blast wave). Form from the ending. Adverbs: size_class -> radius and cost (mana.size_cost 1/1.6/2.5), speed -> missile speed and so momentum (mass from size and the subject's element mass: a large charged fireball is heavy and SLOW), charge 1..casting.charge_power_max from charge_s/casting.full_charge_s, dots -> copies (each weaker, casting.dot_copy_power) fanned (spread), loops -> duration x (1 + casting.loops_duration_step x loops) and extra bounces for missiles, polarity -> push/pull, hot/cold, rise/sink, arc. Element properties (heat, wet, charge, push, damage kind) from data/schools.json; combo name from data/interactions.json; generated name like "Steam Lance" from data/interactions.json subject_adjectives + data/endings.json nouns (combos use the combo word). Stance: standing x casting.standing_power; running -> carries the caster's velocity; crouching -> low along the floor; airborne -> diagonal down (+ a burst under you lifts you). All channels together cap at casting.channel_power_cap x base. Quality: CLEAN normal; MIXTURE = a combination of the two closest symbols (subject+runner-up), flagged as a discovery; CRUMBLE = half effect at full cost; BACKFIRE = explodes on the caster at quality.backfire_power and the wand loses voxels (flag). Perfect: cost x quality.perfect_cost (ranked: discount only, never power). Homing (seal R): x homing.power, x homing.speed, no perfect/crescendo bonus.
   COST (doc "עלות קסם"): base(school) x size x charge x copies x (mana.payload_cost if payload) x (quality.perfect_cost if perfect) x form cost (data/endings.json) x repeat tax (mana.repeat_tax per same school+form within mana.repeat_window_s). The doc's anchors: a small fire Bolt costs about 12; a large charged fireball with a payload about 70: make the defaults land within +-15% of both and test it. Burning: +focus.burning_extra focus for non-water/ice. Spark floor: at 0 mana a small burst is always castable, paid in focus (focus.spark_cost). Cast in debt: a spell costing more than the mana left still goes out; the shortfall becomes blood_debt (a bleeding wound on the casting arm).
3. scripts/casting/grammar/mana_pool.gd (class_name ManaPool): mana 100 regen 8/s starting mana.regen_delay_s after the last cast (x duel.final_test_mana_regen in the final test), focus 100 regen 20/s when not drawing, drains 10/s while drawing, drained by hits and falls; spend(spec) honours debt; cancel(spec_estimate) refunds casting.cancel_mana_refund and costs casting.cancel_focus_cost focus; tremor() rises when focus < focus.low_tremor_below (the input layer will add it to the line); bleeding slows focus regen. Tick-based (step(dt)), deterministic.
4. tests/casting/test_grammar.gd: THE 12 DOC EXAMPLES (table "דוגמאות לקסמים משולבים"), each built as a RecognitionResult by hand and composed, asserting the essentials: (1) small M + flick -> fast fire bolt; (2) big M, 1 s hold, flick -> heavy slow fireball with a wide explosion (bigger radius, more mass, lower speed than (1)); (3) wave , Z + horizontal line -> electrified water wall; (4) square + raise -> stone pillar that launches; (5) REVERSED square + raise -> pit (sink); (6) spiral , M, no ending -> firestorm cone (Firestorm combo, burst); (7) triangle with two dots + flick -> three ice shards in a fan; (8) star + raise -> skeleton raising (necromancy raise); (9) star , square + raise -> bone and stone golem; (10) infinity + beam -> pure force beam that pushes; (11) wave + nova + two loops -> water aura lasting 8 s; (12) triangle + stab down -> ice snare. Plus: cost anchors, order matters, caps, failure bands, repeat tax, debt, spark floor, mana/focus timelines, cancel refund, homing penalties.
5. Make a human-readable dump: a headless script tools/dump_spells.gd that prints the 12 examples as a table (name, form, subject/payload, power, radius, speed, mass, cost) to stdout, and write that output to /home/user/ordan/screens/stage4_spells.txt (the ONE exception to "never touch /home/user/ordan": mkdir -p /home/user/ordan/screens).
Return: files, test results, the 12-example table, the cost numbers vs the doc anchors, every place the doc was ambiguous or contradictory and what you chose, and needed contract changes.`

const ITEMS = [
  { key: 'recognizer', dir: '/home/user/work/recognizer', branch: 'casting/recognizer', task: RECOGNIZER },
  { key: 'grammar', dir: '/home/user/work/grammar', branch: 'casting/grammar', task: GRAMMAR },
]

const FINDINGS = {
  type: 'object',
  properties: {
    tests_run: { type: 'string', description: 'what you ran and the pass/fail counts' },
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          severity: { type: 'string', enum: ['blocker', 'major', 'minor', 'cosmetic'] },
          title: { type: 'string' },
          evidence: { type: 'string', description: 'how to reproduce: a test file/function you wrote, the command, the observed vs expected' },
          doc_section: { type: 'string' },
        },
        required: ['severity', 'title', 'evidence'],
      },
    },
    independent_rates: { type: 'string', description: 'for the recognizer: per-symbol and per-ending rates from YOUR independent generator' },
  },
  required: ['tests_run', 'findings'],
}

const results = await pipeline(
  ITEMS,
  (item) => agent(COMMON(item.dir, item.branch) + item.task, { label: `build:${item.key}`, phase: 'Build' }),
  (built, item) => agent(COMMON(item.dir, item.branch) + `
YOU ARE AN INDEPENDENT VERIFIER for the ${item.key} system that another agent just built on branch ${item.branch} in ${item.dir} (cd there; do NOT clone again; stay on that branch). You do not fix the system's code. You may ADD test files only, under tests/casting/verify_${item.key}_*.gd, and commit them.
The builder's report (claims to check, not to trust):
${typeof built === 'string' ? built.slice(0, 6000) : JSON.stringify(built).slice(0, 6000)}
Read the doc sections the system implements (listed below) and check the implementation against the DOC, not against the builder's own tests.
${item.key === 'recognizer' ? `Most important: the builder's 95% rate was measured on strokes from its OWN generator (circular). Write an INDEPENDENT stroke generator in your verify test (different noise model: e.g. hand-drawn style from control points with Catmull-Rom smoothing, uneven speed, wobble, proportions a real person might use, sloppy corners, starting at different points, drawn in either direction, small/medium/large) and measure top-1 rates for the 6 MVP symbols and all 16, the ending rates (burst/bolt/beam/wall/rune), dots/commas/charge. Also try adversarial cases: a sloppy M that looks like a wave, a square with rounded corners vs the C, a spiral vs a circle-ish eye, very small and very large drawings, a stroke with only 3 points, zero-length strokes, a 10-second stroke, points with identical timestamps, NaN-free outputs, the net round trip with odd screen sizes. Check timing claims.` : `Check each of the 12 examples against the doc's words, the cost anchors (~12 and ~70), the order rule (air+fire vs fire+air), the cap of x2 over base, the failure bands (0.65/0.45/0.3, mixture needs a close runner-up), perfect (0.85; ranked 0.9, discount not power), repeat tax (+30% same school+form within 4 s), spark floor, debt -> blood_debt, mana regen delay 1 s at 8/s, focus 20/s regen and 10/s drain, cancel refund 30%, homing -25% power -30% speed. Try edge cases: no glyphs, unknown school id, 3 glyphs, copies 0 or 5, charge 10 s, negative times, mana exactly 0, NaN-safety, determinism (same input -> identical dict).`}
Doc: docs/DESIGN.md. Return findings with reproducible evidence (the verify test you wrote and its output). Only report what you actually reproduced.`,
    { label: `verify:${item.key}`, phase: 'Verify', schema: FINDINGS }),
  (verdict, item) => {
    const real = (verdict && verdict.findings || []).filter(f => f.severity !== 'cosmetic')
    return agent(COMMON(item.dir, item.branch) + `
You are the BUILDER of the ${item.key} system on branch ${item.branch} in ${item.dir} (cd there; do NOT clone again). An independent verifier reported the findings below.
For each: reproduce it (its verify test is in tests/casting/verify_${item.key}_*.gd), and fix the system if the finding is right; if you believe it is wrong, say why with evidence. Keep the verifier's tests (you may correct a verify test only if it contradicts the DOC, and say so).
Then run ALL suites (${G} --headless --path . --script res://tests/run_suites.gd) and commit. ${item.key === 'recognizer' ? 'Re-take the two screenshots in /home/user/ordan/screens/ if anything visible changed.' : 'Re-write /home/user/ordan/screens/stage4_spells.txt if numbers changed.'}
VERIFIER TESTS RUN: ${verdict ? verdict.tests_run : 'verifier returned nothing'}
INDEPENDENT RATES: ${verdict && verdict.independent_rates || 'n/a'}
FINDINGS: ${JSON.stringify(real)}
Return a final report: files, final test counts, measured numbers, each finding -> fixed / disputed (why), remaining known gaps, doc ambiguities and what you chose, contract changes you need.`,
    { label: `fix:${item.key}`, phase: 'Fix' }).then(fix => ({ key: item.key, verdict, fix }))
  },
)
return results
