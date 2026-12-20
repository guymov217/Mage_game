export const meta = {
  name: 'ordan-effects-critique-1',
  description: 'Independent effects critics judge every effect made so far (glyph trace, sparks, colour, conducting thread, cast flash, names, column break) against docs/style/effects_bar.md from three lenses, then a lead merges a prioritized polish list with concrete fixes',
  phases: [
    { title: 'Critique', detail: 'three independent critics, each a different lens' },
    { title: 'Merge', detail: 'one prioritized polish list' },
  ],
}

const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const BASE = `
PROJECT: ORDAN (Godot 4.7.2 physics wizard duels in voxels, night academy courtyard). Read /home/user/mage_game/CLAUDE.md (the rule "EFFECTS ARE A FIRST-CLASS DELIVERABLE") and /home/user/mage_game/docs/style/effects_bar.md (THE BAR you judge against), and docs/style/style_guide.html (the look), and the doc docs/DESIGN.md sections on the trace the foe reads ("היריב עדיין קורא את הקסם"), the casting chapter, and "תחושה" (feel: school-coloured trail, hitstop, perfect-cast flash). You are an INDEPENDENT EFFECTS CRITIC: you built none of this. Be demanding: the owner said effects are very important and must be judged hard. Compare, in your head, with the best magic effects in shipped games (clarity, shape language, timing), but never propose copying any game's look.
WHAT EXISTS (judge all of it):
- Finals: /home/user/mage_game/screens/stage2_*.png/mp4 (glyph trace in the world, sparks, lock rune, crosshair, grey cancel), stage3_cast_fire.png, stage3_cast_names.png, stage3_casting.mp4 (school-colour trace, placeholder cast flash, floating name), stage1_column_falls.mp4 and stage1_column_down.png (breaking).
- Drafts: ${SP}/shots/stage2b_side_conducting.png and stage2b_magister_conducting.png (the wand conducting the glyph with a light thread), ${SP}/movie/ (casting frames), and any newer *.png/*.mp4 in ${SP}/shots.
- Code (read-only): /home/user/work/phase2 (branch phase2/casting: scripts/ordan/wand_trace.gd, caster*.gd, the placeholder flash, name label) and /home/user/work/arm (scripts/ordan/wand_conduct.gd, the thread). Do NOT edit any repository.
TOOLS: extract frames with ffmpeg (e.g. \`ffmpeg -i in.mp4 -vf fps=10 ${SP}/fxcrit_<you>/f_%03d.png\`), tile contact sheets (ffmpeg tile filter or python PIL), crop at 2x; LOOK at every image you make (Read). You MAY render a few new views if a needed angle is missing (the foe's own camera at 12 m, a close side view): copy the branch to ${SP}/fxcrit_<you>/proj (cp -r, never edit the original) and use its probes (tests/ordan_magister.gd, tests/ordan_cast.gd: see their env flags) with \`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" /opt/godot/Godot_v4.7.2-stable_linux.x86_64 --path . --resolution 1600x900 --fixed-fps 30 ...\` (slow, the machine is busy: at most 3 renders, timeout 1800).
OUTPUT: for EVERY effect: scores 1-5 on readability, school identity, shape/motion, timing, contrast, polish, sound sync (sound: there is none yet: score it 1 and say what each effect needs), what is good, and FINDINGS with concrete fixes (what to change in which file/param, by how much, what the frame should look like after). Prioritize by how much it improves what the player sees.`

const CRIT = { type: 'object', properties: {
  effects: { type: 'array', items: { type: 'object', properties: {
    effect: { type: 'string' }, scores: { type: 'object' }, good: { type: 'string' },
    findings: { type: 'array', items: { type: 'object', properties: {
      priority: { type: 'string', enum: ['P1', 'P2', 'P3'] }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } },
      required: ['priority', 'problem', 'evidence', 'fix'] } } },
    required: ['effect', 'scores', 'findings'] } },
  images_made: { type: 'string' },
}, required: ['effects', 'images_made'] }

const LENSES = [
  { k: 'read', t: 'YOUR LENS: READABILITY AND SCHOOL IDENTITY. Can the foe read the glyph and its school in 0.5 s at 12 m (his own camera)? Can the caster? Are the 6 school colours and shapes distinct (test the colourblind read: convert a frame to deuteranopia/protanopia/greyscale with python and look)? Is the name label readable (size, contrast, placement, all scripts incl. CJK/Thai)? Does the lock rune/crosshair read?' },
  { k: 'motion', t: 'YOUR LENS: MOTION AND TIMING. Work from 10-30 fps frame sheets of every video. Anticipation -> release -> travel/impact -> dissipation: is each phase there, how many frames, does anything pop in/out, linger, or feel floaty? The conducting wand: calm or twitchy, does the tip lead or lag the line, does the thread stay attached? The column break: weight, timing, debris behaviour, dust. The cast flash: does it feel like a spell leaving the wand or a light bulb?' },
  { k: 'craft', t: 'YOUR LENS: CRAFT AND POLISH. 2x crops of the trace ribbon (edge quality, mitres, glow falloff, aliasing, additive blowout to white, how it sits on dark vs. lit stone), sparks (shape, size, count, lifetime, colour over life, gravity), the thread, the flash, the name label (font, outline, shadow), the lock rune. Muddy blobs, uniform round particles, camera-facing billboards seen edge-on, banding. Lighting interaction (does the effect light the wizard and the floor plausibly). Performance smells in the code (per-frame mesh rebuilds, too many lights).' },
]

phase('Critique')
const crits = await parallel(LENSES.map(l => () => agent(BASE + '\n' + l.t, { label: 'critic:' + l.k, phase: 'Critique', schema: CRIT })))
phase('Merge')
const merged = await agent(BASE + `
You are the LEAD EFFECTS DIRECTOR. Three independent critics (readability, motion, craft) reported below. Check the most important claims yourself (open the images/frames they cite), drop what is wrong, merge duplicates, and write ONE prioritized POLISH LIST: per item the effect, the problem, the evidence, the exact fix (file, function, parameter, new value or new behaviour), the acceptance check (what a frame or measurement must show), and which branch owns it (phase2/casting for trace/flash/name/rune, look/conducting-arm for the thread and wand motion, phase3 for breaking). Also list what each effect will need when real spells come (phase 3) and from sound. Write it to ${SP}/effects_polish_1.md (English) and return it.
READ: ${JSON.stringify(crits[0]).slice(0, 25000)}
MOTION: ${JSON.stringify(crits[1]).slice(0, 25000)}
CRAFT: ${JSON.stringify(crits[2]).slice(0, 25000)}`, { label: 'merge:polish-list', phase: 'Merge' })
return { crits, merged }
