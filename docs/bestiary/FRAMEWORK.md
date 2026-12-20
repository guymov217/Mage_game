# The shared creature framework: how a creature plugs in

Every creature and boss is built on one framework so that a per-group builder writes only the creature's own files. The framework
is the reaction layer of [REACTIONS.md](REACTIONS.md) (every spell reaches every creature the wizard's way) plus the animation,
move, AI and data plumbing around it. Nothing here forks Fighter, VoxelPart, CreatureDirector, Knockback or HitChips: a creature is
a `Creature` (which `extends Fighter`), its bodies are `Creature.Core` (`extends VoxelPart`), and its hits go through `HitQueue` /
`SpellHits` / `Knockback` / `HitChips` as a wizard's do.

## The pieces

| file | class | what it does |
| --- | --- | --- |
| `data/creatures/react.json` | | the shared numbers (take rule, read bar, statuses, flash colours, cries, windows, anim and move constants) and one row per creature: mass, mount, tiers, max tier, answers, phases, matter, loose parts, sever stages, cry schools. Written by `python3 tools/react_oracle.py --write` |
| `data/creatures/react_oracle.json` | | the oracle's rows (REACTIONS 4.1) the GDScript oracle must equal (`tests/data/test_creature_framework_data.gd`) |
| `scripts/creatures/creature_react_data.gd` | `CreatureReactData` | reads react.json; `of(cid, model, mass)` (a creature with no row gets a default row by its mass), `predict` (the oracle), `ladder`, `take_for`, `conv`, `tiers`, `phase_of`, `read_bar`, `j_ref` (the medium fire Bolt's J, from the grammar at run time) |
| `scripts/creatures/creature_knock.gd` | `CreatureKnock` | Knockback's creature branch (`Knockback._hit` / `_blast`: `f is Creature`): take, mount, ladder, phase, guard, then the tier's motion on its bodies; telekinesis grips; records into `Knockback.record`, emits `Knockback.pushed`, sets `c.last_knock` |
| `scripts/creatures/creature_react.gd` | `CreatureReact` | the visible answer, one per creature (`c.reactor()`): 0.3 s window, interrupts and the 0.2 s rock-delay cap, cries, the flinch by matter style, the school's first frame (air: none; telekinesis: violet rim), stagger / knockdown / get-up / no-juggling guard, grip-then-throw, the status of its matter (tint, particles, rig curl / sag / stiff) |
| `scripts/creatures/creature_animator.gd` | `CreatureAnimator` | keyed poses with easing, tracks, layered secondary motion, additive hit bends, status bias, feet IK, squash and stretch; `post_visual` draws the flinch on every creature; death is physical (Creature.collapse: it falls the way the last push sent it, spinning by `anim.death_spin_k`) |
| `scripts/creatures/creature_moves.gd` | `CreatureMoves` | attacks as data: tell (>= 0.3 s on every tier) -> active (hit volume swept every step, one blow per fighter through `HitQueue.push`) -> recover -> cooldown; `interrupt()` |
| `scripts/creatures/creature_brain.gd` | `CreatureBrain` | the AI state machine base (idle, approach, strafe, attack, hurt, down, dead) with the difficulty tiers trials / easy / normal / hard |
| `scripts/creatures/creature_def.gd` | `CreatureDef` | loads `data/creatures/bestiary/<id>.json` (both schemas) into moves, tiers, poses, states and its react row |

## The hit path (what you get for free)

    executor (Bolt, Burst, Beam, Nova, Rune, Wall, SolidPieces, a creature's own move, CreatureDirector.impact in the trials)
      -> HitQueue.push(ev, creature, part, J) / push_area(ev, creature)
      -> SpellHits.apply
           -> Knockback.on_hit / on_blast -> CreatureKnock (push by mount, ladder, phase; motion; record)
                -> CreatureReact.answer (window, interrupt, cry, flinch, flash)
           -> HitChips.before / after on the Core (the element's voxel shape; Core.remove_voxels -> Creature.erase_cells)
           -> Creature.apply_hit (crater, sever by damage in two stages, one part per spell) -> element side (Matter)
      -> the creature's own rule (CreatureDirector: _ai(a).hit; a framework creature: override CreatureBrain or connect to
         Knockback.pushed / HitQueue.landed)

A creature never applies its own push for a spell (`Creature.chip(..., push = false)` on the spell path), never absorbs a spell
without an answer, and its bosses resist by phase (react.json `phases`), never by ignoring.

## Plugging in a new creature

1. **Model.** Its voxel model in `art/creatures/catalog.json` and its rig plan (sections, joints) in `CreatureRig`'s plan as today.
2. **Design file.** `data/creatures/bestiary/<id>.json` with at least: `body.mass_kg`, `attacks` (each with `telegraph_s`, `active_s`,
   `recover_s`, `cooldown_s`, `range_m`, `hit {kind, mass_kg, speed_mps | J_Ns, radius_m, can_sever}`), `ai.tiers` (trials, easy,
   normal, hard: `telegraph_k`, `cooldown_k`, `damage_k`, `read_delay_s`, `aggression`, `moves`), `anim.poses`
   (`{"<section>.<x|y|z|pitch|yaw|roll|...>": rad}`) and `anim.states` (`dur_s`, `keys [[t, pose]]`). Every number `{value, doc}`.
   Name poses `<move>_tell`, `<move>_strike`, `<move>_recover` and CreatureMoves plays them on its own.
3. **Reaction row.** Add it to `tools/react_oracle.py` (CREATURES, EXTRA: matter, style, models, section_matter, loose, sever, cry
   schools; PHASES for a boss) and run `python3 tools/react_oracle.py --check` (ladder misses: 0) and `--write`. Without a row the
   creature still reacts (default row: free mount, the wizard's tiers, the take rule on its mass) and the data suite tells you to add it.
4. **Wire it** where it spawns (the director's `spawn`, a wave, a test):

   ```gdscript
   var a := director.spawn("my_creature", at)
   a.def = CreatureDef.load_def("my_creature")
   a.moves = CreatureMoves.new(a, a.def, difficulty)          # its attacks
   a.anim = CreatureAnimator.new(a, a.def)                    # its poses (optional: every creature already flinches)
   a.brain = MyCreatureBrain.new(a, a.def, difficulty)        # extends CreatureBrain; the director ticks it instead of the trial AI
   ```

   Override in the brain only what is its own: `pick_move()`, `enter_<state>()`, `idle(dt)`; add procedural layers with
   `a.anim.add_layer(func(key, axis, t): return ...)`, feet with `a.anim.set_feet([...])`, a move's own hit volume with
   `a.moves.volume = func(c, move): return [centre, radius]`.
5. **Sounds.** Its cries `<cid>_hit_light`, `<cid>_hit_heavy` and `<cid>_hit_<school>` for its `cry_schools` in the trial bank
   (non-human: CC0 recordings or our synthesis, style L1). A missing cue falls back to `<cid>_hit` (`CreatureDirector.cry`).
6. **Boss phases.** Set `a.memory.react_phase` to the phase name from react.json `phases` (or keep `memory.stage` in phase order).
   The toad-like "cannot be interrupted" moment: `a.memory.no_interrupt = true`; the bell's "shifted, never cancelled": row
   `"interrupt": "shift"`.
7. **Tests.** Copy `tests/test_creature_reactions.gd`'s pattern (HitQueue blows on the creature, AI held) and check your
   signature reaction; add the suite to `tests/GATE.txt`.

## What the framework reads from a creature

`Creature.react_row()`, `react_mass()`, `reactor()`, `unlock_upright()`, `right_itself()`, `quest_floor()`, `rx`, `moves`, `brain`,
`anim`, `def`, `last_knock`, `pending_hit` (what an executor knows that SpellHits' hit dict cannot carry: `section`, `guarded`,
`chip_share`, `solution`, `spell`). `Creature.seek` / `face` do nothing while `rx.busy()` (staggered, down, rising, gripped).

## Known deviations from REACTIONS.md (to close in later steps)

- Creatures do not join `Combat.current.fighters` (Combat.process_contacts would make Wrecksmith blows of every creature contact);
  the trial keeps its own spell flight and calls `CreatureDirector.impact`, which now goes through `SpellHits.apply` (the same path).
  The duel executors (HitQueue / SolidPieces) reach a creature through the same branch.
- Status geometry: rime, carved crack lines and char fronts as cells are not built yet; statuses show as tint and glow on the
  matter (shader `status`), particles (embers, frost, drips, sparks) and the rig (curl, sag, stiff, held). HitChips' own char /
  shatter / sand / squeeze shapes do carve the hit point.
- The cry bank has `<cid>_hit` only for most creatures: the light / heavy / school cries are requested (recorded in `rx.cries`)
  and fall back to it until the bank is built (REACTIONS 2.13 step 7).
- Encounter masses in `data/creatures/encounters.json` still differ from the design masses for the shard, bell, tome, whale and
  pot; the push is reckoned on the design mass (react.json `M`), so the reaction is the design's either way.
