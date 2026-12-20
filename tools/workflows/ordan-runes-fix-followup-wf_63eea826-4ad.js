export const meta = {
  name: 'ordan-runes-fix-followup',
  description: 'Runes follow-up: fix what the last verifier and feel critic left open (charge weakens push, leg damage uncapped, fire and razor weak, stone spikes outside, stiff poses, captions), re-film, critics loop',
  phases: [
    { title: 'Fix', detail: 'rules and body fixes on combat/runes' },
    { title: 'Critics', detail: 'verifier (physics/rules) + feel critic (film), loop' },
  ],
}
const W = '/home/user/work/runes'
const COMMON = `
Project: Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz). Work in ${W}, branch combat/runes (git pull first). Reply data only.
Guy's orders that bind this: EVERY RUNE IS DIFFERENT (each school's rune its own mechanic, knockback by rune type, scaled by size/charge/perfect - a charged rune must push MORE, never less); traps never sever; RUNES AND SPELLS LOOK RICH; every hit takes voxels; knockback is physical. See CLAUDE.md and DESIGN "הרונות: כל רונה אחרת", docs/tech/knockback.md 2.10.
COORDINATION: another branch (vfx/rune-sigils, workflow running) is rewriting the rune's FLOOR MARK (the waiting glyph/decal, carve, idle, trigger glow and scar in scripts/ordan/vfx/rune_fx.gd and the glyph-look code). Do NOT redesign the floor mark; keep your changes to mechanics, the burst (pillar, geyser, spikes, ring, lens...), body reactions, data, tests and the film. Commit small and push often so that branch can merge you.
Shared machine: ONE Godot process at a time; check free -m before launch and wait if 'available' < 2500 MB (sleep 60, up to 15 min). Renders with lavapipe (VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" ... --write-movie), convert to mp4 and delete the .avi; write the film's raw clips under /dev/shm or your scratch and keep disk use small (df -h /).
Gate: sh tools/gate.sh <suites> (<= 8 suites per run), GATE.txt/GATE.min green.
Commit trailers:
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
Push: git push origin HEAD (retry up to 4 times). Never push to main. No model names in files.`

let findings = 'Read /home/user/work/runes_r3_findings.md: the last FEEL CRITIC (film) and VERIFIER (physics/rules) reports, with every problem and fix.'
let out = ''
for (let round = 1; round <= 3; round++) {
  phase('Fix')
  out = await agent(`${COMMON}
Runes fix follow-up, round ${round}. ${findings}
Fix every item. The must-fix ones:
1. Charge makes a rune push LESS (leg blows scale with power, cripple the legs, can_stand goes false on the same frame and the anti-juggle guard cuts the rune's own push). The rune's own push must always land at its tier and a charged rune must push MORE (DESIGN rule 7). Add a gate test across sizes x charge (1, 1.5, 2.5) for every MVP rune: tier and push monotone non-decreasing with power.
2. Rune leg damage must be capped (blades depth up to medium, blades.rune_piece_max), never unbounded by power; test it.
3. The five MVP runes must take voxels each its own way (fire chars, water/air sand-blasts small chips, earth craters, telekinesis squeezes out, ice shatters, blades slices) - per CLAUDE.md voxel-loss rule; test the difference.
4. Fire Snare: a real visible knockback of its own (hot updraft lift of the robe and heels, then a stumble back from the heat, arms up to shield) and a pillar that wraps him and climbs the robe (hot core, orange edges, dark red tips), never a flat slab in front of the camera.
5. Razor Snare: the blade ring at shin height (0.3-0.45 m), about 0.7 m across, ringing the leg and closing, lasting long enough to read; the twist and limp on the spot (he must not walk 2.3 m away).
6. Stone spikes only inside/at the glyph, in stone matching the floor.
7. Flight and landing poses alive (ragdoll/active-ragdoll arms flailing, no seated puppet, no plank landing); frost's hold shows a struggle.
8. Captions match what is on screen; show the waiting rune at a far range too (faint past 8 m, never hidden) in the film; make the contact flash readable.
9. The weak 'differ' test, the HitQueue merge issue, the magic numbers - fix as the verifier says.
Run the rune suites, knockback suites and the gate. Re-film shots: /tmp/claude-0/s/000975821764/scratchpad/shots/runes_effects.mp4 and runes_effects_sheet.png (same format as before, push/rise/travel/tier/hold/leaves/voxels/severed per row). Verify with ffprobe. Commit, push. Return what you changed, the numbers table and the paths.`, { label: `fix:r${round}`, phase: 'Fix' })

  phase('Critics')
  const V = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' }, issues: { type: 'array', items: { type: 'object', properties: { problem: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } } }, required: ['pass', 'summary', 'issues'] }
  const [ver, feel] = await parallel([
    () => agent(`${COMMON}
You are an independent VERIFIER (you did not build this). Check ${W} at its HEAD against the earlier findings (/home/user/work/runes_r3_findings.md) and Guy's rules: run the suites and gate, write your own temporary probes (remove them after) - especially charge vs push monotonicity for every MVP rune and size, the leg-damage caps, the per-element voxel loss, nothing severed, determinism. Do not commit. Return pass and a list of issues with fixes.`, { label: `verify:r${round}`, phase: 'Critics', schema: V }),
    () => agent(`${COMMON}
You are an independent FEEL critic (you did not build this). Judge the film /tmp/claude-0/s/000975821764/scratchpad/shots/runes_effects.mp4 and its sheet: extract frames with ffmpeg (10 fps sheets and crops around each trigger into your own temp folder) and look. Is every rune's body outcome clearly different and readable, does each knockback read, do fire and razor now hold up next to the others, are poses alive, do captions match? (The floor mark itself is being redesigned on another branch; judge the burst and the body.) Do not render with Godot. Return pass and issues with fixes.`, { label: `feel:r${round}`, phase: 'Critics', schema: V }),
  ])
  const vs = [ver, feel].filter(Boolean)
  const issues = vs.flatMap(v => v.issues)
  log(`round ${round}: verifier ${ver && ver.pass}, feel ${feel && feel.pass}, ${issues.length} issues`)
  if (vs.length === 2 && vs.every(v => v.pass)) return { round, out: String(out).slice(0, 5000), verdicts: vs }
  findings = 'The critics of the previous round found these (fix all): ' + JSON.stringify(vs, null, 1)
  if (round === 3) return { round, out: String(out).slice(0, 5000), open: vs }
}