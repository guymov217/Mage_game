export const meta = {
  name: 'ordan-spell-look-upgrade',
  description: 'Guy: invest more in the spell visuals. The audit found the lab looks never reach play (placeholder boxes in play). Wire the VFX toolkit into play, upgrade the weakest looks per form and the blades language, critics, in-play film',
  phases: [
    { title: 'Wire', detail: 'VfxDirector forms in the trials and the duel, placeholders removed' },
    { title: 'Wire check', detail: 'verifier + in-play look critic' },
    { title: 'Upgrade', detail: '4 groups in worktrees: nova, beam+wall, bolt+burst, blades; critics each' },
    { title: 'Merge', detail: 'merge groups, gate, in-play film + before/after' },
    { title: 'Panel', detail: '3 independent effect critics, fix loop' },
  ],
}
const W = '/home/user/work/spelllook'
const SHOTS = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const COMMON = `
Project: Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz). Reply data only.
Guy (20 Dec): "invest more in the visuals of the runes and the spells". CLAUDE.md "RUNES AND SPELLS LOOK RICH": no effect ships as a single flat shape, ring or blob; plus SPELL AND COMBAT VISUALS ARE THE TOP PRIORITY, AIR AND TELEKINESIS NEVER LOOK ALIKE (air OPEN shapes only, unlit pale; telekinesis CLOSED violet lens), EFFECTS ARE A FIRST-CLASS DELIVERABLE (docs/style/effects_bar.md), the read decisions (foe 12 m view, Ward #f3ead2 reserved), EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md: visuals must follow the physical contact, never contradict it), voxel style (stepped, never smooth realistic).
THE AUDIT (read it first): docs/style/spell_look_audit.md and shots/spell_look_audit/*.jpg on branch vfx/spell-look. Key finding: the VFX lab looks (VfxDirector -> SpellFx + BoltFx/BurstFx/BeamFx/WallFx/NovaFx/RuneFx) are never played in the game; the trials draw placeholder boxes (scripts/creatures/creature_spells.gd _missile_art/_sigil/_box/director.flash) and duel runes a placeholder ring (rune_trap.gd _make_placeholder).
OUT OF SCOPE (other branches own them; do not build): the rune floor sigil (vfx/rune-sigils), rune mechanics (combat/runes), creature hit reactions (beasts/bestiary), Raise/Imbue/Mark/Tether/Orbit form FX (the new-forms VFX work). Wire so they plug in later.
Shared machine (~15 GB, many agents; the OOM killer already stopped heavy probes): ONE Godot at a time; before each launch run free -m and wait (sleep 60, up to 20 min) while 'available' < 2500 MB; prefer the light lab stage over the full trial room; keep renders short. Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" <godot> --path . --resolution 1600x900 --fixed-fps 30 --write-movie x.avi ..., ffmpeg to mp4 (libx264 yuv420p crf 20), delete the .avi; watch df -h /.
Gate: sh tools/gate.sh <suites> (<= 8 suites per run); GATE.txt/GATE.min green; pure suites: $G --headless --path . --script res://tests/run_suites.gd.
Contracts (scripts/contracts) change only with the lead's OK: if a merge brings a contract change, keep it but list it in your report.
Commits small, trailers:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push: git push origin HEAD (retry 4x). Never push to main. No model names in files.`
const VS = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' }, issues: { type: 'array', items: { type: 'string' } } }, required: ['pass', 'summary', 'issues'] }

phase('Wire')
let wire = await agent(`${COMMON}
Work in ${W} (branch vfx/spell-look = the integration of every branch + main + the audit). FIRST: git merge origin/vfx/spell-physics (conflicts expected in data/tuning.json, docs/tech/knockback.md, scripts/casting/grammar/grammar.gd: keep both sides' intent; the physics branch's Bolt is a live SolidPieces body - its visuals must ride on that body). Run import + pure suites.
TASK: WIRE THE VFX TOOLKIT INTO PLAY. One presentation path for every cast in the game: when a spell is executed in the trials (creature_spells executor) or in a duel, VfxDirector plays the form's FX (Bolt on the live physical body, Burst cone, Beam, Wall curtains for fire/water/air/telekinesis, Nova wave, Rune via RuneFx), with the school's impact at the physical contact point; remove the placeholder art (_missile_art lit cube with sticks, _sigil ring with ticks, director.flash 7 sparks, two-box beam, glass-stick fence). Forms with no FX yet (Raise, Imbue, Mark, Tether, Orbit, and blades everywhere) get a clear temporary hook and a TODO naming who builds them - but blades must not fall back to the generic cube: use the nearest school matter until the blades group lands later in this workflow. Keep budgets (pools, ClutterGovernor, light pool); no per-frame allocation. Tests: a gate test that every school x form cast in play spawns its form FX (not the placeholder) and frees it; determinism. Render ${SHOTS}/spell_look_in_play_before.mp4 is NOT needed (the audit has the before); render ${SHOTS}/spell_look_wired.mp4 (~40 s: a wizard in the trial room or the lab stage casting the 7 MVP schools' Bolt, Burst, Beam, Wall, Nova at a creature/dummy, from the caster and from the foe at 12 m) and a sheet ${SHOTS}/spell_look_wired_sheet.png. Look at your frames. Commit, push. Return what was wired, file list, test numbers, paths.`, { label: 'wire', phase: 'Wire' })

for (let r = 1; r <= 2; r++) {
  phase('Wire check')
  const [v, c] = await parallel([
    () => agent(`${COMMON}
INDEPENDENT VERIFIER (you did not build it). In ${W} at HEAD: run import, pure suites, the gate. Probe: every school x form cast in play (trials executor and duel) plays the VfxDirector FX, never the old placeholders (grep and runtime); FX freed; budgets respected; no errors in a headless trial run (--fixed-fps 30 --quit-after 600). Do not commit. Return pass + issues.`, { label: `wire:verify:r${r}`, phase: 'Wire check', schema: VS }),
    () => agent(`${COMMON}
INDEPENDENT IN-PLAY LOOK CRITIC (you did not build it). Extract frames (ffmpeg, dense around each cast and impact) from ${SHOTS}/spell_look_wired.mp4 and its sheet; compare with ${W}/shots/spell_look_audit/in_play.jpg (the before). Do the lab looks now show in play? Is anything still a box, ring, blob or recoloured copy? Read from the foe at 12 m? Impacts at the physical contact? Do not render. Return pass + issues.`, { label: `wire:critic:r${r}`, phase: 'Wire check', schema: VS }),
  ])
  const vs = [v, c].filter(Boolean)
  log(`wire round ${r}: ${vs.filter(x => x.pass).length}/${vs.length} pass`)
  if (vs.length === 2 && vs.every(x => x.pass)) break
  wire = await agent(`${COMMON}
Work in ${W}. Fix the wiring per these findings: ${JSON.stringify(vs, null, 1)}
Re-run tests and gate, re-render spell_look_wired.mp4 and its sheet, commit, push. Return changes.`, { label: `wire:fix:r${r}`, phase: 'Wire check' })
}

phase('Upgrade')
const GROUPS = [
  { key: 'nova', what: 'NOVA for every school: telekinesis (audit #9: a thick violet lens band with refraction wake, ripples, lifted pebbles), air (#12: three OPEN spiral arms, dust heaps, never a closed outline), earth (#13: floor slabs heave a row, gold seams, dust skirt), ice (#20: frost front of crisp shards in a crown), water (#24: a low wave that breaks and splashes, wet sheen), fire (depth and embers); also fix the lab aura capture and judge the nova aura. Update bible 4.6 (no plain ring).' },
  { key: 'beam', what: 'BEAM: earth beam (#10 dense pebble stream round a seam-gold core, grinding dust cone, stone sparks at the contact), air beam (#19 refraction tube with two turning ribbons, dust stripping), ice beam (#21 facet segments with dark edges and glints, frost creep), and thin lines at 12 m fixed for every beam (fire, water, telekinesis too).' },
  { key: 'walls', what: 'THE MAGIC WALLS (the Wall form) - Guy asked for this specifically on 20 Dec: "improve the aesthetics of the (magic) walls". Today the water wall reads as a flat blue slab with white stripes, the air wall as sparse dashes (rain), the telekinesis wall as a picture frame, the fire wall as a single-plane picket, and earth/ice walls are plain Breakable blocks. Give EVERY school wall (fire, water, earth, air, ice, telekinesis, blades) a rich, beautiful, unmistakable look through its whole life: the RAISE (it grows out of the floor from the drawn line with anticipation: a ground crack/line of the school matter, then the wall rises row by row with a dust skirt), the IDLE (living motion of its own matter: fire tongues that lean and curl with embers and smoke; water falling bands with a foam lip, refraction and a splash skirt; earth stacked stepped stone with seams, moss and chipped edges; air dense open streaks with refraction and hanging dust, never a closed shape; ice clear faceted crystal with dark edges, inner cracks, frost at the base and rim glints; telekinesis an irregular violet lens pane with a warped dark heart, floating pebbles and rim beads, never a rectangle; blades a turning hedge of upright blued-steel blades with edge glints), the HIT REACTION (each spell that strikes it shows where and how hard by the spell physics law: splash, scorch, crack and chip, ripple, deflect streaks, frost bloom, sparks off steel), the DAMAGE STATES (visibly weaker as its durability drops) and the BREAK / EXPIRE (earth and ice fall into real physical pieces, water collapses into a wash and puddle, fire gutters into smoke and embers, air disperses into dust, telekinesis drops what it held, blades fall and clatter - never a pop or an empty frame). Size (small/medium/great) scales it; readable from both sides at 12 m; the wall must not hide a wizard completely from the foe where DESIGN says it is see-through; stays within budgets. Wall lab rows for every school, the 2.3 gate, bible 4.4 updated.' },
  { key: 'boltburst', what: 'BOLT and BURST: earth bolt (#22 rough stacked stone with seams, 90-degree tumble, chip burst and dust; no wireframe-cube charge orb), water bolt (#26 sloshing slug, crest on the nose, splash sheet), water burst (#14 a thick sheet tearing into drops at 60%), earth burst (#17 L chunks skidding, shaded cube dust, never a selection box), air burst (#18 three OPEN arcs that turn as they open; fix bible 4.2), ice burst (#27 5-9 large faceted shards, frost fan decal), fire burst depth (#30); the cross-form defect: replace every soft round white puff blob after air/telekinesis/earth/ice impacts with shaded dust cubes or the school secondaries.' },
  { key: 'blades', what: 'THE BLADES LANGUAGE in the toolkit (audit #4): palette in data/vfx.json (blued steel, a single white edge line, never close to the Ward #f3ead2), thin S-voxel slats, spin and scything arcs, glints that hang 2 frames, hairline cuts; Bolt = a spinning crescent of 3 slats; Burst = a fan of 5-7 skimming blades; Beam = a stream of edge flickers; Wall = a turning hedge of upright blades; Nova = a ring of scything blades thrown out (open arcs, not a plain ring); impacts slice (cut lines, not puffs). Add blades rows to every lab and to the 2.3 gate. (The blades RUNE sigil is built by vfx/rune-sigils: do not touch rune_fx.gd.)' },
]
const ups = await pipeline(GROUPS,
  g => agent(`${COMMON}
UPGRADE GROUP "${g.key}". You are in your own git worktree. git fetch; check out a new branch vfx/spell-look-${g.key} from origin/vfx/spell-look (it now has the wiring). Build: ${g.what}
Each look per docs/style/spell_vfx_bible.md and effects_bar.md: layered (core, matter, secondaries, dust), the school's shape language, anticipation -> release -> impact -> dissipation, readable from the foe at 12 m and in greyscale; touch only your form's files and data plus append-only shared lists. Run its lab (tests/vfx_*.gd) and the affected gate suites. Render ${SHOTS}/spell_look_${g.key}.mp4 (each changed spell: cast, flight/peak, impact, real time then x0.5; caster view and foe 12 m view) and ${SHOTS}/spell_look_${g.key}_sheet.png with the audit's before tile beside each after tile. Look at your frames. Commit, push vfx/spell-look-${g.key}. Return what changed and paths.`, { label: `up:${g.key}`, phase: 'Upgrade', isolation: 'worktree' }),
  async (rep, g) => {
    let report = rep
    const ROUNDS = g.key === 'walls' ? 3 : 2
    for (let r = 1; r <= ROUNDS; r++) {
      const c = await agent(`${COMMON}
INDEPENDENT EFFECTS CRITIC for group "${g.key}" (you did not build it). Extract frames from ${SHOTS}/spell_look_${g.key}.mp4 (dense around casts and impacts), look at ${SHOTS}/spell_look_${g.key}_sheet.png. Judge each spell against the audit's complaint and docs/style/effects_bar.md: rich (layers, matter, motion), unique per school by shape and motion (check air vs telekinesis side by side, greyscale), readable at 12 m, punchy release and impact, no flat shapes/rings/blobs/puffs, voxel style. Do not render. Return pass + issues (spell, second, fix).`, { label: `crit:${g.key}:r${r}`, phase: 'Upgrade', schema: VS })
      if (!c || c.pass) { report += '\nCRITIC: ' + (c ? 'PASS ' + c.summary : 'no verdict'); break }
      report = await agent(`${COMMON}
Group "${g.key}" fix round ${r}. In your own worktree: git fetch; check out vfx/spell-look-${g.key} (origin) and fix every issue: ${JSON.stringify(c, null, 1)}
Re-run its lab and suites, re-render ${SHOTS}/spell_look_${g.key}.mp4 and sheet, commit, push. Return changes.`, { label: `fix:${g.key}:r${r}`, phase: 'Upgrade', isolation: 'worktree' })
      if (r === ROUNDS) report += '\nOPEN AFTER ' + ROUNDS + ' ROUNDS: ' + JSON.stringify(c.issues)
    }
    return `[${g.key}] ` + String(report).slice(0, 3000)
  })

phase('Merge')
let merged = await agent(`${COMMON}
Work in ${W}. git fetch; merge origin/vfx/spell-look-nova, -beam, -walls, -boltburst, -blades into vfx/spell-look (keep both intents). Import, pure suites, full gate (GATE.min = measured). Then the deliverables Guy will see: ${SHOTS}/spell_look.mp4 (~60-75 s, IN PLAY not the lab: a real map or the trial room, a duel-like exchange where the 7 MVP schools and blades cast Bolt, Burst, Beam, Wall and Nova at a foe, with a dedicated walls segment (every school wall raised, struck and broken), caster view and foe 12 m view, a slow x0.5 replay of the best impacts) and ${SHOTS}/spell_look_before_after.png (per form, the audit's in-play before vs now). Look at the frames. Commit, push. Return gate numbers, deliverables, open items.
Group reports: ${ups.filter(Boolean).join('\n')}`, { label: 'merge', phase: 'Merge' })

const PANEL = [
  { key: 'read', p: 'READ critic: from the foe at 12 m and in greyscale and the three colour-blind modes, can every school and form be told apart in 0.5 s by shape and motion? Air vs telekinesis side by side. Thin lines? Clutter?' },
  { key: 'motion', p: 'MOTION/TIMING critic: anticipation -> release -> impact -> dissipation, weight, punch, does the visual follow the physical contact (spell_physics), any pops or empty frames?' },
  { key: 'craft', p: 'CRAFT/MATERIAL critic: is every effect rich (layers, matter, secondaries), voxel-stepped, shaded not muddy additive, nothing a plain ring/box/blob/puff, the night academy contrast, Ward colour reserved?' },
]
for (let r = 1; r <= 2; r++) {
  phase('Panel')
  const vs = (await parallel(PANEL.map(p => () => agent(`${COMMON}
INDEPENDENT ${p.p} Judge ${SHOTS}/spell_look.mp4 (extract dense frames with ffmpeg) and ${SHOTS}/spell_look_before_after.png. Do not render. Return pass + issues (spell, second, fix).`, { label: `panel:${p.key}:r${r}`, phase: 'Panel', schema: VS })))).filter(Boolean)
  log(`panel round ${r}: ${vs.filter(v => v.pass).length}/${vs.length} pass`)
  if (vs.length === 3 && vs.every(v => v.pass)) break
  merged = await agent(`${COMMON}
Work in ${W} (vfx/spell-look). Panel fix round ${r}: fix every issue: ${JSON.stringify(vs, null, 1)}
Re-run the affected labs, suites and gate; re-render ${SHOTS}/spell_look.mp4 and spell_look_before_after.png; commit, push. Return changes and anything still open.`, { label: `panel:fix:r${r}`, phase: 'Panel' })
}
return { wire: String(wire).slice(0, 3000), groups: ups.filter(Boolean).map(x => String(x).slice(0, 1500)), merged: String(merged).slice(0, 4000) }