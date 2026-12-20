# Spell physics: every spell is physical

Guy's order (CLAUDE.md, "EVERY SPELL IS PHYSICAL", 20 Dec). His words: "אני רוצה שכל הקסמים יושפעו פיזיקלית, הכוונה שהם יושפעו
ממתקף והתנגשות ביריב לדוגמא, הדף, פיזור מהפגיעה וכו" (I want all spells to be physically affected: affected by momentum and by the
collision with the foe, for example knockback and scatter from the hit). DESIGN section: "כל קסם הוא פיזיקלי" (docs/DESIGN.md).

This file is the model. Status: **design only, nothing in it is built yet.** The numbers live in two places:
- data/spell_physics.json: classes, the school map, surfaces, media, forms, spell vs spell, net, perf, test tolerances;
- data/tuning.json: the global scalars `spell_physics.*`.

Every number is `impl` (chosen in design, to calibrate in the build). It builds ON three systems that already exist, and adds no second
one of any of them:
- **vfx/solid-matter:** SolidPieces, SolidMatter, data/solid_matter.json (stone, ice and water pieces: lodge, deflect, shatter, splash).
- **The Knockback model:** docs/tech/knockback.md. Every push in this file goes through `Knockback.on_hit` / `on_blast`.
- **The hit path:** HitQueue, then SpellHits, then Fighter.apply_hit and HitChips (voxel loss, sever).

Where this file and the audit (tests/spell_physics_audit.gd, `shots/spell_physics_audit.txt`) disagree with what is built, the build
wins and this file is updated after it, as knockback.md did.

## 0. The rule in one paragraph

Every spell in flight is a physical body with a mass and a velocity. Its momentum `p` is the grammar's: mass x speed, scaled by size,
charge, the perfect cast and the channels. It meets things by a real sweep at the real physics tick, never at a point or frame frozen at
the cast. At the first contact one law, `SpellContact.resolve`, decides four things for every school, form and surface:
1. how much momentum goes into the thing hit, as a vector. This feeds Knockback, or Breakable.struck, or a prop's impulse, or the Ward.
2. what happens to the spell: it stops, lodges, wraps, grips, glances, splashes, spreads, reflects, arcs or ripples.
3. where the rest goes: the incoming velocity, relative to the struck point, mirrored over the struck surface's normal. Restitution and
   friction scale it, the momentum given away slows it, a cone widened by the surface's hardness spreads it, and the struck point's own
   velocity is added.
4. what stays behind.

The school only chooses its **matter class**. The class sets the numbers and its own contact verb, so each school still reads as itself.
Nothing passes through a body. Spells that meet in the air collide by the same law plus the school reactions.

## 1. Matter classes

There are 20 classes. data/spell_physics.json `classes` holds, for each one:
- `mass_unit`: the target range of schools.json `element.mass` for its schools.
- `hardness`, `restitution`, `friction`.
- `absorb`: the share of the spell's mass that stays at the contact (sticks, soaks, lodges, grips).
- `verbs`, `head_on`, `graze`: what happens at a head-on contact and at a graze.
- `spray`: the scatter. `n` particles at `spray_p_ref_Ns` of remainder; `cone_deg` + `hard_widen_deg` x surface hardness; `speed_keep`
  for the cosmetic part; `gravity_k`; `life_s`.
- `leaves`, `reads`, and `engine`: who builds it.

The matter classes reuse solid_matter.json's materials piece for piece. The class only adds what solid_matter has no word for: the
scatter axis, the surfaces, spell vs spell, and the energy schools.

| class | schools | hardness / e / friction / absorb | head-on | graze | scatter (what, cone) | leaves |
| --- | --- | --- | --- | --- | --- | --- |
| **stone** (solid, granular) | earth | 0.7 / 0.2 / 0.6 / 0.3 | pebbles and shards lodge, chunks stop and drop, shatter past the material's energy | glance, scrape | grit and flakes, 20° + 25° x hardness | rubble (ammunition), lodged flakes, dust |
| **brittle** | ice (blood crystal, alchemy glass) | 0.9 / 0.15 / 0.1 / 0.2 | lodge, snap at the tip, shatter as a fan **around the mirror axis** | slides off fast, frost streak | shards (live when big enough) and frost dust, 15° + 30° | melting shards, frost patch |
| **liquid** | water, blood (mud, magma, glue as subs) | 0 / 0 / 0.3 / 0.4 | splash crown in the surface plane; 40% soaks the part and its neighbours | a sheet runs along and leaves off the far edge | droplets, 35° + 30° | soaked robe, drips, puddle (conducts, freezes) |
| **plasma** | fire | 0 / 0 / 0.1 / 0.5 | flattens and spreads over the surface, licks round the part up to `wrap_deg` 110°, ignites | a flame tongue skids along, scorch streak | embers that rise (gravity -0.2), 30° + 20° | burn spot (Fire.tick), scorched cloth, smoke |
| **light** | light | 0 / 1 (reflected share) / 0 / 1 - shine x 0.9 | the absorbed share scorches; the reflected share leaves as a LIVE ray along the exact mirror | from 45° nearly all reflects (Fresnel), bright streak | glints, 3° + 10° | glare spot, scorch streak |
| **electric** | lightning | 0 / 0 / 0 / 0.5 | a jolt, then half the remainder jumps to the nearest conductor within `arc_m` 3 m; with none, sparks along the mirror and a ground arc | skips along to the next conductor | sparks, 25° + 15° | entry and exit pits, fern burn |
| **gust** (air force) | air | 0.05 / 0 / 0 / 0.2 | breaks on him: two OPEN streams flow round the silhouette and shove | bends away along the mirror and keeps going | pale dashed streaks, dust, grit, 40° + 15° | dust ring, flapping robe, loose things blown |
| **field** | telekinesis, levitation, gravity, space, size | 0.4 / 0 / 1.0 / 1.0 | a CLOSED lens contracts round the part and grips it (Knockback TK grip), then throws: all its momentum goes into the grip | the field bends round the part and drags it sideways (a turn) | none: the squeezed chips leave as one group, 2° | violet rim fading, a tidy chip cluster |
| **organic** | life, nature | 0.35 / 0.1 / 0.8 / 0.5 | thorns and stakes lodge, vines and roots wrap (transfer 0.5), never through | a thorn catches the cloth, a vine whips round | leaf bits, thorn tips, 25° + 20° | lodged thorns, vine wrap, sap |
| **metal** | metal | 0.85 / 0.3 / 0.4 / 0.2 | needles lodge, ingots stop and drop; the remainder bends toward metal within 1.5 m (magnetic) | ringing ricochet | sparks, filings, 15° + 25° | needles, ingots, filings (conducts) |
| **bone** | necromancy | 0.65 / 0.25 / 0.5 / 0.25 | splinters lodge or snap, big bones stop and bounce, a skull shatters along the mirror | scores the robe | splinters, 20° + 25° | bones (necromancy ammunition) |
| **edge** | blades | 0.85 / 0.2 / 0.15 / 0.2 | point first lodges; edge first cuts and slides off (slice along the tangential velocity); flat deflects | slices along, leaves along the mirror | fragments, sparks, 12° + 20° | embedded blades, slit cloth |
| **wave** | sound | 0 / 0 / 0 / 0.3 | the struck point becomes a ripple: half the remainder is a small blast of `ripple_m` 1.6 m round it (Knockback blast path); brittle things in it take x1.5 | a ring travels along the surface | no particles: a dust ring, rings in the air, shaking | dust ring, cracks in brittle things |
| **mind** | psychic | 0 / 0 / 0 / 0.4 | the push lands, then the rest crawls over HIS body to the head, and 30% echoes to the nearest other head within 4 m | the ring skates toward the head | distortion motes and rings on the skin, 20° + 10° | fading halo on the head |
| **shade** | shadow | 0 / 0 / 0.9 / 0.3 | clings and wraps the struck side (90°), runs down and pools at his feet (slows them) | a clinging smear that drips | heavy smoke drops (gravity x2), 20° + 10° | shadow pool, darkened robe |
| **force** | arcane | 0.8 / 0.7 / 0.2 / 0.1 | a hard bead: bounces back along the mirror as ONE live body, else bursts into motes; splits in 3 on hard surfaces | clean ricochet | glyph motes, 10° + 20° | ring decal, motes |
| **temporal** | time | 0.3 / 0 / 0.5 / 0.2 | the blow lands in two beats (40% now, the rest after 0.35 s); the scatter hangs still 0.4 s, then falls on | slowed smear | sand grains that freeze, then fall, 25° + 15° | hanging grains |
| **phantom** | illusion | 0 / 0 / 0 / 1.0 | looks like the school it imitates until its first contact; only 30% of its momentum is real; dissolves into shimmer, mirrored | dissolves along the surface | shimmer motes (never live), 25° + 10° | nothing (the tell) |
| **body** | beasts, animation (summons of any school) | 0.5 / 0.25 / 0.6 / 0.3 | a rigid body: bumps, may latch up to 1 s, falls and scrambles; sharp animated things lodge | bounces off and tumbles | paper, feathers, splinters (cosmetic) | the creature or object itself |
| **borrow** | chaos, alchemy | the borrowed class's | chaos: the rolled school's class by the cast's seed; alchemy: the made material's (glass brittle, lead metal, glue liquid, an explosive lump makes a 50 J blast) | as borrowed | as borrowed | as borrowed |

### 1.1 The 28 schools

data/spell_physics.json `schools`:

| school | class | | school | class |
| --- | --- | --- | --- | --- |
| fire | plasma | | blood | liquid (+ brittle for crystals) |
| water | liquid | | arcane | force |
| earth | stone (+ liquid: mud, magma) | | time | temporal |
| air | gust | | gravity | field (well) |
| ice | brittle | | space | field (fold) |
| lightning | electric | | alchemy | borrow (made material) |
| telekinesis | field (grip) | | size | field (scale) |
| levitation | field (lift) | | illusion | phantom |
| metal | metal | | sound | wave |
| psychic | mind | | nature | organic |
| shadow | shade | | light | light |
| necromancy | bone (+ body: skeletons) | | animation | body |
| life | organic | | beasts | body |
| blades | edge | | chaos | borrow (rolled school) |

What a carrier throws (telekinesis, gravity, levitation, size, space) keeps **its own** class: a stone TK flings is stone. This is
solid_matter.json's `carries`, unchanged.

### 1.2 Two data changes the build makes (not made here)

1. **Matter schools with no mass.** schools.json gives necromancy, life, animation, beasts and alchemy `element.mass` 0, so the grammar
   gives them the lightest momentum while they throw bone, thorns and bodies. Blood has 0.2 and is a liquid like water, which has 0.6.
   The build sets them to `schools.<id>.element_mass_target`:
   - necromancy 0.5, life 0.3, blood 0.5, alchemy 0.5, animation 0.6, beasts 0.7.

   Then it re-baselines the grammar tests that pin momenta. The grammar stays the one source of momentum; this file never adds a second
   mass.
2. **Energy that "passes".** solid_matter.json `schools.<energy>.energy_contact` = "pass" contradicts the new rule. The build replaces it
   with the class's contact verb (data/spell_physics.json is the reference) and widens test_solid_matter_data's allowed list. That file
   belongs to the vfx/solid-matter workflow, so the change is made there or merged after it, never duplicated.

## 2. Momentum

### 2.1 What a spell carries

- **p is the grammar's** `SpellSpec.extra.momentum` (Grammar.compose):
  - `missile_mass_kg x (mass_floor + element.mass) x size_mass x speed x power`, with a standing cast x1.15, charge up to x2.5, the
    channels, and running's carried speed, all under `casting.channel_power_cap`.
  - Energy schools (element.mass 0) weigh `mass_floor` 0.4 per unit, so even a gust or a beam of light has real momentum.
  - The perfect cast's extra push stays Knockback's `perfect_push`, outside ranked (knockback.md 2.1).
- **m = p / v0** at release, where v0 is the missile's release speed.
  - Pieces split m and p among them, and the cast cap holds: the pieces of one cast never push more in total than p (solid_matter
    `blow.cast_cap`, SolidPieces.set_cast_cap). Energy rays and sectors follow the same rule.
- **In flight** its velocity is integrated each physics tick:
  - gravity: matter falls (solid_matter `fly.gravity`); energy does not.
  - a class drag where the class has one: a gust decays, light never does.
  - homing.
  - So the momentum at the contact is `m x |w|` at that tick, not the momentum of the cast.
- **SpellFx stops inventing J.** spell_fx.gd:141-143 sets the same J (33.7) for every school. The Bolt's J is the SpellSpec's p
  (audit gap 5). Knockback keeps `school_k` on top, so air still pushes more than it weighs. That is DESIGN's element table and part of
  the model, not a second push.

### 2.2 How much goes into the victim, how much the spell keeps

This is the law of section 3. For one contact:

    J  = (1 + e) mu_red |w_n| along -n   +   min(friction x J_n, mu_red |w_t|) along w_t     (per share: stuck and rebounding)
    |J| <= spell_physics.transfer_cap (1.3) x m |w|
    the spell keeps  m_r x w'   (m_r = the rebounding share, w' = its velocity after, relative to the struck point)

- `mu_red = m M / (m + M)`: the reduced mass.
- M is the struck thing's effective mass:
  - a wizard's part: `spell_physics.body_eff_mass_kg` 14 kg;
  - a prop: its RigidBody mass;
  - Breakables, walls, the Ward and the arena bound: infinite;
  - another spell: its m.
- The share that sticks (`absorb`) gives all of its normal **and** tangential momentum (e = 0, full stick). It stays at the contact as
  what the class leaves: a lodged piece, a soak, a grip, a burn.

Predicted, medium Bolts, standing cast. Momentum is the grammar's approximate value (m = (0.4 + mass) x 1.8 kg, v = 22 / (1 + 0.3 mass)
m/s). Columns: J (N s, share of the spell's relative momentum), then the remainder.

| school (class) | m kg | v m/s | p N s | robe, head-on | robe, graze 70° | stone wall, 45° |
| --- | --- | --- | --- | --- | --- | --- |
| fire (plasma) | 0.90 | 21.4 | 19.2 | 18.6 (0.97), ends | 11.5 (0.60), 0.45 kg at 18.3 m/s along the surface | 16.1 (0.84), 0.45 kg at 11.1 m/s spreading along the wall |
| water (liquid) | 1.80 | 18.6 | 33.6 | 31.5 (0.94), ends (crown) | 18.2 (0.54), 1.08 kg at 14.8 m/s | 28.6 (0.85), 1.08 kg at 7.1 m/s |
| earth (stone) | 2.52 | 16.9 | 42.6 | 40.5 (0.95), 1.76 kg at 1.2 m/s: drops at his feet | 22.1 (0.52), 1.76 kg at 12.2 m/s, 88° | 40.8 (0.96), 1.76 kg at 3.6 m/s, 66° from n |
| air (gust) | 0.72 | 22.0 | 15.8 | 15.3 (0.97), ends: two streams round him | 6.0 (0.38), 0.58 kg at 20.7 m/s | 11.4 (0.72), 0.58 kg at 15.6 m/s |
| ice (brittle) | 1.44 | 19.6 | 28.3 | 27.5 (0.97), 1.15 kg at 1.0 m/s | 11.8 (0.42), 1.15 kg at 16.7 m/s | 23.1 (0.82), 1.15 kg at 10.0 m/s, 83° |
| telekinesis (field) | 0.72 | 22.0 | 15.8 | 15.1 (0.95), all in the grip | 15.1 (0.95), mostly sideways: a turn | 15.8 (1.00), ends |
| lightning (electric) | 0.72 | 22.0 | 15.8 | 15.4 (0.97), the rest arcs | 9.0 (0.57), 0.36 kg at 20.7 m/s | 12.5 (0.79), 0.36 kg at 15.6 m/s |
| light (light) | 0.72 | 22.0 | 15.8 | 15.1 (0.95) on a matte robe | Fresnel: about 52% reflects as a live ray | 15.9 (1.00), matte stone scorches |
| metal (metal) | 2.16 | 17.7 | 38.3 | 37.6 (0.98), 1.73 kg at 1.9 m/s | 17.6 (0.46), 1.73 kg at 13.4 m/s | 36.3 (0.95), 1.73 kg at 5.2 m/s, 64° |
| arcane (force) | 1.26 | 20.2 | 25.4 | 28.9 (1.14), 1.13 kg back at 4.9 m/s | 11.3 (0.44), 1.13 kg at 16.1 m/s, 84° | 26.9 (1.06), 1.13 kg at 9.0 m/s, 48° (nearly the mirror) |
| sound (wave) | 0.72 | 22.0 | 15.8 | 15.4 (0.97), the rest ripples | 6.9 (0.43) | 11.7 (0.74) |
| shadow (shade) | 0.72 | 22.0 | 15.8 | 15.4 (0.97), pools | 8.8 (0.56) | 14.7 (0.93), 3.2 m/s down the wall |
| blades (edge) | 1.08 | 20.8 | 22.4 | 22.5 (1.00) | 9.8 (0.44), 0.86 kg at 17.2 m/s | 19.0 (0.85), 0.86 kg at 9.5 m/s, 79° |
| necromancy (bone) | 1.62 | 19.1 | 31.0 | 30.8 (0.99) | 15.5 (0.50) | 29.5 (0.95), 65° |
| psychic (mind) | 0.72 | 22.0 | 15.8 | 15.4 (0.97), the rest crawls | 7.9 (0.50) | 12.1 (0.76) |
| time (temporal) | 0.72 | 22.0 | 15.8 | 15.3 (0.97), 40% now, 60% at 0.35 s | 7.4 (0.47) | 13.5 (0.85) |

What this says:
- **Head-on, the victim takes 0.94-1.14 of p.** Knockback's calibration (J = the whole momentum, knockback.md 9) therefore still holds
  for the common case. Elastic classes (arcane, metal, stone on stone) push up to x1.3 because they bounce.
- **A graze gives 0.4-0.6** (telekinesis excepted: its field grips at any angle, so a graze drags him sideways). The spell flies on along the mirror with most of its speed, so a grazing hit is visibly weaker and spills
  past him.
- **A moving target changes the blow.**
  - A fire bolt into a foe stepping toward it at 3 m/s: J 21.3 instead of 18.7.
  - Stepping away: J 16.0.
  - A part that turns into the hit (angular velocity x lever) counts the same way. The struck part's velocity is in `w` from the start.

### 2.3 Feeding Knockback (never a second push system)

The law gives a vector J, a point and a part. It goes through the hit path that already exists:
- **A wizard's part:** a HitEvent through `HitQueue.push`, then `SpellHits.apply`, which calls `Knockback.on_hit(ev, f, part, J, at)`
  and then Fighter.apply_hit with HitChips.
  - `ev.velocity` = the relative velocity `w`, which sets the blow's kind and the chips.
  - `ev.mass_kg` = |J| / |w|, so `ev.momentum()` = |J|.
  - **The push's direction** is J's, not w's: at a graze J is mostly normal, plus friction. `Knockback.on_hit` gains one optional
    argument `way: Vector3` (default: as today, `SpellHits.dir_of(ev)`). It is a signature change in knockback.gd, not a contract
    change.
  - HitQueue merges the blows of one cast per fighter per step and holds them under the cast cap, as SolidPieces does today.
- **Wave ripples, energy fronts, temporal delayed shares:** a ripple and an energy Burst or Nova front land as `HitQueue.push_area`,
  then `Knockback.on_blast`. The temporal delayed share is a second `HitQueue.push` timed by the host.
- **A telekinesis field:** `Knockback.on_hit` with the school "telekinesis" already takes the grip-then-throw path. The law only decides
  how much and which way.
- **A Breakable:** `Breakable.struck(at, |J|, J.normalized())`.
- **A RigidBody prop:** `apply_impulse(J, at - origin)`.
- **The Ward:** section 4.4.

### 2.4 Slowed or stopped

- After a contact the spell keeps only `m_r x w'`.
- If `|w'| < spell_physics.stop_mps` (1 m/s), it ends there with the class's stop verb: lodge, drop, pool, wrap, grip, dissolve.
- Through a **medium** (a fire, air, TK or water wall, a steam or shadow cloud, a beam's stream) it loses `stop_Ns_per_m` x the metres
  crossed and gains `flow_Ns_per_m` x metres along the medium's flow (section 4.3).
- A spell that meets nothing flies on until the first collider, for at most `miss_life_s` 2.5 s, then fades by class: a fire bolt gutters
  to embers, a gust thins to dust, a stone falls. It never plays its impact in empty air (audit gap 1).

## 3. The contact law and the scatter

`SpellContact.resolve(cls, m, v, at, n, struck)` is a new pure static function (scripts/spells/spell_contact.gd) in the style of
SolidMatter.resolve. It returns `{kind, J: Vector3, m_r, v_out, cone_deg, crown, n_spray, live: [...], leaves}`.

### 3.1 Steps

1. **Relative motion.**
   - u = the struck point's velocity: `linear_velocity + angular_velocity x (at - origin)` for a RigidBody part or prop; 0 for static.
   - w = v - u; w_n = w . n (negative when approaching); w_t = w - w_n n.
   - Incidence alpha = angle between -w and n: 0 is head-on, 90 is a full graze.
2. **Split the mass.**
   - m_s = m x absorb (sticks) and m_r = m - m_s (rebounds).
   - The rebounding share has e = e_class x e_surface (product) and friction = sqrt(f_class x f_surface) (geometric mean, as Jolt
     combines friction).
   - Light: m_r = m x shine_eff x reflect, with e = 1 and friction 0, where
     `shine_eff = shine + (1 - shine) x smoothstep(classes.light.graze_deg, 90, alpha)` (Fresnel: light glances from 45°).
3. **Impulse on the struck thing.** For each share, `J_n = (1 + e) mu_red |w_n|` along -n and `J_t = min(friction J_n, mu_red |w_t|)`
   along w_t (the stuck share has e = 0 and full stick). Sum both shares, then cap |J| at `transfer_cap x m |w|`.
4. **The struck thing moves.** u' = u + J / M. This is only the contact's bookkeeping; the real push is Knockback's on a wizard and
   Jolt's on a prop.
5. **The remainder's velocity after.** In the struck point's frame after the hit:
   - normal: `w'_n = -e w_n`, out of the surface;
   - tangential: `w'_t = w_t - J_t,r (1/m_r + 1/M)`, never reversed.
   - In the world: `v_out = u' + w'`.
   - **This is the mirror:** the incoming direction reflected over n, the normal part scaled by restitution, the tangential part slowed
     by friction, all of it slowed by what was given away, and carried by the struck thing's own motion. On a static surface with e = 1
     and no friction it is exactly the optical mirror.
6. **What kind.**
   - `|w'| < stop_mps`: the class's stop verb.
   - Head-on (alpha < `head_on_deg` 25°) and `|w'| < crown_k` (0.25) x |w|: a **crown**, which sprays in the surface's plane, lifted
     `crown_lift_deg` 20° out of it (a splash, a fire flattening, a shatter ring).
   - Graze (alpha > `graze_deg` 65°): a **glance**. The spell goes on as ONE body with v_out; it never splits.
   - Between: the class's **scatter** around v_out.
7. **Cone.**
   - Half-angle `theta = min(cone_max_deg, (cone_deg + hard_widen_deg x hardness_surface) x lerp(1, graze_narrow, s))`, with
     `s = smoothstep(head_on_deg, graze_deg, alpha)`.
   - A harder surface spreads it wider: ice off stone fans wider than off a robe.
   - A graze narrows it to a jet along the mirror.
   - Samples that would go back into the surface are reflected out.
8. **Count and speed.**
   - `n = round(spray.n x FxRecipes.count_mult(size, charge) x (m_r |w'| / spray_p_ref_Ns)^spray_p_exp)`: the scatter scales with
     what the victim did NOT take.
   - Each particle's speed is `|w'| x spray.speed_keep x jitter(seed)`, in `spray_speed_jitter`.
   - Gravity is the class's `gravity_k` (embers rise, shadow drops fast).
9. **Live or cosmetic.**
   - A secondary is a **live** spell body (swept; it can hit, push and be hit) when both hold:
     - it carries at least `live_min_share` (0.15) of the incoming momentum;
     - it is at least solid_matter `sweep.min_piece_m` (4 cm) for matter, or it is a reflected ray or ricochet bead for energy.
   - At most `live_max_per_contact` 4 per contact and `live_max_scene` 16 in all.
   - Live secondaries carry exactly the remainder's momentum (they split m_r x w'), so momentum is conserved within
     `tests.conservation_pct`.
   - Everything else is cosmetic. It does not push, but it never passes through a body either: it uses the existing particle colliders,
     solid_matter `sweep.particle_colliders_per_wizard`.
10. **The class's own verb** runs on top, using the same J and v_out (section 3.3).

### 3.2 Grazing vs head-on, the moving target, the turning target

- **Head-on** is the class's full verb:
  - stone stops and drops;
  - ice lodges, or shatters into a crown;
  - water crowns;
  - fire flattens, spreads and wraps;
  - air breaks round him;
  - telekinesis grips;
  - sound ripples;
  - psychic crawls;
  - shadow pools.
- **Grazing** keeps one body:
  - it leaves along the mirror with most of its speed;
  - it gives 0.4-0.6 of the head-on push, mostly normal plus friction (a turn, not a shove);
  - it leaves a streak on the surface (scorch, frost, scrape, slit cloth, a wet stripe).
- **A moving target** is in w:
  - running into a spell hits harder; running away softens it;
  - the scatter is carried with his motion (v_out = u' + w'), so spray off a man running sideways streams sideways;
  - the struck point is where the sweep actually met him, so a strafing foe is struck where he is, or missed (audit gap 6).
- **A turning or falling target** adds angular velocity x lever to u. A hit on a shoulder that is swinging toward the spell pushes more
  and sprays forward. A falling body adds its downward speed, so spray off a man falling onto a fire bolt goes down.

### 3.3 The class verbs (on top of the law)

| class | verb | rule |
| --- | --- | --- |
| stone, brittle, metal, bone, edge, organic, body | as SolidPieces | solid_matter.json decides lodge / snap / glance / deflect / shatter / splash / wrap / bump. The law adds the scatter axis: **shatter fans round the mirror, not the normal** (SolidPieces._shatter, today solid_pieces.gd:745-747). Metal's remainder bends `mag_bias` toward metal within `mag_m`. Edge: point-first lodges, edge-first cuts along w_t |
| liquid | splash | crown head-on, a sheet along the mirror otherwise. `absorb` 0.4 soaks the part and its neighbours (solid_matter splash.part_share); the rest pools. Subs: mud sticks and slows; magma also burns (plasma); glue sticks the part to the next thing |
| plasma | spread, wrap | spray biased along the surface (the tangent part of v_out plus a lift). Flame tongues run over the struck body's hull up to `wrap_deg` 110° round the part, drawn on the hull pushed out `wrap_hull_m`: they lick round his edges and never come out through his far side. Ignites (Fire.tick) |
| light | reflect | the reflected share (Fresnel) is a LIVE ray along the exact mirror, `reflect_max` 1 more bounce. It can hit the caster, his foe or another spell. Shiny surfaces (metal, ice, glass, water, the Ward) reflect most |
| electric | arc | `arc_share` 0.5 of the remainder jumps to the nearest conductor within `arc_m` 3 m: wet parts, metal, puddles, lodged metal, a wet foe. One `intersect_shape` sphere finds it, nearest by distance then instance order. With none: sparks along the mirror and a short ground arc. The jump is a second contact with the law at the conductor |
| gust | flow round | the remainder splits into `stream_split` 2 open streams. Each leaves along the struck body's hull to one side (perpendicular to w in the plane of w and the body's up), carrying dust. Loose things within reach scatter outward. Never a closed ring |
| field | grip | all its mass sticks. The push is Knockback's TK grip (`knockback.tk_*`), with J's direction as the throw. Sub-verbs: levitation tilts J by `lift_bias` toward up; gravity tilts it by `down_bias` down and pulls loose things within `well_r_m` for `well_s`; space sends the remainder out of a rift on the mirror line; size rescales the struck loose thing. The chips it squeezes out (HitChips "squeeze") leave as ONE group along the mirror, spread `spread_deg` 2° |
| wave | ripple | `ripple_share` 0.5 of the remainder is a `push_area` of radius `ripple_m` at the contact (Knockback blast, falloff). Brittle things in it (ice walls, glass, lodged shards) take x `resonance_k` |
| mind | crawl, echo | the remainder is a ring that travels over HIS hull to the head (head share x `head_k`); `jump_share` echoes as a weak hit on the nearest other head within `jump_m` (a wizard or a creature) |
| shade | cling, pool | the remainder runs down the struck surface (gravity x2) and pools at his feet: a slowing decal of `pool_m` |
| force | ricochet | the remainder leaves as ONE live bead along v_out while it is live; on hardness >= 0.7 it splits into `split_n` 3 |
| temporal | delay | `now_share` 0.4 of J lands now, the rest after `delay_s` 0.35 s (host-timed). The scatter hangs still `hang_s` 0.4, then moves on with its velocity |
| phantom | dissolve | J x `real_share` 0.3; no live secondaries |
| borrow | as rolled / made | chaos takes the rolled school's class per piece; alchemy takes the made material's (SolidMatter.alchemy_material); an explosive lump is a `push_area` of `blast_J` |

## 4. Props, walls, breakables, the Ward

The same law applies everywhere (CLAUDE.md: everything breaks). Only the surface changes (data/spell_physics.json `surfaces`):

| surface | hardness | e | friction | shine | conducts | M |
| --- | --- | --- | --- | --- | --- | --- |
| robe | 0.25 | 0.35 | 0.6 | 0 | when wet | body_eff_mass_kg |
| skin | 0.3 | 0.3 | 0.5 | 0.05 | when wet | body_eff_mass_kg |
| metal armour / props | 0.9 | 0.7 | 0.3 | 0.6 | yes | body or prop |
| wood | 0.45 | 0.4 | 0.6 | 0 | no | Breakable |
| stone (masonry, floor) | 0.8 | 0.6 | 0.7 | 0.05 | no | Breakable |
| ice | 0.75 | 0.6 | 0.05 | 0.5 | no | Breakable |
| glass | 0.85 | 0.6 | 0.2 | 0.7 | no | Breakable |
| water (puddle, basin) | 0 | 0 | 0.1 | 0.35 | yes | medium |
| cloth (banners, rugs) | 0.05 | 0.05 | 0.8 | 0 | no | moves |
| the wizard's Ward | 1.0 | 0.6 | 0.2 | 0.5 | no | 4.4 |
| the academy's ward | 1.0 | 0.8 | 0.1 | 0.4 | no | static |

The surface comes from the collider's material: VoxelPart (robe or skin from the clothes layer), Breakable material, the ward groups.

### 4.1 Breakables (gap 3)

**What SolidPieces does today:**
- It pushes only RigidBodies. A Breakable is a StaticBody, so it takes nothing: the wooden screen lost 0 hp to stone, ice and water in the
  audit.
- `_on_bolt_piece` still calls `on_impact` for a contact that is neither a body nor the floor, so a lab-style executor pushes the dummy
  behind the screen.

**The fix:**
- Every contact on a Breakable calls `Breakable.struck(at, |J|, J dir)`.
  - `Breakable.J_MIN` (7 N s) still filters out the small taps.
  - A medium earth bolt (40.8 N s) breaks a 140 hp wood screen's panel at once.
  - A fire bolt (about 16 N s) chips it and sets it alight.
- A spell's blow lands on **what it touched, and nothing else**: `on_impact` is called only with the contact's own collider. The P3-2
  executor never strikes "the target" by name.
- This applies to SolidPieces now (it is vfx/solid-matter's code: fix it there, or here after merging) and to the new energy bodies from
  the start.

### 4.2 Walls of matter, props, the floor

- **Earth, ice, metal, bone and wood walls** are Breakables, so the law applies with their surface.
  - A stone bolt at 45° on a stone wall: 40.8 N s into the wall, and the stone leaves at 66° from n at 3.6 m/s, then drops.
- **Props** (RigidBody crates, chairs, barrels) get J as an impulse at the point. Light props fly; the spell keeps less when M is small
  (reduced mass).
- **The floor** is stone. A spell that hits the floor:
  - craters the top layer (structure rules);
  - scatters along the floor's mirror (a low skim);
  - pools if it is liquid or shade.

### 4.3 Media: walls and clouds that are not solid

Fire, air, telekinesis, water, steam, shadow and sound walls are volumes on `SpellLayers.LAYER_SPELL`. They are not drawings with a
closed-form test, which is what wall_fx.gd `crossing()` does today. A spell body inside one changes, each tick:

    p -= stop_Ns_per_m x d_crossed      (along its own way; at 0 it stops inside)
    p += flow_Ns_per_m x d_crossed       (along the medium's flow)

The deflection therefore depends on momentum (`media` in the data):
- **Air wall** (flow 25 N s per m up, 0.4 m thick): adds 10 N s up.
  - A fire bolt (19 N s) leaves bent about 28° up.
  - A stone bolt (43 N s) bends about 13°.
  - A great charged earth bolt hardly bends.
  - It replaces the fixed 55°.
- **TK wall:** grips (stop 20 N s per m) and bends sideways (flow 30), replacing the fixed 38° and x0.22.
- **Water wall:** stop 60 N s per m.
  - It stops a fire bolt inside it (24 N s > 19), which becomes steam (the named reaction, section 5).
  - It slows a stone bolt from 43 to 19 N s.
  - It soaks what crosses.
- **Fire wall:** barely slows (5), heats and ignites.

The bent missile stays LIVE: it can still strike (today it is a drawing that never strikes). Solid matter pieces test media too, so a
stone no longer flies through a water wall as if it were not there.

### 4.4 The wizard's Ward

The Ward becomes a physical pane: a thin box, kinematic, on its own layer that spell sweeps include and ragdolls do not.
- It sits in front of the camera and covers the head, chest and forearms from the front (DESIGN "הגנה והתחמקות").
- Its surface is "ward": hardness 1, e 0.6, shine 0.5, M infinite for the contact.

What a spell does to it:
- **The spell** scatters off the pane by its class:
  - fire flattens and spreads over it;
  - water crowns on it;
  - stone stops and drops in front of him;
  - light reflects as a live ray;
  - lightning arcs to the nearest conductor;
  - air breaks round the pane's edges;
  - telekinesis grips the pane and drags it, a turn of the holder.
- **The holder** gets `defense.ward_push` 0.5 x J through `Knockback.on_hit` (Knockback.ward_k already applies it).
- **Durability.**
  - The cost is `defense.ward_bolt_damage` [25, 40], linear over `ward_J_range` [15, 50] N s, and `40 x J / 50` above it.
  - A medium fire bolt (J about 19) costs 27; a medium earth bolt (about 47) costs 39.
  - A great charged fire bolt (138) costs 110, which breaks it at once (DESIGN: "קסם גדול וטעון שובר אותו בבת אחת").
- **The counter-glyph deflect** (`defense.deflect_power` 0.7) is the same law: the pane tilts so its normal bisects the incoming way and
  the caster's aim, `n' = normalize(aim - v_hat)`, and bounces with `ward_deflect_e` 1 and no friction. The mirror over n' is then
  exactly the aim. The returning spell is the same live body, with `deflect_power` x its momentum.
- **The pane does not stop what it does not cover.** A hit on the arm from behind or the side passes the Ward plane (DESIGN), and so
  does a blast centred behind it. A blast's front rays meet the pane like any surface (section 6), so blasts reach round it.

### 4.5 The academy's ward

It is a static surface (hardness 1, e 0.8): it shimmers where struck and returns the spell along the mirror.

## 5. Spell vs spell in the air

Every live spell body, including held charged orbs at the wand tip (draw-then-aim), is tested against every other live body each tick.
The test is pure math, with no physics query: the closest approach of the two swept segments less than r1 + r2. The order of
resolution (data `spell_vs_spell.order`):

1. **A named reaction.** interactions.json `pairs` / `order_rules` / `matrix` with kind "named". The subject is the body with the larger
   momentum, the payload the other.
   - It makes **one product** at the meeting point, of mass m1 + m2 and velocity (p1 + p2) / (m1 + m2) (perfectly inelastic). Two
     equals meeting head-on leave the product hanging where they met; a strong one carries it on.
   - The products (data `spell_vs_spell.products`):

     | product | what it becomes |
     | --- | --- |
     | Steam | a steam-cloud medium that drifts |
     | Freezing | a brittle ice chunk |
     | Charged | water that arcs at its contact |
     | Firestorm | plasma, cone x subject_push_width |
     | Magma | a burning liquid |
     | Mud | a sticky liquid |
     | Blizzard | brittle shards fanned x2 |
     | Hurled Stone | TK grips the stone; it leaves along TK's way with TK's momentum added |
     | Conduction | the arc follows the metal |
     | Floating Water | a hanging medium that blocks |

   - The product is a live body under the law: a Freezing chunk that reaches a wizard lodges or drops.
2. **A field grip.** A telekinesis, gravity or levitation body that meets matter takes it: the matter now carries the field's way and
   momentum. A gravity well bends every body within `well_r_m` before any contact.
3. **A mechanical clash.** The two-body law along the line of centres, with e = e1 x e2 and friction as the geometric mean.
   - Each body loses |J|.
   - A body whose loss share |J| / p_i >= `break_share` 0.8 breaks into its class's scatter at the contact; the other flies on, bent and
     slowed.
   - So the larger momentum wins, whether heavier or faster:
     - equals head-on: both break (each loses 1 + e of its momentum);
     - a medium earth bolt (43) against a fire bolt (19): the fire bursts into embers along the mirror (it loses 1.3 x its own momentum) and the
       stone flies on at about 40% of its speed (6.8 m/s), bent by a few degrees;
     - a light ray meeting ice reflects off it (ice shine 0.5).
   - A school that counters the other (schools.json `counter`) clashes with `counter_k` 1.5 x its momentum, so the counter wins ties
     (DESIGN's counter pairs). This is a school reaction, applied inside the law.
4. **Beam vs beam: the struggle.** The two streams end at one meeting point.
   - The point moves toward the weaker flux at `struggle_mps` x (F1 - F2) / (F1 + F2).
   - Both classes spray there.
   - The 3 s cap ends it, and whichever stream remains goes on.
5. **A bolt crossing a beam:** the beam's stream is a medium (`media.beam_stream`). A light bolt is pushed aside; a heavy stone crosses
   it, bent.
6. **Orbit intercepts:** orbiting bodies are live bodies. The matrix's `intercept` kind (block, deflect, absorb, slow...) picks the verb,
   and the law gives the numbers.

## 6. Per form

| form | the spell's body | how it finds contact | how the law applies |
| --- | --- | --- | --- |
| **Bolt** | one EnergyBody, or a SolidPieces piece for matter, from the wand tip at release (draw-then-aim) | a sphere cast of its radius each physics tick when within `near_m` 2 m of a body's or collider's bounds; a ray of its motion farther away | the law at the first contact; the remainder flies on as its class says; a miss flies on (2.4). It may sever (one part at most) |
| **Burst** | matter: SolidPieces, as built (pieces cut at bodies). Energy: a front of `front_rays` [16, 24, 32] rays by size, each carrying p / n | the front advances each tick; each ray stops at its first contact (body, cover, Ward pane) | each ray is a contact. A wizard's push is ONE `Knockback.on_blast` with power x (rays that reached him / rays aimed at him with no cover), the aimed count by math against his capsule. Cover shields what it covers; a Burst through a screen no longer strikes through it (audit gap 7). Each ray's scatter leaves from its own contact |
| **Beam** | a stream with momentum flux F = p / `spell.duration_s.beam` per s, 3 s cap kept | 1 ray per physics tick, plus up to `reflect_max` reflected rays | each tick (`beam_fx` tick_J share) is a contact on F x tick: a continuous push that deflects and sprays along the mirror every tick. Fire spreads over the surface, water crowns and pushes like a hose, stone pebbles lodge and pile (solid_matter beam), light reflects as a live beam up to `reflect_len_m`, lightning arcs. Beam vs beam: the struggle |
| **Wall** | matter walls: Breakables; others: media volumes on LAYER_SPELL | spell bodies test both | surfaces: the law; media: stop and flow per metre (4.3). A missile bent by a wall stays live. A water wall's wash stops at a body and splits round it (solid_matter wall) |
| **Nova** | a ring front of `front_rays` sectors from the caster | sector rays at the front's radius each tick while it expands | each sector stops at its first contact; a wizard's blast share = sectors that reached him / sectors aimed at him. Matter rings are cut per target and heave beneath his soles (solid_matter ring_cut) |
| **Rune** | the rising matter or field (RuneTrap) | as RuneTrap | the law with the **stepper's** velocity: a runner who steps in takes more. The rune's own push spec (data/runes.json, `way_for`) stays: the law sets how hard, the rune sets which way. Traps never sever |
| **Raise** | a rising pillar (rigid) or a summon (body class) | Jolt contacts | the pillar's rising velocity is the striking surface's: a pillar under a wizard lifts or throws him from below; a summon bumps and latches |
| **Imbue** | the hand, wand or item as a weapon of the class | Wrecksmith weapon contacts | the weapon blow, then the class's scatter at the contact (a stone fist sheds grit along the mirror) |
| **Mark** | a dart | as Bolt | sticks with transfer 0 (Guy: the mark is not a hit), but cover and spells still stop it. Its detonation is the detonating spell's contact |
| **Tether** | a cord: a chain of segments on LAYER_SPELL with joints at the ends | spell bodies test the segments | a spell meeting the cord: the law with the cord as a cloth-like surface (`tether.cut_J` cuts it). The cord's pull is Knockback's per-step drive (as the TK grip), never its own impulse system |
| **Orbit** | each orbiting body is a live body | as Bolt | its strike is the law; its intercepts are spell vs spell |

## 7. Networking

**The host decides** (DESIGN "מה עובר ברשת"; data `net.authoritative`):
- every contact's outcome;
- the impulse vector J with its target, part and point;
- live secondaries: spawn, mass, velocity;
- spell vs spell outcomes;
- Ward durability;
- temporal delayed shares;
- Breakable damage.

**Guests run no gameplay queries.** They draw from the host's events, so the budget of section 8 is the host's alone.

**The message.** `NetMsg.CONTACT` is proposed: a contract change for the net task, which needs the lead's OK.
- Fields: `{cast, idx, t, class, kind, at, n, v_in, v_out, J, part, live: [{id, m, v}]}`.
- Values are quantized by `net_quantize` (1 cm, 1°, 0.1 N s): about 64 bytes, at most a few per spell.
- Knockback's own `KNOCK` message (knockback.md 2.9) carries the push itself.

**Cosmetic scatter is seeded.**
- The seed is `hash(cast_id, contact_index, class)`, and it is the spray's only RNG.
- The count, cone, speed and gravity come from the event's fields, which are quantized identically on every machine.
- So the host and each guest draw the same droplets, embers and sparks, in the same directions.
- Cosmetic particles never feed back into gameplay. The same rule as solid_matter `net.cosmetic`.

**No hitstop in networked duels** (CLAUDE.md, Guy 18 Dec). Offline modes keep `feel.hitstop_ms` on the local presentation clock only;
the physics never pauses.

## 8. Performance budget

The target is a 1v1 duel at 60 fps on a mid PC and on the Steam Deck, with physics at 120 Hz (two steps per frame). Gameplay queries run
only on the host and must be identical on every machine, so **the Deck's budget is the budget**. Only cosmetic counts scale by machine.

| what | budget (per physics step unless said) | key |
| --- | --- | --- |
| spell physics time on the host (sweeps, contacts, pairs) | <= 1.0 ms, the Deck included | `cost_ms_step` |
| live spell bodies in the duel | <= 24 | `bodies_max` |
| sphere casts | <= 24 (bodies near something); the rest use rays | `shape_casts_per_step`, `near_m` |
| rays | <= 64: Burst / Nova front rays only while expanding (0.2-0.4 s), 1-2 per Beam, conductor finds, far bodies | `rays_per_step`, `front_rays` |
| solid pieces | as solid_matter: <= 48 sweeps per cast per step, particle colliders <= 32 in the scene | solid_matter `sweep.*` |
| spell vs spell pairs | <= 24 x 23 / 2 = 276 segment tests in GDScript, no physics queries (about 0.1 ms) | |
| live secondaries | <= 4 per contact, <= 16 in the scene | `live_max_*` |
| cosmetic scatter particles alive | <= 2048 mid PC, <= 1024 Deck (GPU particles / VoxelEmitter, pooled) | `cosmetic_max` |
| pools | bodies 48, contact events ring 128, spray emitters 24, decals 64; nothing allocated per contact | `perf.pools` |

When a budget is exceeded:
- Front rays drop to the small size's count.
- Far bodies stay on rays.
- The oldest cosmetic-able secondaries become cosmetic.

The gate counts queries per step; it does not time them, because timing is flaky headless. A probe times them on the Deck profile.

## 9. Air vs telekinesis, and every energy school reads as itself

**Air vs telekinesis** (Guy's order), in physics as well as in drawing:

| | air (gust) | telekinesis (field) |
| --- | --- | --- |
| contact | an instant shove; the gust breaks into two OPEN streams round him | a CLOSED lens contracts round the part and grips it |
| timing | instant | a hold (knockback.tk_grip_s / tk_hold_s), then the throw |
| scatter | wide: cone >= 30° plus `hard_widen`; streaks, dust and grit; loose things scatter and bend away | none spread: squeezed chips and held things move as ONE group, spread <= 5° |
| graze | bends away along the mirror and keeps going | drags him sideways (a turn); the lens slides on |
| through a wall | the air wall's flow lifts missiles by momentum | the TK wall grips (slows), then bends |
| body | limbs splay (knockback.air_splay) | the body goes as one (no spread) |

Each energy school is defined by its verb, never only by colour:
- fire spreads and wraps, and its embers rise;
- light reflects at the exact mirror and keeps full speed;
- lightning jumps to conductors;
- sound makes rings in the air from the struck point;
- psychic makes a ring that crawls over HIM to the head and echoes to another head;
- shadow clings and drips into a pool;
- arcane bounces like a billiard ball;
- time freezes its debris in mid-air;
- illusion pops into shimmer at the first surface.

The VFX critics' 12 m and colour-blind passes (spell_vfx_bible) check these verbs side by side.

## 10. Tests and deliverables

### 10.1 Gate suites

Tolerances are in data `tests`. At most 8 suites per gate run. The new pure suites go in tests/data and run under run_suites; the physics
suites go in tests/ and the gate.

| suite | kind | checks |
| --- | --- | --- |
| test_spell_physics_data | pure | all 28 schools map to a class that exists; every class has every field; every `spell_physics.*` tuning key is used; no school is "pass"; air and telekinesis differ in class |
| test_spell_contact_law | pure (SpellContact.resolve) | **mirror**: on a static surface, the direction of v_out is within `mirror_deg` 10° of the model's mirror (restitution and friction applied), and within `mirror_deg_light` 3° of the optical mirror for light and for e = 1. **Transfer**: |J| within `transfer_pct` 10% of the formula. **Conservation**: m w = J + m_r w' within 2%. **Graze**: alpha 70° gives <= `graze_transfer_max` 0.5 of head-on, for every class but field (its mass all sticks: a graze is a sideways drag, a turn) and light on shiny surfaces (Fresnel). **Moving target**: closing at 3 m/s raises J by (|w| + 3) / |w| within 5%. **Widening**: the cone on stone >= `widen_ratio_min` 1.4 x the cone on robe for the brittle, stone and liquid classes |
| test_spell_through | physics | every class's medium Bolt at a wizard at 12 m: head-on, grazing, walking toward and away at 3 m/s, turning at 3 rad/s. **No live body or cosmetic particle is ever inside his hull or past his far side within his silhouette: `through_frames` 0.** One contact at the real tick; the struck part is the one the sweep met |
| test_spell_cover | physics | the audit's cover case for every class: stops at the screen, the dummy behind moves < 2 cm, the screen loses hp (> 0, J >= J_MIN); an energy Burst behind cover reaches him with only the uncovered rays' share |
| test_spell_empty | physics | a Bolt at nobody plays no impact, flash or blow before a real collider; it reaches the wall or fades by `miss_life_s` |
| test_spell_knock | physics | the momentum given to the victim's centre of mass, after Knockback's gains are divided out, is within `transfer_pct` of the law's J (head-on and graze, three classes) |
| test_spell_vs_spell | physics | equals head-on: both break; heavier wins, the survivor's speed within 10% of the law; Steam / Freezing / Mud / Firestorm products appear at the meeting point with the merged momentum; counter_k decides a tie; beam struggle drift within 15% |
| test_spell_ward | physics | holder push = ward_push x J within 10%; durability cost 25-40 for medium bolts; a great charged bolt breaks it; a counter deflect leaves within 3° of the aim |
| test_spell_seed | pure + replay | the same contact event and seed give bit-identical spray (positions after 1 s); a guest replay from the events matches the host's spray and outcomes |
| test_air_tk_distinct | physics | air's scatter half-angle >= 30° with no grip; telekinesis's spread <= 5° with a grip time > 0; the push profiles differ (air splay vs one piece) |
| test_spell_budget | physics | the worst duel scene (24 bodies, two bursts, two beams, a nova) stays under the queries per step and live body caps (counts, not ms) |

### 10.2 Deliverables

Rendered with the probe `spell_physics_film` (tests/spell_physics_film.gd). The render command is the machine rule's (lavapipe, xvfb,
1600x900, 30 fps, write-movie, then ffmpeg to H.264 yuv420p). One Godot process at a time.

**shots/spell_physics.mp4:**
- **One block per class, 20 blocks.** Each block is a 2x2 tile of:
  - head-on at a wizard;
  - grazing at 70°;
  - a target walking across at 3 m/s;
  - a stone wall at 45°.

  Each block plays in real time, then again slowed x4 around the contact (0.6 s shown in 2.4 s). A thin overlay draws the mirror axis
  against the measured scatter axis, with J and the share as text (English).
- **The Ward:** fire, water, stone, light, lightning, air and telekinesis on a held Ward, and one counter-glyph deflect back along the aim.
- **Two spells meeting:**
  - equals head-on (fire vs fire);
  - heavy vs light (earth vs fire);
  - Steam, Freezing and Mud products;
  - light reflecting off an ice shard;
  - telekinesis catching a stone (Hurled Stone);
  - beam vs beam.
- **Walls:** a fire bolt and a stone bolt through an air wall (different bends); fire into a water wall (steam).
- **The 12 m duel view:** the magister camera at the caster, with the foe filling at least 15% of the screen height. A short exchange
  covering a graze, a head-on hit, the Ward, a clash in the air and a Burst behind cover, in real time.

**shots/spell_physics_sheet.png:** a grid of classes (rows) x head-on, graze, moving, wall and Ward (columns). Each cell is the frame 80 ms
after the contact, with the mirror and the measured axis drawn and J printed. It is for the effects critics' side-by-side pass.

## 11. Build plan

| file | change |
| --- | --- |
| scripts/spells/spell_contact.gd (new) | the law: `resolve(...)`, pure statics, the class verbs' numbers |
| scripts/spells/energy_bodies.gd (new) | live energy spell bodies: pooled, swept like SolidPieces (shared sweep helper), media, conductors, flow-round, crawl, ricochet, reflected rays; spell vs spell pairs. One node per courtyard, next to SolidPieces and Knockback |
| scripts/spells/solid_pieces.gd (solid-matter) | the scatter axis from SpellContact (mirror); Breakable.struck on every Breakable contact; the media test; LAYER_SPELL and Ward pane in `mask()` |
| scripts/ordan/vfx/spell_fx.gd, burst_fx.gd, beam_fx.gd, wall_fx.gd, nova_fx.gd | drawing follows the bodies: no closed-form impact frame; J from the SpellSpec; `on_impact` only for the contact's own collider; fronts with occlusion; wall media; spray from contact events |
| scripts/spells/knockback.gd | optional `way` in on_hit (the impulse direction) |
| scripts/spells/hit_queue.gd | a host-timed push for temporal delayed shares |
| Ward pane (with the Ward task) | a kinematic pane on its own layer, durability from J, the deflect bisector |
| scripts/contracts/net_msg.gd | **contract: needs the lead's OK.** `CONTACT` |
| data/schools.json | element.mass targets (1.2) and the grammar test re-baseline |
| data/solid_matter.json (solid-matter) | energy_contact no longer "pass" (1.2) |

**Order:**
1. SpellContact with its pure suite.
2. The SolidPieces axis and Breakable fixes, with the solid-matter workflow.
3. Energy Bolts.
4. Fronts (Burst, Nova).
5. Beam.
6. Wall media.
7. The Ward pane.
8. Spell vs spell.
9. Net events.
10. The film and the sheet.

Merge origin/vfx/solid-matter before each step.

## 12. Open questions for Guy

1. **Dodge vs "nothing passes through a body."** DESIGN gives the dodge 0.3 s in which "spells pass through you". The proposal: the
   dodging body is left out of spell sweeps for those 0.3 s (the dash itself is the miss). A spell that would overlap his silhouette in
   that window is drawn with a near-miss bend round the dash smear, so it never LOOKS like it passed through him. Guy decides.
2. **Reflected light and arcane ricochets can hit their own caster** after `caster_grace_s`. This is physical and readable, but it
   punishes casting at a polished wall. Keep it?
3. **counter_k 1.5 in clashes** makes the counter school win ties in the air, as its glyph does at the Ward. Keep it, or let momentum
   alone decide?
4. **Grazes push less (0.4-0.6 of head-on).** This is the physics Guy asked for, but it lowers the average push of a duel. The Knockback
   gains stay as tuned for head-on hits.
