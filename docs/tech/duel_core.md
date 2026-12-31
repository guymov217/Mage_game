# The duel core: the first playable duel against a bot (audit and build plan)

Branch `game/duel-core` (cut from `integration/2026-12-19-a` + main; main re-merged at 525e703 for Guy's 20 Dec
decisions). Revision 2: answers every finding of the plan's critic (section 11 maps each finding to its fix). Goal (Guy, 20 Dec: "run stage 2 in parallel"): an
offline duel in the courtyard, player against a bot, best of three, with draw-then-aim, the combat systems, a round
controller, the minimal HUD and a bot that draws its own strokes. DESIGN.md is the source of truth; every number below is
quoted from it (section names in quotes) or marked *impl* (chosen here, in data/tuning.json with `impl: true`).

Four packages run in parallel: **A** draw-then-aim and the caster flow, **B** combat systems, **C** round controller and
the minimal HUD, **D** the bot. No two packages edit the same file (section 6); the files several packages must touch got
an interface stub (section 7). **They are cut only after step 0 (section 8): `vfx/spell-look` merged into
`game/duel-core` and gated green.** Without it no spell executes in the duel, and spell-look rewrites files the packages own.

---

## 1. What exists (audit, with evidence)

### 1.1 Casting pipeline (phase 2 + step 7: built, tested)

| Piece | Where | State |
| --- | --- | --- |
| Input: aim, lock at the press, draw, release, cancel (middle / Esc / wand lost / rune hold), J hand swap, WASD | `scripts/ordan/caster_input.gd` 126-172 (`_input`), 187-217 (`begin`: the lock is taken AT THE PRESS, `cam.frozen = true`), 265-272 (`release`), 276-284 (`cancel`), 307-342 (walk x `casting.walk_speed_while_drawing` 0.7, `trial_walk`, `trial_guard`) | works; mouse-only (no virtual controller before this commit); line 23: "its button is the Ward's (a later step)" |
| Caster: live read + trace colour, release -> Recognizer -> Grammar -> `cast(CastEvent)` | `scripts/ordan/caster.gd` 43-47 (signals), 230-287 (`_live`), 340-397 (`_on_released`), 401-406 (`_go_out` emits `cast` AT THE RELEASE) | works; **no charge state: every form leaves at the release** |
| Echo (tap) with its 0.3 s preview | `caster.gd` 388-393, 411-443 (`casting.echo_preview_s`) | works |
| Mana / focus pool, debt wound, spark floor, cancel price, Beam drain | `scripts/casting/grammar/mana_pool.gd` 28-44 (`step`: regen 8/s after 1 s, x2 in `final_test`, none while `ward_up`), 72-81 (`spend`), 86-93 (`cancel`), 97-102 (`drain`); `caster.gd` 476-494 (`_debt_wound`) | works (test_ordan_mana) |
| Failure by confidence (clean / mixture / crumble / backfire, wand voxels) | Grammar + `caster.gd` 383-384, 499-516 (`_chip_wand`) | works |
| Stance (standing / running / airborne) | `scripts/ordan/cast_body.gd` 79-89 | works; no crouch (no key in the MVP build, line 15) |
| Injuries on casting: cracked / broken arm tremor, head hit 15 s, bleeding slows focus, burning costs focus, wand hand cut off -> other hand catches in 0.5 s, both hands -> `hands_lost` | `cast_body.gd` 6-14, 32-76; `caster.gd` 150-154 (tremor), 159-192 (`_hands`), 198-208 (`_on_hit`) | works; **missing: medium arm cut = light tremor, leg cut limp 85%** |
| Off-hand accuracy -30% | `scripts/casting/recognizer/recognizer.gd` 1954-1958 (`casting.offhand_accuracy_penalty`) | works |
| Mana at the wand tip | `scripts/ordan/wizard.gd` 303-310 (`set_mana_glow`), driven every step by `caster.gd` 141 | works |
| CastEvent (not a contract) | `scripts/ordan/cast_event.gd` 14-20 (`lock_point` at the press, `tip`/`aim_dir` at the release, `out_time`) | works |

### 1.2 Camera and crosshair

- `scripts/ordan/magister_cam.gd` 62-67 (`turn`, ignored while `frozen`), 147-150 (`_process`: the crosshair overlay is
  visible only on the CURRENT camera: a second, non-current MagisterCam for a bot draws nothing), 155-163 (`aim_hit`).
- `scripts/ordan/rune_crosshair.gd` 117-166: the rune crosshair and the pen. **No form reticle, no fuse ring.**
- `scripts/ordan/wand_trace.gd` (the glyph in the world, `release()` 291): **no shrink of the glyph into the tip.**

### 1.3 Defence

- **The Ward exists only in the academy trials**, as a simplified director-side rule: `scripts/creatures/creature_director.gd`
  408-424 (`strike_at`: durability, broken 2.5 s, push x `defense.ward_push`), 569-585 (`warded`, `_statuses`: regen,
  `pool.ward_up`, walk 0.7), 604-620 (the empty hand's button as `guard_button`). Not usable in the duel.
- Knockback's hooks wait for it: `scripts/spells/knockback.gd` 44-51 (`ward_check`, `rune_ward_check`: "Unset (no Ward on
  main yet) ... The Ward task sets it"), 124-129 (`ward_k`).
- On `vfx/spell-look` (not merged here): `SpellPhysics.warded` / `ward_contact` (`scripts/spells/spell_physics.gd` 356-405:
  the curved pane, `current.ward_hp` per fighter, `ward_log`), the deflect law designed in docs/tech/spell_physics.md 4.4
  (not built), and `WardFx` (`scripts/ordan/vfx/ward_fx.gd`: `hit()`, `step()`, `_break()`).
- **Dodge: nothing.** `Fighter` has a jump (`scripts/fighter/fighter.gd` 5078, input "jump") and `untouchable` (127; honoured
  by `apply_hit` 9720 and HitChips), but `Wizard.drive_input` (`wizard.gd` 351-388) never sends "jump" or "dash"; it only
  erases them when ice's rune roots him.
- **Deflect (counter-glyph): nothing.**

### 1.4 Round and match

- `scripts/ordan/round_rules.gd` 54-108: `wizard_out` / `round_over` from `Fighter.died` (causes in fighter.gd: "decap"
  11884/4769, "bisect" 11597, "brain" 12244, "heart" 12239, "bleed" 4750, "wounds" 4769/10430, "ko" 10428) and both hands off.
  Its own header: "The duel's scoring, timer and the next round are the duel controller's". **No timer, no final test, no
  ring-out, no time win by voxels, no best-of, no reset.**
- `scripts/ordan/courtyard.gd` 67-73 (`play`: the player on `wizards[0]`, OrdanHud), 76-82 (`lose` / `round_lost`, a second
  path for "hands"), 124-133 (the two duellists: slot 0 ice adept, slot 1 fire master), 96 (RoundRules attached).
- `scripts/game/bout_rules.gd`, `arena.gd`, `match.gd` are Wrecksmith's (Bread & Circuses) and never used by Ordan
  (`main.gd` 11: "Never builds Wrecksmith's Arena, Match, Hud or menus").
- The contract already carries the duel's messages: `scripts/contracts/net_msg.gd` 13-17: `WARD`, `DODGE`,
  `ROUND {t, phase: "bow"|"fight"|"final_test"|"over", round, score, winner, reason}`. **Offline** no contract change is
  needed. Networked play will need one (not this stage; listed in section 9.3): `CAST` carries the aim at the release,
  there is no FIRE message, and ROUND has no "match_over" phase and no draw winner.
- `Fighter.voxels_lost` (fighter.gd 11886) is the signal a time win counts from.

### 1.5 HUD

- `scripts/ordan/ordan_hud.gd` 1-122: HUD v1 (two plated bars, mana and focus). docs/style/hud_hub.md B11 step 1 replaces
  it: no focus bar, the mana quill with a cost preview and debt hatch, the Ward arc, the dash diamonds, the duel dial,
  the fade rules, captions instead of world labels. Nothing of v2 is built.
- `scripts/ordan/spell_label.gd`: the spell's name in the world over the caster (phase 2), spawned by `caster.gd` 405.
- i18n: `i18n/catalog.json` + 16 language files, `Loc.t()` (`scripts/autoload/loc.gd` 93), `tests/data/test_loc.gd`.

### 1.6 Spell execution in the duel

- On this branch the duel executes nothing: `main.gd` 82 opens the courtyard and every cast is only a placeholder flash
  (CastFlash) and a name. The trials have their own executor (`creature_director.gd` 99 `caster.cast.connect(_cast)`).
- `vfx/spell-look` (tip 663527d, not merged: `git merge-tree` against 525e703 shows **10** conflicts: data/tuning.json
  (the `_duel_*` blocks), docs/tech/knockback.md, scripts/creatures/creature_spells.gd, scripts/ordan/courtyard.gd,
  scripts/spells/{hit_queue,knockback,solid_pieces,spell_hits}.gd, tests/GATE.min, tests/GATE.txt; it also rewrites
  caster.gd, caster_input.gd, wand_trace.gd, magister_cam.gd (A's), spell_hits.gd (B's), courtyard.gd +268 (C's)) adds `scripts/spells/duel_spells.gd`: `DuelSpells.attach(court)` connects the PLAYER's
  `casting.cast` to `execute(ev: CastEvent)`, which plays every form as its physical spell through `SpellPresenter`
  (`play(d, form, opts)`, `opts_of(spec, from, to, extra)`, `charge_too`, `drop(fx)`; SpellFx already has a charged orb
  with `hold_frames` capped at `vfx.orb.auto_fire_s` 1.5). The duel core feeds `execute`; it never rebuilds the look.
- On spell-look the Ward is half built and in the wrong place for the duel: `SpellPhysics.warded` / `ward_contact`
  (spell_physics.gd 356-405) consult the pane only for solid pieces and keep their own `current.ward_hp`;
  `SpellPhysics.beam_contact` (703) ignores the Ward; `DuelSpells._area` (Burst / Nova through `HitQueue.push_area`) only
  halves the push. `SpellPresenter.director` sets `feel.drive_time_scale = false` (spell_presenter.gd 47): the hitstop is
  picture-only there.

### 1.7 Bots

- **No Ordan bot exists.** `scripts/fighter/bot.gd` is Wrecksmith's melee brain (swing marks), unusable.
- The drawing tool exists: `scripts/casting/recognizer/stroke_synth.gd` 1-37 (`StrokeSynth.draw(spec)`: symbols, ending,
  size, speed, dots, charge_s, beam_hold_s, noise 0..2, arc, hand, events, hz; seeded). `tests/test_ordan_casting.gd` 56-82
  shows a StrokeSynth stroke played through the real input sample by sample.

### 1.8 Static state that outlives a courtyard

`Knockback.current`, `ward_check`, `rune_ward_check`, `own_push`, `point_J`, `_added` (knockback.gd 43-57, 699);
`SpellPhysics.current` (with `ward_hp` keyed by fighter id, on spell-look); `DuelSpells.current`, `SolidPieces.current`,
`HitQueue.current`, `Matter.current`, `ClothLayer.current`; `RuneTrap` `waiting`, `_status`, `_cc_until`, `_reacts`,
`_roots`, `_wobble` (rune_trap.gd 51-59; `RuneTrap.reset()` 144); `DuelWard.by_fighter`, `DuelDodge.by_fighter`. Each
`current` is cleared in its node's `_exit_tree` only when it still points at itself, so a new court that enters the tree
BEFORE the old one exits is safe for `current`, but the dictionaries keyed by instance id keep freed ids and the
Knockback hooks keep pointing at the old round's Wards. Section 4.4 sets the rebuild order.

### 1.9 Things that already work and need only a test

- "Down for good after a leg is off": `Fighter.can_stand()` (fighter.gd 3589-3597) returns false once `leg_off()` when
  `sever_rules.legs_drop` is set, which the wizard sets (`wizard.gd` 121, `wizard.legs_drop`); `fights_down()` (3602) keeps
  him acting from the ground. B tests it; fighter.gd is touched only if the test fails (section 6, the narrow hook).
- Walls: `duel.max_walls` 2 is enforced (grammar.gd 383, cast_context.gd 38; DESIGN "בדיקת חורים": "חומה שלישית מפילה את
  הראשונה"). Runes: `rune.ledge_clear_m` 4 moves a glyph back from a ledge; `rune.max_waiting` drops the oldest.

---

## 2. What DESIGN asks (the numbers)

**Draw-then-aim** ("כיוון, מצלמה וידיים" / "צייר, ואז כוון", and "מהלך הטלה" 4):
- Free aim with no button; holding the wand hand's button freezes the camera and draws; walk at 70%.
- Release: "קסם שלא יורים (Burst, Nova, Imbue) יוצא מיד. קסם שיורים (Bolt וקסמים זורמים, Beam, Wall, Rune, זימונים)
  נטען בקצה השרביט": the glyph shrinks into the tip and becomes a humming orb in the school's colour; the camera is freed.
  Mark and Tether are fired forms ("סימן": "קסם שיורים"; "קשירה": "קסם שיורים"); Orbit is not ("מסלול": "קסם שלא יורים").
- Aiming the charged spell: the wand hand follows the crosshair; the crosshair shows what will come out (a dot for a Bolt,
  the wall's footprint turning with the view for a Wall, a ground circle for a Rune, a mark for a summon).
- Fire: a click on the same button fires at the crosshair; a Beam lasts while the button is held, following the camera
  at up to 120 deg/s.
- "הקסם הטעון מחכה עד 1.5 שניות", then it leaves by itself to the point under the crosshair. While charged: walk 70%, no
  mana refill, no Echo from that hand; the mana is taken at the release, not at the fire; a dash does not cancel it and
  its time runs on; no firing while the Ward is up (Guy, 20 Dec: the AUTO-fire at 1.5 s leaves anyway, its mana is never
  lost, and it never strikes its own caster's pane or body); a severed wand arm makes it fizzle; a broken arm shakes the
  crosshair like the line.
- The arc is decided while drawing (released above the crosshair: an arc).
- Echo: a short tap with no charged spell in the wand.

**Combat systems** ("מאנה, ריכוז וסיכון", "כשל הטלה", "פציעות משנות את ההטלה", "הגנה והתחמקות", "ידיים"):
- Mana 100, 8/s from 1 s after a cast; focus 100, 20/s when not drawing, -10/s drawing, hits and falls.
- Failure: > 0.65 clean, 0.45-0.65 mixture, 0.3-0.45 crumble, < 0.3 backfire (quarter power on you, wand voxels).
- Injuries: cracked bone light tremor; broken bone strong tremor (J to the other hand); hand cut off: that hand casts
  nothing; both hands: round lost; leg cut off (thigh, shin or foot): he falls and does not rise, casts from the ground;
  head off: death; head hit: 15 s stricter reading; bleeding: slower focus; medium arm cut: like a cracked bone until it
  clots; medium leg cut: limp at 85% until it clots; burning: +20% focus on non-water/ice spells.
- Dash (Shift): 3 m along the move (backwards standing), 0.3 s spells pass through, 2 charges, 3 s each; mid-stroke it
  cancels the stroke at no mana cost. It answers the manually aimed spells (Bolt, whips, beams); the jump answers blasts
  and Novas ("זינוק, כפיפה, קפיצה"): areas, blasts, debris and falls still land during a dash.
- Ward (the empty hand's button): a pane in front of the camera covering head, chest and arms from the front; durability
  100; a plain Bolt costs 25-40; a great charged spell breaks it at once; while held no mana refill, walk 70%, the push
  through it is half; broken: the hand recoils, no Ward for 2.5 s; refills 20/s when not held; while held the mouse draws
  only counter-glyphs; to attack, release it; a hit on the arm from behind or the side passes it.
- Deflect: a counter-glyph finished within 0.7 s before the hit returns the spell toward the camera at 70% and refunds 50%.
- Jump (Space): in the air no dash and no Ward; a Bolt in the air throws you 1.5x.
- The final test after 60 s: "ה-Ward כבה וחידוש המאנה מוכפל" (also orbits off).

**Round controller** ("מצבים", "לולאות המשחק", "בדיקת חורים"):
- Duel: best of three rounds of 90 s ("במשחק: שני סיבובים"; "הטוב משלושה סיבובים"); the final test at 60 s. Each player
  bans one school before the fight ("כל שחקן פוסל אסכולה אחת לפני הקרב"; out of this stage, section 5C).
- Guy, 20 Dec: a time-out with exactly equal voxels lost is a DRAW nobody scores (no extra round); so a match can run out
  of rounds: after `duel.max_rounds` 3 the higher score wins, equal is a drawn match.
- Round won by: the foe falls (dies: decap, bisect, brain, heart, bleed...), both his hands cut off, or fewer voxels lost
  when the time runs out. "בלי זריקה אל מחוץ לזירה (הזירה סגורה במחסום האקדמיה)": no ring-out in the courtyard;
  "זריקה מהמפה" counts in the deathmatch: the controller supports it for maps with drops.
- Between rounds 6 s of the live court, no playback (Guy, 30 Dec; it was 10 s with the decisive spell replayed); "בסיבוב הבא הגוף חוזר שלם".
- The bow: "הקרב מתחיל כששניהם קדו או אחרי 3 שניות" (`duel.bow_timeout_s` 3, "אישיות: קידה"): a bow input, not only a timer.
- Hitstop 40-60 ms offline, stopping BOTH BODIES ("עוצרת את שני הגופים 40-60 ms"), not only the picture; networked duels
  have NO hitstop (Guy, 18 Dec; bible 10.3).
- The world tells the time ("לולאות המשחק", "מבחן הסיום"): three bell tolls at the round's start; the final test's bell, a
  music change, the academy ward flaring and the palm runes sealing; orbits switch off at the final test (Orbit is not
  built: deferred).

**Minimal HUD** ("ממשק", docs/style/hud_hub.md part A): no health bar; mana at the wand tip; on screen only what the world
cannot show: the crosshair/form reticle and its 1.5 s fuse ring, the mana quill (only when not full, while drawing, when
low), the Ward arc (only when not full), the dash diamonds (only after a dash), the duel dial (time, final-test notch,
pips), the damage crescent (off-view only), a caption for discoveries / mixtures / the first 5 casts. Calm budget <= 3
elements; nothing in the centre box but the reticle. Every player-visible line in all 16 languages.

**The bot** (build step 8 "בוט יריב שמצייר בעצמו עם רעש ... הבוט מנצח שחקן מתחיל בערך בחצי מהקרבות"; "אימון מול בוט בחמש
רמות"; "הבוט מצייר כמו שחקן. בוטים וסוכני בדיקה מטילים דרך אותו מזהה מחוות, עם רעש. אף אחד לא מדלג ישר לקסם"; QA
profiles "מתחיל, ממוצע, מנוסה").

---

## 3. What is missing

1. A charged state between the release and the spell leaving the wand (Caster), the fire click with a defined input
   table (4.1), the 1.5 s auto-fire (under a held Ward too), aim re-taken at the fire, the Beam's hold-and-follow, the glyph
   shrinking into the tip, the orb shown through the VFX, the form reticle, fuse ring and world ghosts (with their invalid
   states), charged rules (walk, no refill, no Echo, manual fire blocked by the Ward, arm loss fizzles, no self-hit).
2. A virtual controller on CasterInput so a bot presses the same buttons as a player (stub committed), with the bow.
3. The duel Ward as THE ONE OWNER of its durability against every spell from the front (bolts, beams, areas), the dash
   (aimed spells only), the jump, the deflect (stretch), the two missing injuries (medium arm cut, leg limp), and a test
   of "down for good" after a leg is off (1.9).
4. A round controller: phases with the bow input, timer, final test with its world events, time win by voxels, ring-out,
   draws, best of three capped at `duel.max_rounds`, a drawn match, a clean rebuild of the courtyard (1.8), the round-end
   beat, the live wait between rounds, the match end, seeds per round, the hitstop that stops the bodies offline.
5. HUD v2 and its 16-language strings (Draw and the time-out verdict included).
6. The bot: perception through snapshots with human delays, a decision brain per tier, a hand that draws StrokeSynth
   strokes through `look`, aiming with error, lead and a turn-rate cap, Ward and dash use, the bow, a beginner profile
   to measure tier 2 against.
7. The duel's executor (DuelSpells) on this branch: it comes with `vfx/spell-look` (section 8, step 0), plus requests
   R1-R9 to the branches that own the spell paths, the VFX and the sound (section 8).

---

## 4. The interfaces between the packages

All names below exist after the stub commits (section 7) unless marked *(A builds)* etc. A package may call another
package's public API only through these names; it never reaches into another package's private state.

### 4.1 CasterInput: the virtual controller and the input state table (file owned by A; stub committed)

```
static func attach(w: Wizard, c: MagisterCam, human_ := true) -> CasterInput   # human_ false: a bot (no mouse, no capture, physics clock)
var human: bool
var walk_mods: Dictionary      # name -> factor on his walk, multiplied: A "charged" 0.7, B "ward" 0.7, B "limp" 0.85, C "bow" 0.0
var holds: Dictionary          # name -> true: no stroke begins, nothing fires: C "bow", C "round_over"
var move_axis: Vector2         # the bot's WASD (x right, y forward)
signal ward_button(down: bool) # the EMPTY hand's button (B)
signal dodge_pressed(dir: Vector3)   # Shift, the dash direction in the world, flat (zero: backwards) (B)
signal jump_pressed()          # Space (B)
signal bow_pressed()           # either hand's button while holds["bow"] is set (C) - stub committed
func press(h: int) / unpress(h: int)   # a hand's button down / up: routed by the table below
func look(rel: Vector2)        # mouse motion: the camera turns, or the pen moves while drawing (the bot's ONLY pen path)
func dodge() / jump()          # Shift / Space
func cancel(reason) / swap_hand()     # existing (pen_to stays internal to look; the bot never calls it)
```
A rewires `_input` so the mouse and keys go through `press / unpress / look / dodge / jump`: one path for player and bot.

**The input state table (A builds it; every row is one case in `tests/test_duel_controller.gd`).** States of one
wizard's input, checked in this order: **bow** (`holds["bow"]`), **hold** (any other hold), **ward** (`DuelWard.held(w)`),
**drawing**, **charged** (`caster.charge != null`), **grace** (within `casting.fire_grace_s` after his charge left, fired or
auto), **idle**. "Consumed" = the press and its matching unpress do nothing else: no stroke, no camera freeze, no Echo.

| Input | bow | hold | ward (no charge) | drawing | charged | grace | idle |
| --- | --- | --- | --- | --- | --- | --- | --- |
| wand press | bow_pressed (consumed) | consumed | consumed (R-B1: a counter stroke, only if B builds the deflect) | (already down) | **fire()** (consumed until its unpress; a Beam streams while held: `held_fn`) | consumed | begin a stroke (freeze the camera) |
| wand unpress | consumed | consumed | consumed | release: instant form leaves; fired form charges; a tap-length stroke is an Echo | ends a Beam's hold; nothing else | consumed | - |
| wand tap (press+unpress within the Echo tap) | bow | nothing | nothing | - | fires (a tap is a click) | nothing (never an Echo) | Echo (existing) |
| empty press | bow_pressed | consumed | (already up) | consumed (no Ward mid-stroke) | ward_button(true): the Ward rises, the charge waits; manual fire blocked; auto-fire still leaves | ward_button(true) | ward_button(true) |
| empty unpress | - | ward_button(false) | ward_button(false) | - | ward_button(false) | ward_button(false) | ward_button(false) |
| middle / Esc | nothing | nothing | nothing | cancel (its price) | **nothing** (a charge is never cancelled by hand) | nothing | nothing |
| J (swap hand) | blocked | blocked | blocked (DESIGN) | blocked (DESIGN) | **blocked** | allowed | allowed |
| Shift | nothing | nothing | dodge_pressed | dodge_pressed (B cancels the stroke, "dodge", free) | dodge_pressed (the charge is kept, its time runs) | dodge_pressed | dodge_pressed |
| Space | nothing | nothing | jump_pressed (B lowers the Ward: none in the air) | jump_pressed | jump_pressed (the charge is kept) | jump_pressed | jump_pressed |
| motion | camera | camera | camera | pen | **camera (free aim)** | camera | camera |

A press of the wand hand within `casting.fire_grace_s` after an AUTO-fire (the click that came a frame late) is consumed,
never a 60% Echo that costs mana.

### 4.2 Caster and the charged spell (files owned by A; stubs committed)

```
signal cast(ev: CastEvent)                      # UNCHANGED meaning: the spell LEAVES THE WAND (DuelSpells.execute, CreatureDirector._cast, tests)
signal charged(ev: CastEvent)                   # a fired form was released and paid: the orb is at the tip (ev.charged_at)
signal charge_ended(ev: CastEvent, how: String) # "fired" | "auto" | "fizzled" | "dropped"
var charge: ChargedSpell                        # null when none; ChargedSpell {ev, hand, form, school, t0, view; left_s(now), frac_left(now), seen()}
var preview: Dictionary                         # while drawing: {school, cost, debt, perfect} (C's quill)
var draw_then_aim := false                      # (A builds) off: every form leaves at the release (the trials, today's tests); DuelMatch sets it on
var forms_allowed: Array = []                   # (A builds) empty: all; the duel sets duel.forms (a form outside crumbles, section 5A.6)
const FREE_CANCEL := ["wand_lost", "held", "dodge", "round"]
static func is_fired_form(form) -> bool         # casting.fired_forms
func fire(at := {}) -> bool                     # (A builds) the MANUAL fire: false when nothing is charged, DuelWard.held(w), or a hold is set
func drop_charge(how: String)                   # (A builds) C calls drop_charge("dropped") at the round's end
```
**The auto-fire is not `fire()`** (Guy, 20 Dec): at `charged_at + casting.charge_max_s` on the Caster's physics clock the
spell leaves whatever he holds (his Ward up included); only a severed wand arm or a lost wand fizzles it, and the round's
end drops it. A spell that leaves never strikes its own caster: it is born at the tip, outside his pane, and the bolt
sweep and the beam ray exclude his body RIDs (beam_contact already does, spell_physics.gd ~703); fired 90 and 180 deg off
his body's facing it still does not touch him (A's test, with B's Ward up and down).

**What is taken when (charge interactions):** the paid power (the stance's standing +15%, the size, the perfect cast, the
mana) is fixed AT THE RELEASE; the running momentum added to the spell and the airborne downward angle are taken AT THE
FIRE (his state when it leaves). A tests both. Not MVP, noted for later: the rhythm window and the repeat tax
(CastContext) must be anchored to the fire for fired forms, or a crescendo becomes impossible.

CastEvent fields (A fills): `press_point`, `charged_at`, `fired_at`, `auto_fired`, `aim_fn: () -> Vector3` (the point
under the crosshair now), `held_fn: () -> bool` (the fire button still held). For a fired form `lock_point`,
`lock_normal`, `tip` and `aim_dir` are taken AT THE FIRE.

**Mana glow and the orb share the wand tip** (hud_hub A6): the mana glow stays the tip's steady halo (`wizard.set_mana_glow`,
B's file, driven by the Caster as today); the charged orb is a disc in the school's colour at the same point, drawn over
the halo, so the foe reads both (how full he is, what is coming). `charge_view.gd` (A) passes `mana_frac` to the orb when
R2 lands; until then the two are simply layered.

ManaPool (file owned by B): `var charged: bool` (stub committed: no refill while true). A sets it while a charge waits.

### 4.3 Combat systems (files owned by B; stubs committed for DuelWard, DuelDodge)

```
DuelWard.attach(w, ci, pool) -> DuelWard        # C attaches one per duellist (never in the trials)
DuelWard.of(w) / of_fighter(f) ; DuelWard.held(w) -> bool       # A: no stroke, no MANUAL fire while held
DuelWard.take(f, cost, at, school) -> hp_left (-1: no Ward)     # THE ONE OWNER of durability; installed as Knockback.ward_take (R8)
DuelWard.install_hooks()                        # sets Knockback.ward_check / rune_ward_check / ward_take; C calls it EVERY round
ward.state() -> {up, hp, max, broken_left_s, sealed}            # C's Ward arc
ward.seal(on)                                                   # C at the final test
signals raised / lowered / struck(w, at, cost, hp_left) / broken
DuelDodge.attach(w, ci) ; DuelDodge.passing(f: Fighter) -> bool  # ONLY the aimed paths ask (R3): bolt sweeps, beam contact
dodge.state() -> {charges, max, refill: [0..1]}                 # C's dash diamonds
signal dodged(w, dir)
CastBody.walk_k(w) -> float      # (B builds) the limp; B writes ci.walk_mods["limp"]
CastBody.injury_tremor(w, side)  # existing; B adds the medium arm cut; A shakes the charged reticle by it
Wizard.jump()                    # (B builds) one jump on the next step (Fighter input "jump"); B owns wizard.gd
```
**The Ward's one owner.** DuelWard holds `hp`, the broken timer, the regen and the seal. Every spell path that meets the
pane charges it through `Knockback.ward_take` (request R8): `SpellPhysics.ward_contact` (solid and energy pieces, the
cost from `SpellContact.ward_cost`), the beam window (`defense.ward_beam_cost_per_s` x the window x the charge factor
while the stream meets the pane), and `DuelSpells._area` for a Burst or Nova whose centre is within the Ward's cover
(`defense.ward_area_cost` x the blast share; the pane takes the blow, the body takes no voxels, the push x
`defense.ward_push`). `SpellPhysics.warded(f, ...)` asks only `Knockback.ward_check` (DuelWard answers false when lowered,
broken or sealed); `SpellPhysics.current.ward_hp` stays only as the fallback when `ward_take` is unset (the trials, the
VFX lab). B drives `WardFx.hit/step` from its own `struck` signal, never from `ward_log`.

**The dodge's scope.** `passing(f)` is asked only by SolidPieces' bolt sweeps (the aimed solid and energy pieces) and by
`beam_contact` (his part RIDs join the exclude list while he passes). `HitQueue.push_area`, `Knockback.on_blast`, debris,
falls and rune bursts never ask: a Burst still hits a dashing wizard. No `Fighter.untouchable` interim: until R3 lands
the dodge only moves him (the test of the pass-through waits on R3, its other tests do not).

#### The dash at a wall

The dash sets his speed at every step (12 to 24 m/s, up to 0.2 m a step), and the arena's bound is 0.2 m thick: his trunk was driven
into it, and the wall itself then held him there, for the rest of the fight. `DuelDodge._clear` now feels ahead of his trunk at the hip
and the chest and takes away what would carry him nearer than `defense.dodge_wall_m` to something solid: straight at a wall he stops,
at a slant he goes on along it. Measured by `tests/dash_walls.gd` (two dashes, then he walks away; 36 places a map, every kind of wall,
slants and corners). "Stuck": he does not get half a metre in any of three directions. "Not played": he could not stand up for the next case.

| Map | before: stuck, in the wall or outside, not played | after |
|---|---|---|
| courtyard | 1, 0, 0 | 0, 0, 0 |
| library | 0, 0, 0 | 0, 0, 0 |
| lake | 6, 0, 15 | 0, 0, 0 |
| alchemy_lab | 6, 3, 1 | 0, 0, 0 |
| greenhouse | 8, 2, 20 | 0, 0, 0 |
| graveyard | 7, 2, 4 | 0, 0, 0 |
| bell_market | 6, 2, 4 | 0, 0, 0 |
| great_hall | 9, 1, 7 | 0, 0, 0 |
| story_library | 2, 0, 2 | 0, 0, 0 |
| story_greenhouse | 5, 0, 27 | 0, 0, 0 |
| story_observatory | 0, 0, 0 | 0, 0, 0 |
| story_atlas_hall | 9, 0, 9 | 0, 0, 0 |
| story_ink_vault | 9, 0, 17 | 0, 0, 0 |
| story_moth_hall | 12, 1, 15 | 1, 0, 0 |
| story_mirror_hall | 7, 0, 7 | 0, 0, 0 |
| story_lecture_hall | 13, 2, 15 | 1, 0, 0 |

The one left in the moth hall and the lecture hall was the same corner: a scroll rack 0.8 m from the side wall, beside the reading
table. The racks now stand against the table, and 90 dashes there in each hall leave him free every time.

What it costs: up to twelve rays a step, only while a dash lasts. Four wizards dashing into corners at once: 0.12 to 0.22 ms a physics
tick for all four (mean, on a busy machine), 1.5 to 2.7 % of the 8.3 ms a tick has.

### 4.4 Round controller and HUD (files owned by C; stub committed for DuelMatch)

```
DuelMatch.start(parent, {mode: "bot", bot_tier: 1..5, seed, headless, rounds_to_win, max_rounds, round_s, final_test_at_s, foe}) -> DuelMatch
DuelMatch.current ; phase ("bow" | "fight" | "final_test" | "over" | "match_over") ; round_i ; score [a, b] ; clock ; court
round_s() / final_test_at_s()   # opts overrides (tests run short rounds), else duel.*
static round_seed(seed, round_i) -> int    # hash([seed, round_i]): Courtyard.build, the bot, every RNG of the round
signal phase_changed(phase, round_i)
signal round_ended({round, winner_slot (-1 draw), loser_slot, cause, time_s, voxels_lost: [a, b], score: [a, b]})
signal match_ended(winner_slot (-1: a drawn match), score)
final_test() -> bool ; time_left() -> float ; round_msg() -> NetMsg.ROUND dict
RoundRules (C): wizard_out(w, cause) / round_over(winner_slot, loser_slot, cause) ; causes: the Fighter.died causes, "hands", "ring_out", "time", "draw"
RoundRules.voxels_lost(w) -> int   # (C builds) every body voxel he lost this round, a severed or missing part counted whole
SpellLabel.policy                  # (C builds, in spell_label.gd) "world" (trials, academy) | "duel" (captions only: discoveries, mixtures, backfires, the first hud.name_teach_casts)
```
**The match's end.** A round ends with a winner (+1 to him) or a draw (nobody scores). The match ends when a score
reaches `rounds_to_win`, or when `max_rounds` (`duel.max_rounds` 3) rounds have been played: the higher score wins,
an equal score is a drawn match, `match_ended(-1, score)`. Draw-draw-draw is a drawn match at 0-0; 1-1 plus a draw is a
drawn match; 1-0 plus two draws is a win.

**The round's rebuild (statics, 1.8).** Between rounds: `holds["round_over"]`, `drop_charge("dropped")`, strokes cancelled
with "round"; then the old court is **freed** (`queue_free`), C awaits one physics frame (its `_exit_tree`s run,
`RuneTrap.reset()`), and only then builds the new one: `Courtyard.build` seeded with `round_seed(seed, round_i)`,
`spawn_duelists`, `play` for slot 0, `DuelSpells.attach(court)`, `DuelWard.attach` + `DuelDodge.attach` for both,
`DuelWard.install_hooks()`, both casters' `draw_then_aim = true` and `forms_allowed = duel.forms`, `DuelBot.attach(court,
wizards[1], tier, round_seed(...))` (D), the bot's `caster.cast` to `DuelSpells.current.execute`. test_duel_match checks
after round 2 that every `.current` (Knockback, SpellPhysics, DuelSpells, SolidPieces, HitQueue, Matter, ClothLayer)
belongs to the new court, and that no static dictionary (`Knockback.own_push`, `_added`, `RuneTrap._status` ...,
`DuelWard.by_fighter`, `DuelDodge.by_fighter`, `SpellPhysics.current.ward_hp`) holds an id of a freed body.

**The bow.** `holds["bow"]` and `walk_mods["bow"] = 0` on both inputs; a press of either hand is a bow
(`bow_pressed`, the body bows); the fight starts when both bowed or after `duel.bow_timeout_s`. The bot bows after its
tier's `bot.tiers.bow_s`. Three bell tolls (R6) during the bow.

**The final test** at `final_test_at_s()`: both pools `final_test = true`, `DuelWard.seal(true)` on both, the bell and
the music change (R6), the academy ward's flare and the palm runes sealing (R7); the caption in a player's first
`duel.final_test_caption_matches` matches (the world says it every time). Orbits switching off: deferred (Orbit is not
built).

**Time and the hitstop: one owner of `Engine.time_scale`, FeelService.** Offline (the bot duel, windowed) C sets
`SpellPresenter.director(court).feel.mode = OFFLINE` and `feel.drive_time_scale = true` (public fields; the VFX files are
not edited), so the 40-60 ms stop holds both bodies. The round-end slow motion writes `feel.base_time_scale =
duel.round_end_slowmo_scale` for `duel.round_end_slowmo_s` and back, never `Engine.time_scale` itself. Networked: mode
NETWORKED and R5 (no hitstop at all). Headless runs (`opts.headless`, every test) keep `drive_time_scale` off so the
physics clock is the test's; test_duel_match checks that a hit asks FeelService for a stop offline (the class and frames
it reports, and `Engine.time_scale` dipping in a windowed probe) and asks for none networked.

**Between rounds nothing is played back** (Guy, 30 Dec: "take the replay down and leave the end pages"; until then 3 s
from the loser's camera played by themselves here). The court stays live under the HUD's end of round for
`duel.round_end_slowmo_s` + `duel.between_rounds_s` (0.5 + 5.5 s), then the next round is built. In an offline party room
the match's own end waits, at most `duel.landing_max_s`, until the man who went out lies still
(`scripts/duel/landing_beat.gd`, test_landing_beat); the step of the next round does not move. `DuelReplay`
(`scripts/duel/duel_replay.gd`) only records: `duel.replay_hz` samples a second of both bodies, cameras and visible traces
for `ReplayArchive`, the recording a player may open himself on the match's end page. test_no_self_playback.

HUD v2 (C) reads only: `Caster.pool`, `Caster.preview`, `Caster.charge` (none: the fuse is A's reticle), `DuelWard.state()`,
`DuelDodge.state()`, `DuelMatch` (phase, clock, score), `Fighter.hit_taken` (the crescent), `round_ended`'s info (the
verdict). It writes nothing. At a time-out the world cannot show who lost fewer voxels, so the HUD says why the round
ended (hud_hub A1): the time-out verdict caption.

### 4.5 The bot (files owned by D; stub committed for DuelBot)

```
DuelBot.attach(court, w, tier, seed, profile := {}) -> DuelBot   # its own MagisterCam.attach(w, false), CasterInput.attach(w, cam, false), Caster
signal acted(entry) ; var history: Array          # the deterministic log of every decision ({t, what, ...})
```
`profile` empty: the tier's row of `bot.tiers`; `bot.beginner` is the scripted QA beginner ("מתחיל"), never a tier.

**The eyes get snapshots, never objects.** `BotEyes` is the only code under scripts/duel/bot/ that touches the world, and
it hands the brain plain Dictionaries, delayed by the tier's `reaction_s` and never below `bot.read_floor_s` after the
thing became visible:
- the foe: `{pos, vel, facing, airborne, down, hands: [l, r], ward_up, dashing}` (what his body shows);
- the foe's trace: its part colours (`WandTrace.part_color`, set only once `casting.color_confidence` is reached) and, after
  the release, its final shape read right with `read_p`;
- the foe's charged orb: `ChargedSpell.seen()` -> `{school, hand}` plus `wizard.tip()` and its direction (A's stub; never
  `charge.ev`);
- spells in flight: `SpellPhysics.in_flight() -> [{pos, vel, school, form, caster_slot, born_t, radius}]` (request R9);
  until R9 lands, BotEyes reads `SolidPieces.current.pieces` read-only (state FLY) and copies only those fields;
- its own pool, Ward state, dash state and body.
It may NOT read the foe's `Stroke` samples, `RecognitionResult`, `SpellSpec`, `charge.ev`, or any future state. A source
scan in test_duel_bot fails if any file under scripts/duel/bot/ contains `RecognitionResult`, `SpellSpec`, `.samples`
or `charge.ev`, and if `bot_brain.gd` contains any node or class reference (it is pure: Dictionaries in, actions out).
It acts only through the virtual controller (4.1): `press`, `look` per pen sample, `unpress`, `look` to aim, `press` to
fire, `dodge`, `jump`, `move_axis`, the bow.

---

## 5. The packages

### Package A: draw-then-aim and the caster flow

**Owns:** `scripts/ordan/caster.gd`, `caster_input.gd`, `cast_event.gd`, `magister_cam.gd`, `rune_crosshair.gd`,
`wand_trace.gd`, `wand_conduct.gd`, `scripts/duel/charged_spell.gd`, new `scripts/duel/charge_view.gd`, tests
`tests/test_duel_charge.gd`, `tests/test_duel_aim.gd`, `tests/test_duel_controller.gd`, `tests/casting/test_charge_rules.gd`.

**Builds:**
1. CasterInput: route the mouse and keys through the virtual controller and the state table of 4.1 (every row);
   `walk_mods["charged"] = casting.walk_speed_while_charged`; `casting.fire_grace_s`; the bow press.
2. Caster: behind `draw_then_aim` (off by default: the trials and today's suites unchanged; DuelMatch turns it on). At
   the release of a fired form pay (as today; the paid power fixed now), make `charge`, emit `charged`, set
   `pool.charged`; keep the trace for the shrink; at `fire()` or after `casting.charge_max_s` (the auto-fire, which ignores
   the Ward) re-take tip / lock / aim from `cam.aim_hit()` and `wizard.tip()`, the running momentum and the airborne angle
   NOW, set `fired_at` / `auto_fired`, emit `cast` and `charge_ended`. Instant forms leave at the release. Fizzle when the
   charge's hand is no longer there (`CastBody.hand_there`) or the wand left it. `drop_charge`. No Echo from the charged
   hand. `preview` on each live read.
3. Beam: `aim_fn` = the crosshair point limited to `aim.beam_follow_deg_s`; `held_fn` = the button; an auto-fired Beam
   streams `aim.autofire_beam_s`.
4. The look, through the VFX only: the glyph shrinks into the tip (`WandTrace`); the orb by `charge_view.gd` asking
   `SpellPresenter` (R2), with the mana halo per 4.2; the rising hum in the last `hud.fuse_flash_s` (R6 cue
   `charge_hum_rise`); the wand arm follows the crosshair.
5. RuneCrosshair: the form reticle morphing over `hud.reticle_morph_s`, the fuse ring, the world ghosts at
   `hud.ghost_alpha` on the caster's layer, WITH THEIR INVALID STATES: a third wall's ghost marks the first wall that will
   fall (`duel.max_walls`, DESIGN "חומה שלישית מפילה את הראשונה"); a Rune's ground circle shows where the glyph will
   really be carved (moved back from a ledge by `rune.ledge_clear_m`) and marks the oldest waiting rune that will vanish
   (`rune.max_waiting`); a broken wand arm shakes the reticle by `CastBody.injury_tremor`.
6. The duel's form ruleset: `forms_allowed = duel.forms` (Burst, Bolt, Beam, Wall, Rune: the DESIGN MVP table, plus Nova,
   which DuelSpells already executes physically *impl*). A form outside it (raise, imbue, mark, tether, orbit: look-only
   in DuelSpells today) reads as a CRUMBLE in the duel (its crumble price, no spell, the caption "That form has no power
   in a duel yet." from C), never a look with no effect.

**Tuning (block `_duel_a`):** `casting.charge_max_s` 1.5, `casting.fired_forms`, `casting.instant_forms`,
`casting.walk_speed_while_charged` 0.7, `casting.fire_grace_s` 0.25 *impl*, `aim.beam_follow_deg_s` 120,
`aim.autofire_beam_s` 0.6 *impl*, `hud.reticle_morph_s`, `hud.fuse_ticks`, `hud.fuse_r_px`, `hud.fuse_flash_s`,
`hud.ghost_alpha` *impl*; A adds `duel.forms` *impl* under its marker.

**Gate tests:** `test_duel_charge` (each fired MVP form charges and each instant one leaves at the release, by drawing;
mana paid at the release, not at the fire; no refill while charged; walk x0.7; auto-fire at exactly `casting.charge_max_s`
on the physics clock to the crosshair point then; **auto-fire with the Ward held leaves and hits neither his pane nor his
body; fired 90 and 180 deg off his facing it does not touch him**; the click fires earlier; the manual fire is refused
under the Ward; no Echo while charged; a tap without a charge is an Echo; a dash keeps the charge; the wand hand cut off
fizzles it; **standing +15% taken at the release, running momentum and the airborne angle at the fire**; a non-duel form
crumbles with `forms_allowed` set and plays with it empty; `draw_then_aim` off = today's behaviour; the same strokes give
the same CastEvents), `test_duel_aim` (the camera turns freely after the release; the fire point is the crosshair hit at
the fire; an arc is decided at the draw; Beam `aim_fn` turns no faster than 120 deg/s and ends when `held_fn` goes false;
the reticle's form per state; the third-wall and rune ghost states), `test_duel_controller` (**one case per row of the
4.1 table**, including the click a frame after an auto-fire, the middle click while charged, J while charged; a stroke
drawn through `press/look/unpress` gives the same CastEvent as through the mouse; a `human = false` input ignores real
mouse events). Pure: `tests/casting/test_charge_rules.gd`. Must stay green: test_ordan_casting, test_ordan_mana,
test_ordan_phase2_fixes, test_ordan_conducting, test_ordan_magister, and the trial suites unchanged
(test_trial_spells.gd:39 "one cast on release" holds because the trials leave `draw_then_aim` off; beasts/bestiary may opt
in later by setting the flag in its director).

**Acceptance demo:** a 1600x900 clip from the player's camera: a fire Bolt drawn, the glyph shrinking into the tip, the
orb humming, the camera turning freely to a walking dummy, the click, the hit; a Bolt left to auto-fire at 1.5 s with the
Ward up; a Burst leaving at the release; a Wall's footprint ghost turning with the view (and the third-wall mark); a
Rune's ground circle; a Beam held and swept across a column.

### Package B: combat systems

**Owns:** `scripts/duel/duel_ward.gd`, `scripts/duel/duel_dodge.gd`, new `scripts/duel/duel_deflect.gd`,
`scripts/ordan/cast_body.gd`, `scripts/ordan/wizard.gd`, `scripts/casting/grammar/mana_pool.gd`; the narrow hook in
`scripts/fighter/fighter.gd` (only if 1.9's test fails: one optional `stand_veto: Callable` read in `can_stand()`, in a
commit titled "HOOK (fighter):"); the R3/R8 fallback hooks (section 8); tests `tests/test_duel_ward.gd`,
`tests/test_duel_dodge.gd`, `tests/test_duel_injuries.gd`, `tests/test_duel_deflect.gd`.

**Builds:**
1. DuelWard, the one owner (4.3): up on `ward_button(true)` (not mid-stroke, not broken, not sealed, not airborne); faces
   the camera; covers what comes within `defense.ward_cover_deg` of its facing; `take()` for every path (bolts, beams,
   areas) with `defense.ward_bolt_damage` 25-40 for a plain Bolt, a great charged spell breaking it at once,
   `defense.ward_beam_cost_per_s`, `defense.ward_area_cost`; broken: recoil, `defense.ward_broken_s`; regen
   `defense.ward_regen_per_s` lowered; `pool.ward_up`; `walk_mods["ward"]`; `install_hooks()`; `seal()`; the pane drawn by
   `WardFx` (public `hit/step` only) and its crack stages (R7 `WardFx.crack(stage)`, R6 `ward_crack_<n>` / `ward_break`).
2. DuelDodge: `defense.dodge_m` in `defense.dodge_s` along `dodge_pressed`'s dir (an impulse program on the trunk, never a
   teleport), `defense.dodge_iframes_s` of `passing` for the aimed paths only (4.3), charges and recharge, a stroke
   cancelled with "dodge", not in the air, not under ice's root (`RuneTrap.takes(f).has("dodge")`); the dust trail (R7
   `dash_dust`) and its sound (R6 `dash`).
3. Jump: `Wizard.jump()` from `jump_pressed`; the Ward lowers; no Ward and no dash in the air.
4. Injuries: a medium cut on the casting arm (`injury.medium_cut_min`) shakes like a cracked bone until it clots; a medium
   leg cut limps at `injury.leg_cut_walk` (`walk_mods["limp"]`) until it clots; a severed leg leaves him down for the
   round, still casting (1.9: test first; the fighter.gd hook only if needed).
5. Deflect (stretch; may slip to the next stage): counter strokes under the Ward (R-B1), `DuelDeflect.armed`, the return
   through the deflect law (R4) at `defense.deflect_power`, refund `defense.deflect_mana_refund`; the ping-pong rule: a
   deflected spell can be deflected once more, then it shatters.
6. Verify by tests the mana, focus, failure, stance and cancel rules already built (1.1).

**Tuning (block `_duel_b`):** `injury.leg_cut_walk` 0.85, `injury.medium_cut_min` *impl*, `defense.dodge_s` *impl*,
`defense.ward_cover_deg` *impl*, `defense.ward_beam_cost_per_s` *impl*, `defense.ward_area_cost` *impl*; existing
`defense.*`, `focus.*`, `mana.*`, `injury.*`.

**Gate tests:** `test_duel_ward` (100; a medium Bolt costs 25-40; a great charged spell breaks it at once; **a Beam held on
it drains it, then breaks it; a Burst from the front is blocked (no body voxels, half the push); a Burst or a Bolt from
behind or the side lands**; 2.5 s broken; 20/s regen lowered; no mana refill and walk 0.7 held; sealed in the final test;
no stroke while held; durability lives only in DuelWard: with the hooks installed `SpellPhysics.current.ward_hp` stays
empty; the hooks re-installed on a second court point at the new Wards), `test_duel_dodge` (3 m +- tolerance; **a Bolt
passes during the 0.3 s; a Burst still hits during a dash; debris and a fall still land**; 2 charges, 3 s each; cancels a
stroke at no mana; keeps a charged spell; not in the air; not under ice's root), `test_duel_injuries` (each injury row,
through real blows on a real body; a severed leg: down for the round, still casting), `test_duel_deflect` (stretch, with
the ping-pong rule). test_ordan_mana and test_ordan_knockback stay green.

**Acceptance demo:** the Ward takes a Bolt (cracks), a Beam drains it, a charged great Bolt shatters it, 2.5 s without it;
a Burst from behind lands; a dash through a Bolt and a dash that a Burst still catches; a broken arm's line shaking; a
limp; the final test sealing both Wards.

### Package C: round controller and minimal HUD

**Owns:** `scripts/duel/duel_match.gd`, new `scripts/duel/duel_replay.gd`, new `scripts/duel/duel_entry.gd`,
`scripts/ordan/round_rules.gd`, `scripts/ordan/ordan_hud.gd`, `scripts/ordan/spell_label.gd`, `scripts/ordan/courtyard.gd`
(the seed passed to `build`; nothing else), ONE line in `scripts/main.gd` (`DuelEntry.maybe_start(self, args)`: the entry
`-- --duel-bot [tier] [seed]` lives in duel_entry.gd, so ui/title-and-maker's edits to main.gd merge cleanly), the i18n
keys as ONE contiguous block appended at the end of `i18n/catalog.json` and of each of the 16 `i18n/<code>.json` (never
interleaved with spell-look's or title-and-maker's keys), tests `tests/test_duel_round.gd`, `tests/test_duel_match.gd`,
`tests/test_duel_hud.gd`, the HUD probe `tests/duel_hud_probe.gd`.

**Builds:**
1. DuelMatch per 4.4: the bow (press or bot `bow_s`, 3 s timeout, three bells), fight, final test, over (the cause, the
   beat through FeelService's `base_time_scale`), the live wait between rounds, best of three capped at
   `duel.max_rounds`, draws, the drawn match, the free-wait-build rebuild, `install_hooks()` each round, seeds
   `round_seed()`, the hitstop ownership, `round_msg()`, the world events through R6/R7 hooks.
2. RoundRules: every Fighter.died cause, "hands", "ring_out" (`duel.ring_out_below_m`), "time" by `voxels_lost` with
   `duel.time_tie_voxels` (equal: a draw), simultaneous outs: a draw; one path (Courtyard.lose a thin caller).
3. HUD v2 (hud_hub.md B11 step 1): no focus bar; the quill with cost preview and debt hatch; the Ward arc; the dash
   diamonds; the dial; the damage crescent; captions instead of world labels in the duel (`SpellLabel.policy`, decided
   inside spell_label.gd: the Caster's call site in `_go_out` is untouched); the time-out verdict caption; Victory /
   Defeat / Draw; the foe's name at the bow; the bow prompt.
4. DuelReplay, the recorder (4.4).
5. Strings, en + the 15 others, test_loc green: "Victory", "Defeat", "Draw", "Round {n}", "Round drawn", "Bow (click)",
   "Time. You were wounded less.", "Time. Your foe was wounded less.", "Time. Equal wounds: a draw.", "Final test: Wards
   are sealed, mana flows twice as fast.", "That form has no power in a duel yet.", the tier names Initiate, Student,
   Scholar, Magister, Archmage.
6. Out of this stage, listed: the school ban ("כל שחקן פוסל אסכולה אחת לפני הקרב") needs the pre-match pick in the hub
   (ui/title-and-maker) and a Grammar refusal of the banned school; the next stage builds both, with the bot banning by
   tier. Crouch (the stance channel's "כפיפה", Ctrl) has no key in the MVP build (cast_body.gd 15) and stays out.

**Tuning (block `_duel_c`):** `duel.between_rounds_s` 5.5, `duel.round_end_slowmo_s` / `_scale`, `duel.match_end_s`,
`duel.ring_out_below_m`, `duel.time_tie_voxels`, `duel.final_test_caption_matches`, `duel.max_rounds` 3,
`duel.replay_hz` *impl*, `hud.*` (as listed in the block); existing `duel.round_s` 90,
`duel.final_test_at_s` 60, `duel.final_test_mana_regen` 2, `duel.bow_timeout_s` 3, `duel.rounds_to_win` 2.

**Gate tests** (every duel test runs short rounds through `opts.round_s` / `final_test_at_s`, <= 20 s of simulated time
each unless named): `test_duel_round` (each cause ends the round with the right winner and cause: decap, bisect, brain or
heart, bleed, hands, ring_out on a test floor with a drop, time by voxels, equal voxels a draw, simultaneous a draw),
`test_duel_match` (the bow: a press from each starts the fight early, else 3 s, and locks casting and walking; the final
test doubles the refill and seals the Wards; best of three ends at 2; **draw-draw-draw is a drawn match; 1-1 plus a draw
is a drawn match; 1-0 plus two draws is a win**; the next round's bodies whole and pools full; **after round 2 every
`.current` belongs to the new court and no static holds a freed id**; **the same seed gives the same round log, checked
on ONE short round**; a hit asks for a hitstop offline and none networked; the slow motion goes through
`base_time_scale`; no charged spell or stroke survives a round end; the recorder samples both bodies
and the trace), `test_duel_hud` (calm budget <= 3; nothing in the centre box but the reticle; no focus bar; the quill,
Ward arc, dash diamonds states; the dial's timing; **the time-out verdict caption for each of the three outcomes**; fade
timing; no string clipped in 16 languages). Pure: tests/data/test_loc stays green.

**Acceptance demo:** a full best-of-three against a scripted dummy (then the bot once D lands), from the player's camera:
the bow, the bells, the dial, a won round, the final test (bell, flare, sealed
Wards), a time-out round with its verdict, the beat, Victory; and the match log.

### Package D: the bot

**Owns:** `scripts/duel/bot/` (`duel_bot.gd`, new `bot_eyes.gd`, `bot_brain.gd`, `bot_hand.gd`, `bot_aim.gd`), tests
`tests/casting/test_bot_brain.gd` (pure), `tests/test_duel_bot.gd`, probes `tests/duel_bot_ladder.gd` and
`tests/duel_bot_beginner.gd` (not in the gate).

**Builds:**
1. DuelBot: its own MagisterCam (not current) and CasterInput (`human = false`) and Caster (`draw_then_aim` on); its
   casts to `DuelSpells.current.execute`; the bow after `bow_s`.
2. BotEyes: the snapshots of 4.5 with `reaction_s` and `bot.read_floor_s`; seeded.
3. BotBrain (pure, seeded): attack / defend / move each think tick from the snapshots; school, form, size, `hold_charge`
   (hold the charged spell to time the fire), chains by tier; the Ward (`ward_p`), a dash against aimed spells and a jump
   against blasts (`dodge_p`), cover; range; feints; the wand arm (`aim_arms`).
4. BotHand: `StrokeSynth.draw` with the tier's `noise` and `speed_k`, never shorter than `casting.cast_time_min_s`; then
   `press`, every sample through `look` at its time on the physics clock, `unpress`; charged: aim, `press` to fire.
5. BotAim: turn toward the target point (lead `lead_k` x velocity x flight time) with Gaussian `aim_error_deg`, never
   faster than the tier's `turn_deg_s`, then fire.
6. The beginner profile (`bot.beginner`) through the same code, for the probe.

**Tuning (block `_duel_d`):** `bot.levels` 5, `bot.default_tier` 2 (Student, Guy 20 Dec), `bot.beginner_winrate` 0.5,
`bot.read_floor_s` 0.2 *impl*, `bot.tiers` *impl* (reaction_s, aim_error_deg, lead_k, noise, speed_k, think_s, read_p,
ward_p, dodge_p, feint_p, schools, forms, chains, **hold_charge** (renamed from `charge`), echo, aim_arms, **turn_deg_s**,
**bow_s**), `bot.beginner` *impl*.

**Gate tests:** `test_duel_bot` (every bot SpellSpec comes from `Recognizer.recognize` of a stroke it drew through
CasterInput, and the count of casts equals the count of released strokes; every stroke lasts >= `casting.cast_time_min_s`;
its camera never turns faster than `turn_deg_s` over any physics step; no action on a foe's cast before visible +
`bot.read_floor_s`; at tier >= 3 it raises the Ward or dashes against an incoming Bolt within its reaction; **the source
scan** (4.5); a tier-3 vs tier-3 round (`round_s` 30) **lands at least 3 body hits** and ends by a legal cause; **tier 5
beats tier 1 by a body cause (not by time) in at least 7 of 12 seeds** (`round_s` 45, each round in a physics space of its own); the same seed gives the same
`history`). Pure: `test_bot_brain` (the tier table's monotony incl. `turn_deg_s`; reaction never under the floor; aim
error seeded within its s.d.; `bot.beginner` has every key a tier row has). Probes (not gated, run once
for the report): `duel_bot_ladder` (20 seeds per adjacent pair: the higher tier wins more) and `duel_bot_beginner` (tier
2 vs `bot.beginner`, 20 seeds: win rate within `bot.beginner_winrate` +- 0.2, the measured number in the report).

**Acceptance demo:** the player's camera against the tier-2 bot for a round (its glyphs readable in the world, its orb,
its Ward, a dash, a jump over a Burst), the ladder and beginner tables, the headless bot-vs-bot match log.

---

## 6. File ownership (no two packages edit the same file)

| File | Owner |
| --- | --- |
| scripts/ordan/caster.gd, caster_input.gd, cast_event.gd, magister_cam.gd, rune_crosshair.gd, wand_trace.gd, wand_conduct.gd; scripts/duel/charged_spell.gd, charge_view.gd | A |
| scripts/duel/duel_ward.gd, duel_dodge.gd, duel_deflect.gd; scripts/ordan/cast_body.gd, wizard.gd; scripts/casting/grammar/mana_pool.gd; scripts/fighter/fighter.gd ONLY the `stand_veto` hook if 1.9 fails ("HOOK (fighter):" commit) | B |
| scripts/duel/duel_match.gd, duel_replay.gd, duel_entry.gd; scripts/ordan/round_rules.gd, ordan_hud.gd, spell_label.gd; scripts/ordan/courtyard.gd (the build seed only); scripts/main.gd (ONE line); i18n/* (one appended block per file) | C |
| scripts/duel/bot/* | D |
| data/tuning.json | shared: each package adds keys ONLY directly under its own marker (`_duel_a` .. `_duel_d`), never edits another's |
| tests/GATE.txt | shared: each package adds suites ONLY between its two marker comments |
| tests/GATE.min | nobody: the lead sets it from the measured ok count at the integration |
| tools/gate.sh | the lead (the lock and the memory wait are in) |
| scripts/contracts/* | nobody (a change needs the lead's OK and a separate "CONTRACT:" commit; none this stage, section 9.3) |
| scripts/ordan/vfx/*, scripts/spells/duel_spells.gd, spell_physics.gd, solid_pieces.gd, knockback.gd, hit_queue.gd, spell_hits.gd, data/vfx*.json | not ours: requests R1-R9 (section 8), with the HOOK fallback |
| scripts/creatures/*, tests/test_trial_*.gd, scripts/ordan/hub/* | not ours (the trials keep their own Ward and `draw_then_aim` off; the hub's duel entry waits for ui/title-and-maker) |

Branches: `game/duel-a` .. `game/duel-d`, cut from `game/duel-core` AFTER step 0 (section 8).

**Known overlaps with other branches** (merge with care, no edits planned on their side): ui/title-and-maker edits
main.gd (C: one line), wizard.gd (B), spell_hits.gd (requests), tuning, GATE and i18n (+287); spell-look edits i18n
(+127). C's i18n block is appended last so both merge as two blocks.

## 7. The stubs

Committed with revision 1 (behaviour-neutral): CasterInput's virtual controller, `human`, `walk_mods`, `holds`,
`move_axis`, the three signals; Caster's `charged` / `charge_ended`, `charge`, `preview`, `FREE_CANCEL`, `is_fired_form`,
`fire` (returns false), `drop_charge`; CastEvent's seven fields; `ManaPool.charged`; `ChargedSpell`; `DuelWard`;
`DuelDodge`; `DuelMatch`; `DuelBot`; the tuning blocks; the GATE.txt markers.

Revision 2 (behaviour-neutral: nothing sets `holds["bow"]`, nothing installs `take`): `CasterInput.bow_pressed` and the bow
branch of `press`; `Caster.fire` documented as the manual fire (the auto-fire exception); `ChargedSpell.seen()`;
`DuelWard.of_fighter`, `take`, `install_hooks` and the one-owner header; DuelDodge's scope header (no untouchable);
`DuelMatch` opts `round_s` / `final_test_at_s` / `max_rounds` / `foe`, `round_s()`, `final_test_at_s()`, `round_seed()`,
the drawn match in `match_ended`, the rebuild order in the header; DuelBot's header (`look`, the snapshots, the scan);
tuning `casting.fire_grace_s`, `defense.ward_beam_cost_per_s`, `defense.ward_area_cost`, `duel.max_rounds`,
`duel.replay_hz`, `bot.tiers.hold_charge` (renamed), `bot.tiers.turn_deg_s`, `bot.tiers.bow_s`,
`bot.beginner`; tools/gate.sh's lock and memory wait. Not stubbed (each package adds them): `Caster.draw_then_aim`,
`Caster.forms_allowed`, `duel.forms`, `SpellLabel.policy`, `DuelEntry`, `DuelReplay`.

## 8. Order, dependencies and the parallel branches

0. **PREREQUISITE, before any package is cut (the lead):**
   a. main merged into game/duel-core: DONE (525e703, Guy's 20 Dec decisions).
   b. tools/gate.sh: one gate at a time (flock on /tmp/ordan_gate.lock) and a free-memory wait (2500 MB, 60 s steps, up
      to 20 min) before each Godot process: DONE (this revision).
   c. Merge `origin/vfx/spell-look` (its tip 663527d, whose own gate added test_spell_look_wired; or its last green
      commit) into game/duel-core, resolving the 10 conflicts of 1.6 by keeping both sides (tuning.json: spell-look's keys
      above the `_duel_a` marker; GATE.txt: both lists, the duel markers kept; GATE.min: re-measured), then the full gate
      (<= 8 suites a run, the lock serialising) green. NOT done in this revision.
   d. Only then cut `game/duel-a` .. `game/duel-d` from that commit.
1. A, B, C and D start at once from step 0's commit. D codes its brain, eyes and hand against the stubs (pure tests
   first) and runs its gate after A merges. C runs its rounds with scripted dummies before D lands.
2. Merge order back to `game/duel-core`: B, A, C, D; the gate (<= 8 suites a run) after each.
3. Then the acceptance demo of the whole: the player against the tier-2 bot, best of three, rendered.

**Machine budget.** One Godot at a time per workflow (`free -m`, wait while "available" < 2500 MB); the gate's lock
serialises gates across worktrees. Duel tests run short rounds (<= 20 s simulated, the named bot tests 30-45 s); the
determinism check runs one short round; ladders and the beginner probe are not in the gate.

**Requests to the parallel branches** (they own the files; the duel core calls the hooks). **Fallback for every R:** if
the owning branch has not landed it when the package needs it, the package makes the minimal edit itself in a separate
commit titled "HOOK (Rn):" touching only the named function, lists it in its report, and the lead forwards it to the
owning branch.
- **R1 (spell-look, DuelSpells):** the Beam reads `ev.aim_fn` for its aim and ends when `ev.held_fn` turns false,
  draining the caster's pool per tick (ManaPool.drain); a second caster may connect its `cast` to `execute`. (A)
- **R2 (spell-look, SpellPresenter):** an orb-only hook: `SpellPresenter.orb(d, spec, tip_fn: Callable, opts {mana_frac})
  -> SpellFx` held until `fire_orb(fx)` or `drop(fx)`. Until it lands, charge_view plays the form with `charge_too` and
  `draw_only` and drops it at the fire. (A)
- **R3 (spell physics):** SolidPieces' bolt sweeps and `SpellPhysics.beam_contact` skip a fighter for whom
  `DuelDodge.passing(f)` is true (his RIDs excluded). `HitQueue.push_area`, `Knockback.on_blast`, debris and falls never
  ask. (B)
- **R4 (spell physics):** the deflect: `SpellPhysics.ward_contact` asks `DuelDeflect.armed(f, school) -> Dictionary` and
  uses the deflect law of spell_physics.md 4.4, with the ping-pong rule. (B, stretch)
- **R5 (VFX, FeelService):** a switch that turns the hitstop fully off for networked duels (today NETWORKED still freezes
  the picture). Offline needs no edit: C sets the public `feel.drive_time_scale = true` and `base_time_scale`. (C)
- **R6 (sound, through `scripts/ordan/vfx/sound_cues.gd` `schedule(cue, frame, pos, seed)`):** cues `duel_bell` (x3 at the
  round's start; C), `duel_final_bell` and the music's final-test state (C), `academy_ward_flare` (C), `palm_runes_seal`
  (C), `ward_crack_1..3` and `ward_break` (B), `dash` (B), `charge_hum_rise` in the last `hud.fuse_flash_s` (A). A missing
  file plays nothing; the names are the contract.
- **R7 (VFX):** `WardFx.crack(stage)` (B), `SealFx.palms(w)` the palm runes sealing (C), `AcademyWardFx.flare()` (C),
  `DashFx.dust(w, dir)` the dash's dust trail (B), the orb's rising hum glow (A, through R2).
- **R8 (spell physics, the Ward's one owner):** `Knockback.ward_take: Callable (f, cost, at, school) -> hp_left`; when
  valid, `SpellPhysics.ward_contact` charges through it instead of `current.ward_hp`, `warded()` stops reading `ward_hp`,
  `beam_contact` / `beam_window` treat a stream from the front of a warded fighter as a pane contact (cost
  `defense.ward_beam_cost_per_s` x window x charge factor), and `DuelSpells._area` sends a covered Burst / Nova to the pane
  (`defense.ward_area_cost` x share, no body voxels, push x `defense.ward_push`). Unset: today's behaviour (trials, lab). (B)
- **R9 (spell physics, read-only):** `SpellPhysics.in_flight() -> Array[Dictionary]` `{pos, vel, school, form,
  caster_slot, born_t, radius}` for the spells in flight; fallback: BotEyes reads `SolidPieces.current.pieces` read-only
  (4.5). (D)
- **R-B1 (inside the duel core, A for B):** while the Ward is held the wand's input draws a counter stroke: CasterInput
  gains `signal counter_released(stroke)`. Only if B reaches the deflect.

## 9. Decisions and what stays open

### 9.1 Guy's decisions (20 Dec; CLAUDE.md on main 9814e7a)

1. A charged spell whose 1.5 s run out while the Ward is held FIRES anyway (its mana is never lost); the manual fire stays
   blocked under the Ward; the spell never strikes its own caster's pane or body (4.2).
2. A time-out round with exactly equal voxels lost is a DRAW that nobody scores, no extra round; the match ends after
   `duel.max_rounds` 3 regardless (4.4).
3. The bot's tiers are the academy ranks Initiate, Student, Scholar, Magister, Archmage; a new player meets tier 2
   (Student, about half wins against a beginner) first.
4. Between rounds the courtyard is REBUILT whole (4.4's rebuild order).

### 9.2 Decided in this plan (*impl*, reversible)

- Non-duel forms (raise, imbue, mark, tether, orbit) crumble in the duel with a caption (5A.6); Nova plays.
- The school ban and crouch are out of this stage (5C.6).
- A press in the bow phase is the bow (no new key).
- The fire grace `casting.fire_grace_s` 0.25 s; the Ward's beam and area costs.

### 9.3 Future contract change (networked duels; not this stage)

CONTRACT (to ask the lead when networking starts): `NetMsg.FIRE {t, hand, aim, client_time}` (CAST carries the aim at the
release today), `ROUND.phase` gains "match_over", `ROUND.winner` -1 for a draw. No contract file changes now.

---

## 10. Gate summary per package

| Package | Suites (GATE.txt, between its markers) | Pure |
| --- | --- | --- |
| A | test_duel_charge, test_duel_aim, test_duel_controller | tests/casting/test_charge_rules.gd |
| B | test_duel_ward, test_duel_dodge, test_duel_injuries (test_duel_deflect if built) | - |
| C | test_duel_round, test_duel_match, test_duel_hud | tests/data/test_loc (green) |
| D | test_duel_bot | tests/casting/test_bot_brain.gd |

## 11. The critic's findings and where each is answered

| # | Finding | Answer |
| --- | --- | --- |
| 1 | spell-look must be merged first; 10 conflicts; main one commit ahead | 8 step 0 (a, b done; c before any cut); 1.6 lists the 10 |
| 2 | Ward only covers Bolts; durability in two places | 4.3 one owner, `DuelWard.take` / `install_hooks` stubs; R8; B's Beam / front Burst / back-side tests |
| 3 | dodge pass-through scope; untouchable | 4.3, R3 narrowed, untouchable dropped; Bolt passes / Burst hits tests |
| 4 | match end with draws | 4.4, `duel.max_rounds` 3, `match_ended(-1)`; "Draw" and three time verdicts in 5C.5; tests in C |
| 5 | fire click input semantics | 4.1 state table, `casting.fire_grace_s`; one test per row |
| 6 | Guy's 20 Dec decisions missing | 9.1; 4.2 auto-fire bypasses the Ward, no self-hit, 90/180 deg tests |
| 7 | offline hitstop does not stop bodies | 4.4: FeelService owns time_scale, `drive_time_scale` true offline, slow motion via `base_time_scale`; R5 |
| 8 | shared machine | 8 step 0b (gate.sh lock + memory wait, done); `opts.round_s` / `final_test_at_s` stubs; one short determinism round |
| 9 | bot tests weak; reading rules; beginner; turn rate; stroke time; pen_to vs look | 4.5 snapshots, `ChargedSpell.seen()`, source scan; 5D tests; `bot.beginner`, `turn_deg_s`, stroke floor; `look` |
| 10 | eyes for spells in flight | R9 `SpellPhysics.in_flight()` with the read-only fallback |
| 11 | statics across rebuilds | 1.8 audit; 4.4 free, wait a frame, build; `install_hooks` each round; `round_seed`; C's test |
| 12 | ownership holes | 1.9 + B's narrow fighter.gd hook; main.gd one line + DuelEntry; i18n one block; `draw_then_aim` flag keeps the trials; `SpellLabel.policy` in spell_label.gd |
| 13 | charge interactions | 4.2: power at the release, momentum and airborne angle at the fire; tests; rhythm note |
| 14 | world and sound events | R6, R7 with named hooks and callers; Orbit off deferred |
| 15 | dead time between rounds | 4.4: 6 s, no playback (Guy, 30 Dec) |
| 16 | ban and bow | ban out of stage (5C.6); bow press, `bot.tiers.bow_s`, test |
| 17 | non-MVP forms; ghost invalid states | 5A.6 crumble ruleset with `duel.forms`; 5A.5 third wall and rune ghosts |
| 18 | LOW items | 9.3 future CONTRACT; crouch out (5C.6); ping-pong (5B.5, R4); `hold_charge`; 4.2 glow and orb |
