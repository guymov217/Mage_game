export const meta = {
  name: 'ordan-sfx-grounded',
  description: 'Guy found the processed voxel SFX "very weird and not good": diagnose exactly why, set a grounded game-polished direction, build an A/B/C comparison of key sounds for Guy to choose, with independent critics',
  phases: [
    { title: 'Diagnose', detail: 'what in the restyle sounds weird; what well-liked voxel games actually do' },
    { title: 'Direction', detail: 'rewrite docs/style/sound_style.md as grounded, game-polished' },
    { title: 'Build', detail: 'A (original) / B (grounded polish) / C (grounded, more crunch) for key events' },
    { title: 'Critique', detail: 'independent naturalness and game-polish critics, fix loop' },
  ],
}

const CTX = `
Project: ORDAN, physics wizard duels in voxels (Godot 4.7.2). Main checkout /home/user/mage_game (branch main; read CLAUDE.md there:
the rule "SOUND EFFECTS FIT A VOXEL GAME, GROUNDED" was just rewritten and is now binding).
History: Guy (the owner) asked that sound effects fit a voxel game and not sound fully real-world. A first restyle
(branch sound/sfx-voxel, clone /home/user/work/sfxvox, commits bf8b212, 6ba7778, 544e809; guide docs/style/sound_style.md there;
builder tool there under tools/) processed every effect with: a parallel bit-crush / sample-rate-reduction layer, stepped
sample-and-hold amplitude modulation, pitch quantized to a scale, synthesized "tuned grains" (2-6 ms excitations into modes)
as a chunk layer, saturation, joint loudness levelling. Guy listened to the before/after and said the processed version
"sounds really, really weird and not good". That restyle is abandoned. The ORIGINAL set (before the restyle) is at commit 1446ef8
on branch sound/sfx (clone /home/user/work/sfx; art/audio/sfx/*.wav, made by tools/gen_sfx.py from CC0 recordings + synthesis;
sources in art/CREDITS.md). A CC0 sample stash is at /home/user/work/samples_cc0. Another workflow is working in /home/user/work/sound
(sound/first-pass) - do NOT touch that clone or /home/user/work/sfxvox (read only).
Your work happens in a NEW clone: /home/user/work/sfxgr on a new branch sound/sfx-grounded created from sound/sfx at 1446ef8
(git clone /home/user/work/sfx /home/user/work/sfxgr if it does not exist, then checkout -b sound/sfx-grounded 1446ef8; set its
origin to the same GitHub remote as /home/user/work/sfx and push the branch with git push -u origin sound/sfx-grounded).
Sources rule: real CC0 / public-domain recordings and our own synthesis only; no ElevenLabs, no AI/TTS. Record every source in
art/CREDITS.md. Network allows github.com, raw.githubusercontent.com, pypi etc.; freesound/archive.org are NOT reachable.
Human voices are out of scope here.
Honest limitation: agents cannot hear. Judge with spectrograms, envelopes, measurements (crest factor, attack, tail length,
centroid, HF share, inharmonicity/ringing modes, quantization noise floor, AM steps), and by reasoning about how listeners
perceive these features. Guy's ear is the final judge; nothing here is "passed" without him.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Never put model names in repo files. Deliverables for Guy go to /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`

const FINDINGS = {
  type: 'object',
  properties: {
    summary: { type: 'string' },
    causes: { type: 'array', items: { type: 'object', properties: {
      cause: { type: 'string' }, evidence: { type: 'string' }, severity: { type: 'string' } }, required: ['cause', 'evidence'] } },
    keep: { type: 'array', items: { type: 'string' } },
  },
  required: ['summary', 'causes'],
}

phase('Diagnose')
const [diag, research] = await parallel([
  () => agent(CTX + `
TASK (diagnosis, read-only except scratch files under /tmp/claude-0/s/000975821764/scratchpad/sfxgr_diag/):
Compare every event of the original set (/home/user/work/sfx @1446ef8, art/audio/sfx) with the restyled one
(/home/user/work/sfxvox @544e809, art/audio/sfx). Also open /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_before_after_r2.mp3
(the exact file Guy heard: each sound original then processed). Work out precisely WHICH processing steps make the restyled set sound
weird, unnatural, digital or bad to a normal listener, with measured evidence (e.g. audible quantization noise / aliasing, stepped
"zipper" envelopes, metallic modal ringing of synthetic grains, pitch-quantized tones, over-compressed/levelled dynamics, lost body,
harsh HF, unnatural cut tails). Rank causes by how much they hurt. Also list what in the ORIGINAL set is already good and what in it
is genuinely weak (too long reverb, mud, hiss beds, boomy steps...), so the new pass fixes real problems only.`, { label: 'diagnose:artifacts', schema: FINDINGS }),
  () => agent(CTX + `
TASK (research, write notes to /tmp/claude-0/s/000975821764/scratchpad/sfxgr_diag/research.md):
How do well-liked voxel / blocky-world games and physical-destruction games make their sound effects (e.g. Teardown, Minecraft,
other voxel destruction or block games)? Use web search and any public talks, interviews, devlogs, postmortems. Principles only:
recorded vs synthesized, layering (impact / body / debris), how destruction debris is sounded, tail length and room, loudness and
punch, variation (pitch/volume randomization, round-robins), how "stylized but not weird" is achieved, how magic/fantasy spell sounds
are usually built in games (organic layered sources, not chip-like). We never copy any game's sounds; we only learn principles.
Return the principles as findings (cause = principle, evidence = source).`, { label: 'diagnose:research', schema: FINDINGS }),
])

phase('Direction')
const direction = await agent(CTX + `
TASK (sound director): in /home/user/work/sfxgr, rewrite docs/style/sound_style.md (copy the old one from /home/user/work/sfxvox as a
starting point for structure only) into the GROUNDED, game-polished direction of the CLAUDE.md rule. Inputs:
DIAGNOSIS: ${JSON.stringify(diag)}
RESEARCH: ${JSON.stringify(research)}
The guide must: open with Guy's correction; state the shared pipeline (source selection, trim, transient shaping, EQ cleanup of mud
and hiss, layering, light saturation only where it adds weight, a short court room instead of long reverbs, loudness targets, take
variation); per category (casting/magic, stone, wood, ice, water, fire, air, telekinesis, body hits/bones, footsteps/cloth, ambience,
UI cues) give concrete recipes built from real recordings (and organic synthesis for magic only); define the "breaking" layer as real
recorded small debris (stone chips, wood splinters, ice) layered and scattered in time, not synthesized grains; keep a FORBIDDEN list
matching the rule; give measurable targets AND naturalness checks (no quantization noise, no stepped envelopes, no metallic ring
unless the material is metal). Keep it readable (no more than ~350 lines). Commit it on sound/sfx-grounded and push.
Return a short summary of the direction and the list of 8-10 representative events you choose for Guy's A/B (cover: column break/crash,
rubble, wood hit/break, a body hit and a bone crack, a stone footstep, a cast spark or lock, a spell impact (fire), ice shatter, Ward crack).`,
  { label: 'direction:guide' })

phase('Build')
const BUILD = `
TASK (builder) in /home/user/work/sfxgr (branch sound/sfx-grounded). Follow docs/style/sound_style.md there (just rewritten).
Director's summary and chosen events: ${direction}
For each chosen event make two new versions, keeping the original as A:
  A = the original take from @1446ef8 (unchanged),
  B = grounded polish (the guide, moderate: real recordings, cleaned, punchy, short room, real debris layer where it breaks),
  C = grounded but a step more game-stylized (more weight and punch, a denser and crunchier real-debris layer, slightly brighter and
      tighter) - still natural, still nothing from the FORBIDDEN list.
Write a reusable tool (tools/sfx_grounded.py or extend tools/gen_sfx.py) so the full set can be rebuilt the same way later; fetch any
extra CC0 recordings you need from reachable hosts (github-hosted CC0 packs etc.), verify their licence, record them in art/CREDITS.md.
Put the A/B/C takes in art/audio/sfx_ab/<event>_{A,B,C}.wav (do NOT replace art/audio/sfx yet - Guy chooses first).
Render the comparison for Guy:
  /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_grounded_abc.mp3 : for each event: A, 0.6 s gap, B, 0.6 s gap, C, then 1.5 s gap;
      a soft 2-note marker (not a beep - a gentle tuned knock) before each NEW event so Guy can count; loudness-matched A/B/C within
      1 LU so louder never wins by itself.
  /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_grounded_abc.txt : the order and start time of every event and take.
  /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_grounded_abc.png : spectrograms of A/B/C per event in a grid.
Commit and push. Return what you built per event (sources and processing in one line each) and the measurements.`

const CRIT_SCHEMA = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['pass', 'fix'] },
    issues: { type: 'array', items: { type: 'object', properties: {
      event: { type: 'string' }, take: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } },
      required: ['event', 'problem', 'fix'] } },
    notes: { type: 'string' },
  },
  required: ['verdict', 'issues'],
}
const LENSES = [
  { key: 'natural', prompt: `LENS: naturalness. You never built these. Hunt for anything a listener would find weird, digital, synthetic, ringy, toy-like, phasey, zippered, or obviously processed in takes B and C; anything from the FORBIDDEN list; cut-off tails, clicks at edges, hiss, mud, loudness tricks. Compare with A: B and C must never sound stranger than A.` },
  { key: 'polish', prompt: `LENS: game polish and fit. You never built these. Do B and C sound like a well-produced modern game (punch, weight, clarity, satisfying breaking crunch, short controlled tails, readable at a glance in a fight, variation across takes) while fitting a stylized voxel world? Is C a clear, useful step beyond B rather than the same or worse? Is the A/B/C file fair (loudness-matched, markers gentle, timings in the txt correct)?` },
]

phase('Build')
let built = await agent(CTX + BUILD, { label: 'build:abc' })
let round = 0, lastCrit = []
while (round < 3) {
  round++
  phase('Critique')
  lastCrit = (await parallel(LENSES.map(l => () => agent(CTX + `
TASK (independent critic, round ${round}). Read /home/user/work/sfxgr/docs/style/sound_style.md and the CLAUDE.md rule. Judge
art/audio/sfx_ab/*.wav in /home/user/work/sfxgr and the comparison files in /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_grounded_abc.*
Builder's report: ${built}
${l.prompt}
Measure and draw spectrograms yourself (scratch: /tmp/claude-0/s/000975821764/scratchpad/sfxgr_crit_${l.key}_${round}/). Return 'pass' only
if nothing in your lens would make Guy say it sounds weird or cheap.`, { label: `critic:${l.key}:r${round}`, phase: 'Critique', schema: CRIT_SCHEMA })))).filter(Boolean)
  const issues = lastCrit.flatMap(c => c.issues || [])
  log(`round ${round}: ${lastCrit.map(c => c.verdict).join(', ')}; ${issues.length} issues`)
  if (lastCrit.length && lastCrit.every(c => c.verdict === 'pass')) break
  if (round === 3) break
  phase('Build')
  built = await agent(CTX + BUILD + `
This is a FIX round. The current takes exist; fix these independent critics' findings (and re-render the comparison files):
${JSON.stringify(issues)}`, { label: `build:fix:r${round}` })
}
return { diag, research, direction, built, rounds: round, critics: lastCrit }
