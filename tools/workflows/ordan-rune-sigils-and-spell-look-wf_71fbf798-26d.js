export const meta = {
  name: 'ordan-rune-sigils-and-spell-look',
  description: 'Guy: invest more in rune and spell visuals; the rune floor mark is too simple. Rune sigil lookdev + build with critics, and an audit of every spell look',
  phases: [
    { title: 'Design', detail: 'rune sigil lookdev per school + audit of every spell look' },
    { title: 'Design critic', detail: 'independent critic of the sigil design' },
    { title: 'Build', detail: 'carved layered sigils, idle, carve, trigger, scar; film + sheet' },
    { title: 'Critics', detail: 'look critic + readability/style critic, fix loop' },
  ],
}

const RL = '/home/user/work/runelook'   // branch vfx/rune-sigils (cut from combat/runes + main)
const SA = '/home/user/work/spellaudit' // branch vfx/spell-look-audit (integration/2026-12-19-a + main)
const COMMON = `
Project: Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz). Reply data only.
Guy's order (20 Dec, now in CLAUDE.md "RUNES AND SPELLS LOOK RICH"): "invest more in the visuals of the runes and the spells; the runes' floor mark, for example, is too simple". Today the rune's mark is a thin white ellipse ring with a small glyph inside; it reads as a UI marker, not magic carved into stone.
Read first: CLAUDE.md, docs/style/spell_vfx_bible.md, docs/style/effects_bar.md, scripts/ordan/vfx/rune_fx.gd (header), scripts/spells/rune_trap.gd, data/vfx_rune.json, data/runes.json, the DESIGN.md section "הרונות: כל רונה אחרת".
The 7 rune schools: fire, water, earth(stone), air(wind), ice(frost), telekinesis(mind-hand), blades(razor). Each rune already does its own mechanic and knockback; keep all mechanics and numbers, this work is the LOOK.
Standing rules that bind the look: voxel/stepped style (never smooth realistic), no Hebrew in the game, a rune is visible at every range (decision 18 Dec), dust is the school accent at 40%, the Ward colour #f3ead2 is reserved, air and telekinesis never look alike, not cluttered, effects judged by independent critics.
Shared machine (~15 GB RAM, many agents): ONE Godot process at a time; before every Godot launch run free -m and if 'available' < 2500 MB wait (sleep 60, re-check, up to 15 min). Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" <godot> --path . --resolution 1600x900 --fixed-fps 30 --write-movie <x.avi> ..., then ffmpeg to mp4 (libx264, yuv420p, crf 20) and DELETE the .avi. Check disk with df -h / and delete your own big temporaries.
Gate: sh tools/gate.sh <suites> (at most 8 suites per run); tests/GATE.txt and tests/GATE.min must stay green.
Commits: small, clear messages ending with the two trailer lines:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push with git push origin HEAD (retry up to 4 times on network errors). Never push to main. No model names in any file.`

phase('Design')
const [design, audit] = await parallel([
  () => agent(`${COMMON}
Work in ${RL} (branch vfx/rune-sigils). YOUR JOB: the rune sigil lookdev design.
1. Study how strong games make ground runes / magic circles / sigils read as magic (search the web: e.g. ARPG ground glyphs, magic-circle design in anime and games, Noita/Magicka/voxel games, real-world carved runic seals, alchemical circles). Extract principles: layered concentric bands, an outer band of micro-script, radial spokes, school geometry (triangle/hex/spiral...), counter-rotating rings, carved relief vs emissive inlay, idle breathing, build-up on carve, crescendo on trigger, aftermath scar.
2. Write docs/style/rune_sigils.md: the shared anatomy of a rune sigil in voxel style (layers, depth in the floor as real stepped voxel relief, emissive inlay, matter on top, light budget, draw cost limits), the 5 stages (carve, idle wait, warning beat, trigger crescendo, scar) and then ONE detailed page per school (7) - its own geometry, its own matter (fire: embers in the cut and heat shimmer, soot; water: the cut fills with water, ripples, droplets climbing; stone: raised stepped stone teeth and cracks; air: the cut is swept clean, dust spirals inward, chimes; ice: frost crystals grow along the lines, rime; telekinesis: floating lifted floor chips orbiting, lens rings; blades: polished steel inlay, a ring of edges that catch the light and glint, scratches) - its colours (from the existing palette data), its idle motion, how it looks at 4 m, 12 m and 25 m (still readable at every range; how the caster vs the foe sees it per the existing rules), and how size (small/medium/large) scales it. Keep it un-cluttered: each sigil has 3-4 layers max with one clear focal point.
3. Make a quick concept still for each school if you can cheaply (a small Godot lookdev scene or a painted image with Python/PIL in voxel style): shots/rune_sigils_concept.png (7 panels). Keep it fast.
4. Add a short Hebrew paragraph to docs/DESIGN.md under the runes section summarising the new look (Hebrew is fine in DESIGN.md only).
Commit and push. Return: the doc path, the concept image path, and a 10-line summary of each school's sigil.`, { label: 'design:rune-sigils', phase: 'Design' }),
  () => agent(`${COMMON}
Work in ${SA} (branch vfx/spell-look-audit, the integration of all branches + main). YOUR JOB: an honest audit of how EVERY spell looks, to find what is "too simple" (Guy's words) - single flat shapes, plain rings, blobs, thin lines, recoloured copies, weak impacts, effects that read as UI not magic.
Find the existing lab/probe scenes that render spells (tests/, tools/, scenes/ - e.g. the VFX lab, forms showcase, school demos). Render, cheaply, a contact sheet per form (bolt, beam, burst, nova, wall, raise, rune, and the newer forms mark/tether/orbit/others if present) across the schools that have it: a few frames per spell (cast, flight/peak, impact) at duel distance. Keep renders short; one Godot process at a time.
Score each spell (school x form) 1-5 for richness, readability, uniqueness vs other schools, and impact punch; list concrete defects. Write shots/spell_look_audit.png (contact sheets) and docs/style/spell_look_audit.md (a ranked table, worst first, with a concrete upgrade idea each). Commit and push.
Return JSON-ish text: the 15 weakest items with score, defect and the upgrade idea, plus paths.`, { label: 'audit:spell-look', phase: 'Audit' }),
])

phase('Design critic')
const dcrit = await agent(`${COMMON}
You are an independent art-direction critic (you did not write it). Read ${RL}/docs/style/rune_sigils.md and look at ${RL}/shots/rune_sigils_concept.png if present, and the current state in /tmp/claude-0/s/000975821764/scratchpad/shots/runes_effects_sheet.png (the old thin ring Guy called too simple).
Judge: will these sigils read as rich carved magic in a voxel game? Is each school instantly distinct (especially air vs telekinesis, fire vs blades)? Readable at 4/12/25 m? Cluttered? Feasible in cost? Is anything still "just a ring"? Give a verdict PASS or REVISE and a numbered list of concrete required changes. Then, if REVISE, apply the changes yourself to the doc (you may edit the doc), commit and push. Return the verdict and the changes.`, { label: 'critic:design', phase: 'Design critic' })

phase('Build')
let build = await agent(`${COMMON}
Work in ${RL} (branch vfx/rune-sigils). FIRST: git fetch origin && git merge origin/combat/runes (another workflow may have added fix commits on it; resolve conflicts keeping their mechanics and our look) and git merge origin/vfx/rune-sigils.
Implement docs/style/rune_sigils.md (as revised by the critic: ${String(dcrit).slice(0, 3000)}) in the game's rune visuals (scripts/ordan/vfx/rune_fx.gd, data/vfx_rune.json, and what they use; blades included - make sure the razor rune has a full sigil, it was barely visible). Real stepped voxel relief in the floor + emissive inlay + the school's matter + idle motion + carve build-up + trigger crescendo + scar; size scaling; caster/foe visibility rules kept; cached textures/meshes, no per-frame allocation; within the existing light/draw budgets. Keep every mechanic, number and test of the runes intact.
Tests: add tests for the new look's invariants (layers present per school, deterministic, budget limits, readability at range) and run the rune suites and the gate; keep GATE green.
Deliverables: shots/rune_sigils.mp4 (about 45-60 s: for each of the 7 schools, the carve, 2 s of idle close up, a pull-back to 12 m and 25 m, the foe stepping on it, the crescendo, the scar; with a small English title card per school) and shots/rune_sigils_sheet.png (7 rows: carve, idle close, idle 12 m, trigger, scar), plus shots/rune_sigils_before_after.png (old ring vs new sigil, per school). Verify the mp4 with ffprobe. Commit and push. Return paths and what you built.`, { label: 'build:sigils', phase: 'Build' })

const CRITICS = [
  { key: 'look', p: 'the LOOK critic: richness and beauty. Does each sigil read as rich, carved, living magic (not a UI ring)? Layers, relief, matter, idle motion, carve and crescendo, scar. Voxel style consistent. Is any school still weak (look hard at blades and air)? Compare to the before/after image.' },
  { key: 'read', p: 'the READABILITY and STYLE critic: is every rune readable at 4, 12 and 25 m and distinct per school at a glance (air vs telekinesis never alike, fire vs blades)? Not cluttered in a duel with the wizards and other effects? Colours follow the palette rules (Ward #f3ead2 reserved, dust at 40% accent)? Does the trigger beat warn clearly? Is cost reasonable?' },
]
for (let round = 1; round <= 3; round++) {
  phase('Critics')
  const verdicts = await parallel(CRITICS.map(c => () => agent(`${COMMON}
You are an independent critic (you did not build this). ${c.p}
Look at ${RL}/shots/rune_sigils_sheet.png, ${RL}/shots/rune_sigils_before_after.png, and extract frames from ${RL}/shots/rune_sigils.mp4 with ffmpeg (at least 3 per school, into your own temp folder) and look at them. Do not render with Godot.
Return: verdict PASS or FAIL, and a numbered list of concrete defects with the school, the frame time and the fix.`, { label: `critic:${c.key}:r${round}`, phase: 'Critics', schema: { type: 'object', properties: { verdict: { type: 'string', enum: ['PASS', 'FAIL'] }, defects: { type: 'array', items: { type: 'string' } } }, required: ['verdict', 'defects'] } })))
  const vs = verdicts.filter(Boolean)
  const fails = vs.filter(v => v.verdict !== 'PASS')
  log(`round ${round}: ${vs.length - fails.length}/${vs.length} critics pass`)
  if (vs.length && !fails.length) break
  if (round === 3) { build = build + '\nFINAL OPEN DEFECTS: ' + JSON.stringify(fails.flatMap(f => f.defects)); break }
  build = await agent(`${COMMON}
Work in ${RL} (branch vfx/rune-sigils). git fetch and merge origin/combat/runes first if it moved. Fix round ${round} for the rune sigils. Fix every defect the critics list:
${JSON.stringify(vs.flatMap(v => v.defects), null, 1)}
Keep all mechanics and tests; run the rune suites and the gate. Re-render shots/rune_sigils.mp4, rune_sigils_sheet.png and rune_sigils_before_after.png. Verify with ffprobe. Commit and push. Return what you changed and the paths.`, { label: `fix:r${round}`, phase: 'Critics' })
}
return { design: String(design).slice(0, 4000), designCritic: String(dcrit).slice(0, 2500), audit: String(audit).slice(0, 6000), build: String(build).slice(0, 4000) }