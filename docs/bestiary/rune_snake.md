# Rune Snake (chapter 4)

Detailed, buildable design. Data: `data/creatures/bestiary/rune_snake.json`. DESIGN.md: table row "נחש רונות" ("a chain of
rune stones on joints, each link from another school; each link casts its school; a hit on a middle link cuts it into two
snakes; hit the head with the counter symbol of the first link") and the Hebrew summary "נחש רונות: התכנון המפורט". It is a
beasts-school summon (DESIGN 341).


**Shared terms (the same in all six chapter 1-4 designs).**

- **Knockback on creatures.** A creature is a Fighter, so a hit pushes it through the same KnockbackModel as a wizard
  (data/tuning.json `knockback.*`: gain_hit 2.0, gain_blast 7.0, school push factor, blast falloff), with the creature's own
  mass. The push's speed of its centre of mass `dv` picks the tier from the creature's `knock.tier_dv` = [stagger, knockdown,
  fly] (m/s). Below the first it **rocks** (flinch only). A stagger or more **interrupts any telegraph** (the attack is
  lost, its cooldown restarts at half). Knockdown and fly release the root's angular X/Z lock (creature.gd:243-244) so the
  body really topples, tumbles and hits things; get-up is a PD righting torque on the root plus the creature's own get-up
  pose. A thrown creature that meets a wall, a prop or a wizard at `knockback.impact_min_mps` or more strikes it as a body
  (`knockback.impact_J_k` x mass x speed): everything breaks.
- **Push tiers of attacks** are the tier the blow gives a 59 kg wizard at normal difficulty (rock, stagger, knockdown,
  fly, or none); `as_spell` means the creature casts or reflects a real spell, which pushes by that spell's own momentum.
- **Damage to a wizard** is never a bare number: every creature blow is a physical contact or a solid/liquid missile with a
  kind (cut, stab, blunt, burn, splash) and a momentum `J` (N s); the wizard's own damage model turns it into voxel loss,
  cloth damage, wounds and push. `J` here is at normal difficulty (x `damage_k` by tier).
- **Poses.** Keyed poses are hinge targets (rad) for the rig's PD motors (creature_rig.gd), blended by the state machine
  (cross-fade 0.08 s unless given); procedural secondary motion is added on top. Times are in seconds at 120 Hz physics,
  previews at 30 fps.
- **Reading the player.** A creature sees what a human foe sees: that a wizard is drawing (the light line is in the world)
  at once; the glyph's identity only `read_delay_s` after the live recognizer passes 0.6 confidence; a charged spell at the
  wand tip (its school colour and size) `read_delay_s` after it appears; where the wand points (draw-then-aim) as a ray. It
  never reads the grammar's result, mana or the player's input directly.
- **Tiers.** `trials` (academy teaching), `easy`, `normal`, `hard` (players vs bots). Effective telegraph = max(0.3 s, base x
  telegraph_k). Numbers in this doc are at `normal` unless marked.
- **Colours.** Body colours keep at least `look.reserved_min_de76` (CIE76 Delta E) from every school colour
  (data/schools.json) and from the Ward #f3ead2; only `magic_palette` entries may use a school's colour, and only to mean
  that school.


## 1. Concept, silhouette and readability

The teaching chain of the first-year school stones (one carved stone per school, used to drill the symbols) woke in a drawer
of the rune hall and taught itself to crawl. Ten slate stones joined by brass links with gilt beads; a slate-and-brass head
with a single gem, a hinged jaw and a forked tongue; a brass rattle at the tail. Not a mythic serpent: it is a teaching tool,
and it teaches the counters.

Stones in order (head to tail): fire, water, telekinesis, earth, psychic, ice, lightning, necromancy, metal, air.

- **Size:** 2.6 m long, 126 px at 12 m.
- **Readability:** the slate is dark and low-chroma; the ten runes are the accent (each glows in its own school's colour,
  14% of the silhouette), so the next caster is the brightest stone. The gem shows the colour of the school that kills it.
- **Colour rules:** the runes and the gem are magic (school colours meaning those schools). Body gilt moved off alchemy's
  and time's colours.

| role | colour | kind |
| --- | --- | --- |
| slate_a | `#344069` | body |
| slate_b | `#424574` | body |
| slate_c | `#3c536b` | body |
| slate_d | `#363451` | body |
| slate_edge | `#71769a` | body |
| slate_shadow | `#494663` | body |
| rune_cut | `#25233c` | body |
| brass | `#976030` | body |
| gilt | `#d4ae6a` | body |
| gilt_light | `#f0d49a` | body |
| head_shell | `#435075` | body |
| jaw | `#624761` | body |
| dark_stone | `#2b2a36` | body |
| runes | `each stone's rune glows in its own school's colour (data/schools.json): the colour means that school, as the rule allows` | magic (reserved meaning) |
| gem | `the head gem glows in the colour of the counter of the first link's school: the hint for the kill` | magic (reserved meaning) |

## 2. Body plan and rig

21 kg: head 2.4, jaw 0.4, ten stones of 1.6, rattle 0.2. The chain is 6DOF joints (yaw +-0.6, pitch +-0.35, roll +-0.2)
so it can undulate on the floor and rear its head 0.9 m.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **head** | 2.4 | 6DOF to the first stone: yaw +-0.6, pitch -0.2..+0.9 (rear), kp 70 | slate core, brass shell 1 voxel, gem 3x3x3 in the brow | the head breaks off only by wear (60% lost: the head half dies); the gem cracks dark at 50% |
| **jaw** | 0.4 | hinge x 0..0.9 rad, kp 80 | slate, brass teeth | breaks off in two stages: no bite after |
| **stone_x (10)** | 1.6 | 6DOF chain: yaw +-0.6, pitch +-0.35, roll +-0.2; kp 50 with a travelling wave | solid slate with the rune carved on four sides; a rune seed (2x2x2, the school colour) at the centre | cracks (rune flickers) at 60% cells, goes dark at 40%: the stone no longer casts; links between stones are the split points |
| **links (10)** | 0.04 | brass ring with a gilt bead: the joint itself | brass | snaps under a split hit (blunt or cut J 8 or more, any Bolt) or a blow on a frozen link |
| **rattle** | 0.2 | hinge y +-1.0, kp 30 | brass ball with stones inside | knocked off by any Bolt: no tail sweep tell sound (the sweep stays, its tell is then only visual) |

**Never hollow:** solid slate to a glowing **rune seed** (2x2x2 in the school's colour) at each stone's centre; a crack lets
its light flicker through. **Splitting:** a brass link snaps under a hit of J 8 or more (any Bolt) if both sides keep 2
stones; the tail half's front stone becomes a **stub head** (no jaw, no bite; its rune is its eye). Pieces are capped (3, or
4 on hard). **Remains:** the chain falls apart into loose stones that roll by their momentum; dark stones stay as props.

## 3. Animation set

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 2 / 5 | keyed coil + slow breathing wave (0.3 Hz, 0.05 rad) | 0 s coil; 1.5 s head rises 0.3 m, tastes the air | tongue flicks every 1-3 s (seeded); runes pulse in order head to tail every 4 s (the 'litany' idle); variation: re-coils the other way 1 in 3 |
| **serpentine** | while moving | procedural travelling wave of yaw targets (1.1 Hz, 0.45 rad, 0.09 s lag per stone) with anisotropic floor friction (0.15 along, 0.9 across): real propulsion |  | head stays level (counter-yaw), rattle trails; stones click on the floor |
| **turn** | 0.35 | the head leads the new heading, the wave carries it down the chain |  | the chain's arc reads the turn |
| **alert** | 0.35 | keyed rear | 0 s coil; 0.35 s rear, head to the wizard | rattle shakes once; gem brightens |
| **link_windup** | 0.55 | keyed: the casting stone lifts 0.1 m (pitch of its neighbours) and the chain bends so that stone faces the target | 0 s chain bends; 0.2 s stone lifts; 0.55 s rune at full glow | the rune's glow rises 0.3 -> 1.0 with its school's casting sound |
| **link_fire** | 0.1 | a real cast through the game's spell executor from that stone (Bolt, small) |  | recoil: the stone kicks back 0.05 m |
| **bite_windup** | 0.4 | keyed rear + jaw opens to 0.9 rad | 0 s rear; 0.25 s jaw open; 0.4 s hold, gem flares | hiss |
| **bite** | 0.25 | physics: a torque impulse throws the head 1.6 m at 6 m/s; the head and jaw colliders hit |  | jaw snaps shut on contact (or on air) |
| **sweep_windup** | 0.45 | keyed sweep_coil, rattle shaking |  | rattle sound + the rattle glows |
| **sweep** | 0.3 | physics: lateral whip of the rear chain; the stones hit what they meet |  | stones clack |
| **litany_windup** | 1 | keyed rear; a ripple of glow runs head to tail across every lit rune, then three consecutive stones lift |  | rising chord of the three schools' casting sounds |
| **recover** | 0.5 | keyed back to coil |  | head low (the head is open to a Bolt) |
| **hurt** | 0.15 / 0.4 | physics impulse at the stone + additive flinch: the chain kinks away from the hit at the struck stone (0.3 rad per m/s of dv) |  | slate chips; the rune flickers; a hiss by tier |
| **stagger** | 0.5 | physics: the chain kinks and slides; head drops |  | the link-cast in windup is lost |
| **knockdown** | 1 | physics: root lock off; the chain flips and rolls; runes face down |  | cannot cast while runes face down |
| **getup** | 0.6 | the wave runs in reverse to roll each stone upright (stones right in order head to tail) |  | clicks |
| **split** | 0.4 | the link's joint is removed; both halves recoil apart; the tail half's front stone becomes its head (the 'stub head': no jaw, its rune is its eye) |  | brass ping, both halves hiss |
| **darkened** | permanent | shader: the struck stone's rune goes out (grey), the seed light dies with a puff |  | that stone skips its turn in the order |
| **death** | 1.2 | physics: all joints released; stones keep their momentum and roll apart |  | by cause: counter-killed (every rune flares in order head to tail, then goes dark, the chain falls apart), shattered (the stones crack to slate chunks, seeds fading), frozen (links snap at once, stones drop where they were), thermal shock (stones crack with steam) |

Key poses (yaw of every other stone and the head's pitch; the stones between take the mean of their neighbours):

| pose (rad) | head.yaw | stone_1.yaw | stone_3.yaw | stone_5.yaw | stone_7.yaw | stone_9.yaw | head.pitch |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **travel_peak** | 0.3 | -0.45 | 0.45 | -0.45 | 0.45 | -0.45 | 0.1 |
| **coil** | 0.5 | 0.55 | 0.55 | 0.55 | 0.55 | 0.55 | 0.3 |
| **rear** | 0 | 0 | 0.2 | -0.2 | 0.1 | 0 | 0.9 |
| **strike_end** | 0 | 0 | 0 | 0 | 0 | 0 | -0.1 |
| **sweep_coil** | -0.3 | -0.3 | -0.4 | -0.55 | -0.6 | -0.6 | 0.2 |

**Hurt flinch:** the struck stone takes the point share of the push, the chain kinks away from the hit (0.3 rad per m/s of
dv) and the rune flickers. **Stagger** kinks and slides it (link-cast lost). **Knockdown** flips it so its runes face down: it
cannot cast until it rolls upright (stone by stone, head to tail, 0.6 s).

## 4. Attacks

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | tiers |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **link_cast** | 0.55 s: the next stone in the order (always the one behind the last that fired) lifts, the chain turns it to you, its rune glows to full in its school's colour with that school's casting sound | 12 m; a small Bolt of that school | active 0.1 s, recover 0.5 s | a real small Bolt of the stone's school cast through the spell executor (its own damage, voxel loss and push); power 0.75 of a wizard's small Bolt | as_spell (a small Bolt of that school: rock; air and water stagger) | the counter symbol of that school within 0.7 s of impact (DESIGN: deflect, refunds 50%); Ward; Wall; cover | 3 | the order is fixed and readable, so the player can draw the counter while the stone winds up: it teaches counter-deflection. Dark stones are skipped | all |
| **head_bite** | 0.4 s: the head rears 0.6 m, the jaw opens wide and the gem flares | 1.6 m; the head's collider along the lunge; it aims at the wand forearm | active 0.25 s, recover 0.5 s | body contact: blunt J 14 by the head and two stab teeth (J 4 each) where the jaw closes | stagger on the arm (rock on the body) | step back 1 m; Ward; a stagger-tier hit on the reared head; move the wand arm away | 3 | a bite on the wand forearm jerks the arm and cancels the stroke in progress (telegraphed 0.4 s: draw short or step back) | all |
| **tail_sweep** | 0.45 s: the rattle shakes and glows; the rear of the chain coils to the side | 1.5 m; a 120 degree arc of the rear chain at shin height on the coiled side | active 0.3 s, recover 0.6 s | the stones hit the shins: blunt J 32 (1.08 m/s: a stagger) | stagger (knockdown if he was running) | jump; step out of the arc; stand at the head side | 4 | the stagger cancels a stroke | all |
| **litany** | 1 s: a ripple of light runs across every lit rune head to tail, then three consecutive stones lift together | 12 m; three small Bolts of three consecutive schools, 0.3 s apart | active 0.7 s, recover 0.8 s | as three link-casts | as_spell (the three bolts') | cover; Wall; a stagger hit during the ripple (the whole litany is lost); deflect the first and dodge the rest | 10 | three schools in 0.7 s: the player cannot counter all; the lesson is to break line of sight | normal and hard, and only with 6+ lit stones |

## 5. Mechanic and school reactions

**What it disrupts:** school choice. **The stone rules come first for every school:** a hit with the **counter** of a stone's
school darkens that stone (it stops casting); a hit with the stone's **own** school feeds it (next bolt x1.5). The **kill**:
a Bolt on the head of the school that counters the **current first link** (the first lit stone behind the head; the gem shows
it). Splitting halves the threat and makes two heads to kill.

Counter pairs used (data/schools.json `counter`): fire<-water, water<-ice, earth<-air, air<-earth, ice<-fire,
lightning<-earth, telekinesis<-arcane, psychic<-light, necromancy<-life, metal<-lightning.

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | hot | Stone does not burn: fire heats the struck stones (they glow dull red for 6 s). A HOT stone hit by water or ice cracks through at once (thermal shock: the stone goes dark). The fire stone is fed by fire (its next bolt x1.5) (hot_s 6) | with water after (thermal shock) or the stone rules |
| **water** | wet | Water is the counter of fire: it darkens the fire stone at once. On other stones: they are wet 6 s (lightning then chains along the whole chain, stunning it 1.5 s). On a hot stone: thermal shock (wet_s 6) | via the stone rules |
| **earth** | - | Stone on stone: an earth Bolt is the best breaker (full blunt, cracks a stone in two hits, lodges between links). Earth is the counter of lightning: darkens the lightning stone | yes: wear, and the stone rules |
| **air** | - | Air is the counter of earth: darkens the earth stone. A gust rolls the chain over (stagger), a strong one flips it (knockdown: runes face down, it cannot cast until it rights itself) | via the stone rules |
| **ice** | frozen | Ice is the counter of water: darkens the water stone. Frost freezes the brass links of the struck stone and its neighbours for 4 s: that part moves as a rigid bar; a blunt blow on a frozen link snaps it (a split). Ice on a hot stone: thermal shock (freeze_s 4) | via the stone rules and splits |
| **lightning** | stunned | Lightning runs the brass links: the whole chain is stunned 0.8 s (1.5 s if wet), and a link-cast in progress is lost. A lightning hit feeds the lightning stone; earth (lightning's counter) darkens it (stun_s 0.8, stun_wet_s 1.5) | only by wear |
| **telekinesis** | gripped | Grips one stone (and the chain hangs from it): held 2 s at most (21 kg pulls free), it can be swung into a wall (impact rule cracks the stones that hit). Arcane is the counter of telekinesis: darkens the telekinesis stone (grip_max_s 2) | by throwing (impact) |
| **levitation** | floating | Lifts the chain: it cannot undulate (no travel) and dangles, runes swinging: its link-casts aim poorly (+-15 degrees) for 4 s (float_s 4, aim_err_deg 15) | no |
| **metal** | pulled | Its links are brass (not magnetic) but the metal stone is iron-cored: a metal spell pulls or pushes the whole snake by that stone (a lasso: the chain whips round). Lightning is metal's counter: darkens the metal stone | via the stone rules |
| **psychic** | confused | The head is a mind (the gem): psychic confuses it 3 s: link-casts fire at the nearest creature or prop instead of the wizard. Light is psychic's counter: darkens the psychic stone. On a SUMMONED snake psychic drives it off (it unravels) (confuse_s 3) | no (drives a summoned one off) |
| **shadow** | blinded | Shadow over its head blinds the gem 3 s: it bites at the last place it saw you and casts at random (blind_s 3) | no |
| **necromancy** | - | Its stones are not a body; the necromancy stone is fed by it. Life is the counter of necromancy: darkens that stone. A dark (dead) stone broken off can be raised by a necromancer as a rolling stone that bowls at his foes (6 s) (raised_s 6) | via the stone rules |
| **life** | - | Nothing to heal or grow in stone. Life darkens the necromancy stone (counter) | via the stone rules |
| **blood** | - | A blood cut only scratches stone (no sever); the snake does not bleed | only by wear |
| **arcane** | - | Raw force: full blunt; darkens the telekinesis stone (counter). An arcane Bolt on the head's gem stuns the whole chain 0.6 s (gem_stun_s 0.6) | via the stone rules |
| **time** | slowed | Slow zone: undulation and link-casts at half speed (telegraphs x2). Rewind (time) is the counter of chaos only; it does not darken anything here (slow_k 2) | no |
| **gravity** | heavy | Heavy: it cannot rear (no bite, link-casts only from the ground, flat arc), travel x0.5 for 4 s (heavy_s 4) | no |
| **space** | - | A portal under its head swallows the front part: the chain is pulled through (a split if the portal closes on it). Its bolts can be portalled back | no |
| **alchemy** | transmuted | Turns the struck stone to glass (brittle: the next blunt hit shatters that stone dark) or to lead (heavy: the chain drags) (transmute_s 6) | yes: transmuted then shattered |
| **size** | resized | Shrink: the snake at x0.5 (bolts small size). Grow: a mistake (shrink_k 0.5) | no |
| **illusion** | - | Its gem sees: an illusion decoy draws its next link-cast and bite (once per decoy) | no |
| **sound** | rattled | A sound wave rattles the links: the chain loses its grip on the floor (slides 1 m) and the rattle answers (it hisses): stagger tier within 4 m (reach_m 4) | no |
| **nature** | bound | Roots grip 2 stones: that part cannot move 3 s (the rest whips) (bind_s 3) | no |
| **light** | - | Light is the counter of psychic: darkens the psychic stone. A light flash on the gem dazzles it 1.5 s (dazzle_s 1.5) | via the stone rules |
| **animation** | - | An animated object is a foe; it bites it | no |
| **beasts** | - | A beasts-school summon fights it; a beasts spell on a WILD snake has no grip on it (only psychic drives beasts off) | no |
| **chaos** | - | A random school at 150%: that school's stone rule applies (counter darkens, same feeds) | via that school |
| **blades** | - | Blades only chip stone, but a blade on a brass link cuts the link: a split (the clean way to divide it). There is no blades stone, so blades feed and darken nothing | splits |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | The kill: a Bolt of the counter of the first link's school on the head. Any Bolt on a middle link splits the chain if both sides keep 2 stones; a Bolt of a stone's counter darkens that stone. |
| **burst** | Hits several stones at once: each struck stone takes its own rule (counter darkens, same school feeds). An earth Burst cracks the front stones. |
| **beam** | A Beam held along the chain sweeps stone after stone: a water Beam on the fire stone darkens it, then wets the rest. |
| **wall** | It does not climb: a Wall in its path makes it go round (+1.5 s). Its link-casts break on Walls; a fire Wall heats the stones that cross it. |
| **nova** | A Nova around the wizard throws the head back (stagger) and splits a coiled snake at the stones it hits hardest. |
| **rune** | It crawls over runes; each stone triggers them in turn (a lightning rune under a wet snake stuns it 1.5 s). |
| **raise** | Beasts Raise summons a rune snake for the caster (see summon). Necromancy Raise on a broken dark stone bowls it. |
| **imbue** | An imbued wand touch counts as that school's hit on the stone touched. |

## 6. AI

| state | behaviour and conditions |
| --- | --- |
| **idle** | coiled; -> hunt when a wizard is within 14 m |
| **hunt** | serpentine toward 3-5 m from the target, keeping the head toward him and the chain broadside (so the casting stone can face him) |
| **cast** | every cooldown: link_cast with the next lit stone; litany when 6+ stones are lit and the target is in the open |
| **melee** | bite if the target is within 1.6 m in front; sweep if he is beside or behind the rear chain within 1.5 m |
| **kite** | back off to 4 m after a bite (the head is its weak point) |
| **split_halves** | after a split the head half keeps hunting; the tail half circles to the other side of the target (a pincer) |

- **Target:** the nearest wizard in its gem's sight; in deathmatch the nearest player; a summoned snake: the summoner's foes only.
- **Cover:** keeps a pillar between its rear chain and the target so only the casting stone is exposed; sweeps through light props (it knocks crates over).
- **Group:** two snakes alternate their link-casts so a fire bolt and its counter-school bolt never come together; pieces of a split snake pincer.

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.2 | 1.15 | 1 | 0.85 |
| cooldown_k | 1.3 | 1.25 | 1 | 0.8 |
| damage_k | 0.6 | 0.7 | 1 | 1.25 |
| count_k | 1 | 0.75 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 1 | 0.8 | 1 | 1.2 |
| aggression | 0.5 | 0.5 | 0.75 | 1 |
| moves | link_cast, bite | link_cast, bite, sweep | all | all |
| max_pieces | 3 | 3 | 3 | 4 |

## 7. Where it appears

- **Trials, chapter 4** (telekinesis, levitation, Rune): the rune hall; one snake, then a snake with two star grains, then
  the Open Tome.
- **Players vs bots:**

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 4 | 1 / 1 / 1 | the first elite: teaches the order |
| 6 | 1 / 1 / 2 | ranged pressure behind root lurkers |
| 7 | 1 / 2 / 2 | with root lurkers |
| 8 | 1 / 2 / 2 | with star grains bending the players' answers |
| 9 | 2 / 2 / 3 | behind mirror shards |

- **Deathmatch:** eligible (weight 0.7); uncoils from a display case or drawer prop.
- **Beasts school summon (a beasts Raise):** its stones are the summoner's last 5 cast schools (4 / 5 / 6 stones by the
  Raise's size); it reads only the summoner's foes, never hits him, wears a band of his robe colour, counts once in the caps
  (6 per wizard, 24 in the arena) and in the 2-summons limit (a split piece is still that summon), lasts 30 s and unravels
  when he falls; psychic drives it off.

## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **crawl** | CC0 stones clicking on stone, chain rattle | soft clicks in the wave's rhythm |
| **rattle** | CC0 seed rattle / maraca, stylized | dry rattle (the sweep tell, the alert) |
| **hiss** | synth: filtered noise burst with a short envelope (not a voice) | a dry stony hiss |
| **link_windup** | the stone's school casting sound (the game's own cue), shortened | you hear the school before it fires |
| **bite** | CC0 stone clack + metal clink | a heavy clack of the jaw |
| **split** | CC0 chain link snap | a brass ping and two hisses |
| **darken** | CC0 candle snuff + small stone crack | a puff and a tick |
| **hurt** | CC0 stone chip | chip by tier |
| **death** | CC0 stones rolling apart | the chain falls apart into rolling stones, a few big ones |

| cue | what it looks like |
| --- | --- |
| **rune_glow** | each rune in its school colour; the casting stone's glow rises to full in the windup (the tell) |
| **gem** | the head gem shows the counter colour of the first lit link |
| **litany** | a ripple of light running head to tail |
| **darken** | the rune goes grey, a puff of its school colour |
| **split** | a brass spark at the snapped link |
| **thermal_shock** | steam from a hot stone hit by water, then a crack |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_data_shape` | parses, no bare numbers, 28 schools, telegraphs >= 0.3 s on all tiers, palette Delta E >= 10 |
| test_rune_snake (gate, to build) | `test_serpentine_propulsion` | the travelling wave with anisotropic friction moves it 1.6-2.4 m/s; with friction isotropic it stalls (the motion is physical) |
| test_rune_snake | `test_cast_order` | link-casts come head to tail skipping dark stones; each is a real cast of the stone's school (CastEvent school matches) |
| test_rune_snake | `test_counter_darkens` | a water Bolt on the fire stone darkens it; a fire Bolt on it feeds it (next bolt power x1.5) |
| test_rune_snake | `test_split` | a Bolt on stone 5 of 10 splits into 5+5 with a stub head; a Bolt on stone 9 does not split (1 stone would be left); pieces never exceed the tier's max |
| test_rune_snake | `test_head_kill` | a Bolt of the counter of the first lit link on the head kills that piece; after the first link is darkened the gem colour and the kill school change to the next |
| test_rune_snake | `test_bite_contact` | the head collider touches the forearm, takes voxels and cancels a stroke in progress; nothing happens if the arm moved 1 m during the 0.4 s windup |
| test_rune_snake | `test_knockdown_no_cast` | a knockdown flips it; no link-cast fires while runes face down; it rights within 0.6 s of the down time |
| test_rune_snake | `test_summon_team` | a summoned snake has the summoner's last 5 schools, never hits him, unravels when he falls |

| shot | what it must show |
| --- | --- |
| snake_cast_order | three link-casts in order from 12 m: the lifted glowing stone each time |
| snake_split | a Bolt on a middle link: the brass spark, two snakes, the stub head |
| snake_counter_kill | the gem's colour, the counter Bolt on the head, the runes flaring head to tail and the chain falling apart |
| snake_bite | rear, jaw open, the bite on the wand forearm |
| snake_thermal_shock | fire then water: steam and a cracked dark stone |
| snake_serpentine_12m | the crawl's wave and the clicking stones |

## 10. Build delta from beasts/chapter1

- Rig: hinge z chain (+-0.32) -> 6DOF chain (yaw +-0.6, pitch +-0.35) with anisotropic floor friction: real serpentine
  propulsion instead of the velocity-seek drive.
- Link-casts go through the game's spell executor (a real Bolt of the school), in a fixed readable order.
- New: stone rules (counter darkens, same feeds), head bite and tail sweep (body contact), litany, knockdown flip.
- Death by counter on the head (as now), by wear (head 60% lost, or all stones dark), never immune.
- Palette: gilt/eyes off the alchemy and time colours; the gem shows the counter colour.
- Summon variant (beasts Raise): the summoner's last 5 schools.
