export const meta = {
  name: 'ordan-spell-physics',
  description: 'Guy: every spell of every school is physically affected: momentum, collision with the foe/props/walls/Ward/other spells, knockback, physical scatter from the hit. Audit, design, critics, build, video, critics, fix',
  phases: [
    { title: 'Audit' }, { title: 'Design' }, { title: 'Design critic' }, { title: 'Build' },
    { title: 'Verify' }, { title: 'Fix' },
  ],
}

const CTX = `Project Ordan (Godot 4.7.2 at /opt/godot/Godot_v4.7.2-stable_linux.x86_64, GDScript, Jolt 120 Hz). Clone: /home/user/work/physics, branch vfx/spell-physics (pushed to origin), cut from origin/vfx/solid-matter and merged with origin/main 5653bc4. Read CLAUDE.md first: the new rule EVERY SPELL IS PHYSICAL (Guy's order, 20 Dec) is the goal; also SPELL MATTER IS SOLID, knockback, voxel loss, sever, draw-then-aim, no hitstop in networked duels, Beam 3 s cap, air and telekinesis never look alike, spell visuals are top priority, 16 languages / no Hebrew in the game.
Guy's words (Hebrew): "I want all spells to be physically affected: they are affected by momentum and by the collision with the foe, for example knockback, scatter from the hit, etc."
Another workflow is still working on vfx/solid-matter (stone/ice/water Burst and Bolt lodge/bounce/splash: SolidPieces, SolidDraw, solid_hit). Build ON it, never duplicate it: before you build and before every fix round run "git fetch origin && git merge origin/vfx/solid-matter" (keep both intents on conflicts). Other relevant branches to read (git show origin/<branch>:path): combat/knockback (Knockback model), body/voxel-loss (HitChips), body/sever-anything, combat/runes, vfx/form-beam, vfx/form-wall, vfx/form-nova, vfx/form-rune, design/new-forms, design/combinations, maps/alive (Breakable), integration/2026-12-19-a (everything merged, gate green 727).
Machine rules: shared machine with about 15 GB RAM and other agents. Run at most ONE Godot process at a time, and check free memory first (free -m; wait if under 2000 MB available). Gate: sh tools/gate.sh <suites> with at most 8 suites per run; pure suites: $G --headless --path . --script res://tests/run_suites.gd. Renders: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> -- --probe <name>, then ffmpeg to mp4 (H.264, yuv420p). Deliverables go to /tmp/claude-0/s/000975821764/scratchpad/shots/.
Git: commit with clear messages ending with the two trailer lines
Co-Authored-By: <model> <noreply@anthropic.com>
Claude-Session: <session link>
and push (git push origin vfx/spell-physics, retry on network errors). Never push to main. Do not modify /home/user/guymov217/voxel_arena.`

phase('Audit')
const audit = await agent(`${CTX}

TASK: AUDIT (read and probe, change no game code). For every school (all 28 in data/schools.json, blades included) and every form (bolt, burst, beam, wall, nova, rune, raise/pit, and the new forms mark/tether/orbit where they exist), on the branches above, find how the spell's matter and energy behave physically today:
- does it carry momentum (mass, speed) and does that momentum feed the victim's knockback (Knockback.on_hit, HitEvent impulse)?
- does it collide with real colliders: the wizard's parts, props, walls, the Ward, other spells? Or is it drawn on a closed-form path that ignores them?
- what happens to the spell itself on contact: does it stop, deflect, split, splash, spread, scatter? In which direction (fixed, along the normal, or mirrored from the incoming direction)? Does a moving or turning target change it?
- what happens when two spells meet in the air (data/interactions.json reactions vs actual code)?
Write a probe in tests/ if needed (commit it). Output: a table school x form with file:line evidence, a ranked list of the biggest gaps a player would SEE, and what the solid-matter branch already solves. Commit any probe, push, and return the full report.`, { label: 'audit', phase: 'Audit' })

phase('Design')
let design = await agent(`${CTX}

AUDIT REPORT:
${audit}

TASK: DESIGN the spell physics model that makes every spell physical, and write it to docs/tech/spell_physics.md (English; data goes in data/*.json and data/tuning.json, no magic numbers). Also add a short Hebrew paragraph to docs/DESIGN.md under the spells section describing the rule for Guy. It must cover:
1. Matter classes and the mapping of every one of the 28 schools to one (or more) of them: solid/granular, liquid, fire/plasma, light, electric, gas/air force, field (telekinesis, gravity, levitation), organic (thorns, roots, vines), metal/magnetic, bone, blades, sound, psychic, shadow, arcane, chaos, etc. Each class: mass per unit, hardness/elasticity, how it collides (lodge, bounce, shatter, splash, spread over the surface, wrap, reflect, arc to a conductor, ripple, pool), and what it leaves.
2. Momentum: p = mass x speed scaled by size/charge/perfect; how much transfers to the victim (feeds the existing Knockback model, never a second push system) and how much the spell keeps; a spell slowed or stopped by what it hit.
3. Scatter from the hit: the incoming velocity mirrored over the struck surface's normal, the cone widened by the struck surface's hardness and the matter's class, speed reduced by the momentum given away; the struck part's own velocity added (a target turning or falling changes it). Grazing vs head-on hits behave differently.
4. Collisions with props, walls, the Ward and breakables (everything breaks): same law.
5. Spell vs spell in the air: momentum exchange plus the school reactions in data/interactions.json; the heavier or faster one wins; deflection.
6. Per form: how bolt, burst, beam (continuous stream: the contact deflects and sprays, 3 s cap kept), wall, nova, rune, raise, mark/tether/orbit apply it.
7. Networking: host-authoritative blows; cosmetic scatter seeded so both sides see the same; no hitstop in networked duels.
8. Performance budget (pieces, ray/shape queries per frame, pooling) for a duel at 60 fps on a mid PC and the Steam Deck.
9. Air vs telekinesis must stay distinct; energy schools must still read as their own school.
10. A test plan (gate suites with measurable checks: nothing passes through a body; scatter direction within X degrees of the mirror; momentum given to the victim within Y% of the model; same seed same scatter) and a deliverable plan: shots/spell_physics.mp4 (each matter class hitting a wizard head-on and grazing, a moving target, a wall, the Ward, two spells colliding; real time and slowed x4; plus the 12 m duel view where the foe fills at least 15% of the screen height) and shots/spell_physics_sheet.png.
Commit and push the docs and data, and return the full design text plus the commit id.`, { label: 'design', phase: 'Design' })

phase('Design critic')
const crit = await agent(`${CTX}

DESIGN (also in docs/tech/spell_physics.md on the branch):
${design}

TASK: You are an independent, adversarial critic of this design, with three lenses: (a) physics plausibility and consistency with the existing knockback, voxel loss, sever and solid-matter systems; (b) gameplay and readability (does each school still read as itself; is it fair; is it fun; does it break any of Guy's rules in CLAUDE.md); (c) cost and networking (frame budget, determinism, host authority). Read the code it builds on. List concrete defects ranked by severity with the fix you want. Do not edit files. Return the list.`, { label: 'design critic', phase: 'Design critic' })

design = await agent(`${CTX}

DESIGN:
${design}

CRITIC FINDINGS:
${crit}

TASK: Revise docs/tech/spell_physics.md, the data and the DESIGN paragraph to answer every finding (or say why not, briefly, in the doc). Commit and push. Return the revised design summary and the commit id.`, { label: 'design fix', phase: 'Design critic' })

phase('Build')
let build = await agent(`${CTX}

FINAL DESIGN:
${design}

TASK: BUILD it. First merge origin/vfx/solid-matter (see context). Implement the shared spell physics layer (reuse SolidPieces/solid_hit, Knockback, HitChips, HitQueue; do not fork them), then apply it to every school in the Bolt and Burst forms first (all schools that have visuals; for schools without built visuals, the physics still applies to their placeholder matter), then Beam, Wall, Nova and Rune as far as you can, in that order. Write the gate suites from the test plan, add them to tests/GATE.txt, run the import, the pure suites and the full gate (in runs of at most 8 suites; GATE.min = the measured count, never lower it to hide a loss), then render the deliverables shots/spell_physics.mp4 and shots/spell_physics_sheet.png as planned (look at your own frames before you finish: the impact must be readable, no blown-out white, the foe large enough at 12 m). Commit in small steps and push. Return: what was built per school and form, what is still missing, the gate numbers, and the deliverable paths.`, { label: 'build', phase: 'Build' })

let last = build
for (let r = 1; r <= 3; r++) {
  const [ver, look] = await parallel([
    () => agent(`${CTX}

LATEST BUILD REPORT:
${last}

TASK: INDEPENDENT VERIFY (round ${r}). Do not trust the report. Check out the branch head, run the import, the pure suites and the full gate yourself (runs of at most 8 suites). Then probe the physics yourself: fire spells of several schools and matter classes at a wizard head-on, grazing, while he moves and turns, at a wall, at the Ward, and against another spell; measure whether anything passes through a body, whether the scatter follows the mirror of the incoming direction, whether the victim's push matches the knockback model, whether the same seed gives the same scatter, and the frame cost. Do not fix. Return concrete failures with evidence (numbers, file:line), or "NO FAILURES".`, { label: `verify:r${r}`, phase: 'Verify' }),
    () => agent(`${CTX}

LATEST BUILD REPORT:
${last}

TASK: INDEPENDENT VISUAL CRITIC (round ${r}). You judge spell and combat visuals, Guy's top priority. Extract frames from /tmp/claude-0/s/000975821764/scratchpad/shots/spell_physics.mp4 (ffmpeg) and look at them and at spell_physics_sheet.png. Does every hit read as physical (momentum, push, scatter that follows the hit, matter that stays or splashes)? Does each school still read as itself; are air and telekinesis distinct; is anything blown out, too small, hidden, or passing through a body? Is the foe at least 15% of the screen height in the 12 m view? Do not edit files. Return concrete defects ranked by severity, or "APPROVED".`, { label: `look:r${r}`, phase: 'Verify' }),
  ])
  const clean = String(ver).includes('NO FAILURES') && String(look).includes('APPROVED')
  if (clean) { log(`round ${r}: verifier and critic both clean`); break }
  last = await agent(`${CTX}

VERIFIER FINDINGS:
${ver}

VISUAL CRITIC FINDINGS:
${look}

TASK: FIX round ${r}. First merge origin/vfx/solid-matter. Fix every real failure and defect (say briefly why for any you reject), re-run the affected suites and the full gate, re-render the deliverables, look at your frames, commit and push. Return what changed, gate numbers, deliverable paths, and anything still open.`, { label: `fix:r${r}`, phase: 'Fix' })
}
return { audit, design, build, last }
