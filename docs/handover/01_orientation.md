<!-- Ordan handover, part 1. Start with docs/handover/00_START.md; load only the part you need. -->

# Part 1. Orientation: the project, the rules, the architecture, how to work

> **20 Dec continuation.** Use [PROGRESS.md](PROGRESS.md) and [00_START §0.2](00_START.md#02-current-work-on-20-dec-2026) for the new branches and the latest test evidence. Guy requires new branches only. Leave `main` and the original source branches untouched. The original workflows, branch operations and pending lists below are historical.

> Original notes from 20 Dec 2026, ~15:30 UTC. The 16:35 UTC handover snapshot is in 00_START §0.6. All workflows stopped. Earlier journals, attempts and render paths below are historical. Cross-references "01..07" / "section 0N" mean Part 1..7 of this handover.

Written 20 Dec 2026 (~15:30 UTC) from the live machine. Everything below is either in the GitHub repo
(https://github.com/guymov217/Mage_game.git, pointed to by branch + path) or was only on Claude's machine and is copied here
in full. Later parts of the handover cover each workstream's exact state; this part is what you need before touching anything.

Conventions in this handover: `G` = the Godot binary (`/opt/godot/Godot_v4.7.2-stable_linux.x86_64` on Claude's machine;
any Godot **4.7.2-stable** build works). "Guy" = the owner. "the lead" = Claude's orchestrating session (now: you).
Hebrew section names in quotes ("צייר, ואז כוון") are headings of `docs/DESIGN.md`; search for them verbatim.

---

## 1. What Ordan is (faithful summary of docs/DESIGN.md)

`docs/DESIGN.md` is in Hebrew and is THE source of truth. Every number in `data/` points to its section. On `main` it is
1151 lines (dated "Dec 16, 2026"); on every feature/integration branch it is ~2700 lines because new chapters were added
(listed in 1.13). Read the branch version (`integration/2026-12-19-a` or `vfx/spell-look`) for the current design.

### 1.1 Pitch and pillars ("קונספט ופיץ'")
- Physics wizard duels in a magic academy. There is no spell menu: **the hand is the spellbook**. Every wand stroke is
  decoded in real time into a spell, and the spell is a real physical object that burns, freezes, smashes and throws
  wizards built of voxels.
- Working title **Ordan** (the academy's name). Old name "Wandsmith" was dropped (sounded like a Wrecksmith sequel).
  Alternatives in the doc: Hexbound, Duels of Ordan. The name is still an open question (check it is free on Steam).
- Four pillars: (1) the hand is the book - shape, speed, size and rhythm of the stroke are the input; (2) grammar, not a
  list - a few rules (symbol + ending + modifiers) combine into thousands of results; (3) the spell is physics - fire eats
  voxels, ice locks joints, earth is mass and momentum; interactions come from the world, not a damage table;
  (4) skill before stats - a clean, accurate stroke gives a stronger and cheaper spell.
- Core moment: you see the foe's wand line start drawing in the air, recognise a water symbol, and draw lightning in time
  to electrify the puddle he is about to make.
- Platform: PC + Steam, mouse first. **Magister camera**: free camera behind and above the wizard, crosshair in the
  centre, **no lock-on** (only homing spells chase). Host-based multiplayer. Gamepad and VR later.

### 1.2 Relationship to Wrecksmith ("מה עובר מ-Wrecksmith")
- Ordan sits on **Wrecksmith's physics layer** (Guy's previous game, repo `guymov217/voxel_arena`, commit **8e4855d**,
  10 Dec 2026; a local copy was at `/home/user/guymov217/voxel_arena`): voxel bodies on joints, PD balance spring,
  per-voxel damage (cut, pierce, blunt; depth by momentum), bones that crack/break, limbs that sever, bleeding, organs,
  Fire.tick, stone (Medusa), Breakable props, Hand of Jupiter telekinesis glove (grab up to 12 m, 3 s, throw 19 m/s),
  grappling, armour plates, the forge (22 materials), host-authoritative GodotSteam net code and the 30 Hz kill-cam
  recording. Everything ABOVE that layer is new: world, characters, combat, camera, UI, loop, progression, name.
- Rule of thumb: whatever touches physics/damage/voxels/body-building is taken from Wrecksmith; whatever looks, sounds or
  feels like Wrecksmith above it is changed. No gladiators, no melee weapons, no Greek-myth monsters, no trainer stats.
- Physics/destruction decisions: **everything in a map breaks** (Guy); elements are states of matter (temperature,
  wetness, charge); injuries change casting (broken hand shakes the line, severed hand cannot cast, head blow blurs it;
  losing both hands = losing the round); severed limbs and corpses are a resource (necromancy raises, telekinesis throws);
  there is always enough mana for the weakest spell (lesson from Wrecksmith's giants standing idle 37% of the time).
- UI: no health bar (read the body from the robe and wounds), mana glows at the wand tip, the menu is the academy itself.
  Colour: stone, night blue and candles; magic is the only saturated thing. Sound: choir + chamber orchestra, stone-hall
  echoes, murmured spells.

### 1.3 Look ("מראה: קוסמים, לא גלדיאטורים")
- Recognise a wizard in 0.5 s, far away and mid-explosion. Wizards are NOT blocky and NOT gladiators: built on
  Wrecksmith's new detailed-gladiator tech (half-size voxels, smooth rounded body, detailed head) as an entirely new
  character: slender, original heads/faces (several ages, beards, brows), wide robe from shoulders to shins with wide
  sleeves, tall pointed hat readable from 20 m, boots. Even on low graphics it stays smooth (no return to cubes).
- Never hollow: under the look stay all of Wrecksmith's voxels, flesh, bones and organs.
- The robe is the armour (cloth voxels on the armour-plate system; runed robes have hidden ward plates; a wet robe is
  heavier and does not burn). Hat flies off on a strong hit. Wand glows in the colour of the last school cast.
  Robes are muted so a school's trail always pops. Archetypes (cosmetic): apprentice, scholar, hermit, duellist, witch,
  old archmage. Duellist stance; a **bow** before the duel (start 12 m apart; the fight starts when both bowed or after 3 s).
  Each symbol murmurs a syllable of an invented language. Blood or glowing dust (gore toggle).

### 1.4 Casting ("מערכת ההטלה: ההנפה היא הקלט")
- One continuous stroke: hold the button of the hand holding the wand (left button = left hand, right = right), draw,
  release. Stroke = **symbol** (what) + **ending** (how it leaves) + **motion quality** (how much, how fast, how long).
- Flow: hold -> camera freezes, wand rises, a line of light is drawn on the casting plane in front of the wizard, walking
  slows to 70%. At recogniser confidence > 60% the line takes the element's colour. Ending = a short last motion. Release.
  Typical cast 0.3-1.2 s (long symbol = strong and slow).
- Parameters: shape ($Q point cloud) -> school; ending = the last **20%** of the line -> form; size = bounding-box diagonal
  as % of screen height (small <15%, medium 15-35%, large >35%) -> radius/area/cost; speed -> projectile speed/momentum;
  accuracy 0..1 -> efficiency; orientation (straight/reversed/mirrored) -> polarity (push vs pull, heat vs cold);
  end hold up to **1.2 s** = full charge, power x1 to x2.5; loops -> duration/bounces; dots (pauses up to 0.3 s) -> 1-3
  copies; chaining: a pause of >= **0.4 s** = comma (line blinks) -> second symbol; arc: release above the crosshair arcs;
  body state (standing/running/crouched/airborne/in water/burning/bleeding).
- Calibrated for the average mouse player: clean cast > **0.65**; mixture 0.45-0.65; crumble 0.3-0.45; backfire < 0.3;
  **Perfect cast > 0.85** (0.9 in ranked) = 30% cheaper + white flash + bell; crescendo window 0.2-0.8 s (0.2-0.6 ranked);
  counter symbol 0.7 s before impact; team joint spell 0.8 s; Echo = press-and-release without drawing (< 3% of screen
  height movement) when no spell is charged. No voice input. Accessibility mode: lower threshold + translucent guide.
  "Apprentice" guide line near each new symbol for the first 5 hours, disappears after 10 clean casts of it.
- The original 8 endings ("הסיומים"): Burst (no ending, short cone, fastest/cheapest), Bolt (straight flick to the
  crosshair, physical missile), Beam (stay aimed and hold; drains mana), Wall (wide horizontal line; barrier perpendicular
  to view), Nova (close a circle around the symbol; wave or aura), Rune (stab down; trap carved at the crosshair point,
  explodes on contact), Raise (sharp upward; summons/structures), Imbue (hook back toward the caster; charges body/wand/item).
  Three more were added by Guy (1.13): Mark, Tether, Orbit -> **11 forms** in `data/endings.json` on branches.
- Speed tools: Echo = last spell at 60% (its symbol shows 0.3 s above the wand first; never twice in a row); skill
  shortcut after 50 clean casts (half the line; the foe sees the full symbol as a shadow); second hand (each mouse button is
  one hand; empty hand = Ward).
- Extra channels (never recognised as gestures, all clear states): stance (+15% standing; running adds momentum; crouched
  low; airborne angled down), rhythm (three different schools in the window -> third +25% "crescendo"; then 1.5 s without),
  seals on Q/E/R/F while drawing (Q return/boomerang, E delay 2 s as a rune, R homing, F turn onto yourself -> harmful
  school becomes a shield of that matter), drawing from a source within 3 m (half mana, double volume, source spent 10 s),
  cancel = middle mouse (R3) before release, 30% mana back, the trace turns grey. One ceiling for everything: all channels
  together <= **x2** base, one seal per spell. No key casts a spell without a symbol.

### 1.5 Grammar ("דקדוק הקסמים")
- A spell is a sentence: subject (first symbol: the body and how it moves) + payload (second symbol, optional: what
  happens on contact) + verb (ending/form) + adverbs (motion parameters). ~30 rules -> ~2.9 million spells
  (27 subjects x 28 payloads x 8 forms x 3 sizes x 3 speeds x 3 charges x 3 copies x 3 durations x 2 polarities).
  Third symbol only after mastering two. Order matters (air then fire = flame-carrying wind; fire then air = fireball that
  bursts into a blast wave).
- Elements are physical properties (fire = hot gas, water = liquid, earth = heavy solid, air = pressurised gas, ice = cold
  solid, lightning = energy jumping through water/metal, arcane = pure force ignoring resistances), and interactions come
  from them (fire+water = steam cloud; water+ice = freeze; water+lightning = electrified puddle; fire+air = firestorm;
  earth+fire = magma; water+earth = mud; ice+air = blizzard; earth+telekinesis = thrown rubble; ice + blunt = shatter...).
- Branch-only chapter "מטריצת השילובים": all 28 x 28 = **784 ordered pairs** defined in `data/interactions.json`
  (`matrix`), each with a unique "hook" (Guy: every combination unique). Rule 11 (approved by Guy 18 Dec): the school base
  cost is the higher of subject and payload; a "control" tier pair pays x1.15 more (`combo.tier_cost_control`).

### 1.6 Schools ("האסכולות")
- `main`: 16 launch schools in 5 families + 11 academy schools = 27. **Branches: 17 launch (+ Blades, Guy's decision) + 11
  = 28** (`data/schools.json`; CLAUDE.md on branches says "28 schools (17 launch incl. the blades, 11 academy), MVP flags (7)").
- Launch: Elements - fire (M), water (wave ~), earth (square), air (spiral), ice (triangle), lightning (Z); Forces -
  telekinesis (C), levitation (Omega), metal & magnetism (horseshoe), **blades** (branch-only); Mind - psychic (eye/lens),
  shadow (crescent); Life & death - necromancy (5-point star), life (heart), blood (drop); Meta - arcane (infinity), time
  (hourglass). Academy (unlocked from campaign chapter 5): gravity (X), space/portals (two vertical lines), alchemy (S),
  size (< / >), illusion (?), sound ((( ), nature (Y), light (+), animation (T), beasts (///), chaos (three small loops).
- **MVP schools: fire, water, earth, air, ice, telekinesis** (+ blades on branches = 7). MVP forms: Burst, Bolt, Beam,
  Wall, Rune.

### 1.7 Grimoire, wands, resources ("גילוי והגרימואר", "שרביטים", "מאנה, ריכוז וסיכון")
- Empty book; every cast writes a line; unknown results get "?" until cast successfully; first lesson in the library
  teaches fire/water/earth/air + Burst/Bolt/Wall; scrolls; copying a foe's line; experiments. Mastery counters (50 clean
  casts -> shortcut, 150 -> +10% power). Knowledge is never locked.
- Wand = body (wood, bone, iron, gold, lead, feather, magnet, spring, glue, explosive, rubber, ice) + core (from bosses) +
  tip gem. Off-hand: empty (Ward), spellbook, second wand, staff, rings, potions. A damaged wand loses voxels/power.
- Mana 100, regen 8/s starting 1 s after a cast; Focus 100, regen 20/s when not drawing, drained by drawing (10/s), hits,
  falls. Cost = school base x size (1 / 1.6 / 2.5) x charge x copies x (1.4 with payload) x (0.7 if accuracy > 0.85).
  Spark floor (a small Burst is always castable, paid in focus); casting in debt opens a bleeding wound on the casting arm.
- Injury table: cracked arm bone = slight tremor; broken = strong tremor (J swaps hands); severed hand cannot cast; head
  blow = blurred line 15 s; bleeding slows focus; burning = +20% focus per non-water/ice spell.

### 1.8 Modes, ranking, campaign ("מצבי משחק")
- PvP first. Duel 1v1 best of 3 rounds of **90 s**, each player bans a school, the **final test** starts at **60 s**
  (Ward off, mana regen doubled); time-out winner = who lost fewer voxels. Teams 2v2/3v3 (120 s), Deathmatch 4-8,
  Tournament 8/16, Players vs Bots (10 waves, boss every 5th). Losing both hands = out of the round in every mode.
- Ranks named after the academy: Initiate, Student, Scholar, Magister, Archmage; council = top 100. 3-month seasons,
  Glicko-2, leaving = loss. Full replays from the 30 Hz recording.
- Academy trials (PvE), 8 chapters (~20 min each) teaching symbols with creatures and a boss; chapter 8 ends with a duel
  against the head of the academy.

### 1.9 Academy and maps ("האקדמיה והמפות הקסומות")
- The academy is the menu (great hall = matchmaking/ladder; training yard = bow-to-duel; library = book/replays/lessons;
  lab tower; wand house; five towers). PvP map rules: >= 1 water source, >= 3 covers each broken by 2 strong hits,
  everything breaks, the boundary is the academy's shimmering ward (never an invisible wall), symmetric spawns **12 m**
  apart, every hazard marked by colour and sound. Maps: Duelling Courtyard (MVP), Great Library, Frozen Lake, Alchemy Lab,
  Greenhouse, Founders' Cemetery (ranked); Observatory, Upside-down Hall, Clock Room, Abyss Bridge (casual).

### 1.10 Bestiary ("הבסטיארי הקסום")
- Secondary role. Original creatures "born from magic", none from mythology or Wrecksmith. Each disrupts a different part
  of casting. 12 creatures: ink drops, glyph moths, wandering echo, mana leech, rune snake, alchemy toad, mirror shard,
  root lurker, living bell, foldling (paper), lantern eater, star grain. 7 bosses: the Open Tome, the Forgotten Lecturer,
  the Ink Whale, the Moth Mother, the Mirror Double, the Pot Heart, the Devouring Cloud (+ final duel vs the academy head).
  NOTE: Guy had **ChatGPT** build all 12 + 7 on branch `beasts/chapter1`; Claude then verified/fixed them.

### 1.11 Feel, reading the foe, controls ("מה הופך דו-קרב למספק", "שליטה וזיהוי מחוות")
- Trail speaks at > 60% confidence; rising school tone; **hitstop 40-60 ms** on strong hits (offline only: see rules);
  perfect cast flash + bell; charging shakes. Every spell leaves a visible trace in the world near the caster while he
  draws (the foe reads it). Counter symbol within 0.7 s deflects. Bluff (start one symbol, finish another). Beam struggle.
  No damage numbers.
- Controls: WASD; mouse turns camera; hold wand-hand button = freeze + draw; empty-hand button = Ward/deflect; short tap =
  Echo; J swap hands, G pick up wand; Space jump, Shift dash; Q/E/R/F seals; middle mouse cancel; Ctrl crouch.
- Recognition: NOT a neural net. $Q point-cloud recogniser + feature extraction in GDScript (< 1 ms); the tail (last 20%)
  is read separately first. Network: the client sends the stroke itself (~64 points); the host re-recognises and decides.
  Personal calibration: draw each symbol 3 times on first run.

### 1.12 Aiming, hands, defence ("כיוון, מצלמה וידיים", "הגנה והתחמקות")
- **Draw, then aim** (Guy's decision): free aim -> hold to draw with a frozen camera -> on release, non-fired forms
  (Burst, Nova, Imbue; + Orbit) go at once; fired forms (Bolt, Beam, Wall, Rune, summons; + Mark, Tether) **charge at the
  wand tip**; aim freely; click the same button to fire. **The charged spell waits up to 1.5 s, then fires by itself at
  the point under the crosshair** (mana is never lost; Guy). While charged: walk 70%, no mana regen, no Echo from that
  hand, mana is charged at release not at fire, a dash does not cancel it, you cannot fire while holding a Ward, a
  severed wand arm dissolves it. Beam: hold; follows the camera at up to **120 deg/s**; **at most 3 s** (Guy kept the
  cap on 18 Dec: "תשאיר"; it also ends on release or when mana runs out; last 0.3 s thins to 60%).
- Homing only via seal R (lock within 15 deg; -25% power, -30% speed, turns 90 deg/s, one in the air, broken by wall /
  Ward / 1 s without line of sight), summons and PvE creatures.
- Dominant hand chosen in the maker (default right); off-hand 30% less accurate; J swaps in 0.3 s; one severed hand: the
  wand falls and is caught by the other within 0.5 s; both severed = round lost; severing takes two stages (broken first);
  one spell severs at most one arm; map traps never sever.
- Defence: dash (Shift, 3 m, 0.3 s pass-through, 2 charges, 3 s each), Ward (empty-hand button, pane of light in front,
  durability 100, broken -> 2.5 s without, regen 20/s when not held, no mana regen while held, off in the final test),
  deflect (counter symbol on a held Ward within 0.7 s), cover (2 strong hits break it), jump (Space).

### 1.13 Chapters that exist ONLY on branches (not on main)
"חומר של קסם הוא מוצק" (solid spell matter), "כל קסם הוא פיזיקלי" (every spell is physical; on `vfx/spell-physics`,
`vfx/spell-look`), "הרונות: כל רונה אחרת" (every rune different; rune knockback k per school, tiers rock/stagger/
knockdown/fly), "מטריצת השילובים" (784 pairs, rules 1-12), "האסכולות: 17 בהשקה", "אסכולת הלהבים" (blades school: crescent
blades of force, cut is the main damage, blades are in the forces family and in the MVP), "שלוש צורות חדשות: סימן, קשירה,
מסלול" (Mark: stamps the school's sign on a target, next hit detonates it ~x2; Tether: a physical cord of the school's
matter pulling two things together; Orbit: 3-5 bodies circling the caster, intercepting and striking), creature rules
("כללים לכל היצורים", "טיפות דיו", "קיפולית"), clothes ("בגדים").

### 1.14 The plan inside DESIGN (MVP, build order, phases, agents)
- MVP answers two questions: is drawing a spell and watching it wreck the room fun the fifth time, and does a 1v1
  networked duel feel fair and tense. MVP scope: courtyard only; two networked players + a training bot; schools fire,
  water, earth, air, ice, telekinesis; forms Burst, Bolt, Beam, Wall, Rune; modifiers size, charge, copies, stance, cancel;
  interactions steam, freeze, firestorm, mud, flying rock, shattering a frozen limb; systems mana, focus, failure by
  confidence, basic book, visible trace, magister camera + manual aim, losing on both hands; 1v1 over Steam, best of 3,
  recognition on the client, physics on the host.
- **Build order ("סדר בנייה")** - each step ends in something playable and tested:

| Step | What | Done when |
| --- | --- | --- |
| 1 | New project copying Wrecksmith's physics layer (voxels, body, damage, Jolt, Breakable, fire, ice) | a robed wizard stands in the courtyard and a click fells a column |
| 2 | Magister camera + crosshair, frozen camera while drawing, trail in the world before the wand | both wizards in frame; the line draws and vanishes on release |
| 3 | $Q recogniser + feature extraction + test screen | 6 symbols recognised at 95% over 100 recorded drawings |
| 4 | Grammar engine | a unit test produces the doc's 12 example spells |
| 5 | Spell execution Bolt, Burst, Wall, Beam, Rune with physics | fire Bolt burns a wooden wall, earth Wall blocks a Bolt |
| 6 | Element interactions | water on fire makes concealing steam, no manual touch |
| 7 | Mana, focus, failure, stance, cancel | a crooked drawing makes a mixture; cancel leaves a grey trace |
| 8 | Bot that draws by itself with noise | the bot beats a beginner in about half the duels |
| 9 | Network 1v1, visible trace, lag compensation | two PCs at 120 ms play best-of-3 with no drift; Ward vs Bolt works on both |
| 10 | Feel: coloured trail, hitstop, perfect cast, deflect | a playtester asks for another round |
| 11 | Basic book + lab | a new combination is written with "?" then with a name |
| 12 | Playtest: 20 human duels | no combination wins > 60% of rounds; a beginner wins >= 1 round in 5 vs an expert |

- **Phases ("שלבים")**: 0 foundations (skeleton, contracts, harness, style guide; gate: Guy approves the style guide);
  1 body & world (steps 1-2); 2 casting (steps 3, 4, 7); 3 spells (steps 5, 6, 10; gate: fire burns a wall, water on
  fire makes steam, and it feels good to Guy); 4 opponent (steps 8-9); 5 vertical slice (steps 11-12; 20 human duels;
  Guy decides to continue); 6 full multiplayer (5 modes, ranking, dedicated server, tournament, 6 ranked maps, wands);
  7 single player (8 chapters, creatures, bosses, PvBots; parallel to 6); 8 all schools (21 remaining, other endings,
  scrolls; gate: no combination > 60%); 9 polish & launch (Guy approves launch).
- 17 builder roles (architecture, physics port, character, camera & controls, recogniser, grammar, spells & elements,
  combat systems, network, AI, maps, UI, feel & effects, art, sound, content & progression, Steam & release) and 12
  review roles (automated tests, bug hunter, code review, gameplay, balance, graphics, sound, performance - 60 fps on a
  GTX 1060 / 4 cores / 1080p, physics step <= 4 ms of 8.3, network & cheating, UX & accessibility, doc consistency,
  release readiness). **An agent never reviews its own work.** Findings: ticket (severity blocking/serious/normal/
  cosmetic, repro seed + recording, owner, doc section) -> triage -> fix -> the same reviewer re-checks -> a phase does
  not close with an open blocking/serious finding.
- Claude vs Guy (DESIGN "מה Claude עושה ומה גיא עושה"): Claude splits stages into tasks, briefs agents, reviews against
  the doc, runs reviewers at each gate, updates the doc when a decision changes, sends Guy a weekly summary. Guy plays
  every gate (~30 min), approves the style guide, records drawings, brings 10 friends for phase 5, and **alone decides**
  core design changes, the name, price and Steam publishing. **Stop and ask Guy** when a reviewer shows the doc does not
  work, when an asset needs a paid licence, and when anything is to leave the project.

### 1.15 Where the project is in that plan (20 Dec 2026)

| Plan item | State | Where |
| --- | --- | --- |
| Phase 0 (skeleton, contracts, harness, style guide v0, colour-blind MVP palette) | DONE | main (a3f3f27, a939538) |
| Phase 1 / steps 1-2 (ported physics layer, courtyard, new wizard, column falls, magister camera, trail) | DONE | main (68a4f16 ... 387ccc1) |
| Phase 2 / steps 3, 4, 7 (recogniser, grammar, mana/focus/failure/stance/cancel/injuries, names in 16 languages, conducting wand arm) | DONE, gate 542 | main (up to e7a97bd; promoted from `phase2/casting`) |
| Phase 3 / steps 5, 6, 10 (spells, interactions, feel) | IN PROGRESS on branches: VFX toolkit + forms (`vfx/*`), knockback, voxel loss, solid matter, sever/bisection, runes, spell physics, spell look; combined on `integration/2026-12-19-a` (gate 727) | branches only |
| Phase 4 / step 8 (bot) + duel core (draw-then-aim, Ward, dash, rounds, HUD) | IN PROGRESS: `game/duel-core` (+ `-A`, `-B`); plan `docs/tech/duel_core.md` | branches only |
| Phase 4 / step 9 (network duel) | NOT STARTED (only the contract `scripts/contracts/net_msg.gd` and Wrecksmith's net code) | - |
| Phase 5 (book + lab, 20 human duels) | NOT STARTED | - |
| Phase 6 pieces pulled forward by Guy: academy hub, HUD design, maps alive, everything breaks, music, sound, clothes, wizard detail, title screen + wizard maker | Built on branches, several critic loops done, NOT on main | `ui/hud-and-hub`, `maps/*`, `music/first-pass`, `sound/sfx-grounded`, `body/clothes`, `look/wizard-detail`, `ui/title-and-maker` |
| Phase 7 pieces pulled forward: creatures (chapter 1 by ChatGPT; reactions + deep bestiary by Claude) | IN PROGRESS | `beasts/chapter1`, `beasts/bestiary*` |
| Phase 8 pieces pulled forward: blades school, new forms Mark/Tether/Orbit (design + grammar), 784 combos | Designed + data + grammar on branches | `design/*` |

Guy's latest direction (20 Dec 10:18): "not yet" to a downloadable build; "continue implementing the rest of the plan and
merge stage by stage" (promotion order in section 6). At 11:31 he asked to run the playable duel ("stage 2") in parallel,
which is why `game/duel-core` exists.

---

## 2. Guy's decisions log (dated; beyond the text of CLAUDE.md)

| Date (UTC) | Decision (Guy's words translated) | Where it lives |
| --- | --- | --- |
| 20 Dec, continuation | “Only new branches, no main or source branch changes.” Includes documentation and promotion. | §6 and [00_START](00_START.md) §0.5 |
| 20 Dec, continuation | Automate integration every six hours when the active work changes. | Local task on Guy's device. See [PROGRESS.md](PROGRESS.md) |
| 16 Dec | Ship in Steam's 16 most played languages, **no Hebrew** (an earlier commit c81201b added Hebrew; reverted by 0b2b76f/424c2c5) | CLAUDE.md, DESIGN "שפות ותרגום", test_loc |
| 16-17 Dec | Wizards never blocky, never gladiators; bodies never hollow; everything breaks; clothes break; sever any part; voxel loss and knockback per hit; maps alive; air vs telekinesis never alike; sound L1 "game-crisp" picked by ear; ElevenLabs only paid, never voices | CLAUDE.md rules |
| 17 Dec 18:39 | Approved adding music-sample sites theremin.music.uiowa.edu and karoryfer.com (and shop.karoryfer.com on 18 Dec) to the environment allowlist | environment setting (Claude's machine) |
| 18 Dec 09:59 | Glyph read at 15% of the foe's screen; rune visible at every range; Ward colour: "you choose" (-> #f3ead2); "don't keep the hitstop" (online); dust colours "you choose"; five blades combinations: yes | CLAUDE.md "GUY'S READ AND FEEL DECISIONS", bible section 10 |
| 18 Dec 14:34 | "Make sure every rune has a different effect, and the knockback depends on the rune's type" | CLAUDE.md "EVERY RUNE IS DIFFERENT", data/runes.json |
| 18 Dec 18:33 | "The stone must not pass through the player but get stuck in him, it is a physical object; and so for every school of physical magic" | CLAUDE.md "SPELL MATTER IS SOLID" |
| 18 Dec 19:40 | Beam cap: keep **3 s** ("תשאיר") | bible 4.3, `spell.duration_s.beam` = 3.0 |
| 18 Dec 20:04-20:08 | Creatures may start in parallel; rule 11 (combo cost) approved | DESIGN "מטריצת השילובים" rule 11 |
| 18 Dec 21:34 | "I gave ChatGPT the creatures to build; saved in BEASTS/CHAPTER1. Check it works, send pictures, continue the rest" | `beasts/chapter1` |
| 19 Dec 09:49 | Merge all branches periodically to check everything plays together | CLAUDE.md "INTEGRATE OFTEN" |
| 19 Dec 10:34 | A main menu; on first launch the player designs his wizard, and can change the look later in the lobby | `ui/title-and-maker` |
| 20 Dec 06:37 | "Continue in Hebrew" (all replies to Guy in Hebrew) | - |
| 20 Dec 06:47 | All spells physically affected (impact, collision, knockback, scatter) | CLAUDE.md "EVERY SPELL IS PHYSICAL" |
| 20 Dec 07:47 | Animations, mechanics, attacks and detailed design for every monster | `beasts/bestiary` |
| 20 Dec ~08:15 | Invest more in rune and spell visuals; rune floor mark too simple | CLAUDE.md "RUNES AND SPELLS LOOK RICH" |
| 20 Dec 09:09 | "Monsters don't look affected by or reacting to the spells that hit them" | CLAUDE.md "CREATURES REACT TO EVERY SPELL" |
| 20 Dec 10:18 | Not yet a playable download; continue the plan and merge stage by stage | promotion order (section 6) |
| 20 Dec 11:31 | Parallelise the duel ("stage 2") with the current work | `game/duel-core` |
| 20 Dec 12:02 | Duel answers: 1. the charged spell fires anyway; 2. draw; 3. accept the recommendation (Student first); 4. the courtyard is rebuilt completely between rounds | CLAUDE.md "GUY'S DUEL DECISIONS", duel_core.md 9.1 |
| 20 Dec 13:25 | In parallel, improve the aesthetics of the **magic walls** (the Wall form) | `vfx/spell-look` walls group |
| 20 Dec 15:24 | Write this handover when weekly usage nears 100% | this handover |

---

## 3. Standing rules (CLAUDE.md on main 9814e7a) as an actionable checklist

Every rule below is binding on every change. Numbers are exact. "(Guy)" = Guy's own order.

### 3.1 Process rules
- [ ] `docs/DESIGN.md` is the source of truth. If you change a number, change `data/tuning.json` AND the doc together.
- [ ] **Contracts** (`scripts/contracts/`: stroke.gd, recognition_result.gd, spell_spec.gd, hit_event.gd, net_msg.gd,
      tuning.gd) change **only through the lead**, never inside a feature task. A feature that needs one adds a field
      behind a default that leaves old behaviour unchanged and reports it for review (pending ones: `net_msg.gd` LOOK
      message on `ui/title-and-maker`; `hit_event.gd` `push` field on `vfx/spell-look-audit`).
- [ ] **No magic numbers**: every number goes into `data/tuning.json` as `{"value": ..., "doc": "<DESIGN section or doc
      path>", "impl": true?}` (`impl: true` = chosen while building, not in the doc). `Tuning.f("key")`; a missing key is
      an error, never a silent default. Parallel packages append their keys under their own marker line (e.g.
      `"_duel_a": "...its new keys go right below this line"`) to avoid merge conflicts.
- [ ] **Bots and tests cast by DRAWING strokes through the recogniser**, never by building a SpellSpec directly (only
      grammar unit tests may).
- [ ] **Deterministic**: seed every RNG; compare numbers and names, never whole nodes. Probes print a HASH; two runs must
      match. Cosmetic scatter is seeded so both sides of a networked duel see the same.
- [ ] GDScript: `:=` cannot infer from a Variant - give the type. Never name things that shadow native properties
      (`scale`, `name`, ...).
- [ ] **No Harry Potter** names, words or symbols. Everything original.
- [ ] **Integrate often** (Guy): every few hours and after any big feature lands, merge ALL active branches on a dated
      branch `integration/YYYY-MM-DD-x` cut from main; resolve conflicts by understanding both sides (never drop one);
      import + pure suites + full gate (`GATE.min` = combined ok count); play the real duel and the trials headless; render
      one combined clip where features meet (a hit that pushes, chips voxels, lodges stone and severs; a rune; a creature).
      Cross-feature bugs are fixed on the integration branch and reported. A branch whose workflow and critics are done is
      promoted to main from a green integration run. Branch work continues on its branch and merges main afterwards.
- [ ] Every new player-readable line ships with its translation in **ALL 16 languages in the same change**: en, zh_CN,
      ru, es, es_419, pt_BR, de, ja, fr, pl, ko, zh_TW, tr, it, uk, th (Steam's most played). **No Hebrew in the game.**
      Spell names are built from translated parts (school adjective + form noun), never translated one by one. Glyphs are
      never translated. `test_loc` fails on any gap.
- [ ] Every sound/music file records its source in `art/CREDITS.md` (ElevenLabs files: the prompt and the date).
- [ ] No model names in anything committed; never commit secrets or the owner's e-mail.

### 3.2 Bodies, damage, physics
- [ ] **Bodies are never hollow**: every wizard keeps Wrecksmith's full inside - flesh, bones (crack, break, sever),
      organs (brain, heart, lungs, guts...). A cut/burn/shatter opens onto flesh and bone. Suites that must stay green on
      the wizard body: test_inner_flesh, test_organs, test_brain, test_arm_cracks, test_torn_off, test_bleed_out...
- [ ] **Every body part can be cut and severed, head included, from any angle** (Guy: "as in Wrecksmith"): hands,
      forearms, upper arms, feet, shins, thighs, head, along the actual cut line (partial cuts may leave a part hanging),
      flesh/bone/blood at both ends. Severed head = death (round ends).
- [ ] **The body can be cut in two** by a great cut or blast through the trunk: upper (head + arms) and lower (hips +
      legs), spine, ribs, organs, gut ropes spilling, flesh and bone at both faces, death.
- [ ] DESIGN guards stay: severing takes **two stages** (broken or deep-cut first, then off); **one spell severs at most
      one part**; **map traps break but never sever** (runes are traps: `can_sever = false`). No school/form may forbid a
      part from coming off.
- [ ] **Every hit takes voxels at the point of impact**, scaled by damage (light = a few surface voxels, heavy = a crater
      into flesh and bone), for every school/form/size/mix, missiles, areas, beams, runes, walls, falling debris, traps.
      Per element: fire chars and crumbles, frost shatters, lightning pits entry and exit, air sand-blasts small chips,
      telekinesis squeezes out, blunt craters, edge slices. Lost voxels fall as real pieces (local, capped, sleeping), never
      vanish. On cloth: the robe holes first; voxels under it go only when damage reaches through.
- [ ] **Every hit knocks the victim back** by the spell's momentum (size, charge, perfect push more) with real impulses on
      ragdoll parts (never teleport/canned animation). Blasts (Burst, Nova, exploding payload, mixture blast wave) throw
      everyone in radius away from centre, falling off with distance. Tiers: small = rock, medium = stagger a step, great /
      close blast = knocked off feet and flying (further in the air). Direction and hit location matter (high on the
      shoulder turns him). Pushing schools (air, water, air payload) push harder than their damage; telekinesis grips and
      throws on its own terms. **The Ward lets half the push through** (`defense.ward_push` = 0.5). Thrown wizards hit
      walls/props/each other and break things; deterministic and networked as gameplay. Design: `docs/tech/knockback.md`.
- [ ] **Spell matter is solid** (Guy): stone, ice, metal and every physical piece (Burst chunks, Bolt bodies, shards,
      wall/pillar debris) never passes through a wizard, prop or wall: hits the first thing, pushes it, takes voxels there,
      then **lodges** (sharp shards and small stones stay stuck in the part and move with it) or **bounces and falls**
      (large blunt chunks). Holds for earth, ice, metal/magnetism, blades, necromancy (bone), life/nature (thorns, wood,
      vines/roots wrap a part), alchemy, animation, beasts, and debris thrown by gravity/telekinesis. Fluids (water, blood)
      splash, soak the robe, drip. Visual-only debris only if too small to read as an object.
- [ ] **Every spell is physical** (Guy, 20 Dec): every school and form carries momentum (mass x speed, scaled by
      size/charge/perfect); on hitting the foe, a prop, a wall, the Ward or another spell it pushes them and is itself
      changed (stopped, deflected, split, splashed, scattered; scatter = incoming direction mirrored over the struck
      surface, widened by hardness, slowed by what it lost). Moving/turning targets change the landing and scatter. Energy
      schools with their own matter: fire splashes, spreads and wraps; light glances and reflects; lightning jumps to the
      nearest conductor; air's gust breaks around and shoves; telekinesis grips and bends; sound and psychic ripple out;
      shadow pools and clings. Nothing passes through a body. Spells meeting in the air collide by momentum + school
      reactions. Only the blow is authoritative. Design: `docs/tech/spell_physics.md` (branch `vfx/spell-physics`).
- [ ] **Everything in a map breaks** (Guy): props/furniture are Breakables; walls, columns, arches, stairs, balustrades,
      statues, fountains are masonry pieces (each its own Breakable, chunked by material); unsupported pieces fall (support
      graph); outer walls break onto more structure; the arena bound is the academy's ward (transparent, shimmers when
      approached or hit), never an invisible wall; floor top layer cracks into shallow craters over unbreakable bedrock
      (marked layers - ice, wooden bridge, wooden gallery floor - break through). Everything sleeps until hit; **220-piece
      cap**, debris sleeping/merging; only gameplay-sized pieces networked. Design: `docs/tech/destruction.md`.
- [ ] **Clothes break too** (Guy): robe, loose sleeves and skirt, sash, hat, boots are a breakable layer: light/glancing
      hits tear/slit/hole cloth without a wound; loose cloth is cut off (falls as light pieces: local, capped, sleeping);
      fire burns the robe before skin (wet robe resists); frozen cloth shatters; soaked cloth darkens and hangs heavy. Under
      cloth: shirt, skin, flesh, bone. **Cloth damage must never read as a wound.** Design: `docs/tech/clothes.md`.
- [ ] **Creatures react to every spell** (Guy, 20 Dec): same path as wizards (SpellHits / HitQueue / Knockback /
      HitChips / solid matter); pushed by momentum (light flinch, heavy stagger, small fly), voxels lost per element, solid
      matter lodges, parts sever where the body allows; visible reaction at once: hurt flinch from the hit's direction,
      its own cry, the school's status on its own matter (paper burns and curls, ink splashes, glass cracks, wax melts, a
      bell rings, frozen, soaked, gripped, cut). The hit interrupts or delays its attack per its design; bosses resist by
      phase, never ignore. Nothing absorbs a spell without a visible answer. Design: `docs/bestiary/REACTIONS.md`
      (branch `beasts/bestiary`).
- [ ] **Every rune is different** (Guy): each school's Rune (Snare) has its own mechanic and status (not a recoloured
      burst) and its own knockback direction + tier through the knockback model, scaled by size/charge/perfect. Traps
      never sever. DESIGN "הרונות: כל רונה אחרת", `data/runes.json`.

### 3.3 Look, read, feel
- [ ] **Wizards never blocky, never gladiator-like**: no Physique "classic"/"strong" cubes; Physique "human" tech
      (FineBody / FineHead / FineSmooth, half-size voxels) as a NEW wizard: slender build, original heads/faces, loose robe
      to the shins with wide sleeves, tall pointed hat, boots; no bare muscled chest, sandals, loincloth or gladiator head.
- [ ] **Spell and combat visuals are the top priority** (Guy): casting, charged orb, travel, impact, hits on bodies,
      wounds, Ward, deflects, interactions, hitstop, camera, round end get the most time/budget: the VFX bible
      (`docs/style/spell_vfx_bible.md`) per school and form, lookdev in the VFX lab before wiring, a panel of independent
      critics (read from the foe at 12 m and colour-blind; motion/timing; craft/material), several iterations.
- [ ] **Air and telekinesis never look alike**, in any form/size/mix. AIR = OPEN shapes only (broken, curved, dashed
      streaks, spiral swirls along travel; never a closed ring or a dark core), pale grey-white, unsaturated, no glow/light,
      dust and grit, fast and gusty, things scatter and bend away. TELEKINESIS = CLOSED shapes (lens or ring with a dark
      warped heart), saturated violet, held things float with a violet rim and a faint tether to the wand, slow
      grip-then-throw, grips and squeezes on contact. Every VFX critic checks the pair side by side, unlabelled, in colour,
      greyscale, the three colour-blind modes and at 12 m: told apart by shape and motion alone.
- [ ] **Runes and spells look rich** (Guy, 20 Dec): a rune's floor mark is never a plain thin ring with a small glyph:
      a carved, layered sigil (outer band with its own micro-script, inner rings, the school's geometry and matter, real
      voxel relief in the floor, living idle motion, build-up on carve, crescendo on trigger, a scar after), different per
      school, readable at every range. **No effect ships as a single flat shape, ring or blob.** Design:
      `docs/style/rune_sigils.md` (branch `vfx/rune-sigils`).
- [ ] **Guy's read and feel decisions (18 Dec)**: the foe sees a drawn glyph at **>= 15% of his screen height at 12 m**
      (135 px at 900p, 162 px at 1080p, ~2.8 m; only the foe's presentation scales; recogniser, mana, physics unchanged);
      a waiting rune is visible at **every range** (readable within 8 m, faint beyond, never hidden); **networked duels have
      NO hitstop at all** (offline keeps 40-60 ms); **the Ward stays neutral warm white #f3ead2** (never a school colour;
      only the hit tiles flash the attacker's colour for 4 frames); glowing-dust mode colours wound dust by the school that
      made it (accent, **40%** energy), warm white #f3ead2 at 30% for wounds with no school. Bible section 10.
- [ ] **Guy's duel decisions (20 Dec, `docs/tech/duel_core.md` section 9)**: a charged spell whose **1.5 s** run out
      while the Ward is held **FIRES anyway** (mana never lost); a time-out round with exactly equal voxels lost is a
      **DRAW** nobody scores (no extra round); bot tiers = academy ranks **Initiate, Student, Scholar, Magister, Archmage**;
      a new player meets **tier 2 (Student)** first (wins about half vs a beginner); between rounds the courtyard is
      **REBUILT whole**.
- [ ] Beam: held at most **3 s** (`spell.duration_s.beam` = 3.0), follows the camera at <= 120 deg/s, drains its up-front
      cost again per second held (`beam.drain_cost_per_s` = 1.0).
- [ ] **Maps feel alive, beautiful, detailed** (Guy): a living place at night (torch/candle flames, banners and cloth in
      wind, fountain water, leaves, embers and dust in light shafts, moths at lanterns, birds/bats, clouds over the moon,
      lit windows with passing silhouettes, floating lanterns, drifting runes, enchanted plants), rich detail (carving,
      trim, wear, cracks, moss, ivy, puddles, rugs, books, clutter), composed light (moon key, warm/cool pools, depth fog,
      starry sky). Cheap (pooled, LOD'd, sleeps off-screen), never clutters the 12 m duel lane or hides a wizard (wizards
      separate by value), everything still breaks.
- [ ] **HUD and the academy hub get real investment but never clutter**: no health bar; mana reads at the wand tip; show
      only what the player cannot read from the world (`docs/style/hud_hub.md`). The menu is the academy (hub): walk to
      the great hall to find a duel; library, lab, wand house, towers are places, not screens.
- [ ] **Effects are a first-class deliverable**: every visual and sound effect gets an INDEPENDENT effects critic (never
      the builder) judging stills, frame sheets and spectrograms against `docs/style/effects_bar.md` (readable in **0.5 s**,
      shape language per school, anticipation -> release -> impact -> dissipation, value/colour contrast against the night
      academy, no muddy additive blobs, no flat placeholder look, sound in sync). Loop fix -> re-judge until pass; what
      could not pass is reported to Guy honestly.

### 3.4 Sound and music
- [ ] **Human voices** (breaths, efforts, pain, deaths) are **never AI and never TTS**: built by our tools from real
      **CC0 / public-domain** human recordings (as Wrecksmith's). The wizards' voice is a quiet wordless mumble.
- [ ] Non-human SFX and music may come from CC0 recordings, our own synthesis, or **ElevenLabs** (sound generation /
      music) **only under a paid ElevenLabs plan** (commercial use, no attribution). ElevenLabs is used for nothing else
      (never voices). Every file's source in `art/CREDITS.md` (ElevenLabs: prompt + date) so the licence and Steam's AI
      survey can be answered exactly.
- [ ] **SFX style = L1 "game-crisp"** (Guy picked by ear from the ladder in `docs/style/sound_style.md` "style levels"):
      built from real recordings then stylised - half tails, almost dry, the main hit plus a few big real pieces, harder
      attack, a little low weight, band **70 Hz-10 kHz**; applies to all effects and destruction chunk bursts.
      FORBIDDEN at every level: tuned resonator grains standing in for matter, pitch quantised to a scale, periodic machine
      timing, digital click onsets, bit-crush or quantisation noise, stepped/sample-and-hold amplitude, fizzing stacked
      saturation. Every restyle is A/B'd and **Guy's ear decides**; measurement-only critics cannot pass a sound alone.
- [ ] **Music sounds produced, not MIDI-ish**: best verified CC0/unrestricted sample sets (VSCO 2 CE, VCSL, Karoryfer CC0
      ...), velocity layers, round-robins, real articulations and legato, human timing, a real mix (convolution reverb, EQ,
      bus compression, stereo image, mastering to the brief's loudness, `docs/style/music_brief.md`), judged by an
      independent audio-engineer critic against professional game soundtracks, looped until it passes.

---

## 4. Code architecture

### 4.1 Toolchain
- Godot **4.7.2-stable**, GDScript only, physics engine **Jolt** at **120 Hz** (`project.godot`:
  `physics_ticks_per_second=120`, `max_physics_steps_per_frame=4`, `physics_interpolation=true`,
  `jolt_physics_3d/simulation/velocity_steps=12`), window 1600x900 (`canvas_items` stretch, `expand`).
- Main scene `res://scenes/main.tscn` (script `scripts/main.gd`). Scenes in the repo: `scenes/main.tscn`,
  `scenes/library.tscn`, `scenes/tools/` - nearly everything is built in code.
- Autoloads (integration branch): `Data` (scripts/autoload/data.gd - Wrecksmith's content tables), `Save`
  (scripts/autoload/save.gd), `Net` (scripts/net/net.gd), `Sfx` (scripts/autoload/sfx.gd). `Loc`
  (scripts/autoload/loc.gd) is a `class_name` static helper, not an autoload; `Tuning` is the contract
  `scripts/contracts/tuning.gd`.
- Python 3 tools (art/sound generation, sheets, checks) in `tools/`; ffmpeg; on headless Linux, lavapipe (software Vulkan,
  `/opt/lavapipe/lvp_icd.json`) + `xvfb-run` for renders.
- Claude's machine: 16 GB RAM, 4 cores, shared by up to ~11 workflows; the OOM killer stopped heavy probes several times
  (hence the one-Godot-at-a-time rule and the memory waits, section 5.4).

### 4.2 Top-level layout (integration branch; main has a subset)
```
CLAUDE.md            standing rules (main is the master copy; branches merge it)
docs/DESIGN.md       design doc (Hebrew, source of truth)
docs/style/          effects_bar.md, spell_vfx_bible.md, style_guide.html, sound_style.md, music_brief.md, hud_hub.md,
                     environment_bar.md, wizard_detail.md, mockups/ (+ rune_sigils.md, spell_look_audit.md,
                     title_and_maker.md on their branches)
docs/tech/           knockback.md, destruction.md, clothes.md (+ spell_physics.md, duel_core.md on their branches)
docs/maps/           academy_hub.md, courtyard_dressing.md, great_library.md
docs/bestiary/       FRAMEWORK.md, REACTIONS.md, boss_rules.md, one file per creature/boss (branch beasts/bestiary)
docs/CREATURE_IDEAS.md, docs/CREATURE_TRIALS.md   ChatGPT's creature notes (beasts/chapter1 lineage)
data/                every number and table (JSON)
i18n/                catalog.json + <code>.json (15 non-English), i18n/spells/, i18n/creatures/
scripts/             game code (4.3)
scenes/              main.tscn, library.tscn, tools/
shaders/, art/       shaders; voxel .glb kits, audio, music, fonts, creatures, art/CREDITS.md
tests/               gate suites (tests/test_*.gd), pure suites (tests/casting, tests/data, tests/destruction),
                     probes (tests/<name>.gd run with --probe), tests/GATE.txt, tests/GATE.min
tools/               gate.sh and generators/checkers (gen_*.py, vfx_*_edit.py sheets, palette_check.py,
                     value_check.py, av_sync_check.py, recognizer_eval.gd, music/ ...)
screens/             committed reference stills/videos (stage1_*, stage2_*, hub_*, vfx_*), screens/tmp ignored
shots/               per-branch deliverable folder (has .gdignore; a few committed, most renders are NOT committed)
native/, extension/  Wrecksmith's native bits (GDExtension) carried over
check.sh             parse check (an --import run, prints SCRIPT ERRORs)
run_tests.sh         check.sh + tools/gate.sh + pure suites
override.cfg         written/removed by gate.sh (ignored by git)
```

### 4.3 Systems and their files (integration/2026-12-19-a unless noted)
- **Entry** `scripts/main.gd`: no args = Duelling Courtyard (`Courtyard.open`); env `ORDAN_MAP=library` = Great Library,
  `ORDAN_MAP=destruction_room` = destruction test room; `-- --trials [id]` = academy trials (default `ink_drops`; B toggles
  trials/home, Tab = trial index, PgUp/PgDn = previous/next, Enter after the end, Home = mixed); `-- --hub` = academy hub
  (`AcademySession`); `-- --test a,b,c` = gate runner (`tests/runner.gd`); `-- --probe name` = `res://tests/<name>.gd` as a
  scene (exit 2 if it does not load). Never builds Wrecksmith's Arena/Match/Hud/menus (`test_ordan_no_wrecksmith`).
  On `ui/title-and-maker` the default boot is the title over the academy (first run: language, title, maker) and adds
  `--duel`, `--title`, `--maker`, `--first-run`.
- **Contracts** `scripts/contracts/`: `stroke.gd` (one wand stroke in screen pixels, from input or bots),
  `recognition_result.gd` (what the recogniser read; host re-runs it), `spell_spec.gd` (the spell sentence:
  `Grammar.compose(RecognitionResult, CastContext) -> SpellSpec`), `hit_event.gd` (a spell touching a body/prop as a
  Wrecksmith blow: kind + momentum, `can_sever`, part, `to_dict()` for the net), `net_msg.gd` (host-authoritative duel
  messages: stroke in, HIT/WARD/DODGE/STATE 30 Hz/ROUND out, `MAX_STROKE_POINTS` 64), `tuning.gd` (Tuning.f). Owner: the
  lead only.
- **Casting** `scripts/casting/recognizer/` (recognizer.gd $Q + features + endings, qpoint.gd, glyph_bank.gd,
  glyph_shapes.gd, glyph_structure.gd, stroke_features.gd, stroke_synth.gd = synthetic strokes for bots/tests),
  `scripts/casting/grammar/` (grammar.gd, cast_context.gd, mana_pool.gd), `scripts/casting/names/spell_names.gd`.
- **The wizard and casting in the world** `scripts/ordan/`: wizard.gd (Wrecksmith Fighter with the whole inside),
  wizard_look.gd, wizard_hat.gd, caster.gd (one casting pipeline per wizard), caster_input.gd (mouse/keys: aim, then draw),
  magister_cam.gd, wand_trace.gd (the glowing glyph in the world), wand_conduct.gd (the conducting wand arm), cast_body.gd
  (stance/injury effects on casting), cast_event.gd, cast_flash.gd, hand_tremor.gd, spell_label.gd, rune_crosshair.gd,
  ordan_hud.gd, ordan_fonts.gd, round_rules.gd, courtyard.gd (the map built in code from the `ac_*` voxel kit),
  destruction_room.gd, `maps/` (library.gd, academy_hub.gd, courtyard_dressing.gd, env shaders), `hub/` (academy_session.gd,
  hub_ui.gd, hub_input.gd, hub_kit.gd, hub_spot.gd, hub_ward.gd, hub_repair.gd, practice_bolt.gd), `vfx/` (4.3 VFX).
- **Spell execution / hit path** `scripts/spells/`: hit_queue.gd (blows wait and land <= `spell.hit_queue_per_tick` = 1
  per wizard per physics step: apply_hit costs 2.6-14 ms), spell_hits.gd (the only path from a non-missile spell to a
  body: `SpellHits.apply` / `hit_dict`), knockback.gd + knockback_model.gd, solid_pieces.gd + solid_link.gd + solid_matter.gd
  (spell matter as real bodies that hit, lodge or bounce; `data/solid_matter.json`), matter.gd (temperature/wetness/charge
  per courtyard, host-authoritative), rune_trap.gd + rune_body_fx.gd (runes, `data/runes.json`), spell_layers.gd (physics
  layers for spell fields). One HitEvent must do push + chips + sever exactly once each.
- **Wrecksmith body layer** `scripts/fighter/` (fighter.gd, combat.gd, anatomy.gd, fine_body.gd, fine_head.gd,
  fine_smooth.gd, physique.gd, pd.gd, fire.gd, stone.gd, hit_chips.gd = Ordan's voxel-loss floor, bot.gd ...),
  `scripts/voxel/` (chunk.gd, greedy.gd, voxel_part.gd, skin.gd, gut_rope.gd, open_fracture.gd), `scripts/game/`
  (Wrecksmith's game layer: breakable.gd, body.gd, arena*.gd ... most of it unused by Ordan), `scripts/beast/`.
- **Clothes** `scripts/body/` (cloth_layer.gd, cloth_piece.gd, cloth_flap.gd, cloth_layout.gd, cloth_surface.gd).
- **Destruction** `scripts/destruction/` (structure.gd + structure_graph.gd support graph, masonry.gd, masonry_draw.gd,
  floor_layer.gd, debris.gd, falling_block.gd, dust_fx.gd, chunk_sound.gd, riders.gd, structure_hits.gd,
  academy_ward.gd = the arena bound). `data/masonry.json`.
- **VFX toolkit** `scripts/ordan/vfx/`: vfx_director.gd (the one place effects are played from: owns LightPool, DecalPool,
  SoundCues, FeelService = hitstop + camera, ClutterGovernor), spell_fx.gd, bolt/burst/beam/wall/nova/rune/ward fx files
  (burst_fx.gd, beam_fx.gd, wall_fx.gd, nova_fx.gd, nova_ring.gd, rune_fx.gd, ward_fx.gd, hero_fx.gd), voxel_emitter.gd,
  voxel_shape.gd, solid_draw.gd, body_overlay.gd, aura_wrap.gd, fx_ribbon.gd, fx_distort.gd, fx_recipes.gd, vfx_palette.gd,
  vfx_seed.gd, vfx_data.gd, decal_pool.gd, light_pool.gd, clutter_governor.gd, feel_service.gd, sound_cues.gd.
  Data: `data/vfx.json`, `vfx_beam.json`, `vfx_burst.json`, `vfx_rune.json`, `vfx_wall.json`. The spell-look audit found
  these looks were not played in the game (trials drew placeholder boxes); `vfx/spell-look` wires them into play.
- **Creatures** `scripts/creatures/` (creature_director.gd = a trial in an isolated Courtyard, creature.gd, creature_ai.gd,
  chapter_ai.gd, boss_ai.gd, creature_rig.gd, creature_visual.gd, creature_spells.gd = trial-only spell executor ->
  director.impact -> SpellHits.hit_dict -> Creature.apply_hit, creature_trace.gd, ink_surface.gd, foldling_surface.gd,
  fold_map.gd, trial_audio.gd, trial_index.gd, trial_view.gd), data `data/creatures/`, i18n `i18n/creatures/`.
- **Duel core** (branch `game/duel-core*` only): `scripts/duel/` (DuelWard, DuelDodge, DuelMatch stub, DuelBot stub),
  tests test_duel_ward / test_duel_dodge / test_duel_injuries / test_combat_rules; plan `docs/tech/duel_core.md` (packages
  A draw-then-aim, B combat systems, C round controller + minimal HUD, D bot; section 6 = file ownership).
- **Net** `scripts/net/` (net.gd, seats.gd, friends.gd, lobby_chat.gd: Wrecksmith's GodotSteam host-authoritative layer).
- **UI** `scripts/ui/` (style.gd, ornament.gd, fps_meter.gd, net_meter.gd).

### 4.4 Data files (`data/`)
`tuning.json` (1052 keys on integration; every number, `{value, doc, impl?}`), `schools.json` (28 schools, glyphs,
elements, colours, MVP flags), `endings.json` (11 forms and how the recogniser detects them), `interactions.json`
(element pairs, order rules, name parts, the 784-pair `matrix`), `glyphs.json` (recogniser templates), `spell_names.json`,
`runes.json` (vocab, dirs, statuses, per-school runes), `solid_matter.json`, `masonry.json`, `vfx*.json`, `music.json`,
`sound_chunks.json`, `wizard_body.json`, `wizard_identities.json`, `fine_head_wizard_*.json`, `creatures/`, plus
Wrecksmith tables kept for the physics layer (`materials.json`, `body.json`, `armor.json`, `beasts*.json`, `fine_*`,
`presets.json`, `controls.json`, `campaign.json`, `modes.json`, `shop.json`).

### 4.5 Localisation pipeline (Wrecksmith's i18n workflow)
- Every player-visible string is written in **English in the code**. `i18n/catalog.json` lists the English lines (with
  where they are used); `i18n/<code>.json` holds each language's translation for the 15 non-English codes; the
  TranslationServer swaps Label/Button text automatically; lines with numbers go through `Loc.t()` before the numbers are
  inserted. Language = system's unless chosen in Options. `Loc.LANGS` in `scripts/autoload/loc.gd` lists the 16.
- Spell names: `i18n/spells/catalog.json` + `i18n/spells/<code>.json` (adjective + noun parts; e.g. zh "Great" = 巨型 as
  size; es/es_419/pt_BR/it say a shared preposition once; pt_BR sentence case). Creatures: `i18n/creatures/`.
- `tests/data/test_loc.gd` fails on any gap in any of the 16 languages, on Hebrew anywhere, and on hub literals that are
  not catalog lines. Every screen must fit the longest language (German).
- On `main` only `i18n/spells/` exists; the general catalog arrived with the hub/creature branches.

### 4.6 What lives only on branches (main lags)
`main` = phases 0-2 only (casting in the courtyard; GATE.min 542; 27 schools; DESIGN 1151 lines; docs = DESIGN,
effects_bar, style_guide). Everything else - VFX bible and toolkit, forms, blades, Mark/Tether/Orbit, 784 combos,
knockback, voxel loss, solid matter, severing anything + bisection, runes, spell physics, clothes, wizard detail, maps
alive, everything breaks, academy ward, hub, HUD design, music, SFX, creatures, bestiary, title + maker, duel core - is on
branches and combined on `integration/2026-12-19-a`. Do not develop new work on main.

---

## 5. How to run things

Set the Godot binary in BOTH variables (Part 0 section 0.4.0):

```
export G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64    # or your Godot 4.7.2; the commands in these files use $G
export GODOT="$G"   # tools/gate.sh, check.sh and run_tests.sh read $GODOT; without it they fall back to /opt/godot/...
```

Without `GODOT`, on a machine where Godot is not at that /opt path, `tools/gate.sh` fails every chunk with "godot exited
127" and `check.sh` prints "Godot not found" and exits 2. Run everything from the clone's root.
After adding any new `class_name` script, run the import once (it also regenerates `.uid` files; commit those).

### 5.1 Getting a clone
`git clone https://github.com/guymov217/Mage_game.git && git fetch origin && git checkout <branch>`. (On Claude's machine a
direct GitHub clone failed with curl error 18, so clones were made locally: `git clone -q /home/user/mage_game <dir>` then
`git remote set-url origin https://github.com/guymov217/Mage_game.git`. Always `git fetch -q origin` first and merge
`origin/<branch>`, never a stale local branch.) Git LFS is not used; the repo is large (art, audio, screens).

### 5.2 Play the game (needs a display + GPU, or xvfb + lavapipe)
```
$G --path .                                    # the Duelling Courtyard (default)
ORDAN_MAP=library $G --path .                  # the Great Library
ORDAN_MAP=destruction_room $G --path .         # the destruction test room
$G --path . -- --trials ink_drops              # academy trials (ids from CreatureDirector; ink_and_paper = mixed)
$G --path . -- --hub                           # the academy hub
# on ui/title-and-maker only:
$G --path .  |  -- --duel  |  -- --title  |  -- --maker  |  -- --first-run
```
Headless smoke run of a mode: `$G --headless --path . --fixed-fps 30 --quit-after 600 -- --trials ink_drops` (check the
log for SCRIPT ERROR / errors).

### 5.3 Tests
```
sh check.sh                                                   # parse every script (prints SCRIPT ERROR lines; empty = ok)
$G --headless --path . --import                               # after adding class_name scripts
$G --headless --path . --script res://tests/run_suites.gd     # all PURE suites (tests/casting, tests/data, tests/destruction)
$G --headless --path . --script res://tests/run_suites.gd -- grammar   # pure suites whose file name contains "grammar"
$G --headless --fixed-fps 120 --path . -- --test test_breakable        # one gate suite directly
sh tools/gate.sh test_breakable,test_torn_off                 # named gate suites (<= 8 per run, see 5.4)
QUICK=1 sh tools/gate.sh                                      # the 5-suite quick gate
sh tools/gate.sh                                              # the full gate (tests/GATE.txt, 3 chunks)
sh run_tests.sh                                               # parse + full gate + pure suites
$G --headless --fixed-fps 120 --path . -- --probe ordan_court # a probe; run twice: the HASH lines must match
```
- Pure suites extend `OrdanTest` (`tests/ordan_test.gd`; helpers `check`, `eq`, `report`); `run_suites.gd` seeds 1234
  before every test and fails on any compile/parse error in a loaded suite.
- Gate suites are `tests/test_*.gd` Nodes whose `test_*` methods may await physics frames; `tests/runner.gd` runs them
  (matching by substring), clears the static build cache `Fighter._listed` per suite, each test has its own physics world
  and seed. Output lines `ok  <suite>.<test>` / `FAIL <suite>.<test>` and `N passed, M failed`.
- Probes are `tests/<name>.gd` scenes (not in the gate) for shots, films and audits, configured by env vars, e.g.
  `vfx_lab` (VFX_SCENE=overview|play, SCHOOL, FORM, SIZE, CHARGE, VARIANT, TARGET, CAM=caster|foe|side|close, SLOWMO,
  DUMP_DIR, LOWGFX=1), `vfx_burst|vfx_beam|vfx_wall|vfx_rune|vfx_nova|vfx_bolts` (VFX_SCENE=...matrix|reel...),
  `runes_film` (ONLY=fire,ice; GLYPH_RANGE=1), `integration_show` (ACT=lab ...), `knockback_audit` (CASES=...),
  `voxel_loss_audit` (AUDIT_OUT, AUDIT_QUICK=1; 325 s), `sever_audit`, `spell_physics_audit` (CASES=mass,cover,...),
  `solid_matter_lab`, `ordan_court` (SHOT_DIR, MOVIE=1), `ordan_magister`, `ordan_systems` (ONLY=<still>), `ordan_trials`,
  `ordan_gore_show`, `ordan_sever_show`, `creature_shots`, `env_court_probe`, `env_library_probe`, `academy_hub`.
  Read the `##` header of each probe file for its options.

### 5.4 The gate (tools/gate.sh), GATE.txt, GATE.min
- `tests/GATE.txt`: one gate suite name per line (# comments); every suite must be listed in full (substring matching),
  and gate.sh FAILS if a listed suite did not run at all. 121 suites on integration (`88ecebd`).
- `tests/GATE.min`: the minimum number of `ok` lines the full gate must print. It is the **measured** ok count of the
  full gate on that branch (not a sum of branches; duplicates count once). Raise it in the same commit that adds tests
  ("Gate: GATE.min N (...)"); never lower it silently - a drop means tests were lost. Current values: main **542**,
  integration/2026-12-19-a **765 committed, true unique count 754** (3A.7 step 0 corrects it), vfx/spell-look **754**, beasts/bestiary **739**, beasts/bestiary-small_a **769**,
  game/duel-core* **727**, ui/title-and-maker **589**, vfx/spell-physics **606**, vfx/solid-matter **568**,
  body/sever-anything **581**, combat/knockback **555**, combat/runes **555**, body/voxel-loss **546**,
  beasts/chapter1 **619**.
- gate.sh FAILS when: Godot exits non-zero (e.g. 137 = OOM kill), any FAIL line, a listed suite did not run, ok count <
  GATE.min, or fewer `N passed` summary lines than chunks (crash/timeout). It writes `override.cfg` (worker_pool
  max_threads=1) for determinism and removes it after. Runs with `--headless --fixed-fps 120`. `CHUNKS` (default 3 for the
  full gate) splits it into separate Godot processes because one process grows past 2 GB; per-chunk `GATE_TIMEOUT`
  default 2400 s; `GATE_LOG` to keep the log; `GATE_MIN_OK` to override.
- The **flock version** (only on `game/duel-core*`, commit 67dfb5c; worth merging everywhere): one gate at a time
  machine-wide via `flock` on `$GATE_LOCK` (default `/tmp/ordan_gate.lock`, wait up to `GATE_LOCK_WAIT_S` 3600 s;
  `GATE_LOCK=none` skips), and before each Godot chunk it waits while `free -m` "available" < `GATE_MEM_MB` (2500) MB,
  checking every 60 s up to `GATE_MEM_WAIT_S` (1200 s), then runs anyway and says so.
- **Per-run suite cap**: agents ran **at most 8 suites per `tools/gate.sh <list>` call**; only the integration/promotion
  step runs the full gate. Machine rules Claude gave every agent: ONE Godot process at a time; before each launch check
  `free -m` and wait (sleep 30-60 s, up to 20 min) while available < 2000-2500 MB; never kill a process you did not start;
  keep renders short; watch `df -h /`.
- A branch is "green" when: `sh check.sh` prints nothing, the pure suites print 0 failed, and the full gate prints
  `gate: PASS` with ok >= GATE.min.

### 5.5 Headless video render (the exact recipe used for every deliverable)
```
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
  $G --path . --resolution 1600x900 --fixed-fps 30 --write-movie out.avi -- --probe runes_film
ffmpeg -y -i out.avi -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart out.mp4 && rm out.avi
```
- `--fixed-fps 30` makes the movie deterministic (physics still 120 Hz = 4 steps per frame). The probe decides the camera,
  captions and when to quit; env vars choose the scene (see 5.3). Stills: probes with `SHOT_DIR=<dir>` save PNGs.
- Lavapipe is slow (a first frame can take ~30 s; 10 stills took 485 s once); keep clips short (30-75 s).
- AVI is huge: convert and delete at once. Deliverable mp4/png went to the scratch `shots/` folder (not in git) and some
  to the branch's `screens/` or `shots/` folder when meant to be kept. `tools/*_edit.py` scripts cut reels and contact
  sheets from probe output (e.g. tools/runes_film_edit.py, tools/vfx_reel_edit.py, tools/solid_matter_edit.py).
- Frames for critics: `ffmpeg -i clip.mp4 -vf fps=8 frames/%04d.png` (dense around casts/impacts), contact sheets, 2x crops;
  greyscale and colour-blind (deutan/protan/tritan) versions; audio spectrograms (`ffmpeg -lavfi showspectrumpic`);
  `tools/palette_check.py`, `tools/value_check.py`, `tools/av_sync_check.py`.

---

## 6. Branch policy, integration and promotion

**Current policy.** Fetch and inspect new commits. Create a fresh working branch for the change, with a separate worktree when running parallel packages. Only write to the new branches created for this continuation. No promotion, rule edit on main, reset or push to a source branch. Record the resolution and compare both sides before testing. Keep the six-hour check device-local. When nothing active has changed, skip the integration. When work has changed, test a new dated combination and report its exact revisions and failures.

### Historical procedure before the new-branch instruction

- **Work branches** by area: `phase*/`, `vfx/*`, `combat/*`, `body/*`, `maps/*`, `design/*`, `beasts/*`, `ui/*`,
  `music/*`, `sound/*`, `look/*`, `game/*`. Parallel packages of one workflow get their own sub-branches
  (`game/duel-core-A`, `-B`; `beasts/bestiary-small_a`, `-small_b`; `vfx/spell-look-<group>`), built in separate git
  worktrees, each owning a disjoint set of files, then merged back into the parent branch.
- **Agents never push to main.** `main` receives only (a) CLAUDE.md rule edits written by the lead when Guy gives a
  standing order ("CLAUDE.md: <rule> (Guy): ..."), and (b) **promotions** of finished stages. Promotions so far were
  fast-forwards of `phase2/casting` into main; after each CLAUDE.md edit the lead merged main into the active branches
  ("Merge main (rule: ...) into <branch>").
- **Integration**: a dated branch `integration/YYYY-MM-DD-x` cut from main; merge `origin/<branch>` for every active
  branch, in groups (hit path: body/voxel-loss, body/sever-anything, combat/knockback, combat/runes, vfx/solid-matter;
  VFX: vfx/language, vfx/form-burst, -beam, -wall, -rune, -nova, vfx/academy-ward; design: design/combinations,
  design/new-forms, design/blades, design/blades-names; world: maps/alive, maps/everything-breaks, body/clothes,
  look/wizard-detail, music/first-pass, sound/sfx-grounded, ui/hud-and-hub; beasts: beasts/chapter1). Conflict policy:
  keep BOTH intents; `tests/GATE.txt` = union; `tests/GATE.min` = what the combined gate measures; JSON must stay valid
  (`python3 -m json.tool`); DESIGN.md keeps both sections; record every non-trivial resolution. Fixes for cross-feature
  bugs are committed on the integration branch ("Integration fix: ...") and reported to the owning branch. Current:
  `integration/2026-12-19-a` (origin `88ecebd`, fix round 1 pushed; the integration clone is clean and equal to origin -
  see Part 3A).
- **Promotion to main** (Guy, 20 Dec): when a branch's own workflow AND its critics are done AND it is green on the latest
  integration run, merge it to main (from the integration resolution), run the gate on main, push, then the next. Order:
  **1. combat/knockback, 2. body/voxel-loss, 3. vfx/solid-matter, 4. body/sever-anything (after the gore showcase),
  5. combat/runes (after the runes follow-up), 6. beasts/chapter1 (creatures)**. None of these has been promoted yet.
  After each promotion, update `tests/GATE.min` on main to the measured count and merge main into the active branches.
- Never resolve a conflict by dropping a side wholesale; never force-push shared branches; push with
  `git push -u origin <branch>` and retry up to 4 times with backoff on network errors.

### 6.1 Commit message conventions
- Imperative-ish, descriptive, sentence case, "<Area>: <what changed> (<why / Guy's order>)". Examples from history:
  `Knockback: every hit pushes by the spell's power, blasts throw (Guy's order)`;
  `Gate: GATE.min 542 (the full gate on ea91889: 542 ok, 0 failed, in 4 chunks)`;
  `Integration: merge body/sever-anything (build cache per suite: ...)`; `Integration fix round 1: ...`;
  `Verify phase 2: ...` (independent verifier's tests); `Duel B: ...` (package prefix);
  `HOOK (R3): ...` (a minimal, default-off hook in a file another package owns, named after the plan's requirement);
  `WIP saved when the usage limit stopped the agent (resume continues from here)` (an interrupted agent's safety commit);
  `CLAUDE.md: <rule> (Guy): ...` (rules on main only).
- Small commits. Every commit Claude made ended with two trailer lines (Co-Authored-By naming the Claude model, and a
  Claude-Session URL). ChatGPT must NOT copy them (not even from the prompts in `P_stage_prompts.md` or
  `chore/workflow-scripts`, where they are redacted to `<model>` / `<session link>`): use your own attribution line only
  if Guy wants one; never put model names inside files.
- Commit the generated `.uid` and `.import` files that the import creates for new scripts/assets; never commit
  `override.cfg`, `.godot/`, AVI files, dev logs (e.g. `hitches.txt`).

---

## 7. The critic process Claude used (how a result "passes")

The archived workflows (`chore/workflow-scripts`) follow the procedure below.

1. **Plan / design** (when the feature is large): a planning agent audits what exists and writes a design doc
   (`docs/tech/*.md`, `docs/style/*.md`, `docs/bestiary/*.md`) with numbers -> an independent critic checks it against
   DESIGN.md -> a revision answers every finding (e.g. "Duel core plan rev 2: answers every critic finding").
2. **Build** on the branch (or in parallel worktrees per package with disjoint file ownership), with tests written in the
   same change, the gate green, and a **deliverable render** (mp4 + contact sheet png) the builder must look at.
3. **Judge**, in parallel, by agents that **never built it** and do not render or commit:
   - an **independent verifier** (runs import, pure suites, the gate, its own probes and break attempts; checks the rules,
     e.g. never hollow, determinism, budgets, no placeholder left);
   - **effect critics** judging frames extracted from the deliverable against `docs/style/effects_bar.md`,
     `docs/style/spell_vfx_bible.md` (checklist 8.5) and the relevant rules. The standard panel has three:
     **READ** (foe view at 12 m, greyscale, the three colour-blind modes: every school and form told apart in 0.5 s by
     shape and motion; air vs telekinesis side by side; thin lines; clutter), **MOTION/TIMING** (anticipation -> release ->
     impact -> dissipation, weight, punch, the visual follows the physical contact, no pops or empty frames),
     **CRAFT/MATERIAL** (rich layers/matter/secondaries, voxel-stepped, shaded not muddy additive, nothing a plain
     ring/box/blob/puff, contrast against the night academy, the Ward colour reserved). Other critics used: in-play look
     critic, film critic, rules/feel/UI critics for the duel, an audio-engineer critic for music, an A/B-by-Guy step for
     SFX (measurement-only critics cannot pass a sound).
   - Each returns JSON `{pass: bool, summary, issues: [ "<spell/second>: <problem> -> <concrete fix>" ]}`. effects_bar's
     scoring: 1-5 on readability, school identity, shape/motion, timing, contrast, polish, sound sync; anything under 4 is
     an issue with a concrete fix.
4. **Fix loop**: the builder fixes every issue, re-runs tests/gate, re-renders, commits; the same kind of critics re-judge.
   Typically 2 rounds (3 for Guy's explicit requests such as the walls), up to ~8 fix rounds for runes.
5. **Pass** = every verifier/critic of the round returns `pass: true` in the same round. If rounds run out, the remaining
   issues are recorded as **"OPEN AFTER N ROUNDS"** and reported to Guy honestly (never hidden).
6. **Merge / integrate / promote** as in section 6, then send Guy the deliverables.

Critics judge rendered pixels, not code; deliverables must be shot in a real map (courtyard or library) or the VFX lab
stage, from the caster's view AND the foe's 12 m view, real time then x0.5 for impacts.

---

## 8. Working with Guy

- Guy writes in **Hebrew** (short messages, often "המשך" = continue, "המשך ותשלח תוצרים" = continue and send deliverables,
  "סטטוס" = status, "סטטוס מה נשאר לממש" = what is left). **Always answer in Hebrew** (he asked explicitly on 20 Dec).
  Code, commits, docs other than DESIGN.md, and in-game text stay English (+ the 15 translations); DESIGN.md is Hebrew.
- **Send images and videos of every result** (mp4 + a contact sheet / stills) as soon as each is ready, with a 1-3 line
  Hebrew explanation of what he is seeing. He reviews visually and often replies with a screenshot of a problem.
- Explain plainly, in short bullet lists; give an honest status (what is playable now, what is only on branches, what is
  blocked) and honest time estimates; never claim something works without a test/render showing it.
- When a decision is his: present 2-3 options with the recommended one marked "(מומלץ)", continue with the recommended
  default meanwhile, and record his answer in CLAUDE.md / DESIGN.md / tuning when it comes. He often answers "כמו
  המומלץ" or by number.
- **Suggest improvements** proactively (e.g. new forms, a Windows test build, more schools' VFX), but only Guy decides on
  core design, the name, price, Steam, paid assets/licences, and anything leaving the project.
- When he gives a standing order, write it into CLAUDE.md on main ("CLAUDE.md: ... (Guy)") and merge main into the
  active branches, and into DESIGN.md if it changes the design.

---

## 9. Saved work and local resources

- The workflow scripts are on `chore/workflow-scripts` at `887381d` in `tools/workflows/`. The workstream chapters preserve journal findings.
- The deliverables folder (renders already sent to Guy): `shots/` in Claude's scratch space and each clone's untracked
  `shots/` - recent ones include wizard_maker.png, title_screen.png, spell_physics.mp4, spell_physics_sheet.png,
  reactions_today_bell.mp4, creatures_action.png, creatures_bosses.png, creatures_lineup.png. To reproduce any of them,
  rerun the probe named in the workstream part with the render recipe in 5.5.
- Lead notes (`lead_followups.md`) and the runes verifier/feel findings (`runes_r3_findings.md`): their content is copied
  into the workstream parts.
- All code and work in progress are on origin. See Part 0 §0.6 before using any WIP.
- The six-hour scheduled check was disabled at handover. Continue integration manually.
- This handover itself: branch `docs/handover` on origin, first pushed as `2ee833a` (later refreshes are newer commits on
  it; see `git log origin/docs/handover`), directory `docs/handover/` (`00_START.md` first).

## 10. Do / don't summary
- DO: read CLAUDE.md + DESIGN.md on the branch you work on; work on a branch; keep tests/gate green and GATE.min honest;
  put every number in tuning.json with its doc section; translate every new line into 16 languages; cast via drawn
  strokes in tests/bots; render and look at your own frames; get an independent review; send Guy the result in Hebrew.
- DON'T: update main or source branches; change contracts inside a feature; drop a side in a merge; leave a body
  hollow or a cloth tear that reads as a wound; ship a flat ring/blob/box effect; make air and telekinesis look alike;
  add hitstop to online duels; colour the Ward; use AI/TTS for human voices or ElevenLabs without a paid plan or for
  voices; put Hebrew in the game; use Harry Potter names/symbols; run several heavy Godot processes at once on a small
  machine; kill processes you did not start.
