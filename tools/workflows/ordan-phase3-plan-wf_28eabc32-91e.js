export const meta = {
  name: 'ordan-phase3-plan',
  description: 'Plan phase 3 (spells executing in the world + element interactions + feel) from the doc, the ported Wrecksmith systems and the phase-2 cast event; two independent plans, then a judged synthesis',
  phases: [
    { title: 'Plan', detail: 'two independent architects (physics-first, feel/readability-first)' },
    { title: 'Synthesize', detail: 'judge and merge into one buildable plan' },
  ],
}

const SCR = '/tmp/claude-0/s/000975821764/scratchpad'
const BASE = `
PROJECT: ORDAN (Godot 4.7.2, GDScript, Jolt 120 Hz; physics wizard duels in voxels on Wrecksmith's ported physics layer). Read /home/user/mage_game/CLAUDE.md and docs/DESIGN.md (Hebrew, source of truth). READ-ONLY task: do not modify any repository. You may run Godot headless probes in a scratch copy under ${SCR}/p3plan_<yourname>/ if you need to measure something.
Code to read: /home/user/mage_game (main: ported physics layer: scripts/fighter/*, scripts/combat/*, Breakable, fire/ice/heat systems as ported, Fx; scripts/ordan/* wizard, courtyard, magister cam, caster_input, wand_trace; scripts/casting/* recognizer+grammar; scripts/contracts/* SpellSpec, HitEvent; data/*.json). The in-progress phase-2 branch (casting hookup: the Caster and its cast event carrying the SpellSpec + lock point, mana/focus/failure) is in /home/user/work/phase2 (branch phase2/casting, read its git log and scripts/ordan/caster*.gd). Wrecksmith original (read-only) is /home/user/guymov217/voxel_arena.
GOAL: a concrete, buildable plan for PHASE "3. קסמים" = build steps 5, 6 and 10 of the doc's "סדר בנייה": spells execute with physics (Bolt, Burst, Wall, Beam, Rune — the MVP endings) for the 6 MVP schools (fire, water, earth, air, ice, telekinesis), element interactions in MVP scope (steam, freeze, firestorm, mud, flying rock, shattering a frozen limb), and feel (school-coloured trail, hitstop, perfect-cast flash, deflection). Gates: "fire Bolt burns a wooden wall; earth Wall blocks a Bolt" (step 5), "water on fire makes steam that hides, with no manual touch" (step 6), feel (step 10). Also the known gap: Breakable columns crumble in place instead of toppling (fallen columns are the doc's cover).
Cover in your plan: for each ending x school, what physical object it is (Jolt bodies? voxel projectiles? area queries?), how it damages the Wrecksmith body (HitEvent contract, burns/freezes/cuts/blunt via the ported damage systems: name the exact functions), how size/charge/copies/payload/order from the SpellSpec change it (numbers -> data/tuning.json with doc sections), material state (heat, wetness, charge) on voxels and bodies and how interactions are detected (no manual touch), the wooden wall test asset, performance budget at 120 Hz with two fine-look wizards, determinism, the test list (drawn through the recognizer per CLAUDE.md), the probes and deliverable shots/videos that prove each gate (beautiful, night-academy style), the order of work split into 3-5 sequential agent tasks each with a clear done-when, and risks. Quote file paths and function names you verified exist; mark anything you could not verify.`

const PLAN = { type: 'object', properties: {
  summary: { type: 'string' },
  endings: { type: 'string', description: 'per ending x school: object, damage path, modifiers' },
  materials_and_interactions: { type: 'string' },
  feel: { type: 'string' },
  column_topple: { type: 'string' },
  tests: { type: 'string' },
  deliverables: { type: 'string' },
  tasks: { type: 'array', items: { type: 'object', properties: { title: { type: 'string' }, scope: { type: 'string' }, done_when: { type: 'string' } }, required: ['title', 'scope', 'done_when'] } },
  risks: { type: 'string' },
  verified_refs: { type: 'string' },
}, required: ['summary', 'endings', 'materials_and_interactions', 'feel', 'tests', 'deliverables', 'tasks', 'risks', 'verified_refs'] }

phase('Plan')
const angles = [
  { k: 'physics', t: 'Your angle: PHYSICS-FIRST. Maximise reuse of the ported Wrecksmith systems (heat/fire/ice/damage/Breakable/Fx); every spell a real physical object; correctness and determinism above all.' },
  { k: 'feel', t: 'Your angle: FEEL-AND-READABILITY-FIRST. A spell must read in 0.5 s, look beautiful in the night academy style, and feel great (impact, hitstop, sound hooks); the opponent must be able to read and answer it (Ward, dodge, cover). Still physically real.' },
]
const plans = await parallel(angles.map(a => () => agent(BASE + '\n' + a.t, { label: 'plan:' + a.k, phase: 'Plan', schema: PLAN })))
phase('Synthesize')
const final = await agent(BASE + `
You are the LEAD ARCHITECT. Two independent plans follow. Check their claims against the code (open the files they cite), score each section, and write ONE final plan taking the best of each and fixing what is wrong. Write it also as JSON to ${SCR}/phase3_plan.json (Write tool) and as a short English markdown ${SCR}/phase3_plan.md.
PLAN A (physics-first): ${JSON.stringify(plans[0]).slice(0, 30000)}
PLAN B (feel-first): ${JSON.stringify(plans[1]).slice(0, 30000)}`, { label: 'synthesize', phase: 'Synthesize', schema: PLAN })
return final
