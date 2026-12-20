export const meta = {
  name: 'ordan-school-combinations',
  description: 'Guy: as many usable school combinations as possible, all defined. Define every ordered pair of the 28 schools (subject then payload, 784 incl. self-doubles) with result, mechanic, name, counter, VFX note; critics for physics consistency, balance, uniqueness; write data + DESIGN chapter + 16-language names + tests + a matrix chart for Guy',
  phases: [
    { title: 'Rules', detail: 'the composition rules: how a subject and a payload combine' },
    { title: 'Define', detail: '7 agents, 4 subject schools each x 28 payloads' },
    { title: 'Critique', detail: 'physics consistency, balance, uniqueness/readability' },
    { title: 'Fix', detail: 'redefine flagged pairs' },
    { title: 'Integrate', detail: 'data, DESIGN chapter, name parts, tests, matrix chart' },
    { title: 'Translate', detail: 'name parts in 15 languages, then a translation critic' },
  ],
}

const SCHOOLS = ['fire','water','earth','air','ice','lightning','telekinesis','levitation','metal','psychic','shadow','necromancy','life','blood','arcane','time','blades','gravity','space','alchemy','size','illusion','sound','nature','light','animation','beasts','chaos']
const GROUPS = [
  ['fire','water','earth','air'], ['ice','lightning','telekinesis','blades'], ['levitation','metal','psychic','shadow'],
  ['necromancy','life','blood','arcane'], ['time','gravity','space','alchemy'], ['size','illusion','sound','nature'], ['light','animation','beasts','chaos'],
]
const SRC = '/home/user/work/combos'
const CTX = `
Project ORDAN (Godot 4.7.2 physics wizard duels in voxels on Wrecksmith's physics layer). Guy's request (verbatim, Hebrew): "תראה שאתה מייצר
גם כמה שיותר שילובים בין האסכולות ששחקנים יוכלו להשתמש בהם והשילובים מוגדרים" = make as many combinations between the schools as possible that
players can use, and every combination defined.
Source of truth: docs/DESIGN.md (Hebrew): "דקדוק הקסמים" (the order rule: the FIRST symbol is the SUBJECT = the spell's body and how it moves;
the SECOND is the PAYLOAD = what happens on contact; air-then-fire = wind carrying flames, a wide fire cone that pushes; fire-then-air = a fireball
that explodes into a blast wave), "כל אלמנט הוא תכונה פיזיקלית" (no arbitrary rock-paper-scissors: results come from material properties - heat,
wet, charge, mass, cold, sharpness...), "אינטראקציות בין אלמנטים", the schools chapters (17 launch incl. Blades, 11 academy; each school's engine
behaviour, signature, weakness, counter), the Blades chapter, "אינטראקציות חדשות" for the academy schools, balance-risk tables, MVP table.
Data: data/schools.json (28 schools), data/interactions.json (today only 15 pairs + 2 order rules + 5 world rules), data/endings.json (8 forms:
burst, bolt, beam, wall, nova, rune, raise/pit, imbue), data/tuning.json, data/materials.json; the name system: data/spell_names.json,
i18n/spells/catalog.json and i18n/spells/<code>.json (names are built from translated PARTS: school adjective + form noun, a size word; a named
mixture like "Steam" replaces the adjectives; 16 languages en, zh_CN, ru, es, es_419, pt_BR, de, ja, fr, pl, ko, zh_TW, tr, it, uk, th).
Code: scripts/casting/grammar/ (RecognitionResult -> SpellSpec, name_parts), scripts/spells/ (spell_hits, matter: what each element does on a hit).
Work clone: ${SRC} (branch design/combinations, made from origin/design/blades-names, which has the 28 schools and the name system). Read CLAUDE.md
there: no Harry Potter names/words/symbols (all names original); no Hebrew in the game; no magic numbers (tuning keys with doc section or impl).
Pairs are ordered (subject, payload); a school with itself ("double") is also defined (an empowered/doubled version, its own result).
Every result must be something the engine's physics can produce from existing systems (fire, wet, freeze, push, grab, cut, mass, charge, gravity,
portals, transmutation, scale, illusions, sound waves, vines, light, animated objects, summoned beasts...), described concretely.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy go to /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`

const PAIR = {
  type: 'object',
  properties: {
    subject: { type: 'string' }, payload: { type: 'string' },
    named: { type: 'boolean', description: 'true if this pair is a distinct reaction with its own name; false if it composes plainly (subject body + payload effect)' },
    name_en: { type: 'string', description: 'English name part (one or two words, original, evocative, translatable) when named; else empty' },
    result: { type: 'string', description: 'what the player sees and what it does to the foe and the world, concrete, one or two sentences' },
    mechanic: { type: 'string', description: 'which engine systems and how (e.g. Fire.tick on contact, wet state, push impulse, joint lock, cut depth...)' },
    forms: { type: 'string', description: 'the notable differences across forms (bolt/burst/beam/wall/nova/rune/raise/imbue), short' },
    counter: { type: 'string', description: 'what stops or answers it' },
    vfx: { type: 'string', description: 'one line: how it reads on screen in 0.5 s (body shape of the subject, payload colour/pattern on contact)' },
    risk: { type: 'string', description: 'balance or readability risk, or empty' },
  },
  required: ['subject', 'payload', 'named', 'name_en', 'result', 'mechanic', 'forms', 'counter', 'vfx', 'risk'],
}
const PAIRS = { type: 'object', properties: { pairs: { type: 'array', items: PAIR } }, required: ['pairs'] }

phase('Rules')
const rules = await agent(CTX + `
TASK (combination system designer). First set up the clone: git clone https://github.com/guymov217/Mage_game.git ${SRC} (or /home/user/mage_game as
a local source then set origin to the GitHub URL), git checkout -b design/combinations origin/design/blades-names. Read the sources above.
Write the COMPOSITION RULES that make all 784 ordered pairs definable and consistent (return them as text; do not write data yet):
- the general rule: what the subject contributes (body, motion, mass, how it travels and lands per form) and what the payload contributes (contact
  effect), how strength and cost combine, how order changes the result, what a school doubled with itself does;
- the property table per school (state, mass, heat, wet, charge, cold, sharpness, force type, mind/life/meta effects) that the reactions follow;
- when a pair is a NAMED reaction (a real new phenomenon: steam, mud, magma...) vs a plain composition (e.g. "Stone ... with Fire payload": a burning
  rock), and the naming style (original, short, evocative, translatable to 16 languages, no existing-franchise words);
- the existing 15 pairs and 2 order rules stay as they are (same names);
- MVP = both schools among fire, water, earth, air, ice, telekinesis, blades;
- balance guards (no pair beats all counters; strong pairs cost more; DESIGN's balance tables) and readability rules (each named reaction has a
  distinct look; the subject's shape language stays readable).
Commit nothing. Return the rules as compact text (at most about 1500 words).`, { label: 'rules' })

phase('Define')
const defined = await pipeline(GROUPS, (g) => agent(CTX + `
COMPOSITION RULES (follow exactly):
${rules}
TASK (combination definer). The clone exists at ${SRC} (read only for you). Define EVERY ordered pair whose SUBJECT is one of: ${g.join(', ')},
with EVERY payload in: ${SCHOOLS.join(', ')} (28 payloads each, including the school itself = doubled). That is ${g.length * 28} pairs.
Keep the 15 existing pairs and 2 order rules exactly as data/interactions.json names them (for an "order: any" pair, both orders share the reaction
but the subject still sets the body). Make results concrete and different from each other; prefer real reactions; name a pair only when it is a
distinct phenomenon. Return all pairs.`, { label: `define:${g[0]}+${g.length - 1}`, phase: 'Define', schema: PAIRS }))

let all = defined.filter(Boolean).flatMap(r => r.pairs)
log(`defined ${all.length} of 784 pairs, named ${all.filter(p => p.named).length}`)

const CRIT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    issues: { type: 'array', items: { type: 'object', properties: {
      subject: { type: 'string' }, payload: { type: 'string' }, problem: { type: 'string' }, fix: { type: 'string' } }, required: ['subject', 'payload', 'problem', 'fix'] } },
    summary: { type: 'string' },
  },
  required: ['pass', 'issues', 'summary'],
}
const LENSES = [
  'LENS: physics consistency. Every result follows the composition rules and the schools\' properties; order (subject vs payload) is applied the same way everywhere; A->B and B->A differ in the right way; the mechanic uses real engine systems; doubles are sensible. Also list any missing pair (subject, payload) of the 784.',
  'LENS: balance and counters. No pair is unanswerable or dominant; cost and counters line up with DESIGN; dangerous loops (stunlocks, instant kills, unblockable + invisible) are flagged with a concrete fix; MVP flags correct.',
  'LENS: uniqueness, readability and naming. No two pairs play the same; every named reaction is a distinct phenomenon with a distinct look; names are original (no Harry Potter or other franchise words), short, evocative and translatable; no duplicate names; plain compositions are not over-named.',
]
const keyOf = p => `${p.subject}>${p.payload}`
let crit = []
for (let round = 1; round <= 2; round++) {
  phase('Critique')
  const listing = JSON.stringify(all.map(p => [p.subject, p.payload, p.named ? p.name_en : '', p.result, p.counter, p.risk]))
  crit = (await parallel(LENSES.map((l, i) => () => agent(CTX + `
COMPOSITION RULES: ${rules}
TASK (independent critic, round ${round}; you did not define these). All defined pairs as [subject, payload, name, result, counter, risk]:
${listing}
${l} Return concrete issues per pair with the fix.`, { label: `critic:${i + 1}:r${round}`, phase: 'Critique', schema: CRIT })))).filter(Boolean)
  const issues = crit.flatMap(c => c.issues)
  log(`round ${round}: ${crit.map(c => c.pass ? 'pass' : 'fail').join(', ')}; ${issues.length} issues`)
  if (!issues.length) break
  phase('Fix')
  const bySubject = {}
  issues.forEach(x => { const g = GROUPS.findIndex(gr => gr.includes(x.subject)); const k = g < 0 ? 0 : g; (bySubject[k] = bySubject[k] || []).push(x) })
  const fixed = await pipeline(Object.keys(bySubject), (gk) => agent(CTX + `
COMPOSITION RULES: ${rules}
TASK (combination definer, fix round ${round}). Redefine ONLY the pairs these independent critics flagged (subjects in ${GROUPS[gk].join(', ')}), and add any
missing pair listed. Current definitions of these subjects' pairs:
${JSON.stringify(all.filter(p => GROUPS[gk].includes(p.subject)))}
Issues: ${JSON.stringify(bySubject[gk])}
Return the corrected and added pairs only.`, { label: `fix:${GROUPS[gk][0]}:r${round}`, phase: 'Fix', schema: PAIRS }))
  const repl = new Map()
  fixed.filter(Boolean).flatMap(r => r.pairs).forEach(p => repl.set(keyOf(p), p))
  const seen = new Set(all.map(keyOf))
  all = all.map(p => repl.get(keyOf(p)) || p)
  repl.forEach((p, k) => { if (!seen.has(k)) all.push(p) })
  log(`after fix ${round}: ${all.length} pairs`)
}

phase('Integrate')
const integ = await agent(CTX + `
COMPOSITION RULES: ${rules}
TASK (integrator) in ${SRC} on branch design/combinations. The final pair definitions (JSON) are in the file you must first write from this
listing: /tmp/claude-0/s/000975821764/scratchpad/combos_pairs.json with content:
${JSON.stringify(all)}
1. data/interactions.json: keep its existing structure and the existing 15 pairs / 2 order rules / world rules; add the full ordered matrix (a new
   "matrix" list or extend "pairs"/"order_rules" in the shape the grammar reads - read scripts/casting/grammar/ first) so EVERY (subject, payload)
   of the 784 resolves to a defined result, name parts and mvp flag. Add tuning keys only where numbers are new (impl: true with a doc section).
2. Grammar: make the grammar resolve any two-school spell to its matrix entry (named reaction -> its name part; plain -> composed name), with
   unit tests (every pair resolves; order matters where defined; existing names unchanged; MVP pairs flagged).
3. i18n/spells/catalog.json: add the English name part of every NEW named reaction (the 15 languages are done by the next stage; leave their
   entries out for now but list the new keys in /tmp/claude-0/s/000975821764/scratchpad/combos_new_keys.json).
4. docs/DESIGN.md (Hebrew, the doc's voice): a new section "מטריצת השילובים" in "דקדוק הקסמים": the composition rules, the count (how many
   named reactions, how many usable two-school spells: pairs x forms x modifiers), a table of all NAMED reactions (subject, payload, name, what
   it does, counter), and a pointer to data/interactions.json for the full matrix; update counts elsewhere if they change.
5. A chart for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/combos_matrix.png (28x28 grid, subject rows / payload columns, family-grouped,
   named cells labelled with the English name, MVP block highlighted, readable at full size; matplotlib) and combos_named.png (a clean table
   of the named reactions with one-line effects, maybe several pages combos_named_1.png...).
Run $G --headless --path . --import and $G --headless --path . --script res://tests/run_suites.gd (G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64);
the spell-name suite will report the missing translations - that is expected until the next stage, but everything else must pass.
Commit (do not push yet). Return what you did, the counts, and the list of new name keys.`, { label: 'integrate' })

phase('Translate')
const LANGS = [['zh_CN', 'zh_TW', 'ja', 'ko', 'th'], ['ru', 'uk', 'pl', 'de', 'tr'], ['es', 'es_419', 'pt_BR', 'fr', 'it']]
await pipeline(LANGS, (ls) => agent(CTX + `
TASK (translator for ${ls.join(', ')}) in ${SRC}. The integrator added new spell name parts (keys in
/tmp/claude-0/s/000975821764/scratchpad/combos_new_keys.json, English in i18n/spells/catalog.json). Integrator report: ${integ}
Translate every new part into ${ls.join(', ')} in i18n/spells/<code>.json following data/spell_names.json's per-language rules (gender, forms,
combining forms, compounds) exactly as the existing parts do; evocative, natural for a fantasy game in that language, original (no franchise terms).
Write only your languages' files. Run the spell-name suite for your languages if possible. Commit your files (git add only them). Return a
short report.`, { label: `translate:${ls[0]}`, phase: 'Translate' }))

const tcrit = await agent(CTX + `
TASK (independent translation and integration critic) in ${SRC}. Check: every language has every new key; spellings and grammar (agreement, word
order) by sampling 40 rendered names per language through the name system; no English left in non-English files; no Latin letters in non-Latin
languages; no Hebrew; all suites pass ($G --headless --path . --script res://tests/run_suites.gd, G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64).
FIX what you find yourself (you may edit), re-run, then commit and push the branch (git push -u origin design/combinations, retry on network
errors). Return what you checked, fixed, and the final counts.`, { label: 'translate:critic' })

return { rules, count: all.length, named: all.filter(p => p.named).length, critics: crit.map(c => ({ pass: c.pass, summary: c.summary })), integ, tcrit }
