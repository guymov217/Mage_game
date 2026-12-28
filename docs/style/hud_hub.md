# Ordan HUD and academy hub

The UI/UX and art direction for the duel HUD (part A) and for the academy hub (part B).

Guy's order: the HUD and the hub get real investment, but they are never cluttered, and nothing is shown that is not needed.

Sources in docs/DESIGN.md:
- **"ממשק"**: your own heart, percentage and quartered health track stay above the resource gauges throughout combat. Read an opponent's injuries from the robe and wounds. Mana is the glow at the wand tip. The menu is the academy itself.
- **"האקדמיה כתפריט"**: the places and what you do in each.
- **Build step 12 "ממשק"**: battle display (mana, Ward durability, dash charges), the book, the lab, the lobby, settings, the apprentice guide line, 16 languages, every screen on keyboard and gamepad.
- **"צייר, ואז כוון"**: the charged orb, 1.5 s, and a reticle that shows the form.
- **"הגנה והתחמקות"**: Ward and dash.
- **"מצבים"**: the 90 s round and the final test at 60 s.
- **"קסמים עוקבים"**: the red mark over the target's head.
- **"קוראים את היריב"**: the foe's glyph.
- **"שפות ותרגום"**: the languages.

This file sits beside docs/style/effects_bar.md (effects) and docs/style/environment_bar.md (the world). Where they speak, they win. Numbers marked *impl* are chosen here. They go into data/tuning.json as `hud.*` / `hub.*` with `impl: true` when they are built, in the existing "px at 900 high" convention (the px below are at **1080 high**; multiply by 0.833).

Mockups (docs/style/mockups/):
- `hud_mock_states.jpg`: the duel HUD in 8 states, painted over real frames, plus the marks sheet and a colour-vision check.
- `hub_plan.png`: top-down plan, walking paths, times.
- `hub_concept.jpg`: eye level, the entrance court and the great hall (a greybox render with a paintover), with plaque cards in four scripts, the queue seal and a prompt.

---

# PART A: THE DUEL HUD

## A1. The question

**What can the player NOT read from the world?** Only that goes on the screen.

The world already carries a lot: the robe and the wounds, the wand glow, the foe's glyph in the air, the Ward panel, the charged orb, hitstop, sound. A screen element that repeats it teaches the player to read the corner of the screen instead of the duel. Ordan's skill is reading the foe, so the HUD must not compete with the foe.

Three outcomes for every candidate:
- **WORLD**: diegetic. It lives on a body, a wand, a spell or the arena, so both players can read it the same way.
- **SCREEN**: a minimal screen element. It is shown only while it changes or matters, then it fades out.
- **NOTHING**: not shown at all. Usually the world or the sound already says it.

## A2. Hard rules

1. **Calm budget.** In a calm moment (no stroke, no charge, everything full, no threat), at most 3 small screen elements are visible. Keep the crosshair, local health and dimmed duel dial visible.
2. **Clear centre.** No screen element in the centre box (x 30-70 %, y 30-70 % of the screen) except the crosshair/reticle and its fuse ring, and the caster's own spell name by his wizard, which stays clear of the aim point and the foe (A5). World elements (the foe, glyphs, the orb, the aim ghosts, the lock mark over your own head) live where the world puts them.
3. **Fade when not changing.** The local health display stays visible. For transient elements:
   - it appears in `hud.fade_in_s` 0.12;
   - it holds while its value changes;
   - it fades out over `hud.fade_out_s` 0.6, starting `hud.linger_s` 1.5 after the last change.
   - The duel dial's ticking does not count as change. Phase changes do.
4. **No numbers in combat** except the dial's last-10-seconds numerals (DESIGN: "אין מספרי נזק על המסך"). No damage numbers, no hit points, no percentages.
5. **Shape first, colour second.** Every signal differs from the others by shape, position and value. Colour only confirms (section A7).
6. **One family.** All HUD marks use the crosshair's **cream ink** (`INK` 1.0/0.93/0.76) over a **dark soft rim** (night 0.02/0.03/0.07 at 0.55). No plates, no boxes, no brass frames in combat. The only saturated HUD colours are mana blue and school colours (magic is the only saturated thing).
7. **Edge bands.** Transient cues (damage direction, the homing chevron, the network mark) live in a 6 % band along the screen edges, never inside it.

## A3. Inventory and decisions

| Candidate | Can the world show it? | Decision | What exactly |
| --- | --- | --- | --- |
| **Mana** | Roughly: the wand-tip glow. Not the exact amount, and not the price of the stroke you are drawing. | **WORLD + SCREEN** (when changing) | WORLD: the tip glow. Its SIZE and steadiness follow mana: a pearl with 3 slow motes when full, a guttering ember under `hud.low_mana` 25. Its COLOUR is the last school cast (DESIGN "השרביט זוהר בצבע האסכולה האחרונה"). The foe reads your mana too, on purpose. SCREEN: the **mana quill** (A4) shows only while mana is not full, while you draw (cost preview), and when low. |
| **Focus** | Yes: the line trembles at low focus (DESIGN: "בלי להוסיף מד נוסף"). | **WORLD only** | The trace tremor, the idle wand hand's tremor, and the breath sound. **The phase-2 focus bar is removed.** The doc says focus has no meter. |
| **Charged-spell timer (1.5 s)** | The orb hums. But you look at the reticle, not at your hand. | **WORLD + RETICLE** | WORLD: a fuse ring around the orb, for the foe. RETICLE: the **fuse ring** around the form reticle burns down over the charged hold, 1.5 s (DESIGN; its key comes with the draw-then-aim work). It is a 12-tick arc in the school's colour; ticks go out clockwise, and the last 0.4 s flash white as the hum rises. With two charged wands, each half of the ring belongs to one hand (left half = left hand). |
| **Ward durability** | Yes while it is up: cracks on the panel. No while it is down. | **WORLD + SCREEN** (only when not full) | WORLD: the panel cracks at 75 / 50 / 25 %, the edges stutter below 25 %, it shatters at 0. While broken (2.5 s), the empty hand's palm rune is dark and relights from the wrist. The player sees the panel from behind as a thin rim and lattice; its centre is 85 % clear, so the foe is not hidden from the holder. SCREEN: the **Ward arc** (A4), 4 segments. |
| **Dash charges** | Partly: two runes on the back of the sash glow and dim (the foe reads them from the front too). From the magister camera the boots are off-frame, so boot runes would be invisible. The sash is on the back, in frame. | **WORLD + SCREEN** (only after a dash) | SCREEN: two **dash diamonds** (A4). Spent = outline only; refilling = filling from the bottom over 3 s. |
| **Round timer, final test** | No. The academy has no clock you can read mid-duel. | **SCREEN: the duel dial**, dimmed | The dial (A4), top centre, at 45 % opacity. It brightens 10 s before the final test and 10 s before the end, when the numerals appear. |
| **Final-test warning** | Partly: the bell, the music change (DESIGN step 15), the academy ward's lattice flaring round the arena, the palm rune sealing. | **WORLD + SCREEN** | The dial's final-test notch glows from T-10 s; at 60 s the dial ring turns hatched and a sealed-Ward mark sits under it. A one-line caption is shown only in a player's first 5 matches (A5). |
| **Score / rounds** | No. | **SCREEN, in the dial** | Two pips each side of the dial: left = you, right = the foe. A won round is a filled pip that is stamped in at round end. |
| **Foe state (body, mana, Ward, dashes)** | Yes: the robe, the wounds, the hanging arm, the hat gone, his tip glow, his Ward cracks, his sash runes. | **NOTHING on screen** | This is the doc's "עיניים על הגוף". A foe health bar would kill it. |
| **Own injuries** | Yes: your own back, arms and robe are in frame, and the line trembles (broken arm), blurs (head hit) or burns. | **NOTHING on screen** | No screen blood, no red vignette. |
| **Hit markers (you hit him)** | Yes: hitstop 40-60 ms, the impact, the wound, the sound. | **NOTHING** | No X on the reticle. The hitstop is the hit marker. |
| **Damage direction (you were hit)** | Only when the source was in view. | **SCREEN, edge band, rare** | A dark **crescent** with a warm rim on the edge toward the source. It appears only when the source was more than `hud.dmg_offview_deg` 50 off your view or out of line of sight. It lasts 0.8 s, has no red flood, and can be turned off in settings. |
| **Homing lock on you** | DESIGN: "סמל אדום מעל הראש" and a sound. | **WORLD + SCREEN chevron** | WORLD: the **three-barbed ring** over your own head (A6), red-orange with a white inner rim, pulsing at 2 Hz. SCREEN: a chevron in the edge band, only while the homing spell itself is out of view. |
| **Spell names** | The glyph and the effect ARE the name, for the foe. | **Mostly NOTHING** (A5) | Never over the foe in a live duel. For the caster: his own spell's name by his wizard, on his screen alone. Full names in recordings, the kill cam and the academy. |
| **Crosshair / reticle per form** | No. Aim is yours. | **RETICLE** (A4) | The rune crosshair while free. While drawing, the camera is frozen and the crosshair gives way to the lock rune on the frozen point (phase 2; it stays, because release above it means an arc). Charged, it morphs to the form, and the form's ghost lies in the world. |
| **Apprentice guide line** | It is in the world already (next to the stroke). | **WORLD, caster only** | A dotted chalk ghost of the new glyph beside the trace, at 25 % value, with no school colour. It fades after 10 clean casts of that glyph (DESIGN "שוליה"). The foe never sees it. |
| **Ping / network** | No. | **SCREEN, only when bad** | A three-arc mark at the top-right edge, only while RTT > 150 ms (DESIGN's rewind window) or loss > 2 %. Full stats are in the pause overlay. |
| **Foe's name** | No. | **SCREEN, round start only** | Small, under the right pips of the dial, for 3 s at the bow. Never over his head in a duel. |
| **Queue / party** | In the duel: no. | **NOTHING in the duel** | |

What the duel screen holds, then:
- **always:** the crosshair (or reticle) and the dimmed dial;
- **sometimes:** the self cluster (quill, Ward arc, dash diamonds), each part separately;
- **rarely:** an edge crescent, the homing chevron, the network mark, a caption.

## A4. The elements

**Rune crosshair / form reticle** (centre). It keeps the phase-2 rune (`aim.crosshair_px` 22 at 900 = 26 px at 1080) and the phase-2 lock rune while drawing, with the effects-critique fixes: one ink family and a 0.1 s crossfade between them (effects polish item 20); dim to 45 % when the centre lies on an enemy glyph (item 9). In the charged state it morphs over 0.1 s, with no 1-frame swap (item 20):

| Form | Screen reticle | World ghost (caster only, cream ink, 35 %) |
| --- | --- | --- |
| Bolt and flowing spells | dot plus 4 short ticks | none for a straight bolt; for an arc, a dotted trajectory and a landing ring |
| Beam | open ring 14 px | none; the beam itself shows (it follows up to 120 deg/s) |
| Wall | short horizontal bar | the wall's footprint on the floor, with faint upright edges; it turns with the view |
| Rune | small circle | a ground circle of the rune's radius, with 6 notches |
| Summon | small up-chevron | a ground ring with an upright tick where it appears |
| Burst / Nova / Imbue | no charged state | none |

The **fuse ring** (radius 22 px, 12 ticks, 2 px) surrounds whichever reticle is up, in the school colour over the dark rim.

**Self cluster** (bottom left, margin 40 px from the left and 44 px from the bottom; at most 260 x 60 px):
- **Mana quill**:
  - 220 x 6 px, round caps, mana blue (`hud.mana_hex` #5B8CFF) over a 2 px soft dark shadow; no plate, no frame.
  - What a cast took stays as a pale ghost for `hud.ghost_s` 0.7 (phase 2 keeps).
  - Refilling, its leading edge is lit.
  - **Cost preview while drawing:** once the live guess passes `casting.color_confidence` (the moment the trace takes its colour), a pale segment at the end of the fill shows what releasing now would cost. If the cost is more than you have (DESIGN "הטלה בחוב"), the overflow is drawn as a **hatched** segment to the left of zero, past the quill's start: "this will cut your arm".
  - A perfect cast snaps the segment 30 % shorter with a white glint.
  - **Low** (under `hud.low_mana` 25): the end pulses in value at 1 Hz. The colour does not change.
- **Ward arc**: a quarter arc of 4 segments (r 18 px) above the quill's left end.
  - Segments go out as durability falls.
  - **Broken:** shattered (the segments are offset and dark), then they refill from the left over the 2.5 s plus the regen time.
  - **Final test:** a small sealed mark (the arc with a bar through it).
- **Dash diamonds**: two 10 px diamonds above the quill's right end. Spent = outline; refilling = filled from the bottom.

**Duel dial** (top centre, 7 % from the top, 150 px wide):
- **The ring** (r 16 px, 2 px) empties clockwise over 90 s. A notch at the 60 s point marks the final test.
- **Pips:** two pips each side (score). Left = you, right = the foe.
- **Opacity:** 45 %; 100 % from T-10 s before the final test and before the end.
- **Numerals:** in those 10 s, numerals (tabular, 22 px) count down inside the ring.
- **Round start:** the dial scales x1.4 for 1.5 s under the three bell tolls. Numerals 3-2-1 are allowed (numbers are not translated).

**Edge cues** (the 6 % band): the damage crescent (90 px long), the homing chevron (24 px), and the network mark (18 px).

## A5. Spell names: when, where, how small

The critic was right: a 30 px label at 12 m outshouts the magic, and the foe learns to read text instead of glyphs. Decisions:
1. **Live duel, other wizards' spells: no names. Ever.** Reading the glyph is the skill. **Except in practice**
   (an offline fight against a bot, the school lab), where the foe's spell name stands small beside his glyph (Guy,
   24 December 2026: docs/tech/glyph_reading.md D4).
2. **Live duel, your own spell:** named 0.3 s after release (the flash owns the release frame), a charged one at the charge,
   in its school's colour by your own wizard, where and as large as the campaign's names, on your screen alone
   (docs/tech/glyph_reading.md B9). With the setting at "discoveries" it shows **only** for:
   - a new combination (a book entry: "?" or new), with the school sigil before it (effects polish item 24);
   - a mixture or a backfire (so you learn what came out);
   - the first `hud.name_teach_casts` 5 clean casts of each combination.
   The setting "Spell names: off / discoveries / always (default)" controls it (docs/tech/glyph_reading.md D3). "Always" still never shows names over the foe.
3. **The academy** (practice yard, lab, trials, library lessons): names float in the world over your own spell, 26 px, as phase 2 does today but with the fixes of effects polish item 10. This is where names are learned.
4. **Recordings, the kill cam and the round-end replay:** full names over the traces, with the glyph overlay (DESIGN "חזרות וצפייה", "מצלמת ההריגה מראה את הקסם").

**Final-test caption.** The first 5 matches show one line under the dial for 2.5 s: "Final test: Wards are sealed, mana flows twice as fast." After that, the dial and the bell alone say it.

## A6. The world side (what the HUD leaves to the world)

The effects workflows own these. They are listed here so the HUD can rely on them.
- **Wand tip:** the mana glow (size = mana, colour = last school), on both wizards.
- **Charged orb:** the school orb with its own fuse ring of motes that go out as the 1.5 s run.
- **Ward panel:**
  - cracks at 75 / 50 / 25 %;
  - a shatter at 0;
  - the palm rune dark for 2.5 s, then relit from the wrist;
  - holder's view: rim and lattice only, centre 85 % clear;
  - foe's view: fuller.
- **Sash runes:** two small runes on the back and the front of the sash, lit = dash ready.
- **Homing mark:** the **three-barbed ring** over the target's head.
  - 0.35 m, red-orange #FF4A2A with a white inner rim, so it reads by value too.
  - Three inward barbs at 120 deg, never four (four would read as an X / plus glyph).
  - A 2 Hz pulse and a sound. Only the target sees it.
- **Final test:**
  - the academy ward lattice round the arena flares once (brass-parchment, never a school colour);
  - every palm rune seals with a small iron-grey bar;
  - the bell rings, and the music changes.

## A7. States

| State | Screen | World |
| --- | --- | --- |
| **Calm** | crosshair; dial at 45 %. Nothing else. | tip pearl, sash runes lit |
| **Drawing** | lock rune on the frozen point; the quill appears with the cost preview once the trace takes its colour | glyph, thread, apprentice ghost (new players), walk at 70 % |
| **Charged (aiming)** | form reticle plus fuse ring; quill (the cost just paid as a ghost) | orb at the tip, wand following the reticle, form ghost on the floor (caster only) |
| **Hit** | an edge crescent only if the source was off-view; the quill if the hit drained mana | hitstop, wound, robe, camera kick 0.2 deg, the line trembles while focus is low |
| **Low mana** | quill end pulsing in value; hatched debt preview while drawing | tip ember guttering (the foe sees it) |
| **Ward broken** | Ward arc shattered, then refilling | shatter, hand recoil, palm rune dark |
| **Final test** | dial at 100 % from T-10, ring hatched after 60 s, sealed mark in the Ward arc, numerals in the last 10 s | academy ward flare, bell, music, sealed palm runes |
| **Round end** | the HUD fades out (0.3 s); the dial moves down to 12 % and grows x1.6; the pip is stamped; then the decisive-spell replay from the loser's view, with the glyph overlay and the name (32 px, centre-low) | slow-motion 0.5 s, then the replay (10 s, DESIGN) |

Match end: "Victory" / "Defeat" (Loc, 64 px) over the replay's last frame for 2 s, then the arch of the great hall.

## A8. Typography (16 languages)

**Faces (all OFL):**
- **Alegreya Sans** Medium/Bold (art/fonts, already in use): Latin (en, es, es_419, pt_BR, de, fr, pl, tr, it) and Cyrillic (ru, uk). A test checks ї є ґ і.
- **Noto Sans CJK** SC / TC / JP / KR, Medium and Bold, bundled and subset to the i18n catalog's characters by a tool at every release. The player's own language's face comes first (OrdanFonts already orders them: ja reads Japanese forms, not Chinese).
- **Noto Sans Thai Looped** for body text (Thai readers expect loops at small sizes); **Noto Sans Thai** for headings.
- **Cinzel** is never used for translated text (Latin capitals only). It is allowed only in the logo.
- **Numerals:** Alegreya Sans tabular lining figures (the dial, the queue seal).

**Minimum sizes** (px of glyph height, em at 1080 high; the UI scale setting goes 80-150 % but never below the floor):

| Use | 1080p | Steam Deck 1280x800 floor | CJK / Thai |
| --- | --- | --- | --- |
| HUD caption (spell name, final-test line) | 20 | 18 | +2 px |
| Dial numerals | 22 | 18 | n/a |
| Interaction prompt verb | 24 | 20 | +2 px |
| Plaque card body (hub) | 30 | 24 | +2 px; Thai line height x1.2 |
| Plaque card title | 40 | 30 | +2 px |
| Pause overlay body | 28 | 24 | +2 px |
| Book pages (close-up) | 30 | 26 | +2 px |
| Match end word | 64 | 48 | |

The Deck floors are above Valve's "smallest character 9 px at 1280x800". We are a game about reading, and the Deck screen is 7".

**Backing:** text sits on a soft scrim (night at 0.55, feathered 8 px), never on a hard box. Outlines are at most 2 px (CJK 2 px, Latin 2 px). Contrast is at least 7:1 against the scrim.

**Never truncate.** Wrap instead. Card width is at most 34 em Latin / 22 em CJK. Every string is checked in German (the longest) and Thai (the tallest). A test fails on any clipped line (DESIGN step 12 "אף שורה לא חסרה או נחתכת").

**Line breaking.** Thai has no spaces between words, and CJK breaks between characters under kinsoku rules. Godot's advanced TextServer (ICU, with its Thai dictionary) breaks them; never break by character in Thai, and never put a line-initial "、" or "。" in Japanese. The Thai and Japanese cards in the hub concept show the expected breaks.

**No Hebrew anywhere.** Glyphs are never translated. Player names come from Steam: arbitrary Unicode, through the same stack plus the system fallback.

## A9. Colour-blind safety

- Every HUD signal has a non-hue channel:
  - quill = a horizontal line;
  - Ward = an arc of segments;
  - dash = diamonds;
  - damage = a crescent at an edge;
  - homing = a barbed ring and a chevron;
  - dial = a ring with a notch;
  - debt = a hatch;
  - low = a value pulse.
- School colour appears only on the fuse ring and the tip glow. Those also carry the school's shape language from the VFX bible, never hue alone (effects polish C2).
- The red-orange homing mark has a white inner rim, so under deuteranopia and protanopia it still reads by value (dL* >= 30 against night stone).
- **Test:** render every state in A7 and run Machado deuteranopia / protanopia / tritanopia plus greyscale. Each element stays separate from its background by dL* >= 15 and from every other element by shape. The critic checks the board.

## A10. Gamepad and input

- Every HUD behaviour is the same on a gamepad. The reticle is the same; the right stick aims; LT/RT draw and fire (DESIGN).
- Device glyphs come from Steam Input (or Godot's joypad name) wherever a prompt appears. Prompts are never text-only and never mouse-only.
- Aim slowdown over a foe exists only in casual matches, and is never visualised (no reticle colour change, no snap).
- Pause = Esc / Start (Menu). In an online duel the game does not pause. The overlay opens over the live duel, and only "forfeit" leaves.

## A11. Settings that touch the HUD

- HUD scale 80-150 %.
- HUD opacity 50-100 %.
- "Always show self cluster" (off by default).
- Spell names: off / discoveries / always.
- Damage direction on/off.
- Reduced motion (no pulses, no dial scaling, no shake).
- Text size (plaques, book) 100-150 %.
- Language (16).
- Captions for the apprentice.

---

# PART B: THE ACADEMY HUB (the menu is the academy)

## B1. Principles

1. **Places, not screens.** You walk to the great hall to find a duel. The library, the lab, the wand house and the towers are rooms you enter. The pause overlay is the only flat menu (settings, quit).
2. **Compact.** From the spawn to the great hall's doors is **25 m: 12 s walking (2.1 m/s), 7 s at the hub stride**. Every other built place's door is within 19 m of the spawn along the brass lines.
   - The hub stride is the Fighter's sprint pace, 3.8 m/s: `hub.stride_mps`, with no fatigue; Shift toggles walk.
   - Returning players can choose to arrive in the great hall.
3. **Signage without words.** Light, banners with emblems, brass lines in the paving, and sound. The world holds no readable text (environment bar gate 8). Text appears only as a **plaque card** (B6), a UI element that rises when you stop at a plaque.
4. **Calm.** In the hub, a calm screen has **zero** screen elements. Only a new player, or one who asked the way, has **one**: the dimmed line of the next step (`docs/tech/academy_guidance.md`). No crosshair outside the practice yard, the lab and the trials. Prompts show only near what you can use.
   - **No minimap.** M (View on a pad) unfolds a parchment map over the world and folds it again in 0.2 s. It is a sheet, not a menu: it shows places and people, and choosing one only sends the star.
5. **Everything breaks, and the academy repairs it** (B5). The rule holds in the hub too. Casting is free in the practice yard, the lab and the trials. Elsewhere the wand is "sheathed": holding the button does nothing, and the academy ward shimmers once.
6. **A night academy of our own.** The environment bar applies here too:
   - moonlit stone, warm pools, the academy livery (slate-indigo, parchment marks, iron);
   - originality fail list: no floating candles in a hall, no moving portraits, no house hourglass, no four houses, no crescent moon.

## B2. Layout (`mockups/hub_plan.png`)

Plan in metres; the spawn is at (0, 0), and north (+y) faces the great hall.

| Place | Where | Size | Door from the spawn | What is there |
| --- | --- | --- | --- | --- |
| **Arrival arch** (spawn) | (0, 0), south side of the court | arch 4 m | n/a | The academy ward lattice shimmers in the arch when you arrive. You face the great hall. |
| **Entrance court** | x -13..13, y -3..19 | 26 x 22 m | n/a | Paving with brass lines from the arrival rondel; the **Waystand** at (-4.5, 6.5), off the hall's axis so it never hides the doors; 4 benches; the apprentice's bench; lamp posts along the lines. |
| **Hall steps** | y 19..25 | 12 m wide, 6 risers of 0.16 m | n/a | Two braziers that frame the doors. |
| **Great hall** | x -15..15, y 25..61 | 30 x 36 m, 14 m to the roof beam | **25 m** (12 s walk / 7 s stride) | The duel arch, the queue daises, the duel board, the seeing pool, the Council portraits (static), side doors to the tower walk. |
| **Library** | west wing, x -45..-17, y -2..22 | 28 x 24 m | 16 m, 8 s walk / 4 s stride (west arcade, door at (-13, 10)) | The spellbook lectern, lesson desks with slates, the recording shelves, the reading room for replays. |
| **Lab tower** | east, centre (24, 10), r 7 m | round, 3 floors (one built) | 16 m, 8 s walk / 4 s stride (east arcade, door at (13, 10)) | A dummy ring (5 dummies), the combination slate, a water trough. |
| **Wand house** | south-east, x 14..30, y -16..-2 | 16 x 14 m | 16 m, 8 s walk / 4 s stride (door at (14, -4)) | Workbench, wand racks, a repair vice, the forge glow (no sparks). |
| **Practice yard** | south-west, x -40..-15, y -30..-5 | 25 x 25 m | 19 m, 9 s walk / 5 s stride (gate at (-15, -7)) | Free casting. Dummies, 3 kinds of cover, a water trough, breakables. Bows start friendly duels. The queue-waiting place (DESIGN "בזמן ההמתנה בתור"). |
| **Robing room** | east, off the court's east wall, x 13..19, y -1.9..2.0 | 6 x 4 m, pitched slate roof | 12.5 m, 6.0 s walk / 3.3 s stride (door at (12.5, 0.5)) | The three-leaf mirror ("[E] Change your look": the wizard maker, docs/style/title_and_maker.md 3 and 5), the turning robing dais, a shelf of cloth bolts in the swatch colours, a hat stand, a wand rack, a cutting table. No tailor. Free, any time. |
| **Tower walk and the five towers** | a covered ambulatory round the back of the hall; towers at (-32, 46), (-24, 70), (0, 78), (24, 70), (32, 46) | towers r 5 m | 55-80 m through the hall's side doors and its north door (15-21 s stride) | One per family. The doors are closed until the trials exist; the banners and lantern rooms are lit from day one. |

Inside the **great hall**:

- **The duel arch**, free-standing at y 50, two thirds into the hall (a north door behind it leads to the tower walk): a tall arch of masonry with an iron grille that becomes a curtain of the academy's lattice light when a match is found. In front of it, two **queue daises** (stone circles of 3 m with floor runes):
  - **Duel**, on the left;
  - **Ranked duel**, on the right. It carries a wax seal until it opens (the first library lesson plus ten casual wins: DESIGN "מצבים").
  - **Stepping onto a dais joins its queue.** There is no button. The Duel dais is 47 m from the spawn: 12 s at the stride.
  - **Waiting is shown on the dais itself:**
    - a ring of 12 candle cups round the dais; each lights as the seconds pass (a slow clock, never an hourglass);
    - one larger cup per party member standing on it.
- **Side arches** for the other modes stand along the long walls, iron grilles closed until each mode exists:
  - Teams;
  - Open fight;
  - Tournament;
  - Wizards vs the academy (players vs bots);
  - Training vs a bot. This one is open in the MVP, and it is a dais too.
- **The duel board**: a large slate on the west wall. Every live duel is a pair of chalk sigils (the two players' banners); the ones you can watch glow faintly.
- **The seeing pool**: a round basin of dark water (5 m) in the middle of the hall. Look into it to watch a live duel ("[A] Watch"), seen from above in the water. Original: a pool, not a portrait.
- **The Council**: the top 100 as small static portraits in long rows on the east and west walls (DESIGN "דירוג"). Your own place in the ranking is the seal on the ranked dais. It shows when you stand on it.
- **Return from a duel**: you appear on the dais you left from, facing the arch. A one-time **seal card** shows the result and the rank change (Loc). "[F] Duel again" stays on the dais for 10 s.

**Queue anywhere.** Once queued, walk anywhere (most go to the practice yard). A small **queue seal** shows top-right: a wax disc with a ring of dots for elapsed time and the mode's emblem, no text. When the match is found:
- the hall bell rings for you, positioned at the hall;
- the seal glows;
- "[F] Enter the duel" shows for 10 s;
- if you stand on the dais, the match is accepted at once.

## B3. Signage without words

**Light is the main sign.** From the spawn, the great hall's open doors are the brightest warm area in view (2700 K pool, about 0.5 luma on the steps). They are the obvious "go here". Each place has a signature light visible from the court:

| Place | Signature light | Banner emblem (parchment on slate-indigo) | Sound at the door |
| --- | --- | --- | --- |
| Great hall | the open doors, the warm pool down the steps | the academy mark (ring, stroke, diamond), never glowing | a low murmur, the hall bell |
| Library | tall windows, candle gold, slow page shadows | an open book seen from above (two filled pages) | pages, quiet scratching |
| Lab tower | one cool-white lamp at the top (neutral, not a school's colour) | a flask silhouette (filled) | glass ticks, bubbling |
| Wand house | a low ember-orange window glow (no sparks: environment bar gate 7) | a wand silhouette (straight shaft, knob, filled) | rasp, light taps |
| Practice yard | open sky, the dummies' rim light | two crossed wands (filled) | breaking, spells, repair clicks |
| Towers | each a warm lantern room | the family emblems below | wind, a small chime each |

**Family emblems** are filled shapes or dot patterns. They are never single-stroke lines, so they can never be one of the 27 casting glyphs (data/glyphs.json: M, wave, square, spiral, triangle, Z, C, omega, horseshoe, eye, crescent, star, heart, drop, infinity, hourglass, X, two bars, S, less-than, question, three arcs, Y, plus, T, claws, three loops):
- **Elements:** a filled quatrefoil.
- **Forces:** a large disc with a small disc beside it.
- **Mind:** a 3x3 lattice of dots.
- **Life and Death:** a disc split vertically, one half filled, one half empty.
- **Meta:** a hexagon outline with a centre dot. This is the one outline; the hexagon is not a glyph and is drawn with a double line.

The five tower roofs differ in silhouette too:
- Elements: stepped crenellation;
- Forces: a spire with an iron ring;
- Mind: a low dome;
- Life and Death: twin peaks;
- Meta: an open lantern belfry.

**The Waystand.** An iron post in the court, beside the hall's axis (never in front of the doors), with arms pointing to each place; each arm carries a small hooded lamp and its banner. From the **arrival rondel** (a brass disc at the spawn), a **brass line** inlaid in the paving runs straight to each door and ends in that place's emblem at the threshold.

**Interactables.** Anything you can use has **brass fittings** and gets a soft brass rim light when you look at it within 3 m (an 8 deg cone, the same on a gamepad). Brass means "you can use this", everywhere. The prompt appears beside it: the device glyph plus one verb (Loc, 24 px), e.g. "[E] Open the book".

## B4. How a new player is guided

**The apprentice** is a young wizard NPC of our own design: a short cape over the robe, no pointed hat but a soft cap (so he is never confused with a duellist), and a lantern on a pole. He speaks with a quiet wordless mumble (real recordings, CLAUDE.md sound rule) plus a **caption card** (Loc, 24 px, 3-4 s, bottom centre like a subtitle, 8 % from the bottom).

1. **Arrival** (3 s, first time only):
   - the arch shimmers;
   - the camera sits behind you, framing the great hall's doors;
   - the apprentice bows at 4 m;
   - caption: "Welcome to Ordan. The library first. Come."
2. **The lamp wave.** He walks 3 m ahead. The lamps along the brass line to his destination brighten one after another (one every 1.2 s, a slow wave toward the door), and the destination's bell or chime sounds once. If you stop, he waits and turns back. He never blocks a door or the path.
3. **Order:**
   - (a) **Library, lesson 1**: four glyphs and three endings, about 10 minutes (DESIGN "גילוי"), at a lesson desk with a slate;
   - (b) **Practice yard**: cast at dummies, break things, watch the academy repair;
   - (c) **Great hall**: "Your first duels are against new wizards and the academy's own." He points at the Duel dais.
4. **After that** he sits on his bench in the court. Talking to him ("[E] Ask") gives the next hint (the lab, the wand house when it opens). He is skippable at any moment: walk away and he only points; "Skip the apprentice" is also in the pause overlay.
5. **The guide line** in casting (A3) is part of his teaching, and it fades by itself after 10 clean casts of each glyph.

## B5. The practice yard: things break, the academy repairs them

Everything in the yard is a Breakable, like a duel map: dummies, cover (stone low wall, wood screen, column), barrels, a rack of practice staves, a water trough, a hay target. The academy repairs it, as a visible effect.

**When.** A Breakable (or a 4 m cell of structure) left alone for `hub.repair_quiet_s` 6 s starts to repair.

**How it looks, over 1.2-2.0 s, staggered bottom-up by support:**
1. **Anticipation (0.3 s):** the pieces tremble, and dust slides off them.
2. **Return:** they lift and fly back along a curved path (ease in-out), turning into place.
3. **Re-weaving:** burned or lost pieces are re-woven from a brass-parchment **lattice**, the academy ward's own language (C* at most 25, never a school's colour). The lattice then fills in with the material.
4. **Seam glint:** a 3-frame glint along the seams.

**Sound:** a soft reversed patter of tuned stone or wood clicks (the voxel sound style), ending in one clean tock.

**Cost:**
- repairs are kinematic tweens, not physics;
- at most `debris.live_max` 32 pieces move at once; the rest wait;
- repairs never run while a wizard stands inside the footprint (it waits).

**Today (what can be built now).** The destruction system on maps/everything-breaks is still a spec (docs/tech/destruction.md; scripts/destruction/ does not exist yet). So hub props are **plain Breakables** (scripts/game/breakable.gd).
- A `HubRepair` node records each Breakable's model, its intact transform and its chunk layout at build.
- On repair, the live pieces (or their last transforms, if CAP 220 already freed them) tween back to their chunk slots in the Breakable's frame. Then the pieces are freed and an intact Breakable is re-instanced in the same frame.
- It is deterministic, driven by a timer from the last hit.

**Conversion when everything-breaks lands:**
- the hub's masonry becomes structure assets (`Masonry.place`);
- `HubRepair` restores graph nodes in support order (lowest first), and floor craters refill (`FloorLayer`);
- the academy ward (`AcademyWard`) bounds the yard;
- the hub keeps its repair layer on top; it is the only place where things come back.

**Network.** The hub instance runs the repair on its host clock. Peers play the same timed tween locally, and only gameplay-sized pieces are synced (the destruction spec's rule).

**Friendly duels.** A bow to another player, answered by a bow within 3 s, starts a casual duel right in the yard. A ring of the academy ward lattice rises round the pair (12 m spawns), the dial appears, and other players stay outside the ring.

## B6. Text when it is needed: plaque cards

The world has no readable text. Where a player needs words (a place's name the first time, what a dais does, a lesson's goal, a locked door's reason), there is a **plaque**: a small brass-rimmed slate at the door or the object. Its face carries only the place's emblem and illegible marks.

When you stop within 2.5 m and look at it, a **plaque card** rises beside it:
- a screen-space panel styled as parchment on slate, with a brass hairline;
- the Loc title (40 px) and one or two lines of body (30 px);
- it never covers the centre box.

It shows the first 3 times you pass a place, then only on look plus "[E] Read". Every card string is in all 16 languages in the same change (test_loc).

**Lines the hub will need** (catalog keys, English; translations land with the code):
- **Place names:** "The Great Hall", "The Library", "The Lab Tower", "The Wand House", "The Practice Yard", "The Tower of the Elements", "The Tower of Forces", "The Tower of the Mind", "The Tower of Life and Death", "The Tower of the Arcane".
- **Daises:** "Duel", "Ranked duel", "Training against the academy", "Step onto the circle to join the queue.", "Opens after the first lesson and ten duels won."
- **Prompts:** "Open the book", "Watch", "Read", "Ask", "Enter the duel", "Duel again", "Leave the queue", "Bow".
- **Apprentice:** the lines in B4.
- **HUD:** "Final test: Wards are sealed, mana flows twice as fast.", "Victory", "Defeat".
- **Locked doors:** "Not open yet." It is shown on a closed tower door. Doors that are not built yet are dark and carry no prompt.

## B7. The library, the lab and the wand house (what each room is for)

- **Library:**
  - **The spellbook:** a large book on a lectern. Opening it moves the camera to a close-up over the pages (the book's own UI: pages, "?" entries, the strokes you drew, rename). LB/RB and A/D turn pages. It is the second "screen" in the game, and it is diegetic.
  - **Lesson desks:** a slate on each desk, with the lesson's glyph in chalk and the apprentice beside you.
  - **Recordings:** wax-sealed scrolls on shelves, one per saved duel. Taking one opens the replay view (names over traces, scrub, the glyph overlay).
- **Lab tower:** five dummies on a ring, a water trough, and the combination slate. The slate shows the combination just cast: its name, its parts' sigils and the book entry, as an in-world card. Names float over your spells here (A5.3). The lab does not count toward mastery (DESIGN).
- **Wand house** (post-MVP: closed and dark until wands exist): workbench slots for body, core and stone as physical sockets; wands on racks; a repair vice.

## B8. The pause overlay (the only flat menu)

Esc / Start opens it.
- **Look:** a dark scrim (0.6) over the live world, plus a narrow parchment column in the left third. Device glyph hints run along the bottom. The world keeps running (online).
- **Items:**
  - Resume;
  - Settings (Video, Audio, Controls, Language, Accessibility, HUD);
  - Party (later);
  - Leave the queue (only when queued);
  - Arrive in: where I left (default) / court / great hall (title_and_maker.md 1.3);
  - Academy map (also M);
  - Skip the apprentice (only while he guides);
  - Network (stats);
  - in a duel, Forfeit, with a confirmation (DESIGN: leaving mid-match is a loss);
  - Quit to the title (title_and_maker.md 1.6: in a duel it asks first and counts as a forfeit; the title's own Quit
    exits the program).
- **Navigation:** d-pad or stick on a gamepad, arrows or the mouse on a keyboard. Focus is a brass underline, and every item is reachable without a mouse.

## B9. Other players in the hub

- **Names:** over another wizard only while you look at him within 10 m, small (20 px), fading 0.5 s after you look away. Never in duels (A3).
- **Bows** are the social verb: a bow invites a friendly duel (practice yard) or a party (later). A party is a thin brass thread between the members' sashes, which only party members see.
- **Instances:** up to `hub.max_players` 16 per hub instance.

## B10. Performance budget

| Item | Budget |
| --- | --- |
| Frame | 60 fps at 1080p on a GTX 1060-class GPU; 60 fps at 800p on Steam Deck (floor 40 with FSR quality) |
| Physics tick (120 Hz) | <= 3 ms with 16 players, the yard idle; the yard's friendly duels follow the duel budget (8.33 ms worst step) |
| Other wizards | drawn as animated **puppets** (the fine body mesh skinned, no per-voxel damage sim), <= 2 ms total. A wizard becomes a full voxel body only inside a friendly-duel ring (at most 2 pairs). LOD: from 25 m, robe and hat only, no face detail. |
| Breakables | <= 3000 sleeping nodes in the whole hub (`structure.max_nodes`), <= 1200 in the yard; everything sleeps until hit |
| Draw calls | <= 1200 in any view (draw cells, destruction spec 11.5) |
| Lights | the moon (one directional, 2 cascades); <= 6 shadowed omni in view; any number of unshadowed small lamps; no SDFGI |
| Streaming | library, lab and wand-house interiors are sub-scenes, preloaded within 20 m of their door and unloaded 30 s after leaving; the great hall is always loaded (it is seen through the doors) |
| VRAM | <= 1.5 GB on the Deck |
| UI | plaque cards, prompts and captions exist only while shown (no hidden Labels updating) |

## B11. What to build, in order

1. **HUD v2** (after phase 2 and the draw-then-aim work merge):
   - remove the focus bar;
   - the quill with cost preview and debt hatch;
   - the Ward arc;
   - the dash diamonds;
   - the dial;
   - the fade rules;
   - captions instead of world labels in the duel.
   Tests: the calm budget (count of visible elements in a calm frame <= 3), the clear centre box, fade timings, state transitions, CVD board, no clipped string in 16 languages.
2. **Form reticles and the fuse ring** with the draw-then-aim branch (DESIGN "צייר, ואז כוון").
3. **Hub greybox:** court, steps, hall shell, yard, as plain Breakables plus `HubRepair`. Measure the 25 m and the walking times in a test.
4. **The great hall:** daises with queue logic, the duel arch, return from a duel, the queue seal.
5. **The library** (book close-up, lesson desk) and **the apprentice** (lamp wave, captions).
6. **The lab tower.** Then the wand house and the towers as their systems arrive.
7. **Art pass** with the environment critic (environment_bar.md applies to the hub), then the UI critic.

8. **The title, the first-run wizard maker and the robing room** (docs/style/title_and_maker.md), after the hub's greybox:
   the game opens on the title over the live academy; the robing room is a place off the court with the maker's panel.

Every step ships with its probe stills, and with the Loc lines in all 16 languages.
