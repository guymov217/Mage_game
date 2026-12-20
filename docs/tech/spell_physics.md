# Spell physics: every spell is physical

Guy's order (CLAUDE.md, "EVERY SPELL IS PHYSICAL", 20 Dec). His words: "אני רוצה שכל הקסמים יושפעו פיזיקלית, הכוונה שהם יושפעו
ממתקף והתנגשות ביריב לדוגמא, הדף, פיזור מהפגיעה וכו" (I want all spells to be physically affected: affected by momentum and by the
collision with the foe, for example knockback and scatter from the hit). DESIGN section: "כל קסם הוא פיזיקלי" (docs/DESIGN.md).

This file is the model. Status: **built in part on vfx/spell-physics (20 Dec): section 14 says what is built, what is not and
the gate numbers.** Revised once after a critic pass (section 13 answers every finding). The numbers live in three places:
- data/spell_physics.json: classes and their combining rules, the school map, surfaces, body normals, media, forms (with each form's
  momentum), spell vs spell, net, perf, test tolerances;
- data/tuning.json: the global scalars `spell_physics.*`;
- docs/tech/spell_physics_predicted.txt: every predicted number in this file, **generated** by tools/spell_physics_table.gd from
  Grammar.compose and the reference law (never typed by hand: critic C2). Rerun it after any change to the grammar, the data or the law:

      $G --headless --path . --script res://tools/spell_physics_table.gd -- --out=$PWD/docs/tech/spell_physics_predicted.txt

Every number is `impl` (chosen in design, to calibrate in the build). It builds ON the systems that already exist, and adds no second
one of any of them:
- **vfx/solid-matter:** SolidPieces, SolidMatter, data/solid_matter.json (stone, ice and water pieces: lodge, deflect, shatter, splash).
  SolidPieces' impulse and velocity math moves into the one law (section 3, H9); SolidMatter keeps choosing the verb.
- **The Knockback model:** docs/tech/knockback.md. Every push on a wizard goes through Knockback, which owns the body's inertia
  (59.3 kg) and gains. The contact law never models the body a second time (C3).
- **The hit path:** HitQueue, then SpellHits, then Fighter.apply_hit and HitChips (voxel loss, sever), one apply_hit per wizard per step.

Where this file and what is built disagree, the build wins and this file is updated after it, as knockback.md did.

## 0. The rule in one paragraph

Every spell, in every form, is a physical thing with a momentum `p` from the grammar (a Bolt's or a Raise's as built; every other
form's by the rule of 2.1, C1). It meets things by a real sweep at the real physics tick, never at a point or frame frozen at the cast.
At the first contact one law, `SpellContact.resolve`, decides four things for every school, form and surface:
1. how much momentum goes into the thing hit, as a vector. This feeds Knockback, or Breakable.struck, or a prop's impulse, or the Ward.
   A wizard's part is an immovable surface for the law (M infinite): his body's response is Knockback's alone.
2. what happens to the spell: it stops, lodges, wraps, grips, glances, splashes, spreads, reflects, arcs or ripples. The school's own
   action (lightning's jump, sound's ripple, psychic's echo, air's streams) takes its share of the INCOMING momentum first, so it plays
   at full strength on the most common hit, head-on (C4).
3. where the rest goes: the incoming velocity, relative to the struck point, mirrored over the struck surface's **smooth** normal (a
   capsule stand-in on a body, C5). Restitution and friction scale it, the momentum given away slows it, a cone widened by the surface's
   hardness spreads it, and the struck point's own velocity is added. The spray's count and speed come from the incoming momentum and the
   closing speed, so a crown sprays even when the remainder stops dead (C4).
4. what stays behind.

The school only chooses its **matter class**. The class sets the numbers and its own contact verb, so each school still reads as itself.
Nothing passes through a body. Spells that meet in the air collide by the same law plus the school reactions.

## 1. Matter classes

There are 20 classes. data/spell_physics.json `classes` holds, for each one:
- `mass_unit`: the target range of schools.json `element.mass` for its schools.
- `hardness`, `restitution`, `friction`.
- `absorb`: the share of the spell's mass that stays at the contact (sticks, soaks, lodges, grips).
- `verbs`, `head_on`, `graze`: what happens at a head-on contact and at a graze.
- `spray`: the scatter. `n` particles at `spray_p_ref_Ns` of INCOMING momentum (C4); `cone_deg` + `hard_widen_deg` x surface hardness; `speed_keep`
  for the cosmetic part; `gravity_k`; `life_s`.
- `e_own` (how much of its own bounce the class keeps on soft surfaces, L1) and `action` (arc, ripple, echo, streams: the share of the
  incoming momentum the class sends elsewhere before the contact, C4).
- `leaves`, `reads`, and `engine`: who builds it.

The combining rules are data `classes_rules` (section 3.1).

The matter classes reuse solid_matter.json's materials piece for piece. The class only adds what solid_matter has no word for: the
scatter axis, the surfaces, spell vs spell, and the energy schools.

| class | schools | hardness / e / friction / absorb | head-on | graze | scatter (what, cone) | leaves |
| --- | --- | --- | --- | --- | --- | --- |
| **stone** (solid, granular) | earth | 0.7 / 0.2 / 0.6 / 0.3 | pebbles and shards lodge, chunks stop and drop, shatter past the material's energy | glance, scrape | grit and flakes, 20° + 25° x hardness | rubble (ammunition), lodged flakes, dust |
| **brittle** | ice (blood crystal, alchemy glass) | 0.9 / 0.15 / 0.1 / 0.2 | lodge, snap at the tip, shatter as a fan **around the mirror axis** | slides off fast, frost streak | shards (live when big enough) and frost dust, 15° + 30° | melting shards, frost patch |
| **liquid** | water, blood (mud, magma, glue as subs) | 0 / 0 / 0.3 / 0.4 | splash crown in the surface plane; 40% soaks the part and its neighbours | a sheet runs along and leaves off the far edge | droplets, 35° + 30° | soaked robe, drips, puddle (conducts, freezes) |
| **plasma** | fire | 0 / 0 / 0.1 / 0.5 | flattens and spreads over the surface, licks round the part up to `wrap_deg` 110°, ignites | a flame tongue skids along, scorch streak | embers that rise (gravity -0.2), 30° + 20° | burn spot (Fire.tick), scorched cloth, smoke |
| **light** | light | 0 / 1 on shiny, 0 on matte / 0 / 1 - shine_eff x 0.9 | the absorbed share scorches; on a shiny surface (shine >= `live_shine_min` 0.3: metal, ice, glass, the Ward) the reflected share leaves as a LIVE ray along the exact mirror; on a matte robe it only glares | on shiny surfaces most reflects from 45° (Fresnel, 58% at 70°); on matte ones a glare skims along, bright streak | glints, 3° + 10° | glare spot, scorch streak |
| **electric** | lightning | 0 / 0 / 0 / 0.5 | a jolt; 50% of the INCOMING momentum jumps to the nearest conductor within `arc_m` 3 m in line of sight (never the caster); with none it grounds through him (folds into his blow), sparks along the mirror and a ground arc | skips along to the next conductor | sparks, 25° + 15° | entry and exit pits, fern burn |
| **gust** (air force) | air | 0.05 / 0 / 0 / 0.2 | breaks on him: 70% shoves him, 30% leaves as two OPEN streams round the silhouette that blow loose things away | bends away along the mirror and keeps going | pale dashed streaks, dust, grit, 40° + 15° | dust ring, flapping robe, loose things blown |
| **field** | telekinesis, levitation, gravity, space, size | 0.4 / 0 / 1.0 / 1.0 | a CLOSED lens contracts round the part and grips it (Knockback TK grip), then throws: all its momentum goes into the grip | the field bends round the part and drags it sideways (a turn) | none: the squeezed chips leave as one group, 2° | violet rim fading, a tidy chip cluster |
| **organic** | life, nature | 0.35 / 0.1 / 0.8 / 0.5 | thorns and stakes lodge, vines and roots wrap (transfer 0.5), never through | a thorn catches the cloth, a vine whips round | leaf bits, thorn tips, 25° + 20° | lodged thorns, vine wrap, sap |
| **metal** | metal | 0.85 / 0.3 / 0.4 / 0.2 | needles lodge, ingots stop and drop; the remainder bends toward metal within 1.5 m (magnetic) | ringing ricochet | sparks, filings, 15° + 25° | needles, ingots, filings (conducts) |
| **bone** | necromancy | 0.65 / 0.25 / 0.5 / 0.25 | splinters lodge or snap, big bones stop and bounce, a skull shatters along the mirror | scores the robe | splinters, 20° + 25° | bones (necromancy ammunition) |
| **edge** | blades | 0.85 / 0.2 / 0.15 / 0.2 | point first lodges; edge first cuts and slides off (slice along the tangential velocity); flat deflects | slices along, leaves along the mirror | fragments, sparks, 12° + 20° | embedded blades, slit cloth |
| **wave** | sound | 0 / 0 / 0 / 0.3 | 70% is the blow; 30% of the incoming momentum is a push-only ripple of `ripple_m` 1.6 m round the struck point (him included); brittle things in it take x1.5 | a ring travels along the surface | no particles: a dust ring, rings in the air, shaking | dust ring, cracks in brittle things |
| **mind** | psychic | 0 / 0 / 0 / 0.4 | the push lands, a ring crawls over HIS body to the head; 30% echoes (push only) to another head within 4 m in line of sight, else it folds into his blow | the ring skates toward the head | distortion motes and rings on the skin, 20° + 10° | fading halo on the head |
| **shade** | shadow | 0 / 0 / 0.9 / 0.3 | clings and wraps the struck side (90°), runs down and pools at his feet (a decal; slowing is a Guy question) | a clinging smear that drips | heavy smoke drops (gravity x2), 20° + 10° | shadow pool, darkened robe |
| **force** | arcane | 0.8 / 0.7 (keeps half on soft, `e_own` 0.5) / 0.2 / 0.1 | a hard bead: bounces back about 8 m/s off a robe along the mirror as ONE live body, else bursts into motes; splits in 3 on hard surfaces | clean ricochet | glyph motes, 10° + 20° | ring decal, motes |
| **temporal** | time | 0.3 / 0 / 0.5 / 0.2 | the blow lands in two beats (40% now, the rest after 0.35 s); the scatter hangs still 0.4 s, then falls on | slowed smear | sand grains that freeze, then fall, 25° + 15° | hanging grains |
| **phantom** | illusion | 0 / 0 / 0 / 1.0 | looks like the school it imitates until its first contact, where it STOPS (never passes through) and dissolves into shimmer, mirrored; it pushes nothing (`real_share` 0, DESIGN 498) | dissolves along the surface | shimmer motes (never live), 25° + 10° | nothing (the tell) |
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

### 1.2 Data changes the build makes (not made here)

1. **Matter schools with no mass.** schools.json gives necromancy, life, animation, beasts and alchemy `element.mass` 0, so the grammar
   gives them the lightest momentum while they throw bone, thorns and bodies. Blood has 0.2 and is a liquid like water, which has 0.6.
   The build sets them to `schools.<id>.element_mass_target`:
   - necromancy 0.5, life 0.3, blood 0.5, alchemy 0.5, animation 0.6, beasts 0.7.

   This is a **balance change** (M9): those schools hit harder and, through `spell.mass_speed_drag`, fly slower. The build re-baselines
   the grammar tests that pin momenta and lists it for Guy. The grammar stays the one source of momentum; this file never adds a second
   mass.
2. **Energy that "passes".** solid_matter.json `schools.<energy>.energy_contact` = "pass" contradicts the rule. The build replaces it
   with the class's contact verb (data/spell_physics.json is the reference) and widens test_solid_matter_data's allowed list. That file
   belongs to the vfx/solid-matter workflow, so the change is made there or merged after it, never duplicated.
3. **Schools.** schools.json has 27 schools; blades is a planned 28th (M10). The data test keys on schools.json, with blades optional.

## 2. Momentum

### 2.1 What a spell carries, per form (C1)

Today Grammar.compose (grammar.gd:401-435) sets `extra.momentum` only for Bolt and Raise; every other form has 0. The build gives every
form a momentum **in the grammar** (one place), with a grammar test per form. The grammar's `mass` for a non-Bolt form is already
`matter x power` (matter = `missile_mass_kg x (mass_floor + element.mass) x size_mass`, power with the standing x1.15, charge and the
channels under `casting.channel_power_cap`). `v_ref` is `spell.bolt_speed_mps[medium]` (22 m/s). `form_k` is data `forms.<f>.form_k`.

| form | p | medium fire / earth / air (generated) |
| --- | --- | --- |
| Bolt | as built: `mass x speed0`, the carry of a run | 22.8 / 63.8 / 18.2 |
| Raise | as built: `mass x spell.raise_speed_mps` | 9.3 / 26.1 / 7.5 |
| Burst | `mass x v_ref x form_k` (1.0) | 22.8 / 63.8 / 18.2 (knockback.md's Burst M is 24) |
| Nova | `mass x v_ref x form_k` (1.0), the ring's power for every target | 22.8 / 63.8 / 18.2 |
| Beam | a flux `F = mass x v_ref x form_k` (0.5) N s per s while held, 3 s cap | 11.4 / 31.9 / 9.1 per s |
| Wall | rising into something: `mass x raise_speed`; its media's stop and flow scale with power | 9.3 / 26.1 / 7.5 |
| Rune | its own: data/runes.json `rune.burst_J[size] x power x k` (EVERY RUNE IS DIFFERENT) | runes.json |
| Mark | `mass x v_ref x form_k` (0.25), only for cover and spells stopping it; transfer 0 on a wizard | |
| Orbit | per body `mass / copies x v_ref x form_k` (0.5) | |
| Tether | none: a joint; its pull is Knockback's drive; `tether.cut_J` cuts it | |
| Imbue | the weapon swing's own (Wrecksmith); the class only changes the contact | |

Mark, Tether and Orbit come from design/new-forms and are not in this grammar yet. Beam's `form_k` is a balance knob: 0.5 gives one and a
half medium bolts of push over a full 3 s hold.

- **m and v at release.** A Bolt's `m = p / v0` (the grammar's `mass_kg`). Pieces split m and p, and the **cast cap** holds: the
  primary blows of one cast never push more in total than `(1 + e_max) x p`, where `e_max` is the class's largest restitution against
  any surface (solid_matter `blow.cast_cap` becomes this, H8). Live secondaries are capped by their own momentum.
- **In flight** its velocity is integrated each physics tick: gravity for matter (solid_matter `fly.gravity`), a class drag where the
  class has one (a gust decays, light never does), homing, media and wells. The momentum at the contact is `m x |w|` at that tick.
- **SpellFx stops inventing J.** spell_fx.gd sets the same J (33.7) for every school. The Bolt's J becomes the SpellSpec's p (audit gap
  5). This re-baselines every school's push (earth x1.9, energy schools x0.54; M9, section 11). Knockback keeps `school_k` on top, so air
  still pushes more than it weighs (DESIGN's element table).

### 2.2 How much goes into the victim, how much the spell keeps

This is the law of section 3. For one contact with a wizard's part, a wall or the Ward (M infinite, C3):

    J_n = (m_s + (1 + e) m_r) |w_n|                         along -n
    J_t = m_s |w_t| + min(friction x (1 + e) m_r |w_n|, m_r |w_t|)   along w_t
    m_r w' = m w - J        (the spell keeps m_r w'; w' relative to the struck point)

- `m_s = m x absorb_eff` sticks (it gives all its momentum), `m_r = m - m_s` rebounds. At a graze most of a splash runs off instead
  of sticking: `absorb_eff = absorb x lerp(1, graze_absorb 0.3, s)` (H10).
- **A wizard's part is M infinite** (C3). Knockback already moves his 59.3 kg body with its own gains, calibrated for J = p
  (knockback.md 2.1). Modelling the part's inertia here too made great charged spells, the heaviest, give the smallest share. The
  reduced mass `mu = m M / (m + M)` stays for props (their RigidBody mass), severed parts (the part's mass) and spell vs spell.
- **The struck thing's velocity after is not invented** (L2): for a wizard v_out uses u (before the push); Knockback moves the body.

Predicted, medium Bolts, standing, uncharged (docs/tech/spell_physics_predicted.txt). Columns: p, m, v from Grammar.compose; J on a robe
head-on (share of p) and the kind; a 70° graze as a share of head-on; head-on with the foe stepping in at 3 m/s as a share of standing;
a static stone wall at 45° (J, the remainder's speed and angle from n); Knockback's whole-body push of the head-on J (dv, m/s; knock-down
from 3.5); the Ward cost; the head-on spray count.

| school | class | p | m | v | robe head-on | graze | toward | stone wall 45° | dv | Ward | n |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| fire | plasma | 22.8 | 1.25 | 18.2 | 22.8 (1.00), stop | 0.40 | 1.17 | 18.0, 9.4 m/s at 90° | 0.88 | 26.6 | 17 |
| water | liquid | 45.5 | 2.87 | 15.8 | 45.5 (1.00), stop | 0.42 | 1.19 | 37.5, 6.1 m/s at 90° | 2.69 | 34.0 | 36 |
| earth | stone | 63.8 | 4.43 | 14.4 | 66.9 (1.05), crown | 0.44 | 1.21 | 60.6, 3.0 m/s at 66° | 3.27 | 39.9 | 21 |
| air | gust | 18.2 | 0.97 | 18.7 | 12.8 (0.70), stop | 0.35 | 1.16 | 9.1, 13.2 m/s at 90° | 1.08 | 25.1 | 17 |
| ice | brittle | 36.4 | 2.18 | 16.7 | 38.0 (1.04), stop | 0.37 | 1.18 | 29.5, 8.5 m/s at 83° | 1.47 | 31.0 | 13 |
| lightning | electric | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 0.37 | 1.16 | 13.5, 13.2 m/s at 90° | 0.61 | 25.1 | 19 |
| telekinesis | field | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 1.00 | 1.16 | 18.2, 0.0 m/s at 0° | 1.35 | 25.1 | 0 |
| levitation | field | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 1.00 | 1.16 | 18.2, 0.0 m/s at 0° | 0.61 | 25.1 | 0 |
| metal | metal | 54.6 | 3.62 | 15.1 | 59.2 (1.08), crown | 0.41 | 1.20 | 51.7, 4.4 m/s at 64° | 2.60 | 37.0 | 20 |
| psychic | mind | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 0.36 | 1.16 | 13.3, 13.2 m/s at 90° | 0.61 | 25.1 | 8 |
| shadow | shade | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 0.46 | 1.16 | 16.8, 2.7 m/s at 90° | 0.61 | 25.1 | 13 |
| necromancy | bone | 18.2 | 0.97 | 18.7 | 19.4 (1.07), crown | 0.42 | 1.16 | 17.3, 4.7 m/s at 65° | 0.65 | 25.1 | 10 |
| life | organic | 18.2 | 0.97 | 18.7 | 18.5 (1.02), stop | 0.49 | 1.16 | 17.4, 2.8 m/s at 74° | 0.63 | 25.1 | 10 |
| blood | liquid | 41.0 | 2.32 | 17.6 | 41.0 (1.00), stop | 0.42 | 1.17 | 33.8, 6.8 m/s at 90° | 1.38 | 32.5 | 34 |
| arcane | force | 31.9 | 1.86 | 17.2 | 45.4 (1.43), scatter | 0.38 | 1.17 | 37.0, 8.5 m/s at 37° | 2.91 | 29.5 | 10 |
| time | temporal | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 0.41 | 1.16 | 15.3, 5.4 m/s at 90° | 0.61 | 25.1 | 15 |
| gravity | field | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 1.00 | 1.16 | 18.2, 0.0 m/s at 0° | 0.61 | 25.1 | 0 |
| space | field | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 1.00 | 1.16 | 18.2, 0.0 m/s at 0° | 0.61 | 25.1 | 0 |
| size | field | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 1.00 | 1.16 | 18.2, 0.0 m/s at 0° | 0.61 | 25.1 | 0 |
| illusion | phantom | 18.2 | 0.97 | 18.7 | 0.0 (0.00), stop | 0.00 | 0.00 | 0.0, 0.0 m/s at 0° | 0.00 | 25.1 | 10 |
| sound | wave | 18.2 | 0.97 | 18.7 | 12.8 (0.70), stop | 0.35 | 1.16 | 9.2, 13.2 m/s at 90° | 0.82 | 25.1 | 0 |
| nature | organic | 31.9 | 1.86 | 17.2 | 32.4 (1.02), stop | 0.49 | 1.17 | 30.4, 2.6 m/s at 74° | 1.09 | 29.5 | 13 |
| light | light | 18.2 | 0.97 | 18.7 | 18.2 (1.00), stop | 0.44 | 1.16 | 15.2, 13.2 m/s at 90° | 0.61 | 25.1 | 6 |
| animation | body | 18.2 | 0.97 | 18.7 | 19.3 (1.06), crown | 0.44 | 1.16 | 17.7, 3.9 m/s at 60° | 0.65 | 25.1 | 6 |
| beasts | body | 18.2 | 0.97 | 18.7 | 19.3 (1.06), crown | 0.44 | 1.16 | 17.7, 3.9 m/s at 60° | 0.65 | 25.1 | 6 |
Alchemy and chaos borrow the class of what they make or roll.

What this says:
- **Head-on, the victim takes the whole momentum** (1.00 for soft classes, 1.02-1.08 for the hard ones, which bounce off). Knockback's
  calibration (J = p) holds. Arcane takes 1.43: a hard bead that springs back (L1) pushes like a billiard ball. Air and sound give 0.70,
  because 30% leaves as streams or a ripple (which also reaches him at d = 0).
- **No uncharged medium Bolt knocks him down**: the largest dv is earth's 3.27 (< 3.5). Large uncharged water, earth, metal and arcane do
  (4.6-5.8), as DESIGN's "great ones knock him off his feet" asks.
- **A graze gives 0.35-0.49 of head-on** (field excepted: its grip at any angle drags him sideways, a turn). The spell flies on along
  the mirror with most of its speed.
- **A moving target changes the blow:** a foe stepping in at 3 m/s takes 1.16-1.21x; stepping away, less. A part turning into the hit
  (angular velocity x lever) counts the same way. u is clamped at `u_max_mps` 6 (L3).
- **Illusion pushes nothing** (DESIGN 498), but it still stops at the first contact.

### 2.3 Feeding Knockback (never a second push system)

The law gives a vector J, a point and a part. It goes through the hit path that already exists:
- **A wizard's part:** a **new HitEvent per contact** (never a shared one mutated, H6) through `HitQueue.push`, then `SpellHits.apply`,
  which calls `Knockback.on_hit(ev, f, part, J, at, way)` and then Fighter.apply_hit with HitChips.
  - `ev.velocity` = the relative velocity `w` (the blow's kind and the chips); `ev.mass_kg` = |J| / |w|, so `ev.momentum()` = |J|.
  - **`way`** (new optional argument, a signature change in knockback.gd, not a contract change) is J's direction. Knockback today
    flattens a push to the horizontal (`_hit`, `flat.length() > 0.3`, H7); with `way` it keeps the vertical part clamped to
    `way_vert_clamp` [-0.5, 0.7], so levitation's lift, gravity's down bias, a falling body and a pillar's angled lift survive.
  - **HitQueue keeps J as a Vector3** per entry and merges only blows of the **same cast** on the same part (vector sum, then the cast
    cap). Blows from different casts stay separate entries, so each keeps its school's element effect; HitQueue's one-blow-per-wizard-per
    step still holds and the second lands a step later (8 ms). Quadrature merging ends (H6, H3).
  - **One apply_hit per (cast, wizard) per step** (H5): a cast's arcs, echoes, secondaries and live pieces that reach the same wizard in
    the same step fold into that blow's J and chips.
- **Push-only blows** (no SpellHits.area craters, no apply_hit): the sound ripple, the psychic echo, the gust streams on loose things,
  the time school's delayed beat, the Ward's push on its holder. They go through a new `Knockback.push_only(f, P, way, at)` (the `_push`
  path that exists), counted in the budget (H5).
- **Energy Burst and Nova:** one `Knockback.on_blast` per wizard at the form's p x his unblocked share (section 6).
- **A telekinesis field:** `Knockback.on_hit` with "telekinesis" already grips and throws; the law decides how much and which way.
- **A Breakable:** `Breakable.struck(at, |J|, J dir)` with J summed per (cast, Breakable) per step (H3).
- **A RigidBody prop:** `apply_impulse(J, at - origin)`, J from the reduced mass.
- **The Ward:** section 4.4.

### 2.4 Slowed or stopped

- After a contact the spell keeps only `m_r x w'`.
- If `|w'| < spell_physics.stop_mps` (1 m/s), it ends there with the class's stop verb: lodge, drop, pool, wrap, grip, dissolve.
- Through a **medium** (a fire, air, TK or water wall, a steam or shadow cloud, a beam's stream, a blast front) it loses
  `stop_Ns_per_m` x the metres crossed and gains `flow_Ns_per_m` x metres along the medium's flow (4.3).
- A spell that meets nothing flies on until the first collider, for at most `miss_life_s` 2.5 s, then fades by class: a fire bolt gutters
  to embers, a gust thins to dust, a stone falls. It never plays its impact in empty air (audit gap 1).

## 3. The contact law and the scatter

`SpellContact.resolve(cls, m, v, at, n, struck, out)` is a new pure static function (scripts/spells/spell_contact.gd) in the style of
SolidMatter.resolve. It writes into a **pooled result object** `out` (a ring of 128 reused SpellContact.Result, L5): `{kind, J: Vector3,
m_r, w_out, v_out, cone_deg, n_spray, spray_speed, live_n, action_share, leaves}`. It is the **one** impulse and velocity core: SolidPieces
calls it from `_contact` (its own `blow_k`, `glance_keep` and `stop_share` become this law, H9), and SolidMatter.resolve keeps only
choosing the verb (lodge, snap, glance, deflect, shatter, splash). This is agreed with the solid-matter workflow and made after merging it.
tools/spell_physics_table.gd holds the reference implementation the tables use; the build moves it here and the tool calls it.

### 3.1 Steps

1. **The normal** (C5). World geometry: the collider's face. **A wizard's part**: the BoxShape3D only finds the contact; the normal
   comes from the part's smooth stand-in (data `body_normals`): a capsule along the box's longest axis with the mean of the two shorter
   half-extents as radius (a sphere for the head and hands). `n = normalize(at - nearest point on the axis segment)`, and `at` is
   projected onto the stand-in. Pure math on the part's cached transform and size.
2. **Relative motion.**
   - u = the struck point's velocity: `linear_velocity + angular_velocity x (at - origin)`, read before Knockback pushes in this step
     (SpellContact runs at the spell bodies' priority, before HitQueue drains), clamped to `u_max_mps` 6 (L3). 0 for static things.
   - w = v - u; w_n = w . n (negative when approaching); w_t = w - w_n n.
   - Incidence alpha = angle between -w and n: 0 is head-on, 90 is a full graze. s = smoothstep(head_on_deg, graze_deg, alpha).
3. **The class action** (C4). If the class has an `action` with a target (data `classes.<c>.action`: lightning's conductor, psychic's
   other head; sound's ripple and air's streams always), its `share` of the INCOMING momentum leaves for it now: `q m w`. The law
   continues on `m' = (1 - q) m`. No target: q = 0 (the share grounds through him).
4. **Split the mass** (data `classes_rules`).
   - `absorb_eff = absorb x lerp(1, graze_absorb, s)` (field: 1 at every angle). m_s = m' absorb_eff sticks; m_r = m' - m_s rebounds.
   - e = `class.restitution x lerp(surface.restitution, 1, class.e_own)` (L1: arcane keeps half its own bounce on cloth);
     friction = `sqrt(f_class x f_surface)` (as Jolt combines friction).
   - Light: on a shiny surface (shine >= `live_shine_min` 0.3) `shine_eff = shine + (1 - shine) x smoothstep(45, 90, alpha)` (Fresnel;
     58% at 70°, L6), e = 1, friction 0; on a matte one shine_eff = shine and e = 0 (a glare that skims). absorb = 1 - 0.9 shine_eff,
     then the graze rule as above.
5. **Impulse on the struck thing.** With `k = M / (m' + M)` (1 for M infinite):
   `J_n = (m_s + (1 + e) m_r) |w_n| k` along -n; `J_t = (m_s |w_t| + min(friction (1 + e) m_r |w_n|, m_r |w_t|)) k` along w_t.
   Then the cast cap (2.1). Phantom: J x `real_share` (0).
6. **The remainder's velocity after, from conservation** (H8). In the struck thing's frame before the contact:
   `m' w - J = m_r w' + m' J / M`, so `w' = (m' w - J - m' J / M) / m_r` (relative to the struck thing after). With M infinite,
   `m_r w' = m' w - J`, which gives exactly `w'_n = e |w_n|` out of the surface and the tangential part slowed by friction, never
   reversed. w' is always derived from this identity, so a capped J recomputes w' and the identity holds exactly.
   - In the world: `v_out = u + J / M + w'` (for a wizard, `u + w'`).
   - **This is the mirror:** the incoming direction reflected over n, scaled by restitution and friction, slowed by what was given away,
     carried by the struck thing's motion. On a static surface with e = 1 and no friction it is exactly the optical mirror.
7. **What kind.** `|w'| < stop_mps`: the stop verb. Head-on (alpha < 25°) and `|w'| < crown_k x |w|`: a **crown**, which sprays in the
   surface's plane, lifted `crown_lift_deg` 20°. Graze (alpha > 65°): a **glance**, ONE body with v_out. Between: the class's
   **scatter** around v_out.
8. **Cone.** `theta = min(cone_max_deg, (cone_deg + hard_widen_deg x hardness_surface) x lerp(1, graze_narrow, s))`. A harder surface
   spreads it wider; a graze narrows it to a jet along the mirror; samples that would go into the surface are reflected out.
9. **Count and speed** (C4).
   - `n = round(spray.n x FxRecipes.count_mult(size, charge) x (m |w| / spray_p_ref_Ns)^spray_p_exp)`: from the INCOMING momentum, so a
     head-on crown, the most common hit, has its full spray.
   - Each particle's speed is `max(|w'| x speed_keep, crown_speed_k x |w_n|) x jitter` (`crown_speed_k` 0.35, `spray_speed_jitter`).
   - Gravity is the class's `gravity_k` (embers rise, shadow drops fast).
   - Cosmetic particles carry no momentum: they are the drawing of the stuck and stopped shares, so they do not enter conservation.
10. **Live or cosmetic.**
    - A remainder or secondary is **live** (swept; it can hit, push and be hit) when it carries at least `live_min_share` (0.15) of the
      incoming momentum and is at least solid_matter `sweep.min_piece_m` (4 cm), or is a reflected ray (on a shiny surface) or a
      ricochet bead. At most `live_max_per_contact` 4 and `live_max_scene` 16.
    - Live secondaries split `m_r w'` exactly. They are owned by the cast (owner id, caster grace solid_matter `caster_grace_s`, the
      cast's one sever token, M7). Shards that SolidPieces marks `q.hits = 1` today get their one strike back when live (H8).
    - Everything else is cosmetic (it never pushes) and never starts inside a body (10.1, M2).
11. **The class's own verb** runs on top with the same J and v_out (3.3).

### 3.2 Grazing vs head-on, the moving target, the turning target

- **Head-on** is the class's full verb: stone stops and drops; ice lodges, or shatters into a crown; water crowns; fire flattens,
  spreads and wraps; air shoves and breaks round him; telekinesis grips; sound ripples; psychic crawls; shadow pools; lightning jumps.
- **Grazing** keeps one body: it leaves along the mirror with most of its speed, gives 0.35-0.49 of the head-on push (a turn, not a
  shove), and leaves a streak on the surface (scorch, frost, scrape, slit cloth, a wet stripe).
- **A moving target** is in w: running into a spell hits harder, running away softens it; the scatter is carried with his motion, so
  spray off a man running sideways streams sideways; the struck point is where the sweep met him (audit gap 6).
- **A turning or falling target** adds angular velocity x lever to u (clamped). A shoulder swinging toward the spell pushes more and
  sprays forward; spray off a man falling onto a fire bolt goes down.
- **The normal is the visible surface's** (C5): a hit on the side of the rounded chest is a graze there, as it looks.

### 3.3 The class verbs (on top of the law)

| class | verb | rule |
| --- | --- | --- |
| stone, brittle, metal, bone, edge, organic, body | as SolidPieces | solid_matter.json decides lodge / snap / glance / deflect / shatter / splash / wrap / bump; the impulse and velocity are this law's (H9). **Shatter fans round the mirror, not the normal** (SolidPieces._shatter). Metal's remainder bends `mag_bias` toward metal within `mag_m`. Edge: point-first lodges, edge-first cuts along w_t |
| liquid | splash | crown head-on, a sheet along the mirror otherwise. `absorb` soaks the part and its neighbours (solid_matter splash.part_share); the rest pools. Subs: mud sticks and slows; magma also burns (plasma); glue sticks the part to the next thing |
| plasma | spread, wrap | spray biased along the surface (the tangent part of v_out plus a lift). Flame tongues run over the struck body's hull up to `wrap_deg` 110° round the part, drawn on the hull pushed out `wrap_hull_m`: they lick round his edges and never come out through his far side. Ignites (Fire.tick) |
| light | reflect | on shiny surfaces the reflected share is a LIVE ray along the exact mirror, `reflect_max` 1 more bounce; it can hit the caster after his grace, his foe or another spell (Guy question 2). On matte ones a glare skims along the surface (cosmetic) |
| electric | arc | `arc_share` 0.5 of the INCOMING momentum jumps to the nearest conductor within `arc_m` 3 m: wet parts, metal, puddles, lodged metal, a wet foe. Candidates from the known lists (fighters' parts, metal Breakables, puddles), nearest by distance then stable id (fighter index, part name), never the caster, with **one line-of-sight ray** (no jump through cover or a Ward, M8). The jump is a second contact with the law at the conductor. With none it grounds through him: the share folds into his blow; sparks along the mirror and a short ground arc are cosmetic |
| gust | flow round | 30% of the incoming momentum (`stream_share`) leaves as 2 OPEN streams along the struck body's hull to both sides (perpendicular to w in the plane of w and the body's up), carrying dust; they push loose things and props they meet (push only), never him. Never a closed ring |
| field | grip | all its mass sticks at every angle. The push is Knockback's TK grip (`knockback.tk_*`), with J's direction (`way`) as the throw. Levitation tilts `way` by `lift_bias` up; gravity by `down_bias` down (well pulls on loose things: Guy question 8); space sends the throw out of a rift; size rescales the struck loose thing. **The chips it squeezes out leave as ONE group along J (the throw way)**, spread `spread_deg` 2°: the field has no remainder, so no mirror (M11) |
| wave | ripple | `ripple_share` 0.3 of the INCOMING momentum is a **push-only** blast of radius `ripple_m` at the contact (Knockback blast falloff; him included at d = 0; no craters, no apply_hit, H5). Brittle Breakables in it take x `resonance_k` |
| mind | crawl, echo | a ring travels over HIS hull to the head (drawing, on the hull pushed out `wrap_hull_m`); `jump_share` 0.3 echoes as a **push-only** hit on another head within `jump_m` in line of sight, never the caster (M8; damage is a Guy question); else it folds into his blow |
| shade | cling, pool | the remainder runs down the struck surface (gravity x2) and pools at his feet as a decal of `pool_m` (slowing is a Guy question) |
| force | ricochet | the remainder leaves as ONE live bead along v_out while it is live (off a robe about 8 m/s back); on hardness >= 0.7 it splits into `split_n` 3 |
| temporal | delay | `now_share` 0.4 of J lands now (with the chips), the rest after `delay_s` 0.35 s as a push-only beat on the host clock. The scatter hangs still `hang_s` 0.4, then moves on (the two beats are a Guy question) |
| phantom | dissolve | stops at the first contact and dissolves; J x `real_share` 0 (DESIGN 498); no live secondaries |
| borrow | as rolled / made | chaos takes the rolled school's class per piece (and can never be deflected, DESIGN 504, 1209); alchemy takes the made material's (SolidMatter.alchemy_material); an explosive lump is a push-only blast of `blast_J` |

## 4. Props, walls, breakables, the Ward

The same law applies everywhere (CLAUDE.md: everything breaks). Only the surface changes (data/spell_physics.json `surfaces`):

| surface | hardness | e | friction | shine | conducts | M in the law |
| --- | --- | --- | --- | --- | --- | --- |
| robe (skin until the clothes layer lands, M10) | 0.25 | 0.35 | 0.6 | 0 | when wet | infinite (C3) |
| skin | 0.3 | 0.3 | 0.5 | 0.05 | when wet | infinite (C3) |
| metal armour / props | 0.9 | 0.7 | 0.3 | 0.6 | yes | a part: infinite; a prop: its mass |
| wood | 0.45 | 0.4 | 0.6 | 0 | no | infinite (Breakable) |
| stone (masonry, floor) | 0.8 | 0.6 | 0.7 | 0.05 | no | infinite (Breakable) |
| ice | 0.75 | 0.6 | 0.05 | 0.5 | no | infinite (Breakable) |
| glass | 0.85 | 0.6 | 0.2 | 0.7 | no | infinite (Breakable) |
| water (puddle, basin) | 0 | 0 | 0.1 | 0.35 | yes | medium |
| cloth (banners, rugs) | 0.05 | 0.05 | 0.8 | 0 | no | its mass |
| the wizard's Ward | 1.0 | 0.6 | 0.2 | 0.5 | no | infinite (4.4) |
| the academy's ward | 1.0 | 0.8 | 0.1 | 0.4 | no | infinite |

The surface comes from the collider's material: VoxelPart (robe or skin from the clothes layer), Breakable material, the ward groups.

### 4.1 Breakables (gap 3, H3)

**What SolidPieces does today:**
- It pushes only RigidBodies. A Breakable is a StaticBody, so it takes nothing: the wooden screen lost 0 hp to stone, ice and water in the
  audit.
- `_on_bolt_piece` still calls `on_impact` for a contact that is neither a body nor the floor, so a lab-style executor pushes the dummy
  behind the screen.

**The fix:**
- Every contact on a Breakable is summed, as a vector, **per (cast, Breakable) per physics step** (a beam's per `beam_agg_s` 0.1 s
  window), then ONE `Breakable.struck(at, |J|, J dir)`. Breakable does `hp -= J² x 0.1` above `J_MIN` 7 N s, so splitting a blow into
  rays or ticks would fall under J_MIN or lose its square (H3); summing first keeps a Burst and a Beam as strong on cover as on a man.
  - A medium earth bolt (60.6 N s at 45°) breaks a 140 hp wood panel at once (367 hp of damage).
  - A medium fire bolt (18-23 N s) chips it (32-52 hp) and sets it alight.
  - A medium fire Beam held 1 s: one 1.1 N s blow per window (under J_MIN); summed per second it is 11.4 N s. So a Beam's windows on a
    Breakable keep summing (one accumulator per (cast, Breakable)) until the sum passes J_MIN, then strike once and reset: about one
    7 N s blow every 0.6 s, 4.9 hp each, with the fire's ignition on top.
- A spell's blow lands on **what it touched, and nothing else**: `on_impact` is called only with the contact's own collider.
- This applies to SolidPieces (vfx/solid-matter's code: fix it there, or here after merging) and to the energy bodies from the start.

### 4.2 Walls of matter, props, the floor

- **Earth, ice, metal, bone and wood walls** are Breakables, so the law applies with their surface. A stone bolt at 45° on a stone wall:
  60.6 N s into the wall, and the stone leaves at 66° from n at 3.0 m/s, then drops.
- **Props** (RigidBody crates, chairs, barrels) get J as an impulse at the point, J from the reduced mass: light props fly, and the spell
  keeps more when M is small.
- **The floor** is stone. A spell that hits the floor craters the top layer (structure rules), scatters along the floor's mirror (a low
  skim), or pools if it is liquid or shade.

### 4.3 Media: walls and clouds that are not solid

Fire, air, telekinesis, water, steam, shadow and sound walls, beam streams and blast fronts are media. They are **analytic volumes**
from the wall's own data (a box per wall segment), tested per tick per body (segment vs box) in GDScript (M3): not Area3D, not
cast_motion (which ignores areas by default and with areas on stops at the edge as at a wall). A spell body inside one changes each tick:

    p -= stop_Ns_per_m x d_crossed x power      (along its own way; at 0 it stops inside)
    p += flow_Ns_per_m x d_crossed x power      (along the medium's flow)

The deflection therefore depends on momentum (`media` in the data; medium walls, power 1):
- **Air wall** (flow 25 N s per m up, 0.4 m thick): adds 10 N s up. After the wall's own slowing (8 N s per m), a fire bolt (22.8 N s) leaves bent
  about 27° up; a stone bolt (63.8) about 9°; a great charged earth bolt hardly bends. It replaces the fixed 55°.
- **TK wall:** grips (stop 20 N s per m) and bends sideways (flow 30), replacing the fixed 38° and x0.22.
- **Water wall:** stop 60 N s per m. It stops a fire bolt inside it (24 N s over 0.4 m > 22.8), which becomes steam (section 5); it slows
  a stone bolt from 64 to 40 N s and soaks what crosses.
- **Fire wall:** barely slows (5), heats and ignites.
- **A blast front** (Burst, Nova) is a moving medium: it pushes a live bolt it crosses outward by the blast's share (M6).

The bent missile stays LIVE: it can still strike. Solid matter pieces test media too, so a stone no longer flies through a water wall.

### 4.4 The wizard's Ward (H1, H2)

**What it stops does not change.** `Knockback.ward_check`'s direction rule stays the coverage test (DESIGN "הגנה והתחמקות": the Ward
stops every spell from the front). A pane covering only the head, chest and forearms would open the legs to it: a balance change the
design does not make (H2).

**Where it meets the spell.** The contact point and normal are those of the **curved pane** WardFx draws (`vfx.ward.curve_deg`,
`size_m`), extended over the front hemisphere where ward_check says it covers: a shot at the shins meets the pane's surface continued
down (Guy question 6: whether the drawn pane should grow there too). The pane is not a physics body; the contact is math against its
surface, so it adds no layer and no query.

**Rewind.** DESIGN (1197, 1256) rewinds the host up to `defense.rewind_ms` 150 for the Ward, deflect and dodge. Each Ward keeps a ring of
20 poses (one per physics step); the host checks a contact against the pose rewound by the guest's latency, as the dodge does.

What a contact on it does:
- **The spell** scatters off the pane by its class, by the law with M infinite: fire flattens and spreads over it; water crowns on it;
  stone stops and drops in front of him; light reflects as a live ray (the Ward is shiny); lightning arcs to the nearest conductor (not
  through the Ward to him); air breaks round the pane's edges; telekinesis grips the pane and drags it (a turn of the holder).
- **The holder** gets `defense.ward_push` 0.5 x the **incoming normal momentum** `m |w_n|`, once, through `Knockback.push_only` (H1). It is
  computed from the incoming momentum, not from J (which includes the bounce), so a bouncy spell, a counter deflect or a reflected light
  ray never pushes him more than half. `Knockback.ward_k` is not applied a second time, and a warded contact **never** goes through
  SpellHits.apply: no apply_hit, no chips, no wound behind a Ward.
- **Durability, from the incoming momentum p** (not J, so an arcane bead costs what a stone of the same p costs):
  - uncharged: `lerp(ward_bolt_damage 25, 40)` over `ward_p_range` [18, 64] (the lightest and the heaviest uncharged medium bolts,
    generated), clamped to [25, 40]. Every uncharged bolt of every size costs 25-40, as DESIGN says (C2).
  - charged: that x `charge^ward_charge_exp` (2). A great charged spell (charge 2.5) costs 156-250 of 100: it breaks the Ward at once
    (DESIGN: "קסם גדול וטעון שובר אותו בבת אחת"). Charge 1.5 costs 56-90.
  - Medium fire 26.6, water 34.0, earth 39.9, metal 37.0, energy schools 25.1 (generated).
- **The counter-glyph deflect** (`defense.deflect_power` 0.7) is the same law: the pane's normal becomes the bisector
  `n' = normalize(aim - v_hat)` and the contact uses `ward_deflect_e` 1 and no friction, so the mirror over n' is exactly the aim. The
  returning spell is the same live body with `deflect_power` x its momentum. The holder's push is still half the incoming normal
  momentum. Chaos can never be deflected (DESIGN 504, 1209): a chaos body meets a deflect as a plain Ward contact.
- **What it does not cover** (ward_check says no: from behind or the side) hits him as if unwarded. A blast's unblocked share is decided by
  target rays (section 6), which the Ward does not stop (blasts reach round it, DESIGN).

### 4.5 The academy's ward

A static surface (hardness 1, e 0.8): it shimmers where struck and returns the spell along the mirror.

## 5. Spell vs spell in the air

Every live spell body is tested against every live body **of another cast** each tick (M6):
- **Broadphase:** sort-and-sweep along x of the bodies' swept bounds, skipping same-cast pairs: about 10-30 narrow tests in a duel, not
  276.
- **Narrow test:** the closest approach of the two bodies' **relative** motion within the tick (both move linearly over it) less than
  r1 + r2. Pure math, no physics query.
- **Order within a tick:** the earliest time of impact wins, a body contact before a clash at equal times.
- **Held orbs (draw-then-aim) are not clash targets** (M5). A held orb has v about 0, so any spell would "break" it at the caster's hand.
  It is anchored to the caster: a spell that meets it meets his hand (a body contact). Whether a charging orb can be shot is a new
  mechanic and a Guy question (5).
- **Fronts and beams** take part as media (4.3): a Burst or Nova front pushes a bolt it crosses; a beam's stream bends a bolt. A named
  reaction between a front or a stream and a body still makes its product.

The order of resolution (data `spell_vs_spell.order`):

1. **A named reaction.** interactions.json `pairs` / `order_rules` / `matrix` with kind "named". The subject is the body with the larger
   momentum, the payload the other.
   - It makes **one product** at the meeting point, of mass m1 + m2 and velocity (p1 + p2) / (m1 + m2) (perfectly inelastic). Two
     equals meeting head-on leave the product hanging where they met; a strong one carries it on.
   - **Ownership:** the product belongs to the subject's caster (kill credit, deflect); caster grace applies to both casters; it has a
     sever token only if both inputs still had theirs (M6, M7).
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
   momentum.
3. **A mechanical clash.** The two-body law along the line of centres, with e = e1 x e2 and friction as the geometric mean, and the
   reduced mass. Each body loses |J|. A body whose loss |J| / p_i >= `break_share` 0.8 breaks into its class's scatter at the contact; the
   other flies on, bent and slowed. Generated, medium Bolts head-on:
   - fire vs fire (22.8 each): J 22.8, both break;
   - earth (63.8) vs fire (22.8): J 31.8; the fire bursts into embers along the mirror, the stone flies on at 7.2 m/s;
   - earth (63.8) vs ice (36.4): J 46.8; the ice shatters, the stone flies on at 3.8 m/s;
   - water (45.5) vs air (18.2): J 25.1; the gust breaks, the water flies on at 7.1 m/s.

   **counter_k** (L7): a school whose schools.json `counter` is the other school (fire.counter = water means water beats fire) clashes
   with `counter_k` 1.5 x its momentum. Never for self-counters (alchemy, size) or the same school. Named reactions come first, so it
   applies only to pairs that have none (Guy question 3).
4. **Beam vs beam: the struggle.** The two streams end at one meeting point, which moves toward the weaker flux at
   `struggle_mps` x (F1 - F2) / (F1 + F2). Both classes spray there. The 3 s cap ends it, and whichever stream remains goes on.
5. **A bolt crossing a beam:** the stream is a medium (`media.beam_stream`). A light bolt is pushed aside; a heavy stone crosses, bent.
6. **Orbit intercepts:** orbiting bodies are live bodies. The matrix's `intercept` kind picks the verb, and the law gives the numbers.

## 6. Per form

| form | the spell's body | how it finds contact | how the law applies |
| --- | --- | --- | --- |
| **Bolt** | one EnergyBody, or a SolidPieces piece for matter, from the wand tip at release (draw-then-aim) | a sphere cast of its radius each tick when "near": math against fighters' AABBs and the Breakables list, the floor an analytic plane (M4); else a ray of its motion | the law at the first contact; the remainder flies on as its class says; a miss flies on (2.4). It may sever (the cast's one token) |
| **Burst** | matter: SolidPieces as built (pieces cut at bodies). Energy: a front **for drawing only** | per target inside the radius (each wizard, each Breakable), **k target rays** from the centre to its parts (wizards `target_rays` 7: head, chest, pelvis, both upper arms, both thighs; Breakables 3), once, when the front first reaches it (H4) | share = unblocked rays / k. A wizard: ONE `Knockback.on_blast` at power p x share (Knockback's falloff by distance on top). A Breakable: ONE `struck(at, p x falloff x share)`. Cover shields what it covers (audit gap 7); the Ward does not (DESIGN). Each unblocked ray's contact point is where its scatter leaves |
| **Beam** | a stream with flux F (2.1), 3 s cap kept | 1 ray per tick, plus up to `reflect_max` reflected rays | contacts summed per (cast, collider) over `beam_agg_s` 0.1 s windows: each window is ONE contact of the law on F x window, one Knockback blow, one Breakable.struck (H3). The spray is a **continuous emission** at `spray.n x (F / spray_p_ref_Ns)^spray_p_exp` per s along the mirror. Fire spreads over the surface, water pushes like a hose, stone pebbles lodge and pile (solid_matter beam), light reflects as a live beam up to `reflect_len_m` on shiny surfaces, lightning arcs. Beam vs beam: the struggle |
| **Wall** | matter walls: Breakables; others: analytic media boxes | spell bodies test both | surfaces: the law; media: stop and flow per metre (4.3). A rising wall pushes like Raise. A water wall's wash stops at a body and splits round it (solid_matter wall) |
| **Nova** | a ring front from the caster, drawn | target rays as Burst, when the ring first reaches each target | as Burst: one on_blast per wizard at p x share, one struck per Breakable. Matter rings are cut per target and heave beneath his soles (solid_matter ring_cut) |
| **Rune** | the rising matter or field (RuneTrap) | as RuneTrap | the rune's own push spec and tiers stay (data/runes.json `dirs`, EVERY RUNE IS DIFFERENT): the law adds only the scatter at the stepper's contact, with his velocity in w. Scaling the push by his speed would change the tiers: a Guy question (8). Traps never sever |
| **Raise** | a rising pillar (rigid) or a summon (body class) | Jolt contacts | the pillar's rising velocity is the striking surface's: a pillar under a wizard lifts or throws him (`way` keeps the lift, H7); a summon bumps and latches |
| **Imbue** | the hand, wand or item as a weapon of the class | Wrecksmith weapon contacts | the weapon blow, then the class's scatter at the contact (a stone fist sheds grit along the mirror) |
| **Mark** | a dart | as Bolt | sticks with transfer 0 (the mark is not a hit), but cover and spells still stop it. Its detonation is the detonating spell's contact |
| **Tether** | a cord: segments with joints at the ends | spell bodies test the segments (math, as media) | a spell meeting the cord: the law with the cord as a cloth-like surface (`tether.cut_J` cuts it). The cord's pull is Knockback's per-step drive |
| **Orbit** | each orbiting body is a live body | as Bolt | its strike is the law; its intercepts are spell vs spell |

## 7. Networking (H11, M1)

**The host decides** (DESIGN "מה עובר ברשת"; data `net.authoritative`): every contact's outcome; J with its target, part and point; live
secondaries; spell vs spell outcomes; Ward durability; delayed beats; Breakable damage. Guests run **no gameplay** queries.

**No new message type.** HIT already carries a HitEvent. The build adds optional contact fields to it: `{kind, n, J (vector), v_out,
live: [{id, m, v}]}`, quantized by `net_quantize` (1 cm, 1°, 0.1 N s). Contacts with no wizard (walls, cover, props) go as HIT with no
fighter. It is still a contract change (HitEvent, NetMsg) and needs the lead's OK. Knockback's own KNOCK carries the push.

**Rates.** A beam sends its contacts aggregated at `net_beam_hz` 20 (about 1.3 KB/s per beam instead of 7.7). A Burst or Nova sends ONE
message per cast with each target's share.

**Spells in flight.** Live bodies ride in STATE (30 Hz, quantized) **only while their motion is not ballistic**: homing, in a well or
a medium, bent by metal, a held stream. Ballistic bodies are sent at spawn and at each contact, and guests integrate them.

**Nothing is drawn through a body on a guest.** Guests draw the remote spells and the remote foe on the **same interpolated time base**
(both delayed by the interpolation delay). They run cosmetic-only sweeps against the interpolated silhouettes: a drawn spell that
reaches his surface stops there and holds its contact frame until the host's HIT arrives (normally within the same interpolation window),
then plays it. If the host says miss, the drawn spell continues.

**Cosmetic scatter is seeded on the CPU, not the GPU** (M1). VoxelEmitter is GPUParticles3D: positions cannot be read headless and differ
across GPUs, drivers and frame rates. Determinism is defined on the **plan**: `VfxSeed.rng(cast_id, "contact", contact_index)` gives the
count, and each particle's direction, speed and size, from the event's quantized fields. The Steam Deck draws a seeded prefix of the same
list (`cosmetic_max`). Cosmetic particles never feed back into gameplay (solid_matter `net.cosmetic`).

**No hitstop in networked duels** (CLAUDE.md, Guy 18 Dec). Offline modes keep `feel.hitstop_ms` on the local presentation clock only.

## 8. Performance budget

The target is a 1v1 duel at 60 fps on a mid PC and on the Steam Deck, with physics at 120 Hz (two steps per frame). Gameplay queries run
only on the host and must be identical on every machine, so **the Deck's budget is the budget**. Only cosmetic counts scale by machine.

| what | budget (per physics step unless said) | key |
| --- | --- | --- |
| spell physics time on the host (sweeps, contacts, pairs, media, normals) | <= 1.0 ms, the Deck included | `cost_ms_step` |
| **Fighter.apply_hit** | at most 1 per wizard per step (HitQueue) and 1 per (cast, wizard) per step; everything else folds in or is push-only (H5). apply_hit costs 2.6-3 ms on a limb and 14 ms on a first trunk blow (hit_queue.gd), so it is outside the 1 ms and counted, not timed | `perf.apply_hit` |
| live spell bodies in the duel | <= 24 | `bodies_max` |
| sphere casts | <= 24, only for bodies "near" by math (M4); the rest use rays | `shape_casts_per_step` |
| rays | <= 64: target rays once per target per Burst or Nova (2 wizards x 7 + Breakables x 3), 1-2 per Beam, line-of-sight rays for arcs and echoes, far bodies | `rays_per_step`, `target_rays` |
| solid pieces | as solid_matter: <= 48 sweeps per cast per step, particle colliders <= 32 in the scene | solid_matter `sweep.*` |
| spell vs spell | sort-and-sweep, same-cast pairs skipped: about 10-30 narrow tests at 3-5 µs on the Deck (0.05-0.15 ms) | `perf.pairs` |
| media | segment vs box, <= 4 walls x 24 bodies | `perf.media` |
| live secondaries | <= 4 per contact, <= 16 in the scene | `live_max_*` |
| cosmetic scatter particles alive | <= 2048 mid PC, <= 1024 Deck (GPU particles / VoxelEmitter, pooled) | `cosmetic_max` |
| pools | bodies 48, contact results ring 128, spray emitters 24, decals 64, Ward poses 20 x 2; nothing allocated per contact (L5) | `perf.pools` |

When a budget is exceeded: far bodies stay on rays; the oldest cosmetic-able secondaries become cosmetic; a Burst's Breakable rays drop
to 1 each. The gate counts queries, narrow tests and apply_hit calls per step; it does not time them (flaky headless). A probe times them
on the Deck profile.

## 9. Air vs telekinesis, and every energy school reads as itself

**Air vs telekinesis** (Guy's order), in physics as well as in drawing:

| | air (gust) | telekinesis (field) |
| --- | --- | --- |
| contact | an instant shove (70% of p); 30% breaks into two OPEN streams round him that blow loose things away | a CLOSED lens contracts round the part and grips it |
| timing | instant | a hold (knockback.tk_grip_s / tk_hold_s), then the throw |
| scatter | wide: cone >= 30° plus `hard_widen`; streaks, dust and grit; loose things scatter and bend away | none spread: squeezed chips and held things move as ONE group along the throw, spread <= 5° |
| graze | bends away along the mirror and keeps going | drags him sideways (a turn); the lens slides on |
| through a wall | the air wall's flow lifts missiles by momentum | the TK wall grips (slows), then bends |
| body | limbs splay (knockback.air_splay) | the body goes as one (no spread) |

Each energy school is defined by its verb, never only by colour:
- fire spreads and wraps, and its embers rise;
- light reflects at the exact mirror off shiny things and keeps full speed, and glares on cloth;
- lightning jumps to conductors;
- sound makes rings in the air from the struck point;
- psychic makes a ring that crawls over HIM to the head and echoes (a push) to another head in sight;
- shadow clings and drips into a pool;
- arcane bounces like a billiard ball;
- time freezes its debris in mid-air;
- illusion stops and pops into shimmer at the first surface, pushing nothing.

The VFX critics' 12 m and colour-blind passes (spell_vfx_bible) check these verbs side by side.


## 10. Tests and deliverables

### 10.1 Gate suites

Tolerances are in data `tests`. At most 8 suites per gate run. The pure suites go in tests/data and run under run_suites; the physics
suites go in tests/ and the gate.

| suite | kind | checks |
| --- | --- | --- |
| test_spell_physics_data | pure | every school in schools.json (blades optional, M10) maps to a class that exists; every class has every field; every `spell_physics.*` tuning key is used; no school is "pass"; air and telekinesis differ in class |
| test_grammar_form_momentum | pure (Grammar.compose) | every form has the momentum of 2.1 (C1): Burst and Nova `mass x v_ref x form_k`, Beam's flux, Wall's rise; Bolt and Raise unchanged; a charged and a large cast scale it |
| test_spell_contact_law | pure (SpellContact.resolve) | **mirror**: on a static surface v_out is within `mirror_deg` 10° of the model's mirror, and within `mirror_deg_light` 3° of the optical mirror for light on a shiny surface and for e = 1. **Conservation** (H8): `m w - J = m_r w' + m J / M` within 2%, for M infinite, a 10 kg prop and a capped J. **Graze**: alpha 70° gives <= `graze_transfer_max` 0.5 of head-on for every class but field and light on shiny surfaces. **Head-on**: J / p in [1.0, 1.5] for every class but gust, wave (0.7) and phantom (0). **Moving target**: closing at 3 m/s raises J by (|w| + 3) / |w| within 5%. **Widening**: the cone on stone >= `widen_ratio_min` 1.4 x the cone on a robe (brittle, stone, liquid). **Crown spray** (C4): a head-on crown has n >= spray.n x (p / p_ref)^exp and speed >= crown_speed_k x |w_n|. **Action** (C4): lightning with a conductor sends 0.5 p to it head-on; without, J = p. **Smooth normal** (C5): a contact on the side of a capsule part gives the capsule's normal, not the box face. **Predicted**: the table of 2.2 is reproduced from tools/spell_physics_table.gd within 1% |
| test_spell_through | physics | every class's medium Bolt at a wizard at 12 m: head-on, grazing, walking toward and away at 3 m/s, turning at 3 rad/s. **No live body is ever inside his hull or past his far side within his silhouette (`through_frames` 0)**, and the CPU spray plan never starts a particle into the hull and keeps each outside the part capsules for its first 0.1 s (M2; GPU particles are best effort). One contact at the real tick; the struck part is the one the sweep met |
| test_spell_cover | physics | the audit's cover case for every class: stops at the screen, the dummy behind moves < 2 cm, the screen loses hp (> 0) with ONE struck per cast per step; an energy Burst with half his target rays covered pushes him with half the share (H4); a Beam on a Breakable damages it (H3) |
| test_spell_empty | physics | a Bolt at nobody plays no impact, flash or blow before a real collider; it reaches the wall or fades by `miss_life_s` |
| test_spell_knock | physics | **on Knockback.record P** (L4), never on the body's motion: P = gain_hit x |J| x school_k within `transfer_pct` for head-on and graze, three classes; a levitation hit's push keeps its lift (way, H7); two casts on one part in one step land as two entries with their own schools (H6) |
| test_spell_vs_spell | physics | equals head-on: both break; heavier wins, the survivor's speed within 10% of the law; Steam / Freezing / Mud / Firestorm appear at the meeting point with the merged momentum; counter_k decides a tie only with no named reaction; a held orb is never a clash target; same-cast pairs are never tested; beam struggle drift within 15% |
| test_spell_ward | physics | holder push = ward_push x the incoming normal momentum within 10%, for a stone, an arcane bead (e 0.6) and a counter deflect (H1); no apply_hit and no chips on a warded contact; durability 25-40 for **uncharged bolts of every school and size** (C2); a great charged bolt breaks it; a counter deflect leaves within 3° of the aim; a contact checked against a Ward pose rewound by 100 ms (H2); coverage is ward_check's (a shot at the shins from the front is stopped) |
| test_spell_seed | pure + replay | the same contact event and seed give a bit-identical CPU plan (count, directions, speeds, sizes; M1); a guest replay from the HIT events matches the host's plans and outcomes. GPU positions are never compared |
| test_air_tk_distinct | physics | air's scatter half-angle >= 30° with no grip and streams; telekinesis's spread <= 5° with a grip time > 0; the push profiles differ (air splay vs one piece) |
| test_spell_budget | physics | the worst duel scene (24 bodies, two bursts, two beams, a nova, two walls) stays under the queries per step, the narrow pair tests, the live body caps and **apply_hit <= 1 per wizard per step** (H5): counts, not ms |

**Re-baselines the build owes** (M9; each listed in its commit):
- SpellFx's invented J (33.7 for every school) becomes the grammar's p (18-64 medium): every school's push and damage moves (earth x1.9,
  energy schools x0.54). Suites: test_ordan_knockback, the voxel-loss suites, the sever suites, Breakable damage.
- "No uncharged medium bolt knocks down" stays true with the real p: the largest is earth's dv 3.27 < `hit_down_dv` 3.5 (2.2). Re-check
  Wrecksmith's 22 N s accumulated-stagger fall against the new spread of p.
- The element.mass targets (1.2) change necromancy, life, blood, alchemy, animation and beasts' momenta and speeds: the grammar tests'
  pinned momenta.
- Every form's momentum (C1): the Burst executor's own momentum and knockback.md's Burst rows (24 N s becomes the grammar's 22.8 for fire).

### 10.2 Deliverables

Rendered with the probe `spell_physics_film` (tests/spell_physics_film.gd). The render command is the machine rule's (lavapipe, xvfb,
1600x900, 30 fps, write-movie, then ffmpeg to H.264 yuv420p). One Godot process at a time.

**shots/spell_physics.mp4:**
- **One block per class, 20 blocks.** Each block is a 2x2 tile of: head-on at a wizard; grazing at 70°; a target walking across at
  3 m/s; a stone wall at 45°. Each plays in real time, then slowed x4 around the contact (0.6 s shown in 2.4 s). A thin overlay draws the
  mirror axis (from the smooth normal) against the measured scatter axis, with J and the share as text (English).
- **The Ward:** fire, water, stone, light, lightning, air and telekinesis on a held Ward, a shot at the shins from the front (stopped),
  and one counter-glyph deflect back along the aim.
- **Two spells meeting:** fire vs fire; earth vs fire; Steam, Freezing and Mud; light reflecting off an ice shard; telekinesis catching a
  stone (Hurled Stone); beam vs beam.
- **Walls:** a fire bolt and a stone bolt through an air wall (27° and 9°); fire into a water wall (steam).
- **Forms:** an energy Burst at a wizard half behind a screen (half the push), a fire Beam on a wood screen until it breaks and burns.
- **The 12 m duel view:** the magister camera at the caster, with the foe filling at least 15% of the screen height. A short exchange
  covering a graze, a head-on hit, the Ward, a clash in the air and a Burst behind cover, in real time.

**shots/spell_physics_sheet.png:** a grid of classes (rows) x head-on, graze, moving, wall and Ward (columns). Each cell is the frame 80 ms
after the contact, with the mirror and the measured axis drawn and J printed. It is for the effects critics' side-by-side pass.

## 11. Build plan

| file | change |
| --- | --- |
| scripts/casting/grammar/grammar.gd | every form's momentum (2.1, C1), a grammar test per form; the element.mass targets (1.2) with the re-baseline |
| scripts/spells/spell_contact.gd (new) | the law: `resolve(...)` into pooled results, the smooth part normals, the class actions' shares (moved from tools/spell_physics_table.gd, which then calls it) |
| scripts/spells/energy_bodies.gd (new) | live energy spell bodies: pooled, swept like SolidPieces (shared sweep helper), analytic media, near-by-math, conductors with line of sight, flow-round, crawl, ricochet, reflected rays; spell vs spell with sort-and-sweep. One node per courtyard, next to SolidPieces and Knockback |
| scripts/spells/solid_pieces.gd (solid-matter) | `_contact` calls SpellContact (one law, H9); the scatter axis is the mirror; Breakable contacts summed per (cast, Breakable) per step; the media test; live shards keep a strike |
| scripts/ordan/vfx/spell_fx.gd, burst_fx.gd, beam_fx.gd, wall_fx.gd, nova_fx.gd | drawing follows the bodies: no closed-form impact frame; J from the SpellSpec; `on_impact` only for the contact's own collider; Burst/Nova target rays; beam windows and emission rates; wall media as analytic boxes |
| scripts/spells/knockback.gd | optional `way` in on_hit with the vertical clamp (H7); `push_only(f, P, way, at)` for ripples, echoes, delayed beats and the Ward holder (H1, H5) |
| scripts/spells/hit_queue.gd | J as a Vector3 per entry; merge only within one cast (vector sum, cast cap); a host-timed push-only beat; `way` through SpellHits.apply (H6) |
| scripts/fighter/hit_chips.gd | the "blow" term follows J's direction; the squeeze group leaves along the throw (M11) |
| Ward (with the Ward task) | contacts against the curved pane's surface, coverage by ward_check, a 20-pose ring for rewind, durability from p, the deflect bisector (H1, H2) |
| scripts/contracts/hit_event.gd, net_msg.gd | **contract: needs the lead's OK.** HitEvent's optional contact fields; STATE entries for non-ballistic spell bodies (H11) |
| data/schools.json | element.mass targets (1.2) |
| data/solid_matter.json (solid-matter) | energy_contact no longer "pass" (1.2); `blow.cast_cap` = (1 + e_max) p (H8) |

**Order:** 1. the grammar's form momenta with their test (C1); 2. SpellContact with its pure suite and the table tool calling it;
3. the SolidPieces law, axis and Breakable fixes, with the solid-matter workflow; 4. HitQueue vectors, `way`, push_only; 5. energy Bolts;
6. Burst and Nova target rays; 7. Beam windows; 8. wall media; 9. the Ward; 10. spell vs spell; 11. net fields; 12. the film and the
sheet. Merge origin/vfx/solid-matter before each step.

## 12. Open questions for Guy

Until Guy answers, the default in brackets is what gets built.

1. **Dodge vs "nothing passes through a body."** DESIGN gives the dodge 0.3 s in which "spells pass through you". Proposal: the dodging
   body is left out of spell sweeps for those 0.3 s, and a spell that would overlap his silhouette in that window is drawn with a
   near-miss bend round the dash smear, so it never LOOKS like it passed through him. [this proposal]
2. **Reflected light and arcane ricochets can hit their own caster** after `caster_grace_s`. Physical and readable, but it punishes
   casting at a polished wall. [yes, they can]
3. **counter_k 1.5 in clashes** makes the counter school win ties in the air when there is no named reaction. Keep it, or let momentum
   alone decide? [keep]
4. **Grazes push less (0.35-0.49 of head-on).** This is the physics Guy asked for, but it lowers the average push of a duel. The
   Knockback gains stay as tuned for head-on hits. [as designed]
5. **Can a charging orb at the wand tip be shot?** A new mechanic. [no: a spell that meets it meets the caster's hand]
6. **The Ward's drawn pane covers the head, chest and forearms**, while ward_check stops everything from the front. Should the drawn pane
   grow to the legs, or stay as drawn with the scatter on its extended surface? [stay; scatter on the extended surface]
7. **Every school's push moves** when SpellFx's flat J becomes the grammar's p (earth about x1.9, energy schools about x0.54), and the
   matter schools' new element masses make them heavier and slower. A balance change. [make it, then the balance pass]
8. **New effects with no DESIGN line:** shadow pools that slow [decal only]; the psychic echo's damage [push only]; the time school's
   two-beat push [two beats, same total]; illusion's push [none, DESIGN 498]; gravity wells pulling loose things [off]; rune pushes
   scaled by the stepper's speed, which would change runes.json's tiers [off: runes.json stays].

## 13. Critic answers (review of 322492c)

| finding | answer | where |
| --- | --- | --- |
| C1 every form but Bolt and Raise has p 0 | every form gets a momentum in the grammar, with a test per form; Burst M fire 22.8 (knockback.md: 24) | 2.1, data `forms.<f>.p`, 10.1, 11 |
| C2 the momentum table is not the grammar's | every table is generated by tools/spell_physics_table.gd from Grammar.compose; the Ward cost uses `ward_p_range` [18, 64] = the real uncharged medium range, clamped to [25, 40] for any uncharged bolt; charged x charge^2 | 2.2, 4.4, docs/tech/spell_physics_predicted.txt |
| C3 the 14 kg reduced mass weakens heavy spells | a wizard's part is M infinite; Knockback alone owns the body's inertia; `body_eff_mass_kg` and `transfer_cap` removed. Reduced mass only for props, severed parts and spell vs spell | 2.2, 3.1 step 5 |
| C4 spray and actions come from a remainder of about 0 head-on | spray count from the incoming momentum, speed from `crown_speed_k` x \|w_n\|; class actions take their share of the incoming p before the law | 3.1 steps 3 and 9, 3.3 |
| C5 box normals on a smooth body | a capsule or sphere stand-in per part gives n; boxes only for world geometry | 3.1 step 1, data `body_normals` |
| H1 the Ward passes too much push and costs too much | holder push = ward_push x incoming normal momentum, once, push-only, no apply_hit; durability from p | 4.4 |
| H2 the pane changes coverage and ignores rewind | coverage stays ward_check's; the curved pane gives point and normal; a 20-pose ring for rewind; the legs are a Guy question | 4.4, 12 Q6 |
| H3 ticks and rays fall below J_MIN and the square | J summed per (cast, collider) per step, beams per 0.1 s window and accumulated to J_MIN; beam spray is an emission rate; no quadrature merge | 4.1, 6 Beam, 2.3 |
| H4 fronts sample too coarsely | 7 target rays per wizard (3 per Breakable) from the centre, once; the front is visual | 6 Burst, Nova |
| H5 more blows break the apply_hit budget | one apply_hit per (cast, wizard) per step; actions and secondaries fold in; ripple, echo, delayed beat, Ward push are push-only; apply_hit counted in the budget test | 2.3, 8, 10.1 |
| H6 the impulse vector does not survive HitQueue | J as a Vector3 per entry, merge only within a cast, a new HitEvent per contact, `way` through SpellHits.apply | 2.3, 11 |
| H7 Knockback flattens the push | `way` keeps its vertical part clamped to `way_vert_clamp` | 2.3 |
| H8 caps and conservation contradict | cast cap (1 + e_max) p; secondaries by their own p; the identity written for finite M; w' always derived from it | 2.1, 3.1 step 6, data `tests.conservation` |
| H9 two contact laws for matter | SpellContact is the one impulse and velocity core, called from SolidPieces._contact; SolidMatter only picks the verb (with the solid-matter workflow) | 3, 11 |
| H10 the predictions break the graze tolerance | the stuck share shrinks at a graze (`graze_absorb` 0.3); generated graze shares 0.35-0.49 <= 0.5 | 2.2, 3.1 step 4 |
| H11 nothing in flight on the net; drawn through on guests | non-ballistic bodies in STATE; one interpolated time base; guests' cosmetic sweeps stop the drawing at his surface; contact fields in HIT; beams at 20 Hz, fronts one message | 7 |
| M1 bit-identical GPU spray impossible | determinism on the CPU plan from VfxSeed; the Deck draws a prefix | 7, 10.1 |
| M2 through_frames for GPU particles | the test covers live bodies and the CPU plan; GPU particles best effort | 10.1 |
| M3 media on LAYER_SPELL and cast_motion | analytic boxes per wall, segment vs box per tick, budgeted | 4.3, 8 |
| M4 near_m is always true | the floor is an analytic plane; "near" is math on fighter AABBs and the Breakables list | 6 Bolt, 8 |
| M5 held orbs as clash targets | not clash targets; anchored to the caster's hand; shooting orbs is a Guy question | 5, 12 Q5 |
| M6 spell vs spell gaps | fronts and beams as media; relative motion within the tick; sort-and-sweep, same-cast skipped; ownership and the in-tick order defined | 5 |
| M7 sever and traps across everything a cast makes | one sever token per cast; secondaries carry owner, cast and caster grace | 3.1 step 10, 5 |
| M8 echo and jump with no line of sight | a line-of-sight ray, never the caster, stable-id tie-break | 3.3 |
| M9 re-baselines not mentioned | listed | 10.1, 12 Q7 |
| M10 dependencies on unbuilt systems | robe maps to skin until the clothes layer; blades optional in the data test; the Ward work goes with the Ward task | 1.2, 4, 10.1 |
| M11 chip directions conflict | chips follow J; the field's squeezed group leaves along the throw | 3.3, 11 |
| M12 new mechanics without DESIGN | all sent to Guy with a default; illusion's push is 0 per DESIGN 498; chaos can never be deflected | 12 Q8, 3.3, 4.4 |
| L1 arcane dud on a robe | `e_own` 0.5: e 0.47 on a robe, a bead springs back about 8 m/s | 3.1 step 4 |
| L2 u' = u + J/14 kg fictional | v_out uses u for a wizard | 2.2, 3.1 step 6 |
| L3 stale and fast u | read before Knockback pushes in the step; clamped to `u_max_mps` 6 | 3.1 step 2 |
| L4 dividing out nonlinear gains | assert on Knockback.record P | 10.1 |
| L5 a Dictionary per contact | a pooled result ring | 3 |
| L6 52% vs 58%, live reflections off matte cloth | 58%; live reflections only off shiny surfaces (`live_shine_min` 0.3), a glare on matte | 3.1 step 4, 3.3 |
| L7 counter direction and self-counters | read as "the counter beats the school"; never for self-counters or the same school; applies only with no named reaction | 5 |

Not changed, and why: the 20 classes and their per-class numbers (no finding questioned them); `front_rays` stays as the visual front's
density (gameplay uses target rays); the pure tests stay pure (the reference law is in a tool, not in a scene).

## 14. Build status (vfx/spell-physics, 20 Dec)

Built on vfx/solid-matter (SolidPieces, SolidDraw, the solid hit path): no second piece system, Knockback, HitChips or HitQueue.

**Built:**
- **The law** (section 3): scripts/spells/spell_contact.gd, `SpellContact.resolve` (pure, pooled results): the momentum law per matter
  class and surface, the graze, the class actions' shares, the remainder by conservation (H8), the kinds (stop, crown, scatter,
  glance, reflect), the smooth body normals (C5), the seeded scatter plan (M1), the Ward's cost and push, the clash law, counter_k
  and the named reactions. tools/spell_physics_table.gd calls it (the predicted table is the game's law).
- **Every form's momentum** (2.1, C1) in Grammar.compose: Burst, Nova, Mark `mass x v_ref x form_k`, Beam's flux, Wall and Rune
  `mass x raise speed`, Orbit per body. (Mark is not an ending on this branch: it composes as a Burst until it lands.)
- **Bolt, every school** (27): a live SolidPieces body. Matter schools throw their material (earth stone, ice shards, water,
  metal, bone, wood, blades, animated objects); every energy school is its class's energy body (placeholder voxel ball of the class
  colour where no VFX is built: lightning, arcane, light, sound, psychic, shadow, time, illusion...). One law at the first contact,
  the blow through HitQueue (one per cast per part per step, vector sum, the law's way) -> SpellHits -> Knockback + apply_hit +
  HitChips; the class verbs in SpellPhysics.energy_contact: fire stops and spreads, light reflects live off shiny things, lightning
  arcs to the nearest wet conductor in sight, air breaks round him into open streams, telekinesis grips (Knockback's grip), sound
  ripples push-only, psychic echoes to another head, arcane bounces back as one live bead, time lands in two beats, illusion
  pushes nothing. A miss flies on to a real collider or fades (miss_life_s). The VFX Bolts (fire, water, earth, air, ice,
  telekinesis) draw their impact where their body meets him, along the law's axis.
- **Burst**: every Breakable in the cone is struck once (summed); a wizard's push is the unblocked share of target rays (H4).
- **Beam**: one law contact per beam_agg_s window at the ray's real hit, a HitQueue blow with the cast and way, Breakables summed.
- **Wall**: solid schools' walls are Breakables the law strikes (they come down early when broken); fire, air, telekinesis,
  water, shadow walls are analytic media (M3): every crossing body loses stop and gains flow per metre, so a light fire bolt
  bends far more than a stone through an air wall; fire in a water wall is steam.
- **The Ward** (4.4): the curved pane in front of a warded wizard (Knockback.ward_check), the holder pushed by ward_push x the
  incoming normal momentum, no wound, durability from p (25-40 uncharged, x charge^2), matter drops, live energy reflects.
- **Spell vs spell** (5): sort-and-sweep of live bodies, closest approach in the tick; named reactions make one product with the
  merged momentum (Steam a cloud); otherwise the two-body clash (equals both break; the heavier flies on bent and slowed).
- **The scatter**: SprayDraw (CPU, seeded plans) draws every contact's spray, the class actions (arc, ripple, echo, streams) and
  reaction puffs.
- **Nova** (6, M6): `SpellPhysics.blast`, a front from the caster's centre of mass going out at `spell_physics.front_mps` (12 m/s) to the
  SpellSpec's radius. As it reaches each thing in the radius it strikes it ONCE: a wizard one `HitQueue.push_area` (Knockback.on_blast,
  falling off with distance, and the area blow's voxels) at p x his unblocked share of target rays x the class's push share (the law
  head-on on robe, at most 1: air 0.70, sound 0.70, illusion 0, the rest 1; a blast never bounces back as arcane's bead); a Breakable
  one struck at p x (1 - d/R)^1.5 x its share; a live spell of another cast is bent outward by p x (1 - d/R)^1.5 x the front's
  thickness (`media.blast_front`), so a light bolt bends far more than a stone, and a bolt faster than the front outruns it. The caster
  is never struck. SpellFx form `nova`: the charged orb breaks at the caster into the front (it was drawn as a Bolt before); SprayDraw
  draws the ring (air's open and dashed). test_spell_nova.
- **Rune (this branch's boom)**: the VFX rune's boom (SpellFx form `rune`) is the same front from its glyph, rising, never severing.
  The rune's own push spec (data/runes.json, RuneTrap) lives on combat/runes and takes over where it lands (forms.rune.built).
- **After merging solid-matter's fix rounds** (fit boxes, push-out, carry by masses): the law's body normal is read toward the piece's
  centre where it met him (a box corner on a box part is a manifold point, which leaned a head-on normal by 39 deg); a remainder the
  Ward turned is never a blow on its holder; a blunt chunk's way off a body is the law's at no more than its own restitution speed.

**Not built yet:**
- **Nova's matter rings** (solid_matter ring_cut: stone heaving beneath his soles, ice) and the Nova's school looks (vfx/form-nova's
  nova_fx and aura_wrap are on an old base): the ring here is the physics layer's own drawing.
- **The Rune's own mechanics** (RuneTrap, runes.json dirs and tiers, the stepper's contact scatter): on combat/runes. Here only the
  VFX rune's boom is physical (a blast front).
- **The moving and turning target cases** of test_spell_through (the law handles u; the suite shoots standing wizards).
- **Networking** (7): HitEvent and NetMsg fields need the lead's OK (contracts); `net_beam_hz`, `net_quantize` unread.
- **Perf budget** (8): only the live body cap is enforced (`bodies_max`: SpellPhysics.cap_bodies retires the oldest body, a remainder
  that already made its contact first, never as a blow) and `test_spell_budget` counts it and the one apply_hit per wizard per
  step (HitQueue). The secondary caps (`live_max_*`), the query counts per step and `cosmetic_max` are not enforced yet.
- **Beam reflection and struggle**, the **counter-glyph deflect** (the counter glyph is not in the game), **wrap_hull_m**:
  test_spell_physics_data names every unread key and fails when one is read and not struck off.
- **GPU particles**: the scatter is CPU only (SprayDraw).

**Gates (20 Dec, after merging solid-matter's fix rounds and the Nova; 12 runs of 8 suites, 96 suites):** pure suites 166 tests,
0 failed; the physics gate 606 ok, 1 failed: test_verify_p3_1's column-on-a-wizard case is order-sensitive (it fails at 0.9 m, head
moved 0.142 m, after the suites before it in its run of 8, and passes alone: 8 ok, 0 failed; the same as before this work).
GATE.min 597 -> 606.
**Deliverables:** the film (tests/spell_physics_film.gd) and the sheet (SHEET=1, one frame 80 ms after each contact).
