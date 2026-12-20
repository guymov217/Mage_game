export const meta = {
  name: 'ordan-combinations-pass2-unique',
  description: 'Guy: every one of the 784 school combinations unique, and many more named (150-250). Uniqueness audit, rewrite all rows in batches (fragments), cross-batch uniqueness critic + physics/balance critic, integrate into data/grammar/DESIGN, translate new name parts in 16 languages, tests, charts for Guy',
  phases: [
    { title: 'Audit', detail: 'near-duplicate clusters among the 784 pairs; naming budget; open fixes' },
    { title: 'Rows', detail: 'rewrite every subject row so each pair is unique; name many more' },
    { title: 'Critics', detail: 'uniqueness + physics/balance critics, fix' },
    { title: 'Integrate', detail: 'data, grammar, DESIGN, tests' },
    { title: 'Translate', detail: 'new name parts in 16 languages + critic' },
    { title: 'Charts', detail: 'matrix and named-reaction pages for Guy' },
  ],
}
const W = '/home/user/work/combos'
const FR = '/tmp/claude-0/s/000975821764/scratchpad/combos2'
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const CTX = `
Project ORDAN (Godot 4.7.2 physics wizard duels in voxels on Wrecksmith's physics layer). Read CLAUDE.md first.
Guy's request: "תראה שאתה מייצר גם כמה שיותר שילובים בין האסכולות ששחקנים יוכלו להשתמש בהם והשילובים מוגדרים". Pass 1 (done, branch
design/combinations at ${W}, HEAD 77b80b4, pushed) defined all 784 ordered pairs (28 subjects x 28 payloads, doubles included) in
data/interactions.json "matrix" (fields subject, payload, kind double/named/plain, name, mvp, tier, result, mechanic, forms, counter, vfx,
risk): 28 doubles, 54 named mixed pairs (34 names), 702 plain. DESIGN section "מטריצת השילובים" has the rules (subject = body, payload =
contact, order matters, physics first from property vectors, payload_share, cost, doubles, chaos, alchemy materials...).
GUY'S NEW DECISIONS (verbatim "1.כן 2.כן, שכל צירוף יהיה ייחודי"):
 1. Magma and Blizzard ARE MVP (confirmed: drop the "pending Guy" marks).
 2. Do the second pass: many more named reactions (target 150-250 named mixed pairs, every name earned by a genuinely distinct phenomenon),
    AND EVERY ONE OF THE 784 COMBINATIONS UNIQUE: no two pairs may play the same (same result, same mechanic, same counter-play, same look).
    A plain pair stays plain-named (two adjectives) if it has no new phenomenon, but it still needs its own distinct hook: a mechanic, an
    interaction with the world or the body, a form behaviour, or a counter that no other pair has, derived from physics (the property vectors)
    and the order rule, not invented arbitrarily, and readable by the foe (glyph colours, shape language, sound).
Lead decisions (apply them): lightning's school part 'Storm' becomes 'Shock' and sound's 'Thunder' becomes 'Echo' if pass 1's critics
flagged those clashes (a one-part retranslation in 16 languages); every "never the head" / "the neck is never taken" exception in the matrix
goes (CLAUDE.md: every part, the head included, can be severed, with DESIGN's two-stage / one-part-per-spell guards; and a great cut can split
the trunk in two). AIR AND TELEKINESIS NEVER LOOK OR ACT ALIKE (CLAUDE.md) in any pair. Every hit takes voxels at the impact point and knocks
back by power (CLAUDE.md): mechanics must be consistent with that. No Harry Potter names or words; names short, evocative, original,
translatable; built from translated parts (a named reaction is one part).
Sources: ${W}/data/interactions.json, data/schools.json, data/tuning.json, docs/DESIGN.md (Hebrew: "דקדוק הקסמים", "מטריצת השילובים",
the element table, the academy schools table, the blades chapter), scripts/casting/grammar/grammar.gd (matrix_entry, reaction_name,
name_parts), i18n/spells/catalog.json + i18n/spells/<lang>.json, tests/casting/test_combinations.gd, test_spell_names.gd.
Git: work in ${W} on design/combinations; push with git push origin design/combinations (retry on network errors). Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Checks: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; $G --headless --path . --import; $G --headless --path . --script res://tests/run_suites.gd
(memory is tight: one Godot process at a time). No model names in repo files.
`
const SUBJ = ['fire','water','earth','air','ice','lightning','telekinesis','levitation','metal','blades','psychic','shadow','necromancy','life','blood','arcane','time','gravity','space','alchemy','size','illusion','sound','nature','light','animation','chaos','beast']
phase('Audit')
const audit = await agent(CTX + `
TASK (auditor). Read the matrix. First check the real list of 28 school ids in data/schools.json (my guessed list: ${SUBJ.join(', ')}; use the
real ids). Find every near-duplicate cluster among the 784 pairs (same result/mechanic/counter/look up to wording: e.g. "X-ball that also does
the payload's plain effect" repeated across subjects), every pair whose hook is just the payload's default effect, every leftover pass-1 open
item (pending Guy marks, Storm/Thunder clashes, head exceptions, materials missing like glass). Write ${FR}/audit.md (mkdir -p ${FR}) with:
the real school ids in 7 batches of 4 subjects; the clusters; a naming budget (which pairs most deserve new names, aiming at 150-250 named
mixed pairs in total, spread over all schools, MVP schools first); a uniqueness checklist (the dimensions a hook can differ on). Return the
7 batches as JSON lines at the end and a short summary.`, { label: 'audit' })

const B = { type: 'object', properties: { batches: { type: 'array', items: { type: 'array', items: { type: 'string' } } } }, required: ['batches'] }
const bj = await agent(`Extract the 7 batches of school ids (arrays of strings) from this auditor report. Return them.\n\n${audit}`, { label: 'batches', schema: B, effort: 'low' })
const batches = (bj && bj.batches && bj.batches.length) ? bj.batches : [SUBJ.slice(0,4),SUBJ.slice(4,8),SUBJ.slice(8,12),SUBJ.slice(12,16),SUBJ.slice(16,20),SUBJ.slice(20,24),SUBJ.slice(24,28)]
log(`batches: ${batches.map(b => b.join('/')).join(' | ')}`)

phase('Rows')
const rows = await pipeline(batches, (b, _, i) => agent(CTX + `
AUDIT: read ${FR}/audit.md.
TASK (row designer ${i + 1}/${batches.length}). Rewrite the matrix rows whose SUBJECT is one of: ${b.join(', ')} (28 payloads each, the double
included). Keep every pass-1 named reaction unless it breaks a rule (say why). Make every pair unique per the audit's checklist; name the pairs
that earn a name (your share of the 150-250 budget; MVP schools first); give each new name a one-line translator note. Before you write, read
every other fragment already in ${FR}/rows_*.json and avoid their hooks and names (uniqueness is across the whole matrix). Write ONLY the file
${FR}/rows_${i + 1}.json: a JSON array of full matrix entries (same fields as data/interactions.json matrix, plus "hook": a one-line statement
of what makes this pair unique, and "name_note" for new names). Do not touch the git clone. Return counts (named, plain, doubles) and the new
names list.`, { label: `rows:${b.join('/')}`, phase: 'Rows' }))

const V = { type: 'object', properties: { pass: { type: 'boolean' }, findings: { type: 'array', items: { type: 'object', properties: {
  pairs: { type: 'string' }, problem: { type: 'string' }, fix: { type: 'string' } }, required: ['pairs', 'problem', 'fix'] } }, summary: { type: 'string' } },
  required: ['pass', 'findings', 'summary'] }
for (let round = 1; round <= 3; round++) {
  phase('Critics')
  const vs = (await parallel([
    () => agent(CTX + `TASK (independent uniqueness critic, round ${round}). Read all ${FR}/rows_*.json (784 entries expected: check the count and that
every ordered pair appears once). Hunt near-duplicates across the WHOLE matrix: compare hooks, mechanics, counters and looks; any two pairs that
would play or read the same to a player are a finding (name both pairs, propose a distinct hook for one). Also names that collide, are too
similar, are Harry-Potter-ish, or do not fit the phenomenon. Air vs telekinesis alike anywhere is a finding. pass = no findings of substance.`,
      { label: `critic:unique:r${round}`, phase: 'Critics', schema: V }),
    () => agent(CTX + `TASK (independent physics and balance critic, round ${round}). Read all ${FR}/rows_*.json. Check each against the property
vectors and the order rule (does the subject really set the body and the payload the contact?), the cost and power rules, the control and zone
caps, the guards (one part severed per spell, traps never sever), no unreadable or unfair control chains, no infinite loops, determinism; and
that a unique hook is not arbitrary. Name the pairs and the fix. pass = no findings of substance.`,
      { label: `critic:physics:r${round}`, phase: 'Critics', schema: V }),
  ])).filter(Boolean)
  const issues = vs.flatMap(v => v.findings)
  log(`round ${round}: ${vs.map(v => v.pass ? 'pass' : 'fail').join(', ')}, ${issues.length} findings`)
  if (vs.length === 2 && vs.every(v => v.pass)) break
  if (round === 3) { log('critics round 3 not passed: findings carried to the report'); break }
  await agent(CTX + `TASK (row fixer, round ${round}). Apply these independent findings by editing the relevant ${FR}/rows_*.json files in place
(keep the JSON valid, every pair once). Findings: ${JSON.stringify(issues)}
Return what you changed and anything you rejected with the reason.`, { label: `fix:r${round}`, phase: 'Critics' })
}

phase('Integrate')
const integ = await agent(CTX + `TASK (integrator) in ${W}. Merge ${FR}/rows_*.json into data/interactions.json "matrix" (784 entries, keep field
order; keep "hook"; drop "name_note" into the catalog's translator notes), add the new English name parts to i18n/spells/catalog.json (with
notes), apply Storm->Shock / Thunder->Echo if decided, update grammar.gd only if needed, update DESIGN "מטריצת השילובים" (Hebrew, the doc's
voice): the uniqueness rule "(החלטה של גיא)", the new counts, the full table of named reactions, Magma and Blizzard MVP confirmed "(החלטה של
גיא)", head exceptions removed. Extend tests/casting/test_combinations.gd: every pair has a non-empty unique hook, no two hooks equal, every
named pair's name part exists, counts. Run the suites (one process). Commit (the English parts may leave other languages failing test_loc /
spell-name tests until the translate stage: say so in the commit) and push. Return counts, the new names list and test results.`, { label: 'integrate' })

phase('Translate')
const LG = [['zh_CN','zh_TW','ja','ko','th'], ['ru','uk','pl','de','tr'], ['es','es_419','pt_BR','fr','it']]
await pipeline(LG, (g) => agent(CTX + `Integrator report: ${integ}
TASK (translator for ${g.join(', ')}) in ${W}. Translate every new or changed spell-name part (and Storm/Thunder replacements if applied) into
${g.join(', ')} in i18n/spells/<lang>.json following each language's rules in the existing files (combining forms, gender, word order the name
system uses). Stage and commit ONLY your five files (other translators work in parallel), push. Run the spell-name suite. Return results.`,
  { label: `translate:${g[0]}`, phase: 'Translate' }))
const tcrit = await agent(CTX + `TASK (translation critic) in ${W}. Check the new parts in all 16 languages: every key present, combining forms right,
no clashes, sample 40 full spell names per language through the name system for grammar and sense; fix real errors; run all suites; commit and
push. Return results.`, { label: 'translate:critic', phase: 'Translate' })

phase('Charts')
const charts = await agent(CTX + `TASK (charts for Guy). From ${W}/data/interactions.json make PNG charts (python matplotlib or PIL, readable on a
phone, English labels, colour per school family): ${SH}/combos2_matrix.png (28x28 grid: doubles, named, plain marked; MVP outlined) and
${SH}/combos2_named_N.png pages listing every named reaction: name, subject > payload, one-line result. Return the file list.`, { label: 'charts', phase: 'Charts' })
return { integ, tcrit, charts }
