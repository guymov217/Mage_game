export const meta = {
  name: 'ordan-spell-vfx-language',
  description: 'Top priority (Guy): spell and combat visuals. A VFX director writes the spell VFX bible; a VFX toolkit and lab are built; the 6 MVP schools Bolt (charged orb, release, travel, impact on stone and on a wizard body, dissipation) and combat feel (hitstop, shake, hit reactions) are prototyped; a panel of 3 independent critics judges; fix loop up to 3 rounds',
  phases: [
    { title: 'Direction', detail: 'spell VFX bible + concept boards' },
    { title: 'Toolkit', detail: 'vfx/ toolkit + VFX lab probe' },
    { title: 'Prototype', detail: '6 MVP Bolts + combat feel' },
    { title: 'Critics', detail: 'read/CVD, motion/timing, craft/material' },
    { title: 'Fix', detail: 'fix and re-judge' },
  ],
}

const SP = '/tmp/claude-0/s/000975821764/scratchpad'
const WT = '/home/user/work/vfx'
const BR = 'vfx/language'
const COMMON = `
CONTEXT (Ordan, Godot 4.7.2 GDScript, Jolt 120 Hz; repo https://github.com/guymov217/Mage_game; the main checkout /home/user/mage_game is READ-ONLY for you).
Guy's order (CLAUDE.md on main, commit 91ba872): SPELL AND COMBAT VISUALS ARE THE TOP PRIORITY - casting and fighting are the main mechanic; plus
"EFFECTS ARE A FIRST-CLASS DELIVERABLE" and "SOUND EFFECTS FIT A VOXEL GAME". Read: /home/user/mage_game/CLAUDE.md, docs/DESIGN.md (Hebrew; the source
of truth: schools and their shape language, forms/endings, the grammar and interactions, "השובל מדבר" the trail speaks, injuries, Ward, deflect,
beam struggle, the duel flow, and the NEW "צייר, ואז כוון" section: a shot spell is charged as an orb at the wand tip after release, aimed freely,
fired by a click, auto-fires after 1.5 s), docs/style/effects_bar.md, docs/style/style_guide.html, and the first effects critique
${SP}/effects_polish_1.md (25 findings: flat uniform flash orb, hue-only school identity that collapses for colour-blind players, no release
beat, labels outshout magic, self-lit dust, uniform gold sparks, no hitstop...). MVP schools: fire (M, #f37c1b), water (wave, #1049c1), earth
(square, #86643f), air (spiral, #e0f9ed), ice (triangle, #5de4fa), telekinesis (C, #c765f7); MVP forms: burst, bolt, beam, wall, rune.
Art style: voxel world (half-size voxels on detailed smooth wizards), night academy, warm torches vs cool moon. Effects must be voxel-native
(cubes, stepped/quantized motion where it helps, crisp shapes) but rich: layered (core, body, sparks/debris, light, distortion, decal, sound),
never muddy additive blobs, never uniform round particles, never flat placeholders. Wizards' bodies are never hollow: impacts open onto flesh,
bone and organs through the existing damage path.
Build on branch phase3/foundations (/home/user/work/p3: spell hit path into bodies and Breakables, hit queue, Matter/Fire tick). Other running
work owns these files - DO NOT EDIT: scripts/ordan/courtyard.gd, scripts/ordan/maps/*, scripts/ordan/caster_input.gd, wand_trace.gd,
cast_flash.gd and spell_label.gd (phase2 / arm branches), docs/maps/*, the structure-destruction files of maps/everything-breaks. Your work lives
in NEW files (scripts/ordan/vfx/*, shaders under art/shaders/vfx or similar, data/vfx.json or tuning entries, tests, the lab probe) so it merges
cleanly; P3-2 later wires it to the real spells, and the effects polish pass later replaces cast_flash with it.
Rules: no magic numbers (data/tuning.json {value, doc|impl} or a data/vfx.json with the same shape); deterministic (seeded); no Hebrew in the
game; no Harry Potter names/symbols; sound per the voxel sound rule (use existing sfx files under art/ or sound branches read-only at
/home/user/work/sfxvox if present; note gaps rather than inventing AI audio).
Tools: G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64; suites: $G --headless --path . --script res://tests/run_suites.gd; rendering:
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30
[--write-movie x.avi] then ffmpeg to H.264 mp4 (audio -c:a aac). The machine is heavily loaded: short renders, few of them, slow-mo via
Engine.time_scale in the lab when you need frame detail.
Work tree ${WT} on ${BR}. Commits end with:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push the branch (git push -u origin ${BR}, retry network errors up to 4 times). No model names in the repo. Never touch main.`

const OUT = { type: 'object', properties: {
  commits: { type: 'array', items: { type: 'string' } }, summary: { type: 'string' },
  deliverables: { type: 'array', items: { type: 'string' } }, open_issues: { type: 'array', items: { type: 'string' } } },
  required: ['summary', 'deliverables'] }
const VERDICT = { type: 'object', properties: {
  pass: { type: 'boolean' }, scores: { type: 'string' },
  findings: { type: 'array', items: { type: 'object', properties: {
    priority: { type: 'string' }, effect: { type: 'string' }, problem: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' } },
    required: ['priority', 'problem', 'evidence', 'fix'] } },
  best: { type: 'string' }, images: { type: 'array', items: { type: 'string' } } },
  required: ['pass', 'findings'] }

phase('Direction')
const bible = await agent(`${COMMON}

YOUR JOB: VFX ART DIRECTOR. Set up the work tree first: clone /home/user/work/p3 to ${WT}, create ${BR} from phase3/foundations HEAD, set origin to the GitHub URL the p3 clone uses, run the importer once.
Then write docs/style/spell_vfx_bible.md (English): the visual language of every spell and fight, concrete enough that a builder can make it and a critic can judge it.
- Per MVP school (and a short line for each of the other 21 schools so the language scales): shape language (fire = licking tongues and rising embers, water = heavy arcs/droplets/sheets, earth = chunky blocks and grit, air = thin curling ribbons/pressure rings, ice = sharp facets/shards/frost creep, telekinesis = warped space/rings/lifted debris), motion signature, material, a CVD-SAFE VALUE LADDER (each school a distinct luminance and pattern, not just hue; prove it with a deutan/protan/tritan/grey board you render with PIL from your palette), light colour and budget, decal left behind, sound beat.
- Per MVP form (burst, bolt, beam, wall, rune) and per beat (anticipation/charge at the wand tip per the new draw-then-aim flow -> release -> travel -> impact (on stone, on wood, on a wizard body, on Ward) -> dissipation/aftermath) with frame counts at 60 fps and sizes in metres; size classes (small/medium/great) and charge (x1-x2.5) scaling; Perfect cast, crumble, mixture (two schools) and backfire variants.
- Combat feel: hitstop (frames by impact energy), camera shake/kick rules (caster vs victim, never nauseating), hit flashes on bodies, body reactions and wound visuals (burn char opening to flesh, frost rime, wet darkening, cut, crush), Ward impact/crack/break, deflect, beam struggle, the round-end replay look, the foe's read from 12 m (min on-screen size, silhouettes), clutter rules (max simultaneous emitters/lights, what dims when many effects overlap), performance budget per effect.
- Interactions at a glance (steam, freeze, firestorm, mud, flying rock, frozen limb shatter).
Also render 2-3 CONCEPT BOARDS (in-engine quick blockouts or PIL paintovers on real frames in ${SP}/shots or /home/user/mage_game/screens): the 6 MVP Bolts side by side at release and at impact, and the value-ladder CVD board. Save them to ${SP}/shots/vfx_concept_*.png. Commit the bible and boards, push.`, { label: 'VFX director: bible + boards', phase: 'Direction', schema: OUT, effort: 'high' })
log('Bible: ' + (bible ? bible.summary.slice(0, 300) : 'none'))

phase('Toolkit')
const kit = await agent(`${COMMON}

YOUR JOB: VFX TECH ARTIST. Read ${WT}/docs/style/spell_vfx_bible.md fully. Build the toolkit in ${WT} (new files only):
- voxel particle emitters (GPU, cube meshes with size/lifetime/spin variation, lit and emissive variants, stepped motion option, sub-emitters),
- ribbon/trail meshes with tapering, UV scroll and per-school patterns (the trail speaks),
- impact decals on voxel surfaces (scorch, frost, wet darkening, cracks, telekinetic warp) with fade,
- a light-flash manager with a global budget and per-effect curves (no scene flooding: short, falloff-limited, coloured by school but value-capped),
- screen-space/mesh distortion (heat haze, pressure ring, warp),
- a FeelService: hitstop (scaled by impact energy, frame-exact, networked-safe: local presentation only) and camera kick/shake rules,
- a CVD-safe palette/value ladder resource from the bible, a clutter governor (max emitters/lights; dims old effects),
- sound cue hooks that fire on the exact beat frame,
- the VFX LAB: scripts/main.gd -- --probe vfx_lab (a dark night-stone stage with a stone target, a wood plank, a dummy wizard body using the real wizard and real damage path, a Ward panel; cameras: caster magister view, foe camera at 12 m, side view, close-up; slow-mo; frame dumps), driven by a small API (vfx_lab.play(school, form, size, charge, variant, target)).
Tests: determinism, budgets enforced (lights/emitters), hitstop frames by energy, no leaks after 200 plays. Run the Ordan suites. Commit, push. Deliver ${SP}/shots/vfx_lab_overview.png.`, { label: 'VFX toolkit + lab', phase: 'Toolkit', schema: OUT, effort: 'high' })

phase('Prototype')
let proto = await agent(`${COMMON}

YOUR JOB: VFX ARTIST. Using the toolkit in ${WT} (report: ${JSON.stringify(kit).slice(0, 2500)}) and the bible, build the 6 MVP schools' BOLT completely and beautifully: charged orb at the wand tip (with the glyph shrinking into it), release (per-school release burst replacing the flat flash orb), travel (projectile + trail that speaks), impact on stone, on wood, on a wizard body (through the real damage path: burn opening to flesh, frost rime, wet, crush), on Ward, and dissipation/aftermath decals; plus the Perfect-cast and crumble variants for fire and ice; plus combat feel (hitstop, kick/shake, body hit flash). Iterate yourself in the lab with frame dumps until each beat matches the bible.
Deliverables (copy to ${SP}/shots/ and ${WT}/screens/): vfx_bolts_lineup.png (6 bolts mid-flight, side view), vfx_bolts_foe12m.png (each bolt's charge+release from the foe camera at 12 m, 6 tiles), vfx_bolts_impacts.png (6 impacts on stone + 6 on a wizard body, 12 tiles), vfx_bolts_reel.mp4 (<= 20 s with sound: each bolt charge -> fire -> impact on the dummy wizard, real time then one in slow-mo), vfx_feel.mp4 (<= 8 s: a great charged fire bolt hitting a wizard with hitstop and kick, real time). Commit, push.`, { label: 'VFX: 6 MVP bolts + feel', phase: 'Prototype', schema: OUT, effort: 'high' })

const LENSES = [
  { key: 'read', text: 'READABILITY lens: from the FOE camera at 12 m and in CVD (deutan/protan/tritan/grey, Machado 2009 in linear RGB): can the school, the form and the size be read in 0.5 s at charge, at release and in flight? Is the charged orb and the wand direction readable? Clutter when two effects overlap? Value contrast against the night academy and torches.' },
  { key: 'motion', text: 'MOTION/TIMING lens: frame sheets at 15-30 fps of every beat; anticipation -> release -> travel -> impact -> dissipation timing vs the bible frame counts; weight; hitstop length; camera kick; no pops (alpha on additive HDR), no lingering, sync of sound to picture within 1-2 frames (spectrogram vs frames).' },
  { key: 'craft', text: 'CRAFT/MATERIAL lens: 2-4x crops; does each school look like its material (fire tongues vs water sheets vs earth grit vs air ribbons vs ice facets vs warped space)? Voxel-native but rich and layered? No uniform squares, no hard-edged uniform spheres, no self-lit dust, decals sit on surfaces, wounds open onto flesh/bone; lighting budget; polish against top-tier action games.' },
]
async function panel(round, p) {
  return await parallel(LENSES.map(L => () => agent(`${COMMON}

YOUR JOB: INDEPENDENT EFFECTS CRITIC, round ${round}, ${L.text}
You never built any of this. Judge ${WT} on ${BR}: the deliverables ${JSON.stringify((p && p.deliverables) || [])} (in ${SP}/shots/vfx_*), and render your own extra evidence in the VFX lab (--probe vfx_lab) as needed (short). Judge against docs/style/spell_vfx_bible.md and docs/style/effects_bar.md. Score each effect 1-5 on readability, school identity, shape/motion, timing, contrast, polish, sound sync; anything under 4 is a finding with a concrete, buildable fix (file, parameter, value). Pass only if every effect is >= 4 on every axis through your lens. Save evidence boards to ${SP}/vfxcrit_${L.key}_r${round}/ and list them. Also say what is best and must survive.`, { label: `critic ${L.key} r${round}`, phase: 'Critics', schema: VERDICT, effort: 'high' })))
}

let verdicts = await panel(1, proto)
for (let round = 1; round <= 3; round++) {
  const ok = verdicts.filter(Boolean)
  if (ok.length === LENSES.length && ok.every(v => v.pass)) { log('Panel passed at round ' + round); break }
  if (round === 3) { log('Not all critics passed after 3 rounds'); break }
  phase('Fix')
  proto = await agent(`${COMMON}

YOUR JOB: VFX ARTIST, fix round ${round}. Fix every finding from the critic panel (P1 first; where critics conflict, follow the bible and say how you resolved it) in ${WT} on ${BR}, keeping what they called best:
${verdicts.map((v, i) => LENSES[i].key + ': ' + JSON.stringify(v).slice(0, 7000)).join('\n\n')}
Re-render all deliverables with the same names (${SP}/shots/ and ${WT}/screens/), commit, push, report.`, { label: `fix r${round}`, phase: 'Fix', schema: OUT, effort: 'high' })
  verdicts = await panel(round + 1, proto)
}
return { bible, kit, proto, verdicts }