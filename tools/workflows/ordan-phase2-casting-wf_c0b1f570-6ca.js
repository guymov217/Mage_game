export const meta = {
  name: 'ordan-phase2-casting',
  description: 'Phase 2 (casting): hook the world stroke to the recognizer and grammar, colour the trace, mana/focus/casting failure/hold/cancel, translated spell names; verify and fix',
  phases: [
    { title: 'Hookup', detail: 'stroke -> recognizer -> grammar -> SpellSpec in the live game; trace colour; translated names' },
    { title: 'Systems', detail: 'mana, focus, failure by confidence (mixtures), hold, cancel (grey trace), minimal HUD' },
    { title: 'Verify', detail: 'independent check of phase 2' },
    { title: 'Fix', detail: 'fix the findings' },
  ],
}

const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const DIR = '/home/user/work/phase2'
const BR = 'phase2/casting'
const SCR = '/home/user/mage_game/screens'

const COMMON = `
PROJECT: ORDAN (Godot 4.7.2 physics wizard duels in voxels). Design doc: docs/DESIGN.md (Hebrew, the source of truth). Read CLAUDE.md first: its Rules are binding, especially
 (a) BODIES ARE NEVER HOLLOW (owner's standing order); (b) NO HEBREW anywhere a player can see (owner's order, given twice): player-visible text is English in code and goes through the i18n (Loc / i18n/catalog.json + i18n/<code>.json) in ALL 16 Steam languages in the same change; test_loc (or the Ordan equivalent) must fail on any gap; (c) wizards are never blocky and never gladiator-like (Physique "human" only); (d) numbers in data/tuning.json with doc section or impl:true; (e) contracts in scripts/contracts/ are fixed (if one truly must change, stop and say why in your report instead of changing it); (f) bots and tests cast by DRAWING strokes through the recognizer, never by building a SpellSpec directly (except grammar unit tests); (g) deterministic.
STATE: phase 1 is merged in main: the Wrecksmith physics layer is ported (gate tools/gate.sh, 466 tests), the wizard (scripts/ordan/wizard.gd, wizard_look.gd, wizard_hat.gd), the courtyard (courtyard.gd), the magister camera (magister_cam.gd), aim-lock-draw-release (caster_input.gd: stroke_released / stroke_cancelled signals, Stroke contract) and the glyph glowing in the world (wand_trace.gd, set_trace_color hook, grey cancel fade). Casting logic is also in main and tested (tests/run_suites.gd, 90 tests): scripts/casting/recognizer/ ($Q + GlyphStructure re-rank, calibrated confidence, live(), stroke features: size, speed, loops, charge, dots, comma, endings) and scripts/casting/grammar/ (grammar.gd compose -> SpellSpec with names "Great Fire Lance" style from data/interactions.json parts; mana_pool.gd; cast_context.gd). The glyph lab tool is scenes/tools/glyph_lab.gd. Read git log for details.
WORKSPACE: \`git clone -q /home/user/mage_game ${DIR} 2>/dev/null || true; cd ${DIR}; git checkout -B ${BR} 2>/dev/null || git checkout ${BR}\` (if ${DIR} exists, just cd in, stay on ${BR}, read git log/status and continue from what is there). Work ONLY in ${DIR}; NEVER modify /home/user/guymov217/voxel_arena or /home/user/mage_game, EXCEPT writing final PNG/MP4 deliverables into ${SCR}/. Commit on ${BR} with messages ending:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
GODOT: ${G}. Import after adding class_name scripts: \`$G --headless --path . --import\`. Physics gate: \`sh tools/gate.sh\` (slow, ~20 min; GATE.txt + GATE.min; add new suites to GATE.txt and raise GATE.min). Ordan logic runner: \`$G --headless --path . --script res://tests/run_suites.gd\`. Probes: scripts/main.gd \`-- --probe <name>\` (see tests/ordan_court.gd, tests/ordan_magister.gd for the pattern; synthetic mouse paths through the real input code).
RENDERING: \`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 ...\`; run stills at --fixed-fps 30 (120 is too slow under lavapipe); use timeout 1500+. VIDEO: add \`--write-movie /path/out.avi --fixed-fps 30\`, then \`ffmpeg -y -loglevel error -i out.avi -c:v libx264 -pix_fmt yuv420p -crf 20 out.mp4\`; 6-12 s. LOOK AT every image you produce (Read the PNG) and judge it honestly (style: docs/style/style_guide.html; night blue, stone, candle light, magic the only saturated thing; readable in 0.5 s) before you deliver it. Any text drawn in a screenshot is English (debug captions in English are fine), never Hebrew.
`

const HOOKUP = `
YOUR TASK (phase "2. הטלה", build steps 3 and 4 wired into the game; doc chapters "מערכת ההטלה: ההנפה היא הקלט" (all its sections: מהלך הטלה, פרמטרי התנועה, הסיומים, מהירות בלי לאבד את הקסם), "דקדוק הקסמים", and the languages chapter for names):
1. CASTING PIPELINE in the live game (scripts/ordan/caster.gd or similar, one per wizard): CasterInput's strokes (glyph, dots, comma, second glyph, ending, charge, beam hold, per the stroke anatomy the recognizer already supports and the doc's "מהלך הטלה") are collected into one cast; on release the Recognizer reads them and the Grammar composes a SpellSpec (contracts). A cast event/signal carries the SpellSpec, the RecognitionResult(s) and the lock point, for phase 3 (spell execution) to consume. Until phase 3, on release show a short placeholder at the wand tip in the school colour (a flash/orb, no damage) so it is visible that a spell came out and which school.
2. LIVE TRACE COLOUR: while drawing, Recognizer.live() (budget: keep it under ~1 ms per call; call it at a sane rate, not every sample) colours the trace with the leading school's colour (data/schools.json colours, colourblind-safe) once confidence is high enough (tuning, impl); white-gold before that; the foe sees the same colour (it lives in the world).
3. SPELL NAMES TRANSLATED: the CLAUDE.md rule: spell names are built from translated parts (size word "Great", school adjectives, form nouns, combo/order names from data/interactions.json), never translated whole; glyphs are never translated. Add the parts to the i18n catalog in ALL 16 languages (en, zh_CN, ru, es, es_419, pt_BR, de, ja, fr, pl, ko, zh_TW, tr, it, uk, th) with per-language word order/agreement rules (e.g. French/Spanish noun-adjective order and gender, Russian/Polish/Ukrainian gender agreement, Japanese/Chinese/Korean/Thai with no spaces where appropriate) in data, a Loc-based compose (Grammar.spell_name stays the English canonical key), and tests: every part has every language; a sample of names (Fire Lance, Great Fire Lance, Great Stone Pit, Inverse Fire Lance, the order names) renders in all 16 without gaps or English leftovers; no Hebrew. Translations must be real, careful and natural (you are writing them; a game players will read).
4. Show the name: after a cast, the spell's name appears briefly near the caster (a small floating label in the world or the HUD, in the player's language via Loc; font must support CJK/Thai: check what Wrecksmith's i18n uses).
5. Tests (Ordan suites in the gate): a probe/test draws real strokes through the real input code (synthetic mouse events) for each of the 6 MVP schools x the 5 MVP endings (Burst, Bolt, Beam, Wall, Rune) and asserts the composed SpellSpec (school, form, size word for a large stroke); the trace colour turns to the school colour mid-stroke; determinism.
DELIVERABLES into ${SCR}/ (LOOK at each): stage3_cast_fire.png (mid-stroke: the trace already orange in front of the wand), stage3_cast_names.png (a grid of 6-8 casts with their names shown, plus the same name in several languages, e.g. en, ru, ja, zh_CN, de, fr, ko, th), stage3_casting.mp4 (8-12 s: aim, draw fire then water then a chain, the trace turning colour, release, the placeholder flash and the name).
Return: files, gate and suite counts, your honest judgement of each image, what phase 3 (spell execution) needs from the cast event, risks.`

const SYSTEMS = `
YOUR TASK (phase "2. הטלה", build step 7; doc chapter "מאנה, ריכוז וסיכון" with "המספרים הפותחים", "עלות קסם", "כשל הטלה", "פציעות משנות את ההטלה", plus whatever the casting chapter says about עמידה (hold) and ביטול (cancel)). The casting pipeline from the previous agent is in this branch (read its commits and report below).
1. MANA and FOCUS per wizard on the live game (reuse scripts/casting/grammar/mana_pool.gd; numbers from data/tuning.json with doc sections): regeneration, the cost of each SpellSpec, what happens when mana is short (per the doc), focus loss when hit and its effect on casting.
2. CASTING FAILURE BY CONFIDENCE (the phase gate: "ציור עקום מוציא תערובת"): a crooked drawing whose recognition confidence is low does what the doc says (a mixture of the top candidates / a misfire, per "כשל הטלה"), deterministic from the seed and the stroke; a clean drawing does not fail; a perfect cast per the doc if it defines one. Visible: the placeholder flash shows the mixture (two school colours) or the misfire.
3. HOLD (עמידה) and CANCEL (ביטול) per the doc: cancel leaves a GREY trace that fades (the second half of the phase gate: "ביטול משאיר עקבה אפורה"; wand_trace already has a grey cancel fade: make sure the whole path works from both Esc and the middle button and from the doc's cancel gesture if it defines one), with the doc's mana/focus refund or cost; hold per the doc.
4. INJURIES CHANGE CASTING ("פציעות משנות את ההטלה"): implement what the doc lists that is in MVP scope (e.g. a broken wand arm, one-handed casting, the loss of both hands = the duel is lost per the MVP table), using Wrecksmith's real limb state, tested.
5. A minimal HUD with NO TEXT (or only Loc text in 16 languages): mana and focus bars in the style guide's look, not Wrecksmith's Hud.
6. Tests (gate): mana spent equals the SpellSpec cost; regen over time; short mana behaviour; a crooked stroke (drawn through the input code with noise from the recognizer's pen model) yields a mixture/misfire with low confidence and a clean one does not; cancel leaves a grey trace that is gone after its fade and refunds/costs per the doc; focus drops on a hit; a broken wand arm changes casting per the doc; determinism.
DELIVERABLES into ${SCR}/ (LOOK at each): stage3_mixture.png (a crooked cast: the mixed result visible), stage3_cancel_grey.png (a cancelled stroke: the grey trace in the world), stage3_hud.png (the mana and focus bars in the duel view), stage3_systems.mp4 (8-12 s: a clean cast, a crooked cast that mixes, a cancel with the grey trace, mana going down and regenerating).
Return: files, gate and suite counts, your honest judgement of each image, doc ambiguities you resolved (and how), risks.`

const FINDINGS = {
  type: 'object',
  properties: {
    tests_run: { type: 'string' },
    images_reviewed: { type: 'string' },
    findings: { type: 'array', items: { type: 'object', properties: {
      severity: { type: 'string', enum: ['blocker', 'major', 'minor', 'cosmetic'] },
      title: { type: 'string' }, evidence: { type: 'string' }, doc_section: { type: 'string' } }, required: ['severity', 'title', 'evidence'] } },
  },
  required: ['tests_run', 'images_reviewed', 'findings'],
}

phase('Hookup')
const b1 = await agent(COMMON + HOOKUP, { label: 'build:hookup', phase: 'Hookup' })
phase('Systems')
const b2 = await agent(COMMON + SYSTEMS + `\nHookup builder's report:\n${String(b1).slice(0, 6000)}`, { label: 'build:systems', phase: 'Systems' })
phase('Verify')
const v = await agent(`${COMMON}
YOU ARE AN INDEPENDENT VERIFIER of phase 2 (casting), built on branch ${BR} in ${DIR} (cd there; do not change system code; you MAY add tests/test_verify_phase2*.gd and commit them).
What was asked:
${HOOKUP}
${SYSTEMS}
The builders' reports (claims to check, not trust):
HOOKUP: ${String(b1).slice(0, 5000)}
SYSTEMS: ${String(b2).slice(0, 5000)}
Check: run the full physics gate and the Ordan suites yourself; read the code against the doc sections and CLAUDE.md; draw your OWN strokes through the input code (different seeds, sloppier hands, left-handed) and check recognition -> SpellSpec -> mana; try to break it (cancel mid-chain, release with no stroke, mana at 0, wand arm severed mid-cast, two casts in one frame); TRANSLATIONS: check every language file for gaps, English leftovers, wrong word order or gender in a sample of names, and that the font renders CJK/Thai (render one); NO HEBREW: grep player-visible strings for [\\u0590-\\u05FF]; NEVER-HOLLOW and NEVER-BLOCKY still hold. Look at every deliverable (Read PNGs; extract MP4 frames with ffmpeg) and judge it against the step and the style guide.
Return findings with severity and evidence.`, { label: 'verify:phase2', phase: 'Verify', schema: FINDINGS })
phase('Fix')
const real = (v && v.findings || []).filter(f => f.severity !== 'cosmetic')
const f = await agent(`${COMMON}
You are the BUILDER of phase 2 (casting) on branch ${BR} in ${DIR} (cd there). An independent verifier reported the findings below. Reproduce each; fix it if right (re-render affected deliverables in ${SCR}/ and LOOK at them), or dispute with evidence. Cosmetic: fix if cheap. Keep the verifier's tests (add them to GATE.txt). Run the full physics gate and the Ordan suites, commit.
VERIFIER: tests=${v ? v.tests_run : 'none'}
IMAGES: ${v ? v.images_reviewed : 'none'}
FINDINGS: ${JSON.stringify(real)}
COSMETIC: ${JSON.stringify((v && v.findings || []).filter(x => x.severity === 'cosmetic'))}
Return: each finding -> fixed/disputed, final gate counts, the final list of deliverables with one honest line each, remaining known gaps, and doc ambiguities that need the owner's decision.`, { label: 'fix:phase2', phase: 'Fix' })
return { hookup: b1, systems: b2, verify: v, fix: f }
