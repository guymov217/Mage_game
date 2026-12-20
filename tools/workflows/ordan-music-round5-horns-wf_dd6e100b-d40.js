export const meta = {
  name: 'ordan-music-round5-horns',
  description: 'Guy allowed theremin.music.uiowa.edu and karoryfer.com: fetch and licence-check the Iowa MIS horns (and other sections that help) and Karoryfer CC0 sets (Bigcat Cello, Smolken bass...), fill the horn C4-D5 gap at pitch, re-render the theme climax and the battle sets with them, 3-lens critic loop, before/after for Guy',
  phases: [
    { title: 'Fetch', detail: 'download, verify licences, index' },
    { title: 'Render', detail: 'horn climax at pitch, cello/bass upgrades, re-render' },
    { title: 'Critique', detail: 'production, composition, game fit; fix loop' },
    { title: 'Deliver', detail: 'before/after for Guy' },
  ],
}
const SH = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const CTX = `
Project ORDAN (Godot 4.7.2 wizard duels in voxels). Read CLAUDE.md in /home/user/mage_game ("MUSIC SOUND QUALITY IS HIGH", the sound-source rule:
our own music only from verified CC0 / public-domain / unrestricted samples and our own synthesis; NO AI, NO ElevenLabs here; every source and its
licence in art/CREDITS.md). Work in /home/user/work/music on branch music/first-pass (pushed; keep pushing with retries). Read first:
tools/music/LIBRARIES.md (the sample-librarian report: the horn C4-D5 gap, rejected and blocked sources), tools/music/README.md, the last
fix rounds' commits (git log -12), docs/style/music_brief.md. Samples stash: /home/user/work/samples_cc0 (never delete); sfizz built at
/home/user/work/tools/bin/sfizz_render; pyroomacoustics installed.
NEW: Guy allowed two more hosts: theremin.music.uiowa.edu (University of Iowa Musical Instrument Samples; its page states the samples may be
used "without restriction": quote the exact current wording and date in LIBRARIES.md and CREDITS.md; if the wording is NOT unrestricted, reject it)
and karoryfer.com (Karoryfer's CC0 sets: Bigcat Cello, Smolken Double Bass, others; check each set's licence file is CC0).
Agents cannot hear: judge by measurement (per-note pitch shift, velocity-layer use, repetition, timing/velocity variance, spectral balance vs
reference curves, stereo, reverb, LUFS/true peak, masking of the spell band against the SFX reel), spectrograms and score analysis; Guy's ear
decides and you say so. Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files.
`
phase('Fetch')
const fetch = await agent(CTX + `
TASK (sample librarian). Download into the stash (own subfolders, keep zips with sha256 in _zips/): the Iowa MIS French horn (all dynamics),
plus Iowa sections that fix known gaps (bassoon for E3 sustains, trombone/tuba if better than what we use); Karoryfer Bigcat Cello and Smolken
Double Bass and any other Karoryfer CC0 orchestral set useful to the scores. Verify licences (quote them), convert/trim/normalise to the engine's
format, extend tools/music/fetch_samples_extra.sh (pinned URLs, sha256, licence check) and the sample index; measure the new horn coverage over the
theme's climax notes (max shift must be <= 1 semitone, no source flips inside a phrase). Update LIBRARIES.md and art/CREDITS.md. Commit, push.
Return what is in, licences, coverage numbers.`, { label: 'fetch' })

phase('Render')
let rend = await agent(CTX + `
Librarian report: ${fetch}
TASK (orchestrator-engineer). Re-voice / re-render with the new sets: the theme's horn climax at pitch on the Iowa horns (one source group per
phrase, velocity layers and round-robins used, legato), cello and bass lines on Bigcat/Smolken where better, bassoon E3s on the new bassoon,
and any open items left from the last critic round (read the last fix commit messages and any critic notes in the repo). Re-render the theme and
both battle sets (all layers), master to the brief, run the checks. Commit and push. Make Guy's previews: ${SH}/music_r5_theme.mp3,
${SH}/music_r5_courtyard.mp3, ${SH}/music_r5_library.mp3 (about 60-90 s each, the most telling sections) and ${SH}/music_r5_before_after.mp3
(the theme climax: before then after, with a short silence between). Return what changed with measured numbers.`, { label: 'render' })

const V = { type: 'object', properties: { pass: { type: 'boolean' }, findings: { type: 'array', items: { type: 'object', properties: {
  severity: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['severity', 'problem', 'fix'] } },
  summary: { type: 'string' } }, required: ['pass', 'findings', 'summary'] }
const LENSES = [
  ['production', 'a professional game-audio mixing/mastering engineer: realism of the instruments, sample artefacts (pitch shift, machine-gun, layer jumps), mix balance, space, loudness, against professional orchestral game soundtracks'],
  ['composition', 'a film/game composer and orchestrator: voicing, idiomatic writing per instrument, ranges, phrasing, the theme\'s identity and climax, the battle sets\' drive and layering'],
  ['gamefit', 'a game audio director: fits a night wizard academy duel game, leaves the spell band (1-4 kHz) to the effects, layer transitions and loops seamless, the brief met'],
]
for (let round = 1; round <= 3; round++) {
  phase('Critique')
  const vs = (await parallel(LENSES.map(([k, who]) => () => agent(CTX + `TASK (independent critic, ${k}, round ${round}; you did not make this).
You are ${who}. Judge the current renders in /home/user/work/music (art/music/ours/) and the previews in ${SH}/music_r5_*.mp3 by measurement and
score reading. Report: ${String(rend).slice(0, 5000)}`, { label: `critic:${k}:r${round}`, phase: 'Critique', schema: V })))).filter(Boolean)
  const issues = vs.flatMap(v => v.findings)
  log(`round ${round}: ${vs.map(v => v.pass ? 'pass' : 'fail').join(', ')}, ${issues.length} findings`)
  if (vs.length === 3 && vs.every(v => v.pass)) break
  if (round === 3) { rend += '\nUNRESOLVED AFTER 3 ROUNDS: ' + JSON.stringify(issues); break }
  rend = await agent(CTX + `TASK (orchestrator-engineer, fix round ${round}). Fix these independent findings, re-render, re-make the previews at the
same paths, commit and push. Findings: ${JSON.stringify(issues)}
Previous report: ${String(rend).slice(0, 5000)}
Return what changed with numbers and what you could not fix.`, { label: `fix:r${round}`, phase: 'Critique' })
}
return rend
