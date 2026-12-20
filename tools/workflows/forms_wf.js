export const meta = {
  name: 'ordan-spell-forms-showcase',
  description: 'Guy wants demos of every kind of spell: build the VFX of each form (burst, beam, wall, rune, nova, raise, imbue) for every MVP school in the VFX lab per the bible, plus sizes, perfect/misfire and the key mixes; independent critic per form, fix; deliver stills and videos per form',
  phases: [
    { title: 'Build', detail: 'one form at a time, all MVP schools, in its own clone' },
    { title: 'Critique', detail: 'independent VFX critic per form (foe read at 12 m and colour-blind, motion/timing, craft)' },
    { title: 'Fix', detail: 'fix and re-render; second check' },
  ],
}

const ITEMS = args.items
const CTX = `
Project ORDAN: physics wizard duels in voxels (Godot 4.7.2, GDScript). Read CLAUDE.md in /home/user/mage_game (read only): SPELL AND
COMBAT VISUALS ARE THE TOP PRIORITY; EFFECTS ARE A FIRST-CLASS DELIVERABLE (judged against docs/style/effects_bar.md).
THE BIBLE: docs/style/spell_vfx_bible.md on branch vfx/language (clone /home/user/work/vfx, READ ONLY for you; another workflow is
finishing the six MVP Bolts and the combat feel there). It defines the seven layers, voxel-native rules, matter shaded vs energy emissive,
the value ladder and colour-vision gate (2.3), per-school language (2.2), beats/sizes/charge (3), and every FORM (4.1 Bolt, 4.2 Burst,
4.3 Beam, 4.4 Wall, 4.5 Rune, 4.6 Nova/aura, Raise/summon, Imbue), quality variants (5), combat feel (6), interactions (7), files (8.2),
budgets (6.10, 6.11). The VFX toolkit and the VFX lab exist there (--probe vfx_lab; the Bolt lab from commit f24de6f).
GUY: "keep sending outputs; I want demos of all the possible kinds of spells". The game has 8 forms (data/endings.json: burst, bolt,
beam, wall, nova, rune, raise, imbue) and the MVP schools fire, water, earth, air, ice, telekinesis (and Blades, a new 7th MVP school
being designed in /home/user/work/blades and looked-dev in /home/user/work/vfxblade: if that clone already has Blades in the toolkit,
include Blades too; otherwise leave a clear TODO and say so).
Spell names in captions are the game's English names built from parts (school adjective + form noun, e.g. "Fire Ray", "Great Ice Wall"):
use the grammar/i18n code (Loc and the name builder) to get them, never hand-write them.
AIR vs TELEKINESIS MUST NEVER LOOK ALIKE (Guy's order, after both read as rings): AIR = OPEN shapes only - broken, curved, dashed
streaks and spiral swirls that sweep along the travel direction, never a closed ring or circle and never a dark core; pale grey-white, low
saturation, no glow and no light; it carries dust, grit, leaves and flutters cloth; fast, gusty, irregular motion; on contact things scatter and
bend away with a dust puff. TELEKINESIS = CLOSED shapes - a lens or ring with a dark warped heart (refraction), saturated violet, held objects
float with a violet rim and hang a beat before they move, slow deliberate grip-then-throw motion, a faint violet tether from the wand to what it
holds; on contact it grips and squeezes. The critic must check this in every form: shown air and TK side by side, unlabelled, in colour,
greyscale and the three colour-blind modes and at 12 m, a viewer tells them apart by SHAPE and MOTION alone.
Rules: no magic numbers (data/tuning.json or the bible's data files with doc refs); deterministic (seeded); voxel-native; no muddy
additive blobs; never a fade-out pop; readable in 0.5 s; respect the per-effect budgets.
Rendering: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0
1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 [--write-movie x.avi] then ffmpeg to H.264 (yuv420p, crf 20). The machine
is heavily loaded: render efficiently (short clips, 30 fps, reuse scenes); keep each video under ~60 s.
Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
No model names in repo files. Deliverables for Guy: /tmp/claude-0/s/000975821764/scratchpad/shots/ .
`
const clone = it => `Your clone: /home/user/work/vfxf_${it.key} on branch vfx/form-${it.key}, created from /home/user/work/vfx's current HEAD
(git clone /home/user/work/vfx /home/user/work/vfxf_${it.key}; git checkout -b vfx/form-${it.key}; set origin to the GitHub remote of
/home/user/work/vfx; push with git push -u origin vfx/form-${it.key}). Put your form's code in its own files (bible 8.2) so the branches
merge cleanly; touch shared toolkit files only when unavoidable and list them.`

const CRIT = {
  type: 'object',
  properties: {
    pass: { type: 'boolean' },
    issues: { type: 'array', items: { type: 'object', properties: {
      school: { type: 'string' }, lens: { type: 'string', enum: ['read', 'motion', 'craft', 'data'] }, problem: { type: 'string' }, fix: { type: 'string' } },
      required: ['lens', 'problem', 'fix'] } },
    summary: { type: 'string' },
  },
  required: ['pass', 'issues', 'summary'],
}

const results = await pipeline(ITEMS,
  it => agent(CTX + clone(it) + `
TASK (VFX artist): ${it.task}
Deliver (overwrite on re-runs): ${it.deliver}
Commit and push. Return what you built per school, measured costs, the deliverable paths, and anything left open.`,
    { label: `build:${it.key}`, phase: 'Build' }),
  (rep, it) => agent(CTX + `
TASK (independent VFX critic; you did not build this). Judge the form "${it.key}" in /home/user/work/vfxf_${it.key} and its deliverables
(${it.deliver}); extract frame sheets from the videos with ffmpeg. Builder's report: ${rep}
Lenses, all of them: READ (as the foe at 12 m and with a colour-blind simulation (deuteranopia, protanopia, tritanopia): which school, which
form, where it will hit, in 0.5 s), MOTION/TIMING (anticipation -> release -> impact -> dissipation per the bible's frame tables, weight,
no floaty or stiff motion, no pops), CRAFT/MATERIAL (voxel-native, matter shaded and energy emissive, no muddy additive blobs, no
placeholder look, value/colour contrast against the night academy), DATA (no magic numbers, determinism, budget).
Be concrete (school, frame/time, what, fix). Pass only if Guy would be impressed.`,
    { label: `critic:${it.key}`, phase: 'Critique', schema: CRIT }).then(c => ({ rep, c })),
  ({ rep, c }, it) => (c && c.pass) ? { key: it.key, rep, critic: c, fixed: false } :
    agent(CTX + clone(it) + `
FIX (VFX artist): the form "${it.key}" exists in your clone. Fix every finding of the independent critic and re-render all deliverables
(${it.deliver}). Findings: ${JSON.stringify(c)}
Commit and push. Return what changed.`, { label: `fix:${it.key}`, phase: 'Fix' })
      .then(fix => agent(CTX + `
TASK (independent VFX critic, re-check; you did not build this). Re-judge the form "${it.key}" in /home/user/work/vfxf_${it.key} after
the fix, with the same lenses (READ incl. colour-blind, MOTION, CRAFT, DATA). Earlier findings: ${JSON.stringify(c)}
Fix report: ${fix}`, { label: `recheck:${it.key}`, phase: 'Fix', schema: CRIT })
        .then(c2 => ({ key: it.key, rep, critic: c, fix, recheck: c2 })))
)
return results
