export const meta = {
  name: 'ordan-sfx-l1-full',
  description: 'Guy picked style level L1 (game-crisp) by ear: rebuild the WHOLE effects set and the 100 destruction chunk bursts at L1 with the ladder critics\' open fixes, independent critic loop, final reel and before/after for Guy',
  phases: [
    { title: 'Rebuild', detail: 'every effect in art/audio/sfx and the chunk bursts at L1' },
    { title: 'Critique', detail: 'L1 fidelity and naturalness, voxel-game fit and polish, integration/tech' },
  ],
}

const CTX = `
Project ORDAN (Godot 4.7.2 wizard duels in voxels). Read CLAUDE.md in /home/user/mage_game (read only), especially the rule
"SOUND EFFECTS FIT A VOXEL GAME: STYLIZED, BETWEEN THE TWO MISSES" (built from real recordings, then stylized; FORBIDDEN at every level:
tuned resonator grains standing in for matter, pitch quantized to a scale, periodic machine timing, digital click onsets, bit-crush or
quantization noise, stepped/sample-and-hold amplitude, fizzing stacked saturation).
GUY'S DECISION (by ear, from the style ladder sfx_style_ladder.mp3): "L1" = GAME-CRISP for the whole effects set.
L1 recipe as built on the ladder (tools/sfx_grounded.py, docs/style/sound_style.md section 9 "style levels"):
tail 0.5x, court room RT60 0.25 s at -24 dB (almost dry), the main hit plus 4-5 DIFFERENT big real pieces (no chip beds, no long falls),
+3 dB on the attack, +2 dB at 110 Hz, band 70 Hz-10 kHz; pieces drawn as different pieces across >= 3 recordings, levelled by their
loudest 10 ms, the first piece the loudest; the end rule (50 dB under peak and 30 dB under the last sound's own peak).
Work clone: /home/user/work/sfxgr, branch sound/sfx-grounded (pushed to origin; keep pushing). Ladder files: art/audio/sfx_ladder/<event>_L{0..3}.wav;
the ladder report /tmp/claude-0/s/000975821764/scratchpad/ladder/report.txt and reel txt /tmp/claude-0/s/000975821764/scratchpad/shots/sfx_style_ladder.txt;
measurement scripts /tmp/claude-0/s/000975821764/scratchpad/lfix/ (meas.py, r_reel.py, survey.py, pools.py). Source pool: /tmp/claude-0/s/000975821764/scratchpad/fresh (and what the tool already fetches).
OPEN FINDINGS from the ladder critics that the L1 build must fix:
- column crash L1: a steady 2.35 kHz partial from the break layer (bfh1_rock_breaking_01) rings under all the pieces (>12 dB out in 51% of
  46 ms frames, vs 6% in L0). Notch it (-8..-10 dB, Q~6) or end the break layer after ~100-120 ms; check <= ~10% of frames afterwards.
  Check every other L1 event for the same kind of steady partial exposed by removing the beds.
- loudness: the short L1 files sit under their in-game targets (crash -6.1 LU, wood -2.8, ice -2.6, flesh -1.6). Fix by setting short
  events' targets on short-window loudness (LUFS-M max / 100-400 ms) per category in the guide, or a larger but still clean limiter
  budget - NOT by more attack boost and never by saturation. Document the rule in the guide.
Other workflows run in other clones (do NOT touch /home/user/work/{breaks,sound,sfxvox,...}). The destruction branch (/home/user/work/breaks,
read only) ships ChunkSound with pre-mixed bursts art/audio/sfx/chunk_burst_<mat>_<size>_<take>.wav (mats ice, marble, stone, ward, wood;
sizes 4, 12, 40, 120, 400; 100 files) made by tools/gen_chunk_bursts.py from the ABANDONED synthetic grain bank, rules in
data/sound_chunks.json, played by scripts/destruction/chunk_sound.gd. Read them there. Our replacements must keep names, take counts and
comparable lengths so ChunkSound needs no code change (the merge will drop ours in).
Sources: real CC0/public-domain recordings and our own synthesis (synthesis only for magic tones, never as matter); no ElevenLabs, no AI/TTS;
every source in art/CREDITS.md with its licence. Human voices out of scope. Machine memory is tight (many Godot processes from other
workflows): do not run Godot renders; only --import and the logic suites. Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`

const REBUILD = `
TASK (sound builder) in /home/user/work/sfxgr.
1. Make L1 the set's level: the guide (docs/style/sound_style.md) states Guy picked L1 and gives the L1 recipe per category (stone/marble,
   wood, ice, water, fire, air, telekinesis, body hits/bones/sever/stab/cut, footsteps and cloth, casting and school casts/impacts, Ward,
   ambience, UI-like cues). Fix the open findings above first on the 8 ladder events.
2. REBUILD EVERY effect in art/audio/sfx (all ~84 files) at L1, keeping every existing file name, take count and loop length, so the
   game code needs no change. Takes differ (different real pieces/slices, small continuous pitch and level variation, never quantized).
   Magic (casts, school tones, Ward) may use our own synthesis for the magical part, layered over real matter, at the same L1 crispness;
   ambience loops stay seamless and are not shortened (L1 applies to their one-shot elements and room, not their loop length).
3. Chunk bursts at L1 from REAL recorded debris: art/audio/sfx/chunk_burst_<mat>_<size>_<take>.wav for mats ice, marble, stone, ward
   (an organic magical shatter over real glass/stone), wood and sizes 4, 12, 40, 120, 400, same take counts as the breaks branch, lengths
   comparable but L1-crisp (bigger sizes: more different pieces and a heavier body, still a short tail), natural irregular timing, no grains.
   Generator in tools/ (e.g. tools/sfx_grounded.py --chunks) so it re-runs byte-identically.
4. Update art/CREDITS.md; run $G --headless --path . --import (G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64) and the suites
   ($G --headless --path . --script res://tests/run_suites.gd).
5. Deliver for Guy: sfx_l1_reel.mp3 (every event once, grouped by category, short gaps, at game loudness) + sfx_l1_reel.txt (order and
   start times), sfx_l1_chunks.mp3 (each material from size 4 to 400) + txt, and sfx_l1_before_after.mp3 (the 8 ladder events: the
   original set's file, then the final L1, loudness-matched) + txt, all in /tmp/claude-0/s/000975821764/scratchpad/shots/.
Commit and push. Return per category what you did, measurements, and anything still open.`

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
  'LENS: L1 fidelity and naturalness. Guy chose L1 by ear: every rebuilt file must sit where the ladder\'s L1 sits (tail, room, piece count, attack, band) - compare by measurement against art/audio/sfx_ladder/*_L1.wav - and nothing may drift toward L0 (realistic beds, long tails) or L2/L3 (block clacks, boxy room, pitched-up pieces). Hunt for anything weird, synthetic, ringy (exposed steady partials), toy-like, clicky, phasey, hissy, muddy or from the FORBIDDEN list; cut-off tails; loop seams.',
  'LENS: voxel-game fit and polish: punch, weight, crisp real pieces, readability in a fight, variation across takes (no machine-gun repeats on footsteps, rubble, hits), consistency of the whole set as one world, chunk bursts that grow sensibly by size and differ by material, magic that sits with the matter.',
  'LENS: integration/tech: every original file name, take count and loop length kept; chunk bursts match the breaks branch names/counts and comparable lengths; loudness per category on the guide targets (short-window rule documented and applied); .import files; suites green; CREDITS complete with verified licences; reels fair and their txt timings correct; byte-identical re-runs.',
]

phase('Rebuild')
let built = await agent(CTX + REBUILD, { label: 'rebuild:L1' })
let round = 0, crit = []
while (round < 3) {
  round++
  phase('Critique')
  crit = (await parallel(LENSES.map((l, i) => () => agent(CTX + `
TASK (independent critic, round ${round}; you did not build this). Judge /home/user/work/sfxgr (art/audio/sfx, tools, guide, CREDITS) and the
reels sfx_l1_*. Builder's report: ${built}
${l} Measure yourself (scratch /tmp/claude-0/s/000975821764/scratchpad/sfxl1_c${i}_r${round}/). You cannot hear: say so where a call needs an ear,
and pass only if nothing in your lens would make Guy say it sounds weird, cheap, too realistic or unlike the L1 he chose.`,
    { label: `critic:${i + 1}:r${round}`, phase: 'Critique', schema: CRIT })))).filter(Boolean)
  log(`round ${round}: ` + crit.map(c => c.pass ? 'pass' : 'fail').join(', '))
  if (crit.length === LENSES.length && crit.every(c => c.pass)) break
  if (round === 3) break
  phase('Rebuild')
  built = await agent(CTX + REBUILD + `
FIX ROUND: the L1 rebuild exists; fix these independent critics' findings and re-render the reels:
${JSON.stringify(crit.map(c => ({ summary: c.summary, issues: c.issues })))}`, { label: `rebuild:fix:r${round}` })
}
return { built, rounds: round, critics: crit }
