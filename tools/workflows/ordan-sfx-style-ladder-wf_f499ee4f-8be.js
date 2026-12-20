export const meta = {
  name: 'ordan-sfx-style-ladder',
  description: 'Guy: the original/grounded effects are too realistic, the first restyle was too weird. Build a stylization ladder (4 levels from realistic to retro-voxel, all without the weird artifacts) on 8 key events so Guy picks the level by ear; independent critic',
  phases: [
    { title: 'Ladder', detail: 'four levels L0..L3 on 8 events, one tool, loudness-matched reel' },
    { title: 'Critique', detail: 'monotonic, distinct steps, no weirdness; fix' },
  ],
}

const CTX = `
Project ORDAN (Godot 4.7.2 wizard duels in voxels). Read CLAUDE.md in /home/user/mage_game (read only).
THE STORY SO FAR with Guy (the owner) on sound effects:
 1. He asked that effects fit a voxel game and NOT sound fully like the real world.
 2. A first restyle (branch sound/sfx-voxel, clone /home/user/work/sfxvox, read only) sounded "really really weird and not good". Its
    diagnosed causes: synthetic tuned resonator grains replacing real matter (one mallet/xylophone instrument for stone, bone, wood),
    pitch quantized to a pentatonic scale (rubble played little tunes), machine-periodic timing (13 ms grain trains = buzz), body removed
    (thin), digital click onsets on every grain, stacked saturation, plus bit-crush grit and stepped AM.
 3. Then a grounded pass (branch sound/sfx-grounded, clone /home/user/work/sfxgr: tools/sfx_grounded.py, docs/style/sound_style.md,
    art/audio/sfx_ab/<event>_{A,B,C}.wav): real recordings, cleaned and polished. Guy then watched an in-game video with the original
    real-recording set (A) and said: "the effect is too REALISTIC for the game".
So the target is BETWEEN: clearly stylized for a voxel game (think of how the best-loved blocky/voxel games sound: short, dry, simple,
chunky, a little lo-fi and toy-adjacent in a charming way), but none of the artifacts that made version 1 weird.
A judge panel already picked the best grounded take per event (majority): world_column_crash_1 C, world_rubble_1 C, world_wood_hit_2 B,
body_flesh_hit_1 B, body_bone_crack_1 B, world_step_stone_08 C, cast_lock_1 C, cast_fire_impact_1 C, world_ice_shatter_1 B,
cast_ward_crack_1 C. These picks are LEVEL 0 of the ladder.
Work in /home/user/work/sfxgr on branch sound/sfx-grounded (push to origin). Agents cannot hear: decide by measurement and reasoning
about perception; Guy's ear picks the level. Sources: real CC0 recordings and our own processing/synthesis (synthesis only where a level
calls for a tonal accent, and never as tuned grains replacing matter); no ElevenLabs, no AI/TTS; credit every new source in art/CREDITS.md.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files.
`

const LADDER = `
TASK (sound designer): build a STYLIZATION LADDER as a reusable stage in the tool (e.g. tools/sfx_grounded.py --style N, documented in
docs/style/sound_style.md as "style levels"), applied on top of the level-0 picks, for 8 events: world_column_crash_1, world_rubble_1,
world_wood_hit_2, body_flesh_hit_1, a footstep SEQUENCE (4 consecutive stone steps from different takes, natural walking rhythm),
cast_fire_impact_1, world_ice_shatter_1, cast_lock_1.
 L0 grounded: the picked take as is (realistic, polished).
 L1 game-crisp: shorter and drier (tail roughly halved, almost no room), simplified to the one main hit plus a few big pieces (thin out
    dense real debris), exaggerated attack and a little extra weight, band kept to ~70 Hz - 10 kHz (no sub rumble, no airy hiss).
 L2 chunky voxel: L1, and every break/debris is a handful of distinct chunky "block" clacks/thocks taken from REAL recordings of hard
    small objects (wood blocks, stones, bricks, toy blocks - real takes, sliced), with human, irregular timing and small random pitch
    variation (never scale-tuned); warm soft-saturated, low-passed ~7 kHz, a tiny boxy room; body hits as a short muffled "thump-pop".
 L3 retro voxel: L2 further simplified and punchier: very short, strongly compressed, a gentle lo-fi colour from band-limiting
    (low-pass ~5 kHz and high-pass ~120 Hz, like an old game at a low sample rate, but with NO quantization noise and NO bit-crush), pieces
    slightly pitched up so they read as small blocks, the whole sound a little "toy-like" but still recognizably stone/wood/flesh/fire/ice.
FORBIDDEN at every level (these made version 1 weird): tuned resonator grains, pitch quantized to a scale, periodic machine timing,
digital click onsets (every onset needs a natural 1-3 ms rise; files start at zero), bit-crush/quantization noise, stepped/sample-and-hold
amplitude, stacked saturation that fizzes.
Deliver for Guy:
 /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_style_ladder.mp3 : for each event: L0, 0.7 s, L1, 0.7 s, L2, 0.7 s, L3, then 2 s of
   silence; every level of an event loudness-matched (so louder never wins); no marker sounds.
 sfx_style_ladder.txt : event order, start time of every level, and one plain line per level describing it.
 sfx_style_ladder.png : spectrograms grid (events x levels).
Keep the files in art/audio/sfx_ladder/<event>_L{0..3}.wav. Commit and push. Return what each level does (numbers) and per-event notes.`

phase('Ladder')
let built = await agent(CTX + LADDER, { label: 'ladder:build' })
const CRIT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    issues: { type: 'array', items: { type: 'object', properties: {
      event: { type: 'string' }, level: { type: 'string' }, problem: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } },
    summary: { type: 'string' },
  },
  required: ['pass', 'issues', 'summary'],
}
let round = 0, crit = []
while (round < 3) {
  round++
  phase('Critique')
  crit = (await parallel([
    'LENS: no weirdness. Hunt every level for the FORBIDDEN artifacts (tuned rings/sine grains, scale pitches, periodic onsets, click onsets, quantization noise, stepped envelopes, fizz), cut tails, clicks at file edges.',
    'LENS: the ladder itself. Is each step clearly and audibly different from the previous (measure duration, tail, density of onsets, band, brightness, crest), monotonic from realistic to retro, each level still recognizable as its material, L2/L3 charming-voxel rather than cheap; is the reel fair (loudness-matched, timings in txt correct)?',
  ].map((l, i) => () => agent(CTX + `
TASK (independent critic ${i + 1}, round ${round}; you did not build this). Judge art/audio/sfx_ladder/ and the reel files
sfx_style_ladder.* in /tmp/claude-0/s/000975821764/scratchpad/shots/. Builder's report: ${built}
${l} Measure yourself (scratch /tmp/claude-0/s/000975821764/scratchpad/ladder_c${i}_r${round}/).`, { label: `critic:${i + 1}:r${round}`, schema: CRIT })))).filter(Boolean)
  log(`round ${round}: ` + crit.map(c => c.pass ? 'pass' : 'fail').join(', '))
  if (crit.length === 2 && crit.every(c => c.pass)) break
  if (round === 3) break
  phase('Ladder')
  built = await agent(CTX + LADDER + `
FIX ROUND: fix these independent critics' findings and re-render the reel: ${JSON.stringify(crit)}`, { label: `ladder:fix:r${round}` })
}
return { built, rounds: round, critics: crit }
