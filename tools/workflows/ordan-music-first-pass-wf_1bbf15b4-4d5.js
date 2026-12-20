export const meta = {
  name: 'ordan-music-first-pass',
  description: 'Guy: the main theme and the battle music of every map, each made twice (ElevenLabs Music and our own composition from CC0 samples/synthesis) so he can choose; music director brief, two producers in parallel, music critic, fix',
  phases: [
    { title: 'Brief', detail: 'music director: brief, themes, prompts for all 10 maps' },
    { title: 'Produce', detail: 'ElevenLabs producer + own composer in parallel' },
    { title: 'Critic', detail: 'independent music critic' },
    { title: 'Fix', detail: 'one fix round' },
  ],
}

const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const WT = '/home/user/work/music'
const BR = 'music/first-pass'
const COMMON = `
CONTEXT: Ordan, physics wizard duels in voxels (Godot 4.7.2). Repo https://github.com/guymov217/Mage_game; main checkout /home/user/mage_game is READ-ONLY for you.
Guy's request: make the MAIN THEME and the BATTLE MUSIC of every map TWICE - once with ElevenLabs Music, once composed "here by ourselves" (our own
composition: code-written score rendered with CC0 instrument samples, e.g. VSCO 2 Community Edition (CC0, github.com/sgossner/VSCO-2-CE), and/or our own
synthesis; no other AI) - and he will choose. Rules (read /home/user/mage_game/CLAUDE.md): ElevenLabs only for music and non-human effects; every file
records its source in art/CREDITS.md (ElevenLabs: endpoint, the exact prompt/composition plan, date 2026-12-17, plan tier unknown - flag that shipping
requires a PAID ElevenLabs plan, which Guy has not yet confirmed); sound style docs/style/sound_style.md (on branch sound/sfx-voxel, read-only at
/home/user/work/sfxvox) - music is not stylized like the effects, but must sit with a voxel world: crafted, characterful, not generic epic trailer
music, not chiptune, not cartoon. No vocals with words (wordless choir/hums only if any; no language), no Harry Potter-like melodies or
instrumentation clichés (no celesta "wizard school" waltz pastiche), original themes. The game: a night academy of duelling wizards, stone
courtyards, a great library of paper and wood, frozen lake, alchemy lab, greenhouse, founders' graveyard in fog, observatory roof with lightning,
the upside-down hall (gravity flips every 30 s), the clock room (gears, giant pendulum), the abyss bridge (portals). Duel round = 90 s; after 60 s
"the final test": the Ward goes out and everything is exposed - DESIGN says the music changes at the final test. Duels are tense, readable,
skill-based; casting is drawing glyphs with a wand: music must leave room for spell sounds (mid-range clear during fights, no constant
cymbals/big drums masking impacts).
ElevenLabs: the session's network proxy injects the key for api.elevenlabs.io (header xi-api-key) - never print or store any key. Music endpoint:
POST https://api.elevenlabs.io/v1/music (JSON: prompt or composition_plan, music_length_ms; check the current API shape by a small first call; if a
"detailed" or composition-plan endpoint exists, prefer it for structure). Credits cost real money: generate only what is listed below, no wasteful
retries (at most one retry per piece for a broken result). If the music endpoint answers 401/403 (missing permission or plan), STOP ElevenLabs work
and report the exact error text.
Tools: python3 (pip install what you need: numpy, scipy, soundfile, mido, pydub...), ffmpeg. Loudness: battle loops at -18 LUFS integrated, main
theme -16 LUFS, true peak <= -1 dBTP; 48 kHz; deliver OGG for the game (art/music/*.ogg) and MP3 previews. Loops must loop seamlessly (test by
concatenating 3x and listening to the seam in a spectrogram/waveform).
Work tree ${WT} on branch ${BR} (create it from main: git clone /home/user/mage_game ${WT}; set origin to the GitHub URL main uses; new branch).
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push (git push -u origin ${BR}, retry network errors up to 4 times). No model names in the repo. Never touch main. Large audio: keep repo files
reasonable (OGG q5); previews go to ${SP}/shots/ and ${WT}/screens/audio/.`

const OUT = { type: 'object', properties: {
  summary: { type: 'string' }, files: { type: 'array', items: { type: 'string' } },
  commits: { type: 'array', items: { type: 'string' } }, problems: { type: 'array', items: { type: 'string' } } },
  required: ['summary', 'files'] }
const VERDICT = { type: 'object', properties: {
  per_piece: { type: 'array', items: { type: 'object', properties: {
    file: { type: 'string' }, score: { type: 'number' }, good: { type: 'string' }, problems: { type: 'string' }, fix: { type: 'string' } },
    required: ['file', 'score', 'problems'] } },
  recommendation: { type: 'string' }, pass: { type: 'boolean' } },
  required: ['per_piece', 'pass'] }

phase('Brief')
const brief = await agent(`${COMMON}

YOUR JOB: MUSIC DIRECTOR. Create the work tree and branch. Read DESIGN.md (Hebrew) for tone (schools, maps, duel flow, the final test, the academy fiction) and the sound style doc. Write docs/style/music_brief.md (English):
- The game's musical identity: palette (instruments/textures), harmonic language, tempo ranges, what makes it Ordan and not generic; what to avoid.
- MAIN THEME: a memorable original motif (write it as notes/rhythm, e.g. in ABC or note names), form and length (about 2:00-2:30, menu/title use, with a loopable tail), orchestration, emotional arc.
- BATTLE MUSIC per map (all 10 maps): each map's character, instrumentation twist, tempo, key, its link to the main motif; ADAPTIVE structure for a 90 s round: layer A (opening/probing), layer B (exchange), FINAL TEST layer (after 60 s: the Ward goes out - lift/intensify), round-end sting (win/lose), all loopable and sync-able (same tempo/key per map; bar-aligned loop points). Leave the mid-range clear for spell sounds.
- For every piece: an ElevenLabs prompt AND, if the API supports it, a composition plan (sections, durations, styles to include/exclude - exclude vocals with words, exclude trailer clichés), plus the score sketch for our own version.
Priority order for production now: (1) main theme, (2) the Duel Courtyard battle music, (3) the Great Library battle music - the two maps being built. The other 8 maps' prompts/sketches are written now but produced only after Guy picks a direction.
Commit and push. Return the brief path and summary.`, { label: 'music director: brief', phase: 'Brief', schema: OUT, effort: 'high' })

phase('Produce')
const [eleven, ours] = await parallel([
  () => agent(`${COMMON}

YOUR JOB: ELEVENLABS PRODUCER. Brief: ${WT}/docs/style/music_brief.md (${brief ? brief.summary.slice(0, 1500) : ''}). Generate with ElevenLabs Music exactly:
1. MAIN THEME: 2 variants (A, B) per the brief, ~2:00-2:30 each.
2. DUEL COURTYARD battle: 1 piece containing the opening/exchange material and the final-test intensification as clear sections (or 2 generations: base loop ~1:30 + final-test loop ~0:45, same tempo/key if the API allows specifying it), plus a short win sting and lose sting if cheap (<= 10 s each).
3. GREAT LIBRARY battle: same as 2.
Post-process with your own tools only for loudness, trimming, loop points (find bar-aligned seamless loop points; crossfade only if needed) - never alter the music's content beyond that. Save to ${WT}/art/music/eleven/*.ogg and MP3 previews named music_eleven_<piece>.mp3 to ${SP}/shots/ and ${WT}/screens/audio/. Log every request (endpoint, body without secrets, response status, credits if reported) into ${WT}/art/music/eleven/requests.md and CREDITS. Commit, push.`, { label: 'ElevenLabs producer', phase: 'Produce', schema: OUT, effort: 'high' }),
  () => agent(`${COMMON}

YOUR JOB: COMPOSER (our own version; no AI generation of any kind). Brief: ${WT}/docs/style/music_brief.md (${brief ? brief.summary.slice(0, 1500) : ''}). Compose and render:
1. MAIN THEME (one strong version, ~2:00-2:30) on the brief's motif.
2. DUEL COURTYARD battle: stems/layers per the brief (A opening, B exchange, FINAL TEST, win/lose stings), same tempo/key, bar-aligned seamless loops.
3. GREAT LIBRARY battle: same.
Write the score in code (a small composition toolkit under tools/music/: notes, voicing, humanised timing/velocity, articulations), render with CC0 samples (download VSCO 2 CE from GitHub into a fresh directory, verify its CC0 licence file; or other verified CC0 sample sets) and/or your own synthesis, mix with reverb/EQ/compression in Python. Make it sound like real crafted music, not MIDI-ish: velocity layers, round-robins, legato overlaps, room. Save art/music/ours/*.ogg, the stems, and MP3 previews music_ours_<piece>.mp3 (+ a 90 s 'round demo' per map: A -> B -> final test at 60 s -> win sting) to ${SP}/shots/ and ${WT}/screens/audio/. Record sources/licences in CREDITS. Commit, push.`, { label: 'own composer', phase: 'Produce', schema: OUT, effort: 'high' }),
])

phase('Critic')
const files = [].concat((eleven && eleven.files) || [], (ours && ours.files) || [])
let verdict = await agent(`${COMMON}

YOUR JOB: INDEPENDENT MUSIC CRITIC (you made none of it). Listen analytically to every piece: ${JSON.stringify(files)} (also ${SP}/shots/music_*.mp3). For each: spectrogram and loudness (ebur128), seam test of loops (3x concatenation), tempo/key consistency between a map's layers, mid-range room for spell sounds (does it mask a 1-4 kHz impact? mix a reference spell sfx from /home/user/mage_game/screens/audio/sfx_reel_voxel.mp3 under it and judge), originality (no Harry Potter-like or generic trailer cliché), fit to the brief and to a voxel night-academy duel game, production quality (MIDI-ish? robotic? AI artifacts? vocals with words?). Score 1-5 each, concrete fixes. Then a recommendation table for Guy: for each piece, ElevenLabs vs ours, strengths of each. pass = every piece >= 3.5 and no hard defects (broken loop, clipping, words in vocals).`, { label: 'music critic', phase: 'Critic', schema: VERDICT, effort: 'high' })

if (verdict && !verdict.pass) {
  phase('Fix')
  const fix = await agent(`${COMMON}

YOUR JOB: fix round. Fix the critic's findings in ${WT} (for ElevenLabs pieces: only loudness/trim/loop fixes, or at most ONE regeneration of a piece with a hard defect such as words in vocals or a broken structure; for our own pieces: re-compose/re-mix freely). Critic: ${JSON.stringify(verdict).slice(0, 12000)}
Re-export with the same names, commit, push, report.`, { label: 'music fix', phase: 'Fix', schema: OUT, effort: 'high' })
  verdict = await agent(`${COMMON}

YOUR JOB: INDEPENDENT MUSIC CRITIC, re-judge after fixes (${JSON.stringify(fix).slice(0, 3000)}). Same method as before; same pieces (${SP}/shots/music_*.mp3). Give per-piece scores and the recommendation table for Guy.`, { label: 'music critic r2', phase: 'Critic', schema: VERDICT, effort: 'high' })
}
return { brief, eleven, ours, verdict }