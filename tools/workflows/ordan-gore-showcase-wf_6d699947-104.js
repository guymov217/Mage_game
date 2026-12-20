export const meta = {
  name: 'ordan-gore-showcase',
  description: 'Guy: finish severing (gore critic round, framing, neck stump) + the body cut in two by a spell + one gore demo video: knockback, limbs off, head off, body cut in two. Independent gore-readability critic and verifier, fix loop',
  phases: [{ title: 'Build' }, { title: 'Verify' }, { title: 'Fix' }],
}

const CTX = `Project Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz). Clone: /home/user/work/sever, branch body/sever-anything (head 7c7b1b7, pushed). Read CLAUDE.md first; the rules here: every body part, the head included, can be severed from any angle (Guy: "like Wrecksmith, every body part can be cut off from any angle, including the head"); THE BODY CAN BE CUT IN TWO by a spell (Guy asked for a demo of "the body cut in two by a spell"); bodies are never hollow (flesh, bone, organs at both ends); knockback by spell power and blasts; voxel loss on every hit; traps never sever; one spell severs at most one part; spell and combat visuals are the top priority; draw-then-aim; no Hebrew in the game.
Where things stand (from the last sever workflow): every limb and the head come off along the real cut line at level, oblique and tilted planes, two stages (never on the first blow), one spell one part, traps never sever, round_rules.gd ends the round on decap or both hands off. Deliverables /tmp/claude-0/s/000975821764/scratchpad/shots/sever_angles.mp4 and sever_sheet.png. Still open: (1) NO independent gore critic has approved it yet; (2) in the head's death shot the head rolls against the shoulders and hides the trunk's stump; some upper-arm and foot stump stills are framed badly (sleeve or skirt in the way); (3) cuts within about 20 degrees of lengthwise do not sever (they split and take a flap): keep that envelope, it is documented; (4) test_skin_shells.test_a_chop_in_at_the_shoulder_lands_on_his_trapezius fails only after test_blade_cuts in the same process (pre-existing on main): find the leaked static state and fix it; (5) the body cut in two (bisection at the waist / through the trunk) is NOT built.
Other branches with related work (read with git show origin/<branch>:path; merge only what you need, keep both intents): combat/knockback (Knockback), body/voxel-loss (HitChips), vfx/solid-matter, vfx/spell-physics (new rule: every spell is physical), combat/runes, integration/2026-12-19-a (everything merged, gate green).
Machine rules: shared machine with about 15 GB RAM and other agents; at most ONE Godot process at a time and check free -m first (wait if under 2000 MB available). Gate: sh tools/gate.sh <suites>, at most 8 suites per run; pure suites: $G --headless --path . --script res://tests/run_suites.gd. Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> -- --probe <name>, then ffmpeg to H.264 yuv420p mp4. Deliverables go to /tmp/claude-0/s/000975821764/scratchpad/shots/.
Git: small commits with clear messages ending with the two trailer lines
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
then git push origin body/sever-anything (retry on network errors). Never push to main. Contracts (scripts/contracts) change only with the lead's OK: avoid it. Do not modify /home/user/guymov217/voxel_arena.`

phase('Build')
const build = await agent(`${CTX}

TASK: BUILD.
A) The body cut in two. A strong cutting spell (blades, air blade, a great or charged cut; the blade-plane edge line from SpellHits) through the trunk can split the wizard in two at the waist or across the chest, along the real cut plane, as Wrecksmith's physics layer allows (look at how Fighter and VoxelPart split, slot_through, holds_child, and what Wrecksmith does). Two stages like every sever (the trunk must be broken or deep-cut first; one blow never does it). Both halves are real physics bodies with flesh, organs (the inside of the body exists: never hollow), spine bone and blood at both cut faces; the legs fall, the upper half drops and tips; it ends the round (death "bisect"). Write the rule in DESIGN (Hebrew paragraph in the sever section) and data/tuning.json (no magic numbers). Gate test: a level and a slanted trunk cut each split him in two within N blows, never on the first; both halves have bone and inner flesh at the cut; trap blows never split him; one spell one part still holds.
B) Fix open items (2) and (4) above.
C) The gore demo video Guy asked for, shots/gore_showcase.mp4 (about 60-75 s, H.264, readable at full speed with slow-motion repeats), in four chapters with a short title card each (English is fine in a dev video): 1. knockback: a medium and a great hit push and knock him down, a blast throws him; 2. limbs: a hand, a forearm and a leg come off from different angles (two stages visible); 3. the head: a slanted cut takes the head off, the head falls clear of the body, the stump with the spine reads, the round ends; 4. the body cut in two: the trunk is cut through, the halves separate and fall, both cut faces read. Use the real wizard in the courtyard, a camera close enough that the gore reads (and one 12 m duel-view shot per chapter, where the foe is at least 15% of the screen height). Also shots/gore_sheet.png with the key frames. Look at your own frames (extract with ffmpeg) before finishing: nothing hollow, nothing hidden by sleeves, no blown-out white, blood not in giant cubes.
Run the import, pure suites and full gate (GATE.min = the measured count). Commit and push. Return what was built, the gate numbers, the deliverable paths and anything still open.`, { label: 'build', phase: 'Build' })

let last = build
for (let r = 1; r <= 3; r++) {
  const [ver, look] = await parallel([
    () => agent(`${CTX}

LATEST REPORT:
${last}

TASK: INDEPENDENT VERIFY (round ${r}). Do not trust the report. At the branch head run the import, the pure suites and the full gate yourself. Then probe: can the trunk be split in two at several planes and blow strengths; never on the first blow; traps never split or sever; one spell severs at most one part (Burst, Nova); the halves are real bodies with bone and inner flesh; the round ends on bisect/decap; any leaked static state between suites. Do not fix. Return concrete failures with evidence, or "NO FAILURES".`, { label: `verify:r${r}`, phase: 'Verify' }),
    () => agent(`${CTX}

LATEST REPORT:
${last}

TASK: INDEPENDENT GORE-READABILITY CRITIC (round ${r}). Extract frames from /tmp/claude-0/s/000975821764/scratchpad/shots/gore_showcase.mp4 (ffmpeg, every 0.5 s around each event) and look at gore_sheet.png and sever_sheet.png. Judge as a player and as Guy: does each event read at full speed and in slow motion (the push, the limb leaving, the head leaving clear of the body, the body in two halves)? Flesh and bone at both ends, never hollow, never a flat red cap; blood sized to the voxel style (not giant cubes); cloth reads as cloth, not meat; framing shows both ends; the 12 m duel view reads. Do not edit files. Return concrete defects ranked by severity, or "APPROVED".`, { label: `gore critic:r${r}`, phase: 'Verify' }),
  ])
  if (String(ver).includes('NO FAILURES') && String(look).includes('APPROVED')) { log(`round ${r}: clean`); break }
  last = await agent(`${CTX}

VERIFIER:
${ver}

GORE CRITIC:
${look}

TASK: FIX round ${r}. Fix every real failure and defect (say briefly why for any you reject), re-run the affected suites and the full gate, re-render the deliverables, look at your frames, commit and push. Return what changed, gate numbers, deliverable paths, anything still open.`, { label: `fix:r${r}`, phase: 'Fix' })
}
return { build, last }
