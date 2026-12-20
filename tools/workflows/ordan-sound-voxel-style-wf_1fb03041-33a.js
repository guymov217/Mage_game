export const meta = {
  name: 'ordan-sound-voxel-style',
  description: 'Restyle every sound effect for a voxel game (not fully real-world): a sound director writes docs/style/sound_style.md with concrete recipes, a builder re-processes all effects (incl. a material-tuned voxel-break chunk system), and an independent sound critic loop (max 3 rounds) judges against it',
  phases: [
    { title: 'Direct', detail: 'sound style guide with recipes and measurable targets' },
    { title: 'Restyle', detail: 're-process every effect; voxel-break chunk layer per material' },
    { title: 'Critique', detail: 'independent critic -> fix loop' },
  ],
}

const SCR = '/home/user/mage_game/screens'
const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const DIR = '/home/user/work/sfxvox'
const BR = 'sound/sfx-voxel'
const COMMON = `
PROJECT: ORDAN (Godot 4.7.2 physics wizard duels in VOXELS: everything is made of small cubes that crack, chip and break into chunks; night academy courtyard). Read /home/user/mage_game/CLAUDE.md (binding: the rule "SOUND EFFECTS FIT A VOXEL GAME", the sound-sources rule: real CC0 / public-domain recordings and our own synthesis only, NO ElevenLabs or any AI in this workflow, human voices untouched; every file's source in art/CREDITS.md; the effects rule) and docs/style/effects_bar.md and docs/style/style_guide.html.
THE OWNER'S ORDER (exact meaning): the sound effects must fit a voxel-based game and must NOT sound entirely like the real world. Not chiptune, not cartoon, not toy-like silliness: a stylized, crafted, slightly "digital-crafted" world, punchy and readable, where breaking sounds are made of pieces.
STARTING POINT: branch sound/sfx in /home/user/work/sfx (commit 1446ef8): tools/gen_sfx.py, art/audio/sfx/*, CREDITS entries; its reel ${SCR}/audio/sfx_reel.mp3. Another workflow is integrating those files into the game on sound/first-pass (/home/user/work/sound) via data/sounds.json: KEEP EVERY FILE NAME AND EVENT the same so the restyled files drop in; add new files only for new layers (e.g. the chunk layer) and list them.
WORKSPACE: \`git clone -q /home/user/work/sfx ${DIR} 2>/dev/null || true; cd ${DIR}; git checkout -B ${BR} 2>/dev/null || git checkout ${BR}\`. Work only there. Final reels into ${SCR}/audio/. Drafts for the lead: ${SP}/shots/ (only *.mp3 reels and stage-style images, no internal plots there; keep plots in ${SP}/sfxvox_work/).
YOU CANNOT HEAR: judge by measurements (transient crest factor and attack time, tail length to -40 dB, spectral centroid and band energy, onset count/density, pitch steps, loudness LUFS/true peak, loop seams) and by LOOKING at spectrograms you render (keep them in ${SP}/sfxvox_work/).
COMMIT messages end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Never modify /home/user/guymov217/voxel_arena or /home/user/mage_game except deliverables in ${SCR}/audio/.`

phase('Direct')
const guide = await agent(COMMON + `
YOU ARE THE SOUND DIRECTOR (build nothing but the guide). Study the current effects (render spectrograms of a sample of art/audio/sfx/* in ${DIR} after cloning), the doc's sound mentions (docs/DESIGN.md: the sound agent row, the drawing sound rising with the charge, Ward, hits, breaking, the perfect-cast bell, music changing in the final test), and what makes the sound of the best stylized voxel/blocky games feel crafted rather than realistic (describe principles only; never copy any game's sounds). Write docs/style/sound_style.md in ${DIR} and commit it. It must give, per category (casting/magic, stone & marble, wood, ice, water, fire, air, telekinesis, body hits/bones/sever (weighty but stylized, not gory-realistic), footsteps & cloth, ambience, UI-like cues): the character in words, a PROCESSING RECIPE with numbers (e.g. transient shaping, tail truncation with fades, EQ bands, saturation, a light sample-rate/bit-depth reduction ON A PARALLEL LAYER only, pitch quantization to a scale for tonal layers, short dry stone room parameters), the VOXEL CHUNK LAYER design (breaking/cracking = N tuned clicks/knocks per material, density follows the number of voxels freed, pitch by chunk size, a material's base note set), the measurable TARGETS per category (attack ms, tail ms, crest factor, centroid range, LUFS), and what is forbidden (chiptune bleeps, cartoon boings, muddy realistic reverb tails, hiss beds, long realistic rumbles). Return the guide verbatim.`, { label: 'sound-director', phase: 'Direct' })

phase('Restyle')
let report = await agent(COMMON + `
YOU ARE THE BUILDER. cd ${DIR} (branch ${BR}; the director committed docs/style/sound_style.md). Re-process EVERY effect in art/audio/sfx/ per the guide by extending tools/gen_sfx.py (a 'voxel' stage: reproducible from the raw sources, seeded), keep file names, add the chunk layer files (e.g. art/audio/sfx/chunk_<material>_<n>.wav and a small data/sound_chunks.json describing how the game should trigger them by freed-voxel count and size), measure every file against the guide's targets (a table in ${SP}/sfxvox_work/targets.md), render spectrograms and LOOK. Update CREDITS. Deliverables: ${SCR}/audio/sfx_reel_voxel.mp3 (the same order as sfx_reel.mp3) and ${SCR}/audio/sfx_before_after.mp3 (for 8 key effects: the old version, 0.4 s gap, the new version; with a 1 s gap between effects). Commit.
SOUND DIRECTOR'S GUIDE: ${String(guide).slice(0, 12000)}
Return: what changed per category, the targets table summary (pass/fail per file), honest weaknesses.`, { label: 'build:restyle', phase: 'Restyle' })

const CRIT = { type: 'object', properties: {
  scores: { type: 'object', description: 'category -> 1-5 (voxel character, punch/readability, consistency, cleanliness, fit with the picture)' },
  passed: { type: 'boolean' },
  findings: { type: 'array', items: { type: 'object', properties: {
    priority: { type: 'string', enum: ['P1', 'P2', 'P3'] }, file_or_category: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } }, required: ['priority', 'problem', 'evidence', 'fix'] } },
  summary: { type: 'string' },
}, required: ['scores', 'passed', 'findings', 'summary'] }

let verdict = null
for (let round = 1; round <= 3; round++) {
  phase('Critique')
  verdict = await agent(COMMON + `
YOU ARE AN INDEPENDENT SOUND CRITIC (round ${round}); you built nothing. cd ${DIR} (branch ${BR}); read docs/style/sound_style.md. Judge every effect: re-measure the targets yourself (do not trust the builder's table), render spectrograms of the before/after pairs and LOOK, check: does it read as a voxel world (crafted, punchy, made of pieces) and NOT as plain field recordings, while avoiding chiptune/cartoon? consistent across categories? clean (clipping, clicks at fades, DC, noise beds)? the chunk layer: plausible per material, density scales, no machine-gun repetition (check variation between takes: cross-correlation)? loops seamless? levels per category consistent? Be demanding.
Builder's latest report: ${String(report).slice(0, 6000)}
Return scores (1-5), passed (only if every score >= 4), findings with concrete fixes.`, { label: `critic:r${round}`, phase: 'Critique', schema: CRIT })
  if (!verdict || verdict.passed) break
  report = await agent(COMMON + `
YOU ARE THE BUILDER (round ${round} fixes). cd ${DIR} (branch ${BR}). Fix every P1 and P2 (P3 if cheap) from the independent critic, re-render ${SCR}/audio/sfx_reel_voxel.mp3 and sfx_before_after.mp3, re-measure, commit.
SCORES: ${JSON.stringify(verdict.scores)}
FINDINGS: ${JSON.stringify(verdict.findings)}
Return: each finding -> fixed/disputed with evidence, honest remaining weaknesses.`, { label: `fix:r${round}`, phase: 'Critique' })
}
return { guide, report, verdict }
