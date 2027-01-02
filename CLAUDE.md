# CLAUDE.md

**Resume from [docs/handover/HANDOFF_CHATGPT_2027-01-01.md](docs/handover/HANDOFF_CHATGPT_2027-01-01.md)** (Hebrew; branch by branch in [STREAMS.md](docs/handover/2027-01-01/STREAMS.md)). The handover of 30 December ([00_START.md](docs/handover/00_START.md)) and docs/tech/CONTINUE.md are history. Check the worktree before changing anything. Update the current handover after a verified milestone.

ORDAN: physics wizard duels in voxels (Godot 4.7.2, GDScript, Jolt at 120 Hz). The wand stroke is the spell: a symbol
drawn with the mouse is recognized ($Q), composed by a grammar into a spell, and the spell is a physical object acting on
voxel wizards built on WRECKSMITH's physics layer (Voxel_arena, commit 8e4855d). The design is docs/DESIGN.md (Hebrew):
it is the source of truth. UI text: English in the code, translated to Steam's 16 most played languages (see Rules).

## Layout

```
docs/DESIGN.md        the design doc (source of truth); every number in data/ points to its section
data/tuning.json      every number the game plays by: {value, doc, impl?} (impl = chosen while building, not in the doc)
data/schools.json     the 28 schools (17 launch incl. the blades, 11 academy), symbols, elements, MVP flags (7)
data/endings.json     the 8 endings (forms) and how the recognizer detects them
data/interactions.json element pairs, order rules, name parts
data/glyphs.json      recognizer templates per symbol
scripts/contracts/    the contracts between systems (Stroke, RecognitionResult, SpellSpec, HitEvent, NetMsg, Tuning)
scripts/casting/      recognizer/ ($Q + features + endings), grammar/ (RecognitionResult -> SpellSpec)
tests/run_suites.gd   headless runner for pure-logic suites (tests/casting, tests/data); suites extend OrdanTest
```

## Checks

```bash
G=/opt/godot/Godot_v4.7.2-stable_linux.x86_64
$G --headless --path . --import                                   # after adding class_name scripts
$G --headless --path . --script res://tests/run_suites.gd         # all pure-logic suites
$G --headless --path . --script res://tests/run_suites.gd -- grammar
```

## Rules

- Contracts (scripts/contracts/) change only through Claude, never inside a feature task.
- No magic numbers: put it in data/tuning.json with its doc section (or impl: true).
- Bots and tests cast by DRAWING strokes through the recognizer, never by building a SpellSpec directly (except grammar unit tests).
- Deterministic: seed RNGs; compare numbers and names, never whole nodes.
- GDScript: `:=` cannot infer from a Variant; give the type. Avoid names that shadow native properties (`scale`, `name`...).
- No Harry Potter names, words or symbols. All symbols and names are original.
- Bodies are never hollow (Guy's standing order): every wizard keeps Wrecksmith's full inside — flesh, bones
  (that crack, break and sever), and internal organs (brain, heart, lungs, guts...). A cut, burn or shatter must open
  onto flesh and bone, exactly as in Wrecksmith. The physics-layer port keeps the inner-flesh / organ / bone suites
  (test_inner_flesh, test_organs, test_brain, test_arm_cracks, test_torn_off, test_bleed_out...) passing on the wizard body.
- EVERY BODY PART CAN BE CUT AND SEVERED, HEAD INCLUDED, FROM ANY ANGLE (Guy's order: "as in Wrecksmith"): hands, forearms, upper
  arms, feet, shins, thighs and the head come off when the damage is enough, along the line the blow or spell actually cut (any angle,
  partial cuts that leave a part hanging included), onto flesh, bone and blood at both ends (never hollow). A severed head is death (the
  round ends). THE BODY CAN BE CUT IN TWO by a spell (Guy's order): a great enough cut or blast through the trunk splits the torso along
  the cut line into two bodies (upper: head and arms; lower: hips and legs), spine, ribs, organs and guts spilling (Wrecksmith's gut
  ropes), flesh and bone at both faces, death. DESIGN's guards stay unless Guy changes them: severing takes two stages (broken or deep-cut first, then off), one spell
  severs at most one part, map traps break but never sever. No school or form may forbid a part from coming off.
- EVERY HIT TAKES VOXELS FROM THE BODY AT THE POINT OF IMPACT (Guy's order): any blow a wizard takes - every school, form, size and
  mix, missiles, areas, beams, runes, walls, falling debris and map traps - can knock voxels off the body right where it landed, scaled by
  the damage (a light hit chips a few surface voxels, a heavy one craters into flesh and bone). No harmful hit leaves the body whole:
  each element takes them its own way (fire chars and crumbles them, frost shatters them, lightning pits the entry and exit, air
  sand-blasts small chips, telekinesis squeezes them out, a blunt blow craters, an edge slices). Lost voxels fall as real pieces (local,
  capped, sleeping), never vanish. Where the hit lands on cloth the robe holes first and the voxels under it go only when the damage
  reaches through (clothes rule). Never hollow: what opens shows flesh, bone and blood.
- EVERY HIT KNOCKS THE VICTIM BACK, BY THE SPELL'S POWER AND BY BLASTS (Guy's order): a spell that hits a wizard pushes his body
  physically (real impulses on the ragdoll parts, never a teleport or a canned animation), scaled by the spell's momentum: its size,
  charge and a perfect cast push more; a blast (Burst, Nova, an exploding payload, a mixture's blast wave) throws everyone in its radius
  away from its centre, falling off with distance. Small hits rock him, medium ones stagger him a step, great ones and close blasts
  knock him off his feet and send him flying (further in the air, DESIGN "קפיצה"); the push follows the hit's direction and where it
  landed (a hit high on the shoulder turns him). Pushing schools (air, water, an air payload) push harder than their damage; telekinesis
  grips and throws on its own terms. The Ward lets half the push through (defense.ward_push). Thrown wizards hit walls, props and each
  other and break things (everything breaks), deterministic and networked as gameplay.
- Wizards are never blocky and never look like gladiators (Guy's standing order): no Physique "classic"/"strong" cubes.
  They use the tech of Wrecksmith's new detailed gladiator (Physique "human": FineBody / FineHead / FineSmooth, half-size
  voxels, smooth rounded body) as an entirely NEW wizard character: a slender build of its own, original heads/faces,
  a loose cloth robe to the shins with wide sleeves, a tall pointed hat, boots. No bare muscled chest, sandals, loincloth
  or gladiator head. The look is drawing only: the voxels, organs and bones underneath stay Wrecksmith's (never hollow).
- CLOTHES BREAK TOO (Guy's order): robe, loose sleeves and skirt, sash, hat and boots are their own breakable layer over the
  body: a light or glancing hit tears, slits or holes cloth without a wound; loose cloth is cut off with no wound and falls as
  light cloth pieces (local, capped, sleeping); fire burns the robe away before the skin (a wet robe resists); frozen cloth
  shatters; soaked cloth darkens and hangs heavy. Under cloth: shirt, then skin, flesh and bone (never hollow). Cloth damage
  must never read as a wound.
- EVERYTHING IN A MAP BREAKS (Guy's order; DESIGN "החלטות על פיזיקה והרס"): no static, unbreakable dressing or
  structure. Props and furniture are Breakables; walls, columns, arches, stairs, balustrades, statues and fountains are
  built of masonry pieces (each its own Breakable, chunked by material); unsupported pieces fall (support graph); outer
  walls break onto more structure behind them; the arena bound is the academy's ward (a transparent barrier that shimmers
  when approached or hit), never an invisible wall; the floor's top layer cracks into shallow craters over unbreakable
  bedrock (marked layers - ice, wooden bridge, wooden gallery floor - break through). Everything sleeps (costs nothing)
  until hit; the 220-piece cap and debris sleeping/merging hold; only gameplay-sized pieces are networked.
- A SMASH IS A SPECTACLE (Guy, 30 Dec: "when things crash it is important that it is impressive"): the break starts at the true
  contact and reads the blow (weak, middle and strong look different; a table is gone THROUGH, in big boards that tumble, then
  splinters, dust and the one last cup), heavy, layered in sound, its wreckage stays. Never a pop into equal cubes.
- WHO CRASHES THROUGH A THING IS HURT WHERE HE HIT IT (Guy, 31 Dec: "a player who crashes into an object and breaks it can take damage at
  the points of impact and lose voxels"): every part of him that truly met the thing takes its own share of the blow, by his speed and by
  what it was (glass scratches, wood bruises and splinters, stone craters). The robe tears first, then voxels fly from that very spot.
  It never cuts off a part, and the crash and the landing after it are not both charged in full.
- A TELEKINETIC THROW CRASHES HARDER STILL (Guy, 31 Dec, after the film of the crash wounds: "I want them to smash even harder into
  things with the telekinesis"): the man flies visibly faster, the thing he meets bursts and its pieces fly on, stone cracks where he
  struck, what is left of his speed carries him into the next thing, and the wounds follow the blow. The counters, the limit on time
  without control and "a throw alone never kills or cuts off" stay. Social rooms only.
- EVERY SPELL EARNS ITS PLACE (Guy, 31 Dec: "go over all the spells and combinations and make sure there is a reason to use every one"):
  each school, form and ordered pair has a situation in which a player would choose it, adds something fun and interesting, and looks
  excellent. "It is unique in the data" is not a reason.
  WHAT A SPELL IS FOR (Guy, 31 Dec): a spell may be IMPRESSIVE, or FUNNY, or ENTERTAINING, or any mix of them. Not every spell must be a
  joke: name which it is and make it excel at that. An impressive spell keeps its weight and is never turned into slapstick; a
  spell that is none of the three is the one to rebuild.
  WAVE 1 IS THE BAR (Guy, 1 Jan 2027, on the films of wave 1, team b: Rainbow, Fool's Gold, Smoke Lid, Amber Statue, Late Light, Black Sun:
  "you are making very impressive spells now; I want you to put the same into all the other spells that have to be sharpened or rebuilt"): every
  one of the 464 pairs and 290 single spells of the review gets the care of those six: a real thing in the room, seen from across the hall, that
  both wizards can use, with an end of its own, filmed and judged. The spells are the main work after the join, before new maps and bosses.
- FUNNY CRASHES AND AMUSING INJURIES (Guy, 2 Jan 2027, on the film of wave 2, team b: "Rubber was not bad. I would be glad to see these
  spells cause funny crashes and amusing injuries"): a funny or mixed spell brings the man INTO something, with weight, and leaves him
  an injury one sees and smiles at, in real voxels and cloth, at the place that was hit. Silly, not cruel: not more blood, not more
  damage. An impressive spell stays impressive; there the crash is great, not silly.
  "And physical hits, of course" (Guy, the same day): crash, blow and injury come out of the real physics, mass, speed and the true point
  of contact, never an animation laid on him; another throw gives another injury.
  THE EIGHT INJURIES ARE APPROVED (Guy, 2 Jan, on the drawing: "all of them are funny, I loved them, continue"): wears the table, pumpkin
  head, hat over the eyes, swollen hand, scarecrow, the bump, himself in the wall, sat in the embers. Keep them as drawn; they cost no life.
- EVERY KIND OF BLOW LEAVES ITS OWN MARK (Guy, 2 Jan 2027: "and improve the damage, the hit and the tearing of the clothes from different
  blows"): blade, pierce, blunt, crash, gravel, scrape, gust, fire, lightning, frost, water and acid each tear the cloth, open the body, burst
  and move the man in a way of their own, told apart from 10 m by shape first and colour second. Cloth gives first and wider than the wound;
  a face stays a face; nothing hangs in the air; who wins does not change. The plan is docs/tech/wounds_and_tears.md.
- THE LAB'S SPELLS OPEN IN FRIENDS' BATTLES (Guy's yes, 31 Dec): what works today only in the School Lab and in practice (waking furniture,
  space doors, glass boots, the doubles, marks, tethers, orbits, raises that do something) also works in friends' rooms. Ranked, exams and
  the campaign stay closed to it until each is measured fair and Guy says so.
- ONE SPECIAL THING PER SOCIAL MAP (Guy's yes, 31 Dec, after the bell film): each social map gets one ordinary, physical object like the market's
  bell, set off by a thrown body, with a trace, a second beat and a ruin. Not a magic item. Guy sees a drawing of each before it is built.
  DECIDED after the sketches (31 Dec): fountain (courtyard), giant open book (library), hanging ice block (lake), cactus (greenhouse), stone
  angel on an empty tomb (graveyard, Guy: the tomb is fine), copper BOILER that takes off like a rocket and comes back (alchemy hall, not the
  scales). TOMBS (Guy, 31 Dec: "some of the tombs will have skeletons or bodies and some will not"): a tomb that breaks
  open is empty, or holds a skeleton, or a dead wizard; which one changes from round to round, the same for everybody. No names on them.
  NO DASHED LINE ON THE FLOOR (Guy, 1 Jan 2027: "I do not like the marking on the floor of the statue that falls in the graveyard"): where a
  special thing will fall is told by the thing itself and its own shadow (`marks = false`): angel, ice block and cactus, and whatever comes next.
  The boiler still has its line: Guy was asked and has not answered. `danger()` stays for the bots and the return places.
- A PORTAL IS A REAL HOLE (Guy, 31 Dec: "more impressive, not just a player teleported from top to bottom"): the opening has an inside that
  is seen, a body goes in part by part and comes out part by part at the other mouth, and the place around it answers. Never an empty ring.
- A MOVE ENDS IN A BLOW THAT IS SEEN (Guy, 31 Dec, on Freefall: "he does not look as if he takes damage, this is not an impressive move at
  all"): speed is kept until contact, never braked just before it; the wound is where he hit, with voxels, cloth and blood; the place is marked;
  the body shows it afterwards. A pair that is only funny may spare the blood, not the weight.
- A FULL PORTAL FALL BREAKS A LEG (Guy, 31 Dec, "yes, let it break a leg"): the whole Freefall, landed at full speed, breaks one leg, the
  one he lands on first, and he limps on it afterwards. Never both, never off; a soft landing (guard, a column or wall beside him) breaks
  nothing.
- THE SPELLBOOK IS IN THE HAND, IN EVERY KIND OF BATTLE (Guy's yes, 1 Jan 2027): hold F (left shoulder on a pad) and the wizard opens a real
  book in the off hand with up to four spells, one large symbol on each leaf; he draws while it is open. The price: no Ward while it is open, no
  book without that hand, a blow flaps it shut. The rival sees that he reads, never what. No list of symbols on the screen.
- FOUR FAVOURITES (Guy, 1 Jan 2027, after the pictures: "yes, but improve the look"): four coloured ribbons in the academy's book choose what the
  book in the hand shows. Never a limit: every other known symbol works. Both books must look far richer than the sketch (leather, paper, silk, ink).
- BOTH BOOKS LOOK LIKE THE GAME (Guy, 1 Jan 2027, on the first pictures of a realistic leather book: "both the book the player holds in battle and
  the book he opens must fit the character and the look of the game"): one voxel book, in the hand and large on the screen: matte cells, stepped
  edges, painted light, rich but never photographic leather, metal or parchment. Letters stay a readable font. The same holds for every new screen.
  THE BOOKS SPEAK THE GAME'S OWN MAGIC (Guy, 1 Jan 2027, on the crisp symbols: "the symbols are completely clear, but the style does not
  fit the style of the game at all; run several rounds of improvements with agents who criticise your work"): the clarity is approved and
  stays; flat coloured lines with red dots and red arrows on beige are rejected. 
  THE BOOKS ARE THINGS OF THIS WORLD (Guy, 1 Jan 2027, on three drafts with glowing symbols on night blue, in parchment seals and in stone
  windows: "I did not connect to the style. I wanted something that blends in better with the look of the map, the players and the
  graphics"): glowing neon signs are rejected too. The book is a solid thing of cells, painted and lit like the market's sign, the furniture
  and the robes, and the open book is rendered in the place where he stands, never a panel laid over the game. 
  THE CHOSEN LOOK (Guy, 1 Jan 2027): the book the market's sign painter would build (branch look/book-world-e-2027-01-01): walnut and plum
  boards, cream trim, cloth fields, one bold emblem of cells with real thickness, lying on a lectern in the hall. "This direction is better,
  only the drawings of the spells must be clearer. And see how you can improve the book more."
  First in every improvement of the book (his words): "the aesthetics, the fit to the character of the game, and how clear the spells are".
  No look of a book is final before independent critics for fit, reading and craft have passed it in rounds.
  THE LOOK IS APPROVED (Guy, 2 Jan 2027, on round_1's pictures of the open book and the book in the hand: "yes, this is the look; it is important
  that it be at the right size"). From here on only clarity, mistakes and size are worked on, never the style again. Size is judged on a large and a small
  screen: every sign read at a glance, and neither foe nor aim covered.
  THE SYMBOLS IN THEM ARE CRISP (Guy, 1 Jan 2027: "the drawings in the book are too blurred, it is not so clear what one has to draw"): a symbol is
  treated like a letter, a smooth, thick, dark line on a calm ground, big, never stepped or soft; the line's parts (first symbol, second, ending) are
  told apart by colour, one start dot, one arrow at the end, and a light shows the order. Whoever sees it can copy it at once.
- LEAD'S RULINGS on that work (not Guy's words; he may overrule them): a full telekinetic throw may not cut off or break the spine, and only a long row of
  them may kill; a Ward softens the portal's landing only if it was up BEFORE the floor opened; a broken leg still walks (forward about half the pace);
  whoever is thrown stands within 3.4 s of the grip; the lake's beacons may break; the public casual queue keeps its old rules, the social chaos
  belongs to private rooms and to games by invitation.
- FUNNY MOMENTS (Guy, 30 Dec): the game must produce funny, shareable moments by itself, out of its physics (docs/plans/fun_plan_he.md:
  comedy rules, order of building). Chaos lives in the social mode; ranked, exams and the campaign stay as they are.
  NO KILLCAM (Guy, 30 Dec): no replay that the game plays by itself to show how somebody was hit, from any side: no side replay, no
  "moment of the round", no automatic best-moment tape. The laugh happens live: let him land and let everybody see it as it happens.
  GUY SAID YES (30 Dec) TO: (1) recoil: casting on ice or water slides the caster back, social mode only; (2) Ctrl while running is
  a belly slide, crouch stays on Ctrl when standing; (3) one silly round, "tied" (two foes on a rope), only when the room asks; (4) in
  friends' rooms the Ward stays usable to the end of the round; (5) THE END PAGES STAY (Guy: "it is actually pretty
  and nice"): at the end of a round and of a match, as they are. THE REPLAY GOES (his yes, 30 Dec): the 3 s from the
  loser's eyes that played by itself between rounds of a two-seat duel.
  NO MAGIC ITEMS for now (Guy, 30 Dec): not the rain jug, bell of lost things, broom or any other from academy_items_he.md. Ordinary
  furniture and crockery that breaks, and lifting and throwing it with telekinesis, are wanted.
- Sound sources (Guy's decision): HUMAN voices (wizards' breaths, efforts, pain, deaths) are never AI and never
  text-to-speech: they are built by our own tools from real CC0 / public-domain human recordings (as Wrecksmith's were).
  Non-human sound effects (spells, impacts, ambience) and the game's MUSIC may come from CC0 recordings, our own
  synthesis, or ElevenLabs (sound generation / music), the latter ONLY under a paid ElevenLabs plan (commercial use,
  no attribution). ElevenLabs is used for nothing else. Every file records
  its source in art/CREDITS.md (ElevenLabs files: the prompt and date), so the licence and Steam's AI survey can be
  answered exactly.
- SPELL AND COMBAT VISUALS ARE THE TOP PRIORITY (Guy's order: casting and fighting are the main mechanic; he means the
  VISUAL effects first). When
  time or budget must be split, the look, motion, feel and readability of spells and fights (casting, charged orb,
  travel, impact, hits on bodies, wounds, Ward, deflects, interactions, hitstop, camera, round end) get the most:
  a VFX bible (docs/style/spell_vfx_bible.md) per school and form, lookdev in the VFX lab before wiring, a panel of
  independent critics (read from the foe at 12 m and colour-blind, motion/timing, craft/material), several iterations.
- AIR AND TELEKINESIS NEVER LOOK ALIKE (Guy's order), in any form, size or mix: AIR is OPEN shapes only (broken, curved, dashed
  streaks and spiral swirls along the travel, never a closed ring or a dark core), pale grey-white, unsaturated, no glow or light, carrying dust
  and grit, fast and gusty; things scatter and bend away. TELEKINESIS is CLOSED shapes (a lens or ring with a dark warped heart), saturated
  violet, held things float with a violet rim and a faint tether to the wand, slow grip-then-throw motion; on contact it grips and squeezes.
  Every VFX critic checks the pair side by side, unlabelled, in colour, greyscale, the three colour-blind modes and at 12 m: told apart by
  shape and motion alone.
- MAPS FEEL ALIVE, BEAUTIFUL AND DETAILED (Guy's order): every map is a living place at night, not a set: things move on their own
  (torch and candle flames, banners and cloth in the wind, fountain water, drifting leaves, embers and dust in light shafts, moths at
  lanterns, birds or bats overhead, clouds over the moon, lit windows with passing silhouettes, the academy's own small magic: slow
  floating lanterns, drifting runes, enchanted plants), rich detail (carving, trim, wear, cracks, moss, ivy, puddles, rugs, books,
  clutter of a lived-in academy) and a composed, beautiful light (moon key, warm and cool pools, depth fog, a sky with stars). It stays
  cheap (ambient life is pooled, LOD'd and sleeps off-screen), never clutters the 12 m duel lane or hides a wizard (wizards separate from
  the background by value), and everything still breaks.
- BRANCHES (Guy's order, 24 Dec 2026; it replaces the dated integration branches): `main` is the current game. Open a branch for each new
  piece of work, cut from `main`. When the piece is finished and works, merge it back into `main` and delete the branch, on GitHub and
  locally. Merge often: every few hours, and after any big feature lands. "Works" means proven together with what is on `main`: resolve
  every conflict by understanding both sides (never by dropping one side), run the import, the pure suites and the full gate (GATE.min =
  the combined ok count), play the real duel and the trials headless, and render one combined clip where the features meet. Only then
  does `main` move, and only forward (never a force push). Mark a milestone with a tag, not a branch. Never delete a branch that holds
  commits `main` does not have without looking at them and asking Guy.
- SPELL MATTER IS SOLID (Guy's order): stone, ice, metal and every other physical piece a spell throws (Burst chunks, Bolt bodies, shards, wall and pillar debris) is a physical object. It never passes through a wizard, a prop or a wall: it hits the first thing in its path, pushes it (knockback model), takes voxels there (voxel loss), and then lodges in the body (sharp shards and small stones stay stuck in the part they hit and move with it) or bounces and falls at his feet (large blunt chunks). This holds for EVERY school of physical matter, in every form: earth (stone), ice (shards), metal and magnetism, blades, necromancy (bone), life and nature (thorns, wood, vines and roots wrap a part, never pass through it), alchemy (whatever the matter became), animation (animated objects), beasts (creature bodies) and the debris gravity or telekinesis throws. Fluids (water, blood) never pass through either: they splash on the body, soak the robe and drip. Pure energy (fire, light, air's gust, telekinesis's field, lightning, sound, psychic, shadow, arcane) may wrap around a body but never ignores it (see EVERY SPELL IS PHYSICAL). Visual-only debris is allowed only if it is too small to read as an object.
- EVERY SPELL IS PHYSICAL (Guy's order, 20 Dec): every spell of every school, in every form, is physically affected by
  what it meets, not only the physical schools. It carries momentum (mass x speed, scaled by size/charge/perfect); when it
  hits the foe, a prop, a wall, the Ward or another spell it pushes them (knockback model) and is itself changed by the
  hit: it is stopped, deflected, splits, splashes or scatters from the contact, and the scatter follows the physics (the
  incoming direction mirrored over the struck surface, widened by its hardness, slowed by what it lost to the victim).
  A moving or turning target changes where it lands and how it scatters. Energy schools follow the same law with their
  own matter: fire splashes and spreads over the surface and wraps him, light glances and reflects, lightning jumps to
  the nearest conductor, air's gust breaks around him and shoves, telekinesis's field grips and bends, sound and psychic
  ripple out from the struck point, shadow pools and clings. Nothing passes through a body as if he were not there.
  Spells that meet in the air collide by their momentum and the school reactions. Cosmetic scatter is seeded so both
  sides of a networked duel see the same; only the blow is authoritative. Design: docs/tech/spell_physics.md.
- CREATURES REACT TO EVERY SPELL (Guy, 20 Dec: "monsters don't look affected by or reacting to the spells that hit them").
  Every creature and boss is hit by spells exactly as a wizard is, through the same path (SpellHits / HitQueue / Knockback /
  HitChips / solid matter): it is pushed by the spell's momentum (light ones flinch, heavy ones stagger, small ones fly), it
  loses voxels at the point of impact in the element's own way, solid matter lodges in it, parts sever where its body allows,
  and it reacts visibly at once: a hurt flinch from the hit's direction, its own cry, and the school's status on its own
  matter (paper burns and curls, ink splashes, glass cracks, wax melts, a bell rings, frozen, soaked, gripped, cut). The hit
  interrupts or delays its attack as its design says (bosses resist by phase, never ignore). Nothing absorbs a spell without
  a visible answer. Design: docs/bestiary/REACTIONS.md.
- NO CREATURE IS A STATUE (Guy, 25 Dec: "no boss or monster may be static or without animation"). Its own body moves, at
  rest, going about, before a blow, in it, hurt and dying; one block that slides, turns or bobs does not count, however busy
  the fight is. Never approve a creature from single stills: look at consecutive frames and run the motion measurement (no
  large part stiff). How: docs/tech/creature_motion.md.
- CREATURES BREAK LITTLE, AND A CUT HALF FALLS (Guy, 25 Dec: "break fewer pieces off the bosses and monsters; and if one is cut
  in two, as in Wrecksmith, the piece that is off the base is severed and falls"). A blow breaks out only the heart of its
  crater (body.json break_share); the rest wears the body down unseen, so fights last as long. Whatever no longer holds to the
  body's biggest lump comes off whole and drops; nothing of a creature hangs in the air. test_break_off.
- RUNES AND SPELLS LOOK RICH (Guy, 20 Dec: "invest more in the visuals of the runes and the spells; the runes' floor mark
  is too simple"). A rune's floor mark is never a plain thin ring with a small glyph: it is a carved, layered sigil (outer
  band with its own micro-script, inner rings, the school's own geometry and matter, real voxel relief in the floor, living
  idle motion, a build-up on carve and a crescendo on trigger, a scar after), different per school and readable at every
  range. Every spell and form gets the same bar: no effect ships as a single flat shape, ring or blob. Judged by the
  independent effect critics against docs/style/spell_vfx_bible.md; design: docs/style/rune_sigils.md.
- EVERY RUNE IS DIFFERENT (Guy's order): each school's Rune (Snare) does its own thing when triggered (its own mechanic and
  status, not a recoloured burst) and its KNOCKBACK depends on the rune's type (direction and tier per school, through the
  knockback model, scaled by size/charge/perfect). Traps still never sever. Design: DESIGN "הרונות: כל רונה אחרת", data/runes.json.
- GUY'S READ AND FEEL DECISIONS (18 Dec): the foe sees a drawn glyph at no less than 15% of his screen height at 12 m (his
  presentation scales up; the recognizer, mana and physics never change); a waiting rune is visible at every range (faint past
  8 m, never hidden); networked duels have NO hitstop at all (offline modes keep it); the Ward stays neutral warm white #f3ead2
  (never a school colour); glowing-dust mode colours wound dust by the school that made it (accent, 40% energy), warm white for
  wounds with no school. Details: docs/style/spell_vfx_bible.md section 10.
- GUY'S DUEL DECISIONS (20 Dec, docs/tech/duel_core.md section 9): a charged spell whose 1.5 s run out while the Ward is held
  FIRES anyway (its mana is never lost); a time-out round with exactly equal voxels lost is a DRAW that nobody scores (no
  extra round); the bot's tiers are the academy ranks Initiate, Student, Scholar, Magister, Archmage, and a new player meets
  tier 2 (Student, wins about half against a beginner) first; between rounds the arena (the courtyard) is REBUILT whole.
- HUD AND THE ACADEMY HUB GET REAL INVESTMENT (Guy's order), but never cluttered: no display that is not needed.
  DESIGN "ממשק": no health bar (the body is read from the robe and the wounds), mana reads at the wand tip; show on
  screen only what the player cannot read from the world (docs/style/hud_hub.md). The menu is the academy itself (the
  hub): walk to the great hall to find a duel; library, lab, wand house, towers are places, not screens.
- MUSIC SOUND QUALITY IS HIGH (Guy's order): our own music must sound produced, not MIDI-ish: the best verified CC0 /
  unrestricted sample sets (VSCO 2 CE, VCSL, Karoryfer CC0 sets...), velocity layers and round-robins, real articulations
  and legato, human timing, a real mix (convolution reverb, EQ, bus compression, stereo image, mastering to the brief's
  loudness), judged by an independent audio-engineer critic against professional game soundtracks, looped until it passes.
- EFFECTS ARE A FIRST-CLASS DELIVERABLE (Guy's order): every visual effect (glyph trace, sparks, thread, casts,
  spells, impacts, fire, steam, ice, breaking, Ward, hitstop) and every sound effect gets real investment and an
  INDEPENDENT EFFECTS CRITIC before it ships: an agent that never built it, judging stills, frame sheets of the videos
  and audio spectrograms against docs/style/effects_bar.md (readable in 0.5 s, shape language per school, anticipation
  -> release -> impact -> dissipation timing, value/colour contrast against the night academy, no muddy additive
  blobs, no flat placeholder look, sound in sync with the picture). Its findings are fixed and re-judged in a loop
  until it passes; what it could not pass is reported to Guy honestly.
- SOUND EFFECTS FIT A VOXEL GAME: STYLIZED, BETWEEN THE TWO MISSES (Guy's order). Two directions failed by his ear: the
  heavily processed "digital-crafted" restyle sounded "very weird and not good" (synthetic tuned grains replacing matter,
  scale-tuned pitch, machine timing, click onsets, bit-crush, stepped amplitude), and the plain real-recording set was "too
  realistic for the game". The target is in between: built from real recordings, then clearly stylized for a voxel game -
  short, dry, simple, chunky, punchy, a touch lo-fi in a charming way - at the STYLE LEVEL Guy picked by ear from the ladder:
  L1 "game-crisp" (docs/style/sound_style.md "style levels": half tails, almost dry, the main hit plus a few big real pieces, a
  harder attack, a little low weight, band 70 Hz-10 kHz) for the whole effects set and the destruction chunk bursts. FORBIDDEN at every level: tuned resonator grains
  standing in for matter, pitch quantized to a scale, periodic machine timing, digital click onsets, bit-crush or
  quantization noise, stepped/sample-and-hold amplitude, fizzing stacked saturation. Every restyle is A/B'd and Guy's ear
  decides; measurement-only critics cannot pass a sound by themselves. Human voices stay real (the quiet wordless mumble).
- Every new line of text a player can read comes with its translation in ALL languages in the same change (Guy's
  standing order; Wrecksmith's i18n workflow: i18n/catalog.json + i18n/<code>.json, Loc.t(), test_loc fails on any gap).
  Languages: en, zh_CN, ru, es, es_419, pt_BR, de, ja, fr, pl, ko, zh_TW, tr, it, uk, th (Steam's most played).
  Spell names are built from translated parts (school adjective + form noun), never translated one by one. Glyphs are never translated.
- **Guy's decisions of 24 December 2026** (details in docs/tech/glyph_reading.md, academy_guidance.md, campaign_puzzles.md and
  docs/bestiary/living_bosses.md):
  - **Explain only at the start.** The tutorial and chapter 1 explain each new thing once. After that: no briefing, instruction,
    glyph demonstration or automatic hint in a fight or a room. One story line may open a scene. Help comes when asked for.
  - **A puzzle is a question the room asks.** The game never states the answer unasked. No silent failure; accept what the physics
    suggests; never require a form the player was not taught.
  - **Boss fights move.** A wizard who stands still and only casts loses on Normal. Every attack is telegraphed and has a safe
    place. Creatures are busy between attacks, and their death is unmistakable.
  - **A stage ends with its bestiary page**, inked in and sealed with wax: ordinary, boss, chapter, puzzle and defeat (unsealed).
  - **Your own spell is always named**, by the wizard. The foe's is named in offline practice and the school lab only.
  - **The Beam hold is 0.55 s**, shown by a ring that breaks when it is let go early.
  - **The academy leads by a compass at the top of the screen** (Guy, 25 Dec), only there and only while there is a task: no star, no
    path, no arrow. The person at the goal offers one thing. The map opens with M; there is no permanent minimap.
