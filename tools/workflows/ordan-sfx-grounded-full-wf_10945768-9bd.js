export const meta = {
  name: 'ordan-sfx-grounded-full',
  description: 'Guy delegated the choice: pick per event the take (B or C) that fits a voxel game best by an independent judge panel, then rebuild the WHOLE effects set and the destruction chunk bursts in that grounded direction with the open fixes, critic loop, full reel for Guy',
  phases: [
    { title: 'Judge', detail: 'three judges pick B or C per event, with the fixes each pick needs' },
    { title: 'Rebuild', detail: 'every effect in art/audio/sfx and the chunk bursts, by category recipes' },
    { title: 'Critique', detail: 'naturalness, voxel-game fit and polish, integration/tech' },
  ],
}

const CTX = `
Project ORDAN (Godot 4.7.2 wizard duels in voxels). Read CLAUDE.md in /home/user/mage_game (read only), especially the rule
"SOUND EFFECTS FIT A VOXEL GAME, GROUNDED" (real recordings, game-polished; FORBIDDEN: bit-crush/sample-rate reduction, stepped AM,
pitch quantized to a scale, synthesized tuned grains standing in for matter, anything digital, metallic-ringy or toy-like).
Work clone: /home/user/work/sfxgr, branch sound/sfx-grounded (pushed to origin; keep pushing). Guide: docs/style/sound_style.md there.
Tool: tools/sfx_grounded.py (rebuilds takes byte-for-byte: python3 tools/sfx_grounded.py --src /tmp/claude-0/s/000975821764/scratchpad/fresh --ab --reel <stem>).
A/B/C takes for 10 events: art/audio/sfx_ab/<event>_{A,B,C}.wav; the reel Guy got: /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_grounded_abc.{mp3,txt,png}
(the txt ends with a "Still open" list of measured misses).
GUY'S ANSWER: "choose the option that sounds most fitting for a voxel game" - he delegated the pick. Agents cannot hear: decide by
measurement and by reasoning about perception (spectrograms, envelopes, onset density, ring/sine detection, brightness, repetition
risk), and be honest that Guy's ear has the last word.
Open critic findings from the last round (must be resolved in the rebuild): flesh hit C and bone crack C keep a sine-like 65-90 Hz
Kenney body (synthetic 808-like boom); stone step B/C brighter than the raw recording and B has 3 near-identical ticks in 150 ms
(clip-clop risk on the most repeated sound); fire impact has no contact moment (a swelling whoosh, back-to-back hits blur); crash has a
2.5 dB soft saturation on the whole mix (guide allows <= 1 dB on the body only, none on debris) and B/C are half A's length (may sound
small); ice C tail is pitched window-glass tinkle (no CC0 ice recording yet: look for one on reachable hosts - github, raw.githubusercontent,
sourceforge, gitlab, pypi; freesound and archive.org are blocked); lock B claves+bell octave (toy risk); trim_take fades late debris from
its peak.
Other workflows run in other clones (do NOT touch /home/user/work/{breaks,sound,sfxvox,...}). The destruction branch (/home/user/work/breaks,
read only) ships ChunkSound with pre-mixed bursts art/audio/sfx/chunk_burst_<mat>_<size>_<take>.wav (mats ice, marble, stone, ward, wood;
sizes 4, 12, 40, 120, 400; 100 files) made by tools/gen_chunk_bursts.py from the ABANDONED synthetic grain bank, rules in
data/sound_chunks.json (N = k F^0.6 ...), played by scripts/destruction/chunk_sound.gd. Read them there.
Sources: real CC0/public-domain recordings and our own synthesis (synthesis for magic only); no ElevenLabs, no AI/TTS; every source in
art/CREDITS.md. Human voices out of scope. Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`

const PICK = {
  type: 'object',
  properties: {
    picks: { type: 'array', items: { type: 'object', properties: {
      event: { type: 'string' }, take: { type: 'string', enum: ['B', 'C'] }, why: { type: 'string' }, fix: { type: 'string' } },
      required: ['event', 'take', 'why', 'fix'] } },
    general: { type: 'string' },
  },
  required: ['picks', 'general'],
}
const JUDGES = [
  'LENS: voxel-game fit: punchy, readable in a fight, a satisfying crunch of real pieces when things break, short controlled tails, slightly exaggerated weight - the feel of well-liked voxel / destruction games - while staying natural.',
  'LENS: naturalness: which take is least likely to sound weird, synthetic, ringy, toy-like, clicky or processed to a normal player; never stranger than the original A.',
  'LENS: in-game context: repetition over a 90 s duel (footsteps, rubble, hits play hundreds of times), mix against spells and music, variation potential, how the pick scales to the whole category (stone, wood, body, magic...).',
]

phase('Judge')
const judged = (await parallel(JUDGES.map((j, i) => () => agent(CTX + `
TASK (independent judge ${i + 1}; you did not build these). For each of the 10 events in the reel pick B or C for Ordan, with why and the
fix the pick still needs. Measure the takes yourself (art/audio/sfx_ab/). ${j}`, { label: `judge:${i + 1}`, schema: PICK })))).filter(Boolean)

const tally = {}
judged.forEach(j => j.picks.forEach(p => { (tally[p.event] = tally[p.event] || { B: 0, C: 0, fixes: [] }); tally[p.event][p.take]++; tally[p.event].fixes.push(`${p.take}: ${p.fix}`) }))
const decision = Object.entries(tally).map(([ev, t]) => ({ event: ev, take: t.B >= t.C ? 'B' : 'C', votes: `B${t.B}/C${t.C}`, fixes: t.fixes }))
log('picks: ' + decision.map(d => `${d.event}=${d.take}(${d.votes})`).join(', '))

phase('Rebuild')
const REBUILD = `
TASK (sound builder) in /home/user/work/sfxgr. The judge panel's picks per event (majority) with their fixes:
${JSON.stringify(decision)}
Judges' general notes: ${JSON.stringify(judged.map(j => j.general))}
1. Finalize the 10 events from the picked take with every fix (and the open findings in the context).
2. Generalize the picked recipe per category (docs/style/sound_style.md; update the guide where the picks teach something) and REBUILD
   EVERY effect in art/audio/sfx (all ~84 files: casting, school casts/impacts, stone/marble, wood, ice, water, fire, air, telekinesis,
   body hits/bones/sever/stab/cut, footsteps and cloth, ambience loops with clean seams, UI-like cues), keeping every existing file name,
   take count and loop length, so the game code needs no change. Variation: takes differ (different source slices, small pitch/level
   variation, never pitch-quantized).
3. Make grounded chunk bursts for the destruction system: art/audio/sfx/chunk_burst_<mat>_<size>_<take>.wav for mats ice, marble, stone,
   ward, wood and sizes 4, 12, 40, 120, 400 with the same take counts and comparable lengths/loudness as the breaks branch's files (read
   /home/user/work/breaks/tools/gen_chunk_bursts.py and data/sound_chunks.json for the rules), built from REAL recorded debris (stone
   chips, wood splinters, ice/glass, the ward as an organic magical shatter), scattered with natural (irregular) timing - no grains.
   Put the generator in tools/ (e.g. extend tools/sfx_grounded.py with --chunks) so it can be re-run.
4. Update art/CREDITS.md, keep Godot .import files consistent (run $G --headless --path . --import with
   G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64), run the suites ($G --headless --path . --script res://tests/run_suites.gd).
5. Deliver for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_final_reel.mp3 (every event once, grouped by category, short gaps,
   at game loudness) with sfx_final_reel.txt (order and times), and sfx_final_before_after.mp3 (the 10 key events: original A then final,
   loudness-matched) with its txt.
Commit and push. Return per category what you did, measurements, and anything still open.`

let built = await agent(CTX + REBUILD, { label: 'rebuild:all' })
const CRIT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    issues: { type: 'array', items: { type: 'object', properties: {
      file: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } },
    summary: { type: 'string' },
  },
  required: ['pass', 'issues', 'summary'],
}
const LENSES = [
  'LENS: naturalness. Hunt across ALL rebuilt files for anything weird, synthetic, ringy, toy-like, zippered, clicky, phasey, hissy, muddy, or from the FORBIDDEN list; cut-off tails; loop seams.',
  'LENS: voxel-game fit and polish: punch, weight, crunch of real pieces, short tails, readability in a fight, variation across takes (no machine-gun repeats), consistency of the whole set as one world, chunk bursts by size and material.',
  'LENS: integration/tech: every original file name, take count and loop length kept; chunk bursts match the breaks branch names/counts/lengths; loudness per category on the guide targets; .import files; suites green; CREDITS complete and licences verified; reels fair and their txt timings correct.',
]
let round = 0, crit = []
while (round < 3) {
  round++
  phase('Critique')
  crit = (await parallel(LENSES.map((l, i) => () => agent(CTX + `
TASK (independent critic, round ${round}; you did not build this). Judge /home/user/work/sfxgr (art/audio/sfx, tools, CREDITS) and the
reels sfx_final_*. Builder's report: ${built}
${l} Measure yourself (scratch /tmp/claude-0/s/000975821764/scratchpad/sfxfin_c${i}_r${round}/). Pass only if nothing in your lens would
make Guy say it sounds weird or cheap.`, { label: `critic:${i + 1}:r${round}`, phase: 'Critique', schema: CRIT })))).filter(Boolean)
  log(`round ${round}: ` + crit.map(c => c.pass ? 'pass' : 'fail').join(', '))
  if (crit.length === LENSES.length && crit.every(c => c.pass)) break
  if (round === 3) break
  phase('Rebuild')
  built = await agent(CTX + REBUILD + `
FIX ROUND: the rebuild exists; fix these independent critics' findings and re-render the reels:
${JSON.stringify(crit.map(c => ({ summary: c.summary, issues: c.issues })))}`, { label: `rebuild:fix:r${round}` })
}
return { decision, judged, built, rounds: round, critics: crit }
