export const meta = {
  name: 'ordan-music-quality',
  description: 'Guy: invest more in the sound quality of the music. Better CC0 sample sets and render engine (velocity layers, round-robins, legato, humanize), a real mix and master, fix the critic\'s open items, 3-lens critic panel loop, before/after for Guy',
  phases: [
    { title: 'Audit', detail: 'sample sets and licences; production weaknesses of the current render' },
    { title: 'Engine', detail: 'render and mix engine upgrade' },
    { title: 'Render', detail: 'theme, courtyard, library re-rendered; open critic items fixed' },
    { title: 'Critique', detail: 'production/mix, composition/orchestration, game fit' },
  ],
}

const CTX = `
Project ORDAN (Godot 4.7.2 wizard duels in voxels). Read CLAUDE.md in /home/user/mage_game (rules: "MUSIC SOUND QUALITY IS HIGH" and the
sound-source rule: our own music only from verified CC0 / public-domain / unrestricted samples and our own synthesis; NO AI, NO ElevenLabs
here; record every source and licence in art/CREDITS.md).
Work in /home/user/work/music on branch music/first-pass (pushed to origin; keep pushing). Do not touch /home/user/mage_game (read only).
Current state (commit 2d27516): our own main theme (art/music/ours/theme_own.ogg, D dorian 75 BPM, 45 bars, loop from 118.4 s) and
the Duel Courtyard and Great Library battle sets (a / b / prefinal / final / win / lose layers each) are composed as code
(tools/music/score/*.py) and rendered by tools/music/build_ours.py with tools/music/omusic/* (samples.py, render.py, synth.py, master.py,
check.py) from VSCO 2 CE and VCSL (both CC0). Brief: docs/style/music_brief.md. data/music.json holds loop data.
Guy (the owner) asked: "invest more in the sound quality of the music" - it must sound PRODUCED like a professional game soundtrack, not
MIDI-ish. Separately, he heard an over-processed sound-effects restyle and called it "very weird and not good": so quality here means
natural, real-instrument, well-mixed sound - never gimmicky processing.
Open items from the last independent music critic (must be fixed):
 - theme: A3 climax horns are pitch-shifted 3-7 semitones because VSCO horn_sus has no samples between C4 and D5, and the nearest-sample pick
   flips sources note to note (timbre/vibrato changes inside the main phrase). Tail loop: the bar-45 D4 stone chime jumps ~7 dB over the bed.
 - courtyard final: still masks spells (23% of spell events hidden in 1-4 kHz; target <15%, median gap >8 dB); E/Bb tritone colour borders
   on horror - keep dark but heroic.
 - library final: contradicts the brief - sparser and sustained instead of denser/driving; worst masking (24%); murky tuning from timpani/tremolo.
   Rewrite for drive: plucked/spiccato ostinato, stretto entries of the motif, short timpani strokes; 1-4 kHz under -40 dB.
 - library win sting: weak G in the mid register.
Agents cannot hear: judge by measurement (sample-shift amounts per note, velocity-layer use, repeated-sample detection/machine-gun, timing
and velocity variance, spectral balance against reference curves, stereo image, reverb tail and pre-delay, LUFS/true peak, masking of the
spell band using the existing SFX reel), spectrograms, and score analysis. Guy's ear decides; say so honestly.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files.
BEFORE previews Guy already has: /tmp/claude-0/s/000975821764/scratchpad/shots/fix1_music_{theme,courtyard_round,library_round}.mp3
`

phase('Audit')
const [libs, prod] = await parallel([
  () => agent(CTX + `
TASK (sample librarian): find the best instrument sample sets we may legally use (CC0, public domain, or explicitly "no restrictions"),
reachable from this network (github.com, raw.githubusercontent.com, objects.githubusercontent.com, release-assets, pypi, sourceforge, gitlab;
NOT freesound or archive.org). Candidates to check: the full VSCO 2 Community Edition (all articulations), VCSL, Karoryfer Samples' CC0 sets,
the University of Iowa MIS (check its exact terms), other CC0 orchestral/folk sets (dulcimer, psaltery, harp, frame drum, recorder, fiddle,
low brass, timpani), CC0 impulse responses for halls/rooms (for convolution reverb). For each: licence text verified (quote it), download it
into /home/user/work/samples_cc0/<set>/ (shared stash; do not delete what is there), list instruments, ranges, velocity layers, round-robins,
articulations and gaps. Specifically solve the horn gap (C4-D5) and any other instrument the scores use where notes are shifted >2 semitones.
Also check whether sfizz (sfz renderer) can be installed (apt/pip/build) and works headless. Write /home/user/work/music/tools/music/LIBRARIES.md
and commit. Return the inventory and recommendations.`, { label: 'audit:libraries' }),
  () => agent(CTX + `
TASK (audio engineer audit): measure the current renders (art/music/ours/*.ogg and stems/) and read the render chain code. List every
production weakness that makes it sound MIDI-ish or amateur, with measured evidence: per-note pitch shift amounts, velocity layers unused,
repeated identical samples (machine-gun), quantized timing and flat velocities, missing legato/portamento transitions, missing release
samples, unnatural note ends, room/reverb (algorithmic vs convolution, one room for everything vs depth), EQ build-up, bus compression,
stereo placement and depth, mastering. Compare with how professional orchestral/chamber game soundtracks are produced (principles). Return a
ranked, concrete upgrade plan for the engine and the mix (what to build, numbers to aim for).`, { label: 'audit:production' }),
])

phase('Engine')
const engine = await agent(CTX + `
TASK (render/mix engine builder): upgrade tools/music/omusic/* (or a new render path, e.g. sfizz with SFZ maps) so every piece renders with:
the best available samples (per the librarian), never shifted more than 2 semitones (choose by range; re-voice the score where an
instrument has no samples), velocity layers chosen by dynamics with crossfades, round-robin rotation (no identical repeated samples),
legato/portamento transitions for sustained lines, release tails, humanized timing (per-section, musically shaped, not random jitter) and
velocity/expression curves (CC-like swells), a per-section stereo seating, convolution reverb from a verified CC0 IR with send levels for
depth (front/back), per-bus EQ and gentle glue compression, and a master chain to the brief's loudness (-16 LUFS theme, battle layers per
brief, true peak <= -1 dBTP). Keep it deterministic (seeded). Keep build time and memory sane (the theme already peaks ~1.5 GB).
LIBRARIAN: ${libs}
ENGINEER AUDIT: ${prod}
Commit and push. Return what changed and a measured before/after on one short test excerpt.`, { label: 'engine:build' })

const RENDER = `
TASK (orchestrator/producer): with the upgraded engine, re-render the main theme and both battle sets (courtyard, library) and fix every
open critic item listed in the context (theme horns re-voiced where samples exist, tail chime levelled, courtyard final masking and colour,
library final rewritten for drive, library win sting G). Keep loop data correct (data/music.json, loop_offset, seams), run all score
checks and seam/masking checks. Engine notes: ${engine}
Deliver for Guy (overwrite on re-runs):
 /tmp/claude-0/s/000975821764/scratchpad/shots/music_q_theme.mp3, music_q_courtyard_round.mp3, music_q_library_round.mp3 (same structure as
 the BEFORE previews so he can compare), and music_q_before_after.mp3: for each piece the same 25-30 s excerpt, BEFORE then AFTER,
 loudness-matched, with a 1.5 s gap; plus music_q_before_after.txt listing the excerpts and times.
Also refresh screens/audio/ previews in the repo. Commit and push. Return per-piece what changed and the measurements.`

const CRIT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    per_piece: { type: 'array', items: { type: 'object', properties: {
      piece: { type: 'string' }, score: { type: 'number' }, problems: { type: 'string' }, fix: { type: 'string' } }, required: ['piece', 'problems', 'fix'] } },
    summary: { type: 'string' },
  },
  required: ['pass', 'per_piece', 'summary'],
}
const LENSES = [
  { key: 'production', p: 'LENS: production and mix against professional orchestral/chamber game soundtracks: sample realism (shifts, layers, repeats), timing and expression, room and depth, balance, EQ, dynamics, stereo, master. Score 1-10; pass needs >= 8 on every piece.' },
  { key: 'composition', p: 'LENS: composition and orchestration: does each piece follow the brief, is the writing idiomatic for the instruments (ranges, breathing, bowing), is the motif strong and original (no known tune contours), are layers distinct (A/B/final denser and darker but heroic, not horror or trailer cliche)? Score 1-10; pass needs >= 8.' },
  { key: 'gamefit', p: 'LENS: game fit: the spell band (1-4 kHz masking against the SFX reel: <15% events hidden, median gap > 8 dB in battle layers), loop seams and loop_offset, adaptive switches (A->B on first hit, prefinal breath, final at 60 s), loudness per layer, listener fatigue over a 90 s round and long menu stays. Score 1-10; pass needs >= 8.' },
]

phase('Render')
let rendered = await agent(CTX + RENDER, { label: 'render:all' })
let round = 0, crit = []
while (round < 3) {
  round++
  crit = (await parallel(LENSES.map(l => () => agent(CTX + `
TASK (independent music critic, round ${round}; you did not make this). Judge the current renders in /home/user/work/music (art/music/ours,
stems, the previews in /tmp/claude-0/s/000975821764/scratchpad/shots/music_q_*). Producer's report: ${rendered}
${l.p} Measure yourself (scratch dir /tmp/claude-0/s/000975821764/scratchpad/mq_${l.key}_${round}/). Be concrete: file, time, measurement, fix.`,
    { label: `critic:${l.key}:r${round}`, phase: 'Critique', schema: CRIT })))).filter(Boolean)
  log(`round ${round}: ` + crit.map((c, i) => `${LENSES[i] ? LENSES[i].key : i}=${c.pass ? 'pass' : 'fail'}`).join(' '))
  if (crit.length === LENSES.length && crit.every(c => c.pass)) break
  if (round === 3) break
  rendered = await agent(CTX + RENDER + `
FIX ROUND: fix these independent critics' findings, re-render and re-deliver:
${JSON.stringify(crit.map(c => ({ summary: c.summary, per_piece: c.per_piece })))}`, { label: `render:fix:r${round}`, phase: 'Render' })
}
return { libs, prod, engine, rendered, rounds: round, critics: crit }
