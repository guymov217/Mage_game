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

Stones in order (head to tail): fire, water, telekinesis, earth, psychic, ice, lightning, necromancy, metal, air (waves and
deathmatch). The chapter 4 trial snake has 7: fire, water, earth, air, ice, lightning, metal (11.5).

- **Size:** 2.6 m long, 126 px at 12 m.
- **Readability:** the slate is dark and low-chroma; the ten runes are the accent (each glows in its own school's colour,
  14% of the silhouette), so the next caster is the brightest stone. The gem shows the glyph shape and colour of the school that kills it.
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
| gilt | `#6f9e8c` | body (verdigris, the accent) |
| gilt_light | `#9cc4b2` | body |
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
| **stone_x (10)** | 1.6 | 6DOF chain: yaw +-0.6, pitch +-0.35, roll +-0.2; kp 50 with a travelling wave | solid slate with the rune carved on the crown and both flanks (the belly is plain); a rune seed (2x2x2, the school colour) at the centre | cracks (rune flickers) at 60% cells, goes dark at 40%: the stone no longer casts; links between stones are the split points |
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
| **serpentine** | while moving | procedural travelling wave of yaw targets (1.1 Hz, 0.45 rad, 0.09 s lag per stone) with a lateral damping force per stone (c 40 N s/m across, free along): real propulsion |  | head stays level (counter-yaw), rattle trails; stones click on the floor |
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
| **knockdown** | 1 | physics: root lock off; the chain flips belly-up and rolls |  | cannot cast while belly-up |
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
dv) and the rune flickers. **Stagger** kinks and slides it (link-cast lost). **Knockdown** flips it belly-up (plain slate): it
cannot cast until it rolls upright (stone by stone, head to tail, 0.6 s).

## 4. Attacks

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | tiers |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **link_cast** | 0.55 s: the next stone in the order lifts, the chain turns it to you, and it projects its school's SIGIL (2.1 m, the school's carved shape, a micro-script ring, voxel relief) that builds with the school's casting sound and peaks as it fires | 12 m; a small Bolt of that school | active 0.1 s, recover 0.5 s | a real small Bolt of the stone's school cast through the spell executor (its own damage, voxel loss and push); power 0.75 of a wizard's small Bolt | as_spell | the counter symbol of that school within 0.7 s of impact (DESIGN: deflect, refunds 50%); Ward; Wall; cover | 3 | the order is fixed and readable, so the player can draw the counter while the stone winds up: it teaches counter-deflection. Dark stones are skipped | all |
| **head_bite** | 0.4 s: the head rears 0.6 m, the jaw opens wide and the gem flares | 1.6 m; the head's collider along the lunge; it aims at the wand forearm | active 0.25 s, recover 0.5 s | body contact: head and jaw 2.8 kg at 6 m/s = 16.8 N s (blunt 12.8, two teeth 2 each); on the wand forearm it cancels the stroke | rock | step back 1 m; Ward; a stagger-tier hit on the reared head; move the wand arm away | 3 | a bite on the wand forearm jerks the arm and cancels the stroke in progress (telegraphed 0.4 s: draw short or step back) | all |
| **tail_sweep** | 0.45 s: the rattle shakes and glows; the rear of the chain coils to the side | 1.5 m; a 120 degree arc of the rear chain at shin height on the coiled side | active 0.3 s, recover 0.6 s | the stones hit the shins: blunt J 32 (1.08 m/s: a stagger) | stagger | jump; step out of the arc; stand at the head side | 4 | the stagger cancels a stroke | all |
| **litany** | 1 s: a ripple of light runs across every lit rune head to tail, then three consecutive stones lift together | 12 m; three small Bolts of three consecutive schools, 0.3 s apart | active 0.7 s, recover 0.8 s | as three link-casts | as_spell | cover; Wall; a stagger hit during the ripple (the whole litany is lost); deflect the first and dodge the rest | 10 | three schools in 0.7 s: the player cannot counter all; the lesson is to break line of sight | normal and hard, and only with 6+ lit stones |

## 5. Mechanic and school reactions

**What it disrupts:** school choice. **The stone rules come first for every school:** a hit with the **counter** of a stone's
school darkens that stone (it stops casting); a hit with the stone's **own** school feeds it (next bolt x1.5). The **kill**:
a Bolt on the head of the school that counters the **current first link** (the first lit stone behind the head; the gem shows
it). Splitting makes two heads to kill but never more casts: the pieces share one cast clock and one order
pointer, and stub heads cast at half rate (11.5).

Counter pairs used (data/schools.json `counter`): fire<-water, water<-ice, earth<-air, air<-earth, ice<-fire,
lightning<-earth, telekinesis<-arcane, psychic<-light, necromancy<-life, metal<-lightning.

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | hot | Stone does not burn: fire heats the struck stones (they glow dull red for 6 s). A HOT stone hit by water or ice cracks through at once (thermal shock: the stone goes dark). The fire stone is fed by fire (its next bolt x1.5) (hot_s 6) | with water after (thermal shock) or the stone rules |
| **water** | wet | Water is the counter of fire: it darkens the fire stone at once. On other stones: they are wet 6 s (lightning then chains along the whole chain, stunning it 1.5 s). On a hot stone: thermal shock (wet_s 6) | via the stone rules |
| **earth** | - | Stone on stone: an earth Bolt is the best breaker (full blunt, cracks a stone in two hits, lodges between links). Earth is the counter of lightning: darkens the lightning stone | yes: wear, and the stone rules |
| **air** | - | Air is the counter of earth: darkens the earth stone. A medium gust staggers it (2.2 m/s), a great one throws it; a small one only kinks it (11.1) | via the stone rules |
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
| telegraph_k | 1.3 | 1.15 | 1 | 0.9 |
| cooldown_k | 1.5 | 1.25 | 1 | 0.8 |
| damage_k | 0.6 | 0.7 | 1 | 1.25 |
| count_k | 1 | 0.75 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 1 | 0.8 | 1 | 1.2 |
| aggression | 0.4 | 0.5 | 0.75 | 1 |
| moves | link_cast, bite | link_cast, bite, sweep | all | all |
| max_pieces | 3 | 3 | 3 | 4 |

## 7. Where it appears

- **Trials, chapter 4** (telekinesis, levitation, Rune): the rune hall; one snake, then a snake with two star grains, then
  the Open Tome.
- **Players vs bots:**

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 4 | 1 / 1 / 1 | the first elite: teaches the order |
| 6 | 1 / 1 / 1 | ranged pressure behind root lurkers |
| 7 | 1 / 1 / 2 | with root lurkers |
| 8 | 1 / 1 / 1 | with star grains bending the players' answers |
| 9 | 2 / 2 / 2 | behind mirror shards |

- **Deathmatch:** eligible (weight 0.7); uncoils from a display case or drawer prop.
- **Beasts school summon (a beasts Raise):** its stones are the summoner's last distinct cast schools, 4 / 5 / 6 of them by
  the Raise's size; it reads only the summoner's foes, never hits him, wears a band of his robe colour, counts once in the caps
  (6 per wizard, 24 in the arena) and in the 2-summons limit (a split piece is still that summon), lasts 30 s and unravels
  when he falls; psychic drives it off.

## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **crawl** | CC0 stones clicking on stone, chain rattle | soft clicks in the wave's rhythm |
| **rattle** | CC0 seed rattle / maraca, stylized | dry rattle (the sweep tell, the alert) |
| **hiss** | CC0 recording (a slow puncture or steam valve), stylized | a dry stony hiss |
| **link_windup** | the stone's school casting sound (the game's own cue), shortened | you hear the school before it fires |
| **bite** | CC0 stone clack + metal clink | a heavy clack of the jaw |
| **split** | CC0 chain link snap | a brass ping and two hisses |
| **darken** | CC0 candle snuff + small stone crack | a puff and a tick |
| **hurt** | CC0 stone chip | chip by tier |
| **death** | CC0 stones rolling apart | the chain falls apart into rolling stones, a few big ones |

| cue | what it looks like |
| --- | --- |
| **rune_glow** | each rune in its school colour; the casting stone's glow rises to full in the windup (the tell) |
| **gem** | the head gem shows the counter glyph shape (and colour) of the first lit link |
| **cast_sigil** | the casting stone's 2.1 m carved, layered sigil (11.5) |
| **litany** | a ripple of light running head to tail |
| **darken** | the rune goes grey, a puff of its school colour |
| **split** | a brass spark at the snapped link |
| **thermal_shock** | steam from a hot stone hit by water, then a crack |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_data_shape` | parses, no bare numbers, 28 schools, telegraphs >= 0.3 s on all tiers, palette Delta E >= 10 |
| test_rune_snake (gate, to build) | `test_serpentine_propulsion` | the travelling wave with the lateral damping force moves it 1.6-2.4 m/s; with the force off it stalls (the motion is physical) |
| test_rune_snake | `test_cast_order` | link-casts come head to tail skipping dark stones; each is a real cast of the stone's school (CastEvent school matches) |
| test_rune_snake | `test_counter_darkens` | a water Bolt on the fire stone darkens it; a fire Bolt on it feeds it (next bolt power x1.5) |
| test_rune_snake | `test_split` | a Bolt on stone 5 of 10 splits into 5+5 with a stub head; a Bolt on stone 9 does not split (1 stone would be left); pieces never exceed the tier's max |
| test_rune_snake | `test_head_kill` | a Bolt of the counter of the first lit link on the head kills that piece; after the first link is darkened the gem colour and the kill school change to the next |
| test_rune_snake | `test_bite_contact` | the head collider touches the forearm, takes voxels and cancels a stroke in progress; nothing happens if the arm moved 1 m during the 0.4 s windup |
| test_rune_snake | `test_knockdown_no_cast` | a knockdown flips it; no link-cast fires while belly-up; it rights within 0.6 s of the down time |
| test_rune_snake | `test_summon_team` | a summoned snake has the summoner's last distinct schools (4 / 5 / 6 by size), never hits him, unravels when he falls |

| shot | what it must show |
| --- | --- |
| snake_cast_order | three link-casts in order from 12 m: the lifted glowing stone each time |
| snake_split | a Bolt on a middle link: the brass spark, two snakes, the stub head |
| snake_counter_kill | the gem's colour, the counter Bolt on the head, the runes flaring head to tail and the chain falling apart |
| snake_bite | rear, jaw open, the bite on the wand forearm |
| snake_thermal_shock | fire then water: steam and a cracked dark stone |
| snake_serpentine_12m | the crawl's wave and the clicking stones |

## 10. Build delta from beasts/chapter1

- Rig: hinge z chain (+-0.32) -> 6DOF chain (yaw +-0.6, pitch +-0.35) with a lateral damping force per stone: real serpentine
  propulsion instead of the velocity-seek drive.
- Link-casts go through the game's spell executor (a real Bolt of the school), in a fixed readable order.
- New: stone rules (counter darkens, same feeds), head bite and tail sweep (body contact), litany, knockdown flip.
- Death by counter on the head (as now), by wear (head 60% lost, or all stones dark), never immune.
- Palette: gilt/eyes off the alchemy and time colours; the gem shows the counter colour.
- Summon variant (beasts Raise): the summoner's last distinct schools (4 / 5 / 6 by size).
- Cast sigils (11.5) and the shared cast clock of split pieces; i18n: no new player-visible names.

## 11. Revision 1: answers to the critique of 20 Dec

The shared rules are in [ch1to4_shared.md](ch1to4_shared.md); this section applies them to this body and answers every
finding (11.7). Where this section and sections 1-10 differ, this section wins.

### 11.1 Knockback calibrated against real spell momentum (finding 1)

21 kg of chained slate with take_k 0.4: a small fire, air or ice Bolt rocks it (a kink and chips), a small water or earth Bolt and every medium Bolt stagger it (the windup is lost), medium water and earth knock it down (belly-up, no cast), and only great Bolts throw it. A throw into a wall cracks stones but never kills: the kill stays the counter Bolt on the head (or wear), so the lesson cannot be skipped by a wall.

Body M = 21.0 kg, take_k = 0.4. dv = soft_cap(take_k x push_mult x 2.0 x J x school_k / M) (shared 1).

| Bolt | J (N s) | school_k | push_mult | dv (m/s) | tier |
| --- | --- | --- | --- | --- | --- |
| small fire bolt | 12.6 | 1.15 | 1.0 | 0.55 | rock |
| medium fire bolt | 31.0 | 1.15 | 1.0 | 1.36 | stagger |
| great fire bolt | 138.0 | 1.15 | 1.0 | 5.69 | fly |
| small water bolt | 25.2 | 1.75 | 1.0 | 1.68 | stagger |
| medium water bolt | 62.1 | 1.75 | 1.0 | 4.14 | knockdown |
| great water bolt | 276.4 | 1.75 | 1.0 | 7.0 | fly |
| small earth bolt | 35.3 | 1.45 | 1.0 | 1.95 | stagger |
| medium earth bolt | 86.9 | 1.45 | 1.0 | 4.8 | knockdown |
| great earth bolt | 386.4 | 1.45 | 1.0 | 7.0 | fly |
| small air bolt | 10.1 | 2.5 | 1.0 | 0.96 | rock |
| medium air bolt | 24.8 | 2.5 | 1.0 | 2.36 | stagger |
| great air bolt | 110.4 | 2.5 | 1.0 | 7.0 | fly |
| small ice bolt | 20.2 | 1.15 | 1.0 | 0.88 | rock |
| medium ice bolt | 49.7 | 1.15 | 1.0 | 2.18 | stagger |
| great ice bolt | 221.2 | 1.15 | 1.0 | 6.97 | fly |

### 11.2 Every hit reads (Guy, 20 Dec)

Within 0.1 s: the tier's push, at least 6 cells lost at the point as real pieces, the matter flash, a hurt sound by
tier and the school's state. The smallest flinch that must read from 12 m: 0.05 m or 0.14 rad of the struck part.

| tier | what the player sees |
| --- | --- |
| rock | the struck stone kicks 3-6 cm and the chain kinks 0.15-0.3 rad there, 6+ slate chips fly, the rune flickers through the crack, a dry hiss |
| stagger | the chain kinks and slides 0.3-0.6 m, the head drops; a link-cast in windup is lost (its sigil shatters into falling flakes of light) |
| knockdown | it flips belly-up (plain slate up, runes on the floor and flanks hidden) and rolls; it cannot cast until it rights stone by stone, head to tail (0.6 s) |
| fly | only great Bolts: it tumbles as a loose chain, stones clacking; into a wall at 6 m/s the stones that hit crack (2 rings) |

### 11.3 Its blows on a wizard, from momentum (finding 13)

| attack | class | blow (moving mass x speed x share, or force x time) | J (N s) | dv on 59.3 kg (m/s) | tier |
| --- | --- | --- | --- | --- | --- |
| link_cast | ranged | a real spell: a small Bolt of the stone's school at 0.75 power (small fire Bolt x0.75 0.37 rock; small water Bolt x0.75 1.12 stagger; small earth Bolt x0.75 1.3 stagger; small air Bolt x0.75 0.64 rock; small ice Bolt x0.75 0.59 rock) | - | - | as_spell |
| head_bite | melee | 2.8 kg x 6.0 m/s x 1.0: the head and jaw lunging | 16.8 | 0.57 | rock |
| tail_sweep | melee | 6.4 kg x 5.0 m/s x 1.0: the rear four stones whipping at the shins | 32.0 | 1.08 | stagger |
| litany | ranged | a real spell: three link-casts, 0.3 s apart (small fire Bolt x0.75 0.37 rock; small water Bolt x0.75 1.12 stagger; small earth Bolt x0.75 1.3 stagger; small air Bolt x0.75 0.64 rock; small ice Bolt x0.75 0.59 rock) | - | - | as_spell |



### 11.4 Off-camera rule, disruption budget and the four VFX beats (findings 2, 3, 19)

| attack | from outside the frozen drawing camera | disrupts |
| --- | --- | --- |
| link_cast | in view only: the AI starts it only from inside the target's view while he draws | none (a real Bolt: its own effects (push as_spell)) |
| head_bite | in view only: the AI starts it only from inside the target's view while he draws | cancel (a bite on the wand forearm cancels the stroke (telegraphed 0.4 s)) |
| tail_sweep | in view only: the AI starts it only from inside the target's view while he draws | cancel (the stagger cancels a stroke) |
| litany | in view only: the AI starts it only from inside the target's view while he draws | none (three real Bolts) |

| attack | anticipation | release | impact | dissipation | greyscale / colour-blind / 12 m |
| --- | --- | --- | --- | --- | --- |
| link_cast | 0-0.55 s: the stone lifts 0.1 m; its sigil builds in front of it: the school's geometry etched (0-0.2), the micro-script ring turns in (0.2-0.4), the relief rises 2 cells (0.4-0.55); a thin aim line runs from the sigil's centre to the target | 0.55 s: the sigil flares to full and collapses into its centre; the Bolt leaves from there; the stone kicks back 0.05 m | impact: the school's own Bolt impact (spell executor): voxels, push, school state | 0.55-1.05 s: the sigil's fragments fall as glowing flakes that fade in 0.5 s; the rune dims to idle | the sigil is the brightest thing on the snake; the slate is dark / the sigil's SHAPE names the school (fire / lightning / earth and ice / air differ by geometry, not hue) / a 2.1 m sigil = 15% of the screen height at 12 m |
| head_bite | 0-0.4 s: the head rears 0.6 m, the jaw opens to 0.9 rad, the gem flares showing the counter glyph; hiss | 0.4 s: the lunge: 1.6 m at 6 m/s, a dust puff where the chain pushes off | 0.45 s: the jaw clacks shut: slate tooth sparks, a cloth tear, forearm voxels and a bead of blood | 0.45-0.95 s: it recoils to coil, head low (open to a Bolt) | the open jaw and the flaring gem against dark slate / shape: the rear and the open jaw / a 0.6 m rear of a 2.6 m chain |
| tail_sweep | 0-0.45 s: the rattle shakes and its verdigris beads glow; the rear four stones coil to the side | 0.45 s: the rear chain whips through a 120 degree arc at shin height, a dust arc on the floor | 0.5 s: stones clack on the shins: slate chips, a robe hem torn, a dust ring | 0.5-1.1 s: the chain slides back into line, rattle trailing | the rattle's glow and the coil silhouette / motion and the rattle sound carry it / a 1.5 m arc of the rear chain |
| litany | 0-1 s: the ripple runs head to tail; three sigils build in turn (0.3 s apart), each with its aim line | 1-1.7 s: three Bolts, 0.3 s apart, each from its collapsing sigil | impact: each Bolt's own impact | 1.7-2.5 s: the three sigils' flakes fall; the runes dim together | three sigils, the brightest values / three different shapes / three 2.1 m sigils in a row |

### 11.5 Changes

- **Calibration (finding 1):** 21 kg, take_k 0.4, tier_dv [1, 2.5, 5]. A wall at 6 m/s cracks stones but never kills.
- **Sigils (finding 5, Guy's "runes look flat" and main's RUNES AND SPELLS LOOK RICH):** the casting stone projects its school's
  glyph as a 2.1 m carved, layered sigil (15% of the screen at 12 m): the school's geometry etched 2 cells deep, a turning
  ring of micro-script, voxel relief with a bright rim. It builds over the 0.55 s windup and collapses into the Bolt. The shape
  names the school, so the tell survives greyscale and colour-blindness. The gem shows the counter's glyph shape, not only its
  colour. The litany builds three sigils in a row.
- **Runes on crown and flanks (finding 5):** the belly is plain slate; a knockdown flips it belly-up, which is why it cannot cast.
- **Splitting no longer multiplies casts (finding 6):** the pieces share one cast clock and one order pointer; stub heads cast
  at half rate; melee stays per piece. Test `test_split_no_more_casts`.
- **Trial (finding 4):** the chapter 4 trial snake has 7 stones: fire, water, earth, air, ice, lightning, metal. Every counter is
  taught by chapter 4. Waves and deathmatch keep the full 10.
- **Blows from momentum (finding 13):** the link-cast table (11.3) shows a small Bolt x0.75: fire, air and ice rock, water and
  earth stagger (the old text said air stagger: it is 0.64 m/s, a rock). The bite is 2.8 kg x 6 m/s = 16.8 N s (rock on the
  body; it cancels the stroke on the forearm). The sweep is 4 stones (6.4 kg) x 5 m/s = 32 N s, a stagger.
- **Propulsion (finding 21):** a lateral damping force per stone instead of anisotropic friction (not native in Jolt).
- **Accent (finding 16):** verdigris `#6f9e8c` on the beads and rattle (was pale gold `#d4ae6a`), light `#9cc4b2`.
- **Hiss (finding 18):** a CC0 recording instead of filtered noise synthesis.
- **Summon (LOW):** the last distinct schools, as many as the Raise's size gives (4 / 5 / 6), not "the last 5".
- **Tiers (LOW):** trials telegraph_k 1.3, cooldown_k 1.5, aggression 0.4 (trials no longer equal easy); hard telegraph_k 0.9.

### 11.6 Where it appears (finding 3)

The section 7 wave table is the revised one (the group's share of the arena cap, shared 5).

### 11.7 Findings answered

| finding | answer |
| --- | --- |
| 1 light bodies | 21 kg, take_k 0.4: small fire rocks, medium stagger; a wall cracks, never kills |
| 3 waves | w4/w6/w8 1 each, w7 hard 2, w9 2 (shared 5) |
| 4 trial schools | trial order fire, water, earth, air, ice, lightning, metal; every counter taught by chapter 4 |
| 5 colour-only tells, flat runes | 2.1 m carved layered sigil per cast (shape names the school), gem shows the counter glyph, runes on crown and flanks only |
| 6 split gets stronger | one shared cast clock and order pointer; stub heads at half rate; test |
| 13 push tiers | link-cast table per school (air is a rock); bite 16.8 N s; sweep 32 N s stagger |
| 16 sameness | verdigris accent; the ranged tell is a sigil and an aim line (shared 6) |
| 18 sound | the hiss is a CC0 recording |
| 19 VFX | four beats per attack with checks (11.4) |
| 21 buildability | lateral damping force per stone |
| LOW | summon stones by Raise size; trials differ from easy; hard telegraph_k 0.9 |
