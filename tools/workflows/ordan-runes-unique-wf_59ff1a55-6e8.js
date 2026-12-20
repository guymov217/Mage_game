export const meta = {
  name: 'ordan-runes-unique',
  description: 'Guy: every rune does a different thing, and its knockback depends on the rune type. Design all 28 school runes (effect + knockback vector/tier), critics, build on the knockback model, tests, video, critics, fix',
  phases: [
    { title: 'Design', detail: 'per-school rune table: effect, status, knockback direction and tier' },
    { title: 'Design critic', detail: 'uniqueness + balance/fairness, fix loop' },
    { title: 'Build', detail: 'RuneTrap on the knockback model, data, tests, video' },
    { title: 'Verify', detail: 'independent verifier + combat-feel critic, fix loop' },
  ],
}

const G = '/opt/godot/Godot_v4.7.2-stable_linux.x86_64'
const SHOTS = '/tmp/claude-0/s/000975821764/scratchpad/shots'
const DIR = '/home/user/work/runes'
const BR = 'combat/runes'

const COMMON = `
PROJECT ORDAN (Godot 4.7.2, GDScript, Jolt 120 Hz): physics wizard duels in voxels on Wrecksmith's physics layer. Read CLAUDE.md first; docs/DESIGN.md (Hebrew) is the source of truth.
GUY'S ORDER (verbatim, Hebrew): "תוודא שכל רונה עושה השפעה אחרת, וגם שיהיה הדף תלוי בסוג הרונה" = make sure every rune (the Rune/Snare form: a trap carved into the floor at the crosshair, waits up to 15 s, bursts upward when a foe steps on it) does a DIFFERENT effect, and that the KNOCKBACK depends on the rune's type.
WORKSPACE: ${DIR}, branch ${BR}. If ${DIR} does not exist: git clone -q https://github.com/guymov217/Mage_game.git ${DIR} && cd ${DIR} && git fetch -q origin combat/knockback vfx/form-rune design/combinations && git checkout -B ${BR} origin/combat/knockback . If it exists: cd there and stay on ${BR}. Work ONLY inside ${DIR} (other clones under /home/user/work are other agents' live work: read-only for you).
Existing pieces to build on (read them, do not rebuild):
- The knockback model (Guy's order): docs/tech/knockback.md, scripts/spells/knockback.gd and knockback_model.gd on this branch: tiers rock/stagger/knockdown/fly, school push factors, blasts radial, airborne x1.5, Ward x0.5, telekinesis grips then throws, thrown wizards break things, deterministic.
- The rune VFX (bible 4.5 per school: fire pillar, water geyser, earth spikes, air launch ring, ice frost bloom gripping the feet, TK lift lens) lives on origin/vfx/form-rune (scripts/ordan/vfx/rune_fx.gd, tests/vfx_rune.gd, docs/style/spell_vfx_bible.md 4.5 and section 10: a waiting rune is visible at every range, faint past 8 m, never hidden - Guy).
- The 28 schools: data/schools.json; the combination matrix (subject > payload, every pair unique, 784 rows with a "hook") on origin/design/combinations data/interactions.json and DESIGN "מטריצת השילובים". The blades rune already exists in DESIGN (אסכולת הלהבים, הצורות: a ring of blades closing on the shins, depth up to medium, never severs, a limp).
STANDING RULES that bind runes: traps NEVER sever (can_sever=false; two-stage severing elsewhere); every hit takes voxels at the impact point and knocks back (DESIGN rules 12-14 on design/combinations); air and telekinesis never look or act alike; bodies never hollow; no magic numbers (data/tuning.json or a data file with doc refs); deterministic; all player-readable text in all 16 languages (i18n); no Hebrew in the game; no Harry Potter names.
CHECKS: G=${G}. Import after new class_name scripts: $G --headless --path . --import. Pure suites: $G --headless --path . --script res://tests/run_suites.gd. Gate: sh tools/gate.sh <names> (prefix match; at most 8 per run; ONE Godot process at a time - the machine is shared and memory is tight; never run two Godot processes in parallel). Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie ... then ffmpeg (H.264 yuv420p).
GIT: commit with messages ending in the two lines
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
and push with: git push -q -u origin ${BR} (retry up to 4 times on network errors). If the push is refused by a permission rule, say so in your report and stop trying; the lead will push.
Report in plain English: what you did, files, measured numbers, what is left open. Be honest about anything that falls short.`

phase('Design')
const DESIGN_TASK = `${COMMON}
YOUR TASK (design, no game code yet): write the rune design so that every school's rune is unmistakably its own, in gameplay and in knockback.
1. A new DESIGN.md section "הרונות: כל רונה אחרת (החלטה של גיא)" (Hebrew, under the forms chapter, after "הסיומים: צורת הקסם"), with a table of ALL 28 schools: what the rune does when triggered (its own mechanic, not just damage), the status / lasting effect, the damage kind and the voxel loss at the feet/legs, the KNOCKBACK (direction: straight up / up and away from the rune's centre / inward pull to the centre / along the floor in the caster's aim / toward the caster / spin / none-because-it-holds, and its tier per size small/medium/great on the existing rock/stagger/knockdown/fly scale with the existing school push factors), the counter (how the foe escapes or answers it), and its one-line hook. No two rows may share both mechanic and knockback; air and telekinesis must differ in both (air: a fast upward gust launch, light body thrown high, no hold; telekinesis: grip and lift, hang, then a throw in a direction - or similar - never a gust). Ice holds (roots the feet) so its knockback is ~none but a hit on the frozen foe has its own rule; earth spikes knock up and away; water geyser lifts and drops wet; fire pillar burns with a small upward shove; blades keep their existing ring (no knockback, a limp). Fill the academy schools with mechanics that fit their nature (gravity, space, time, sound, light, shadow, nature, necromancy, blood, psychic, illusion, chaos, beasts, animation, alchemy, size, arcane, levitation, metal, lightning, life...).
2. Rules: traps never sever; triggered only by a foe's step (or a body/object landing on it if you decide so - say it); size scales radius and tier; charge and perfect cast scale the push like any spell; a rune with a payload (two glyphs, subject>payload) = the subject's rune mechanic and knockback + the payload's contact per the combination matrix (give 6 examples from the MVP schools, e.g. fire>water rune, earth>ice rune); one trigger per rune; the rune's knockback goes through the knockback model (the Ward lets half through only if raised and facing down? - decide and justify); fairness: the waiting rune is visible at every range (Guy), the trigger warning beat (0.1 s) stays.
3. Data: a new data/runes.json with one entry per school: {mechanic, status, status_s, damage_kind, knock: {dir, tier_small, tier_medium, tier_great, push_scale}, radius_scale, doc} (every number with its doc section or impl:true), plus tuning keys in data/tuning.json if needed. A pure data suite test (tests/data/test_runes_data.gd): 28 entries, every school present, no two schools with the same (mechanic, knock.dir) pair, air vs telekinesis differ in mechanic AND dir, can_sever false for all, tiers non-decreasing with size.
4. Run the pure suites; commit and push. Report the full 28-row table in English in your final message.`
let design = await agent(DESIGN_TASK, { label: 'design', phase: 'Design' })

phase('Design critic')
const CRIT_SCHEMA = { type: 'object', properties: { pass: { type: 'boolean' }, summary: { type: 'string' }, issues: { type: 'array', items: { type: 'object', properties: { problem: { type: 'string' }, fix: { type: 'string' } }, required: ['problem', 'fix'] } } }, required: ['pass', 'summary', 'issues'] }
for (let r = 1; r <= 2; r++) {
  const crit = await agent(`${COMMON}
You are an INDEPENDENT game-design critic. You did not write this design. Read ${DIR} (branch ${BR}): the DESIGN section "הרונות: כל רונה אחרת", data/runes.json, tests/data/test_runes_data.gd, and the knockback doc. Judge against Guy's order:
- Is every one of the 28 runes truly DIFFERENT in what it does (not the same root/launch/damage with a new colour)? List any pair that a player would call "the same rune".
- Does the knockback really depend on the rune type (direction AND strength), and is it consistent with the knockback model (tiers, push factors, Ward, airborne)?
- Air vs telekinesis distinct in mechanic and motion?
- Balance/fairness: any rune that is a guaranteed kill or an inescapable lock (stun-lock combos with other runes, launch into a fall death, a hold + a free great bolt)? Traps never sever. Counters exist and are learnable.
- Data matches the doc; the data test really enforces uniqueness; Hebrew doc is clear; no magic numbers.
Return pass=true only if a demanding designer would ship it. Be concrete.`, { label: `design-critic:r${r}`, phase: 'Design critic', schema: CRIT_SCHEMA })
  if (!crit || crit.pass) { log(`design critic r${r}: ${crit ? 'PASS' : 'no result'}`); break }
  design = await agent(`${COMMON}
YOUR TASK: fix the rune design in ${DIR} per this independent critic's findings, then re-run the pure suites, commit and push. Findings:
${JSON.stringify(crit.issues, null, 1)}
Summary: ${crit.summary}
Report what changed and the final 28-row table.`, { label: `design-fix:r${r}`, phase: 'Design critic' })
}

phase('Build')
let build = await agent(`${COMMON}
YOUR TASK (build): make the runes real in play on this branch, per the DESIGN section "הרונות: כל רונה אחרת" and data/runes.json already written here.
1. Bring the rune visuals: merge origin/vfx/form-rune into ${BR} (git merge --no-edit origin/vfx/form-rune). Resolve conflicts carefully (keep both sides; DESIGN/tuning merges by hand). If the merge is impossible without breaking the knockback suites, stop it (git merge --abort), keep placeholder visuals, and say so.
2. A RuneTrap (scripts/spells/rune_trap.gd, a node per rune): carved at a point, waits (visible at every range), detects a foe's step (feet within radius, deterministic), plays the 0.1 s warning beat, then applies the school's mechanic and its status through the real hit path (SpellHits / HitQueue with can_sever=false, so voxel loss at the feet and legs happens) and its KNOCKBACK through Knockback (the existing model), with the direction and tier from data/runes.json scaled by size/charge/perfect. Holds (ice root, TK grip, blades ring, others the design names) hold for their time and release. Wire the RuneFx burst so the visual matches the mechanic (the same frame as the push).
3. Gate suite tests/test_ordan_runes.gd: for each of the 7 MVP schools (fire, water, earth, air, ice, telekinesis, blades) a dummy wizard steps on a medium rune: assert the measured outcome signature (centre-of-mass displacement vector direction within 25 deg of the doc's dir, peak height, tier reached, status flags, hold time, voxels lost > 0 at legs/feet, no part severed); all 7 signatures pairwise different; small < medium < great push for each; a Ward raised gives the design's rule; a rune never triggers for its caster if the design says so; deterministic (two runs identical). Add the suite to GATE.min. Run it and the knockback suites (one Godot process at a time, <= 8 per gate run).
4. Deliverables for Guy (look at every frame you send): ${SHOTS}/runes_effects.mp4: the 7 MVP runes, each 4-5 s: carved, a dummy wizard walks onto it, the effect and the knockback, captioned in English with the game name (e.g. "Fire Snare: a pillar of fire, a small upward shove") from a side camera wide enough to show the whole flight; then ${SHOTS}/runes_effects_sheet.png: one row per school, 8 frames from the step to 2 s after, captioned with the measured push (m/s), height, tier and hold.
5. Commit and push. Report the measured table and anything left open.`, { label: 'build', phase: 'Build' })

phase('Verify')
for (let r = 1; r <= 3; r++) {
  const [ver, feel] = await parallel([
    () => agent(`${COMMON}
You are an INDEPENDENT VERIFIER. You did not write this code. In ${DIR} (branch ${BR}) check the rune build adversarially: read rune_trap.gd, data/runes.json, the DESIGN section, tests/test_ordan_runes.gd; run the runes suite and the knockback suites yourself (one Godot process at a time). Try to break it: does each MVP rune really do its own mechanic in play (not just pass a test that asserts its own constants)? knockback direction and tier really from the rune type? can any rune sever (it must not)? voxel loss at the feet? caster/ally triggering per the design? determinism? holds release? air vs telekinesis distinct? magic numbers? Return pass=true only if everything holds; list concrete, reproducible issues with fixes.`, { label: `verify:r${r}`, phase: 'Verify', schema: CRIT_SCHEMA }),
    () => agent(`${COMMON}
You are an INDEPENDENT COMBAT-FEEL AND READABILITY CRITIC. You did not build this. Judge ${SHOTS}/runes_effects.mp4 and ${SHOTS}/runes_effects_sheet.png (extract frame sheets with ffmpeg at 10-30 fps around each trigger and LOOK at them; save your evidence under /tmp/claude-0/s/000975821764/scratchpad/runecrit/). Questions: from the video alone, can a player tell the 7 runes apart by what they DO to the body and how he is thrown? does the knockback read (anticipation beat, the push in the right direction, weight, landing)? does the visual match the mechanic in the same frame? air vs telekinesis distinct? any rune that looks weak/placeholder or pops? is the wait visible? Return pass=true only if Guy would be impressed; concrete issues with fixes.`, { label: `feel:r${r}`, phase: 'Verify', schema: CRIT_SCHEMA }),
  ])
  const issues = [...((ver && ver.issues) || []), ...((feel && feel.issues) || [])]
  const allPass = (!ver || ver.pass) && (!feel || feel.pass)
  log(`round ${r}: verifier ${ver ? ver.pass : 'n/a'}, feel ${feel ? feel.pass : 'n/a'}, ${issues.length} issues`)
  if (allPass || !issues.length) break
  if (r === 3) return { design, build, unresolved: issues }
  build = await agent(`${COMMON}
YOUR TASK: fix these independent findings on the rune build in ${DIR}, re-run the runes and knockback suites (one Godot process at a time), re-shoot ${SHOTS}/runes_effects.mp4 and runes_effects_sheet.png if anything visible changed (look at them), commit and push. Findings:
${JSON.stringify(issues, null, 1)}
Report what you fixed, measurements, and anything you could not fix.`, { label: `fix:r${r}`, phase: 'Verify' })
}
return { design, build }
