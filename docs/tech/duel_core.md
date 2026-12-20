# The duel core: the first playable duel against a bot (audit and build plan)

Branch `game/duel-core` (cut from `integration/2026-12-19-a` + main). Goal (Guy, 20 Dec: "run stage 2 in parallel"): an
offline duel in the courtyard, player against a bot, best of three, with draw-then-aim, the combat systems, a round
controller, the minimal HUD and a bot that draws its own strokes. DESIGN.md is the source of truth; every number below is
quoted from it (section names in quotes) or marked *impl* (chosen here, in data/tuning.json with `impl: true`).

Four packages run in parallel: **A** draw-then-aim and the caster flow, **B** combat systems, **C** round controller and
the minimal HUD, **D** the bot. No two packages edit the same file (section 6); the files several packages must touch got
an interface stub in the same commit as this document (section 7).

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
  `ROUND {t, phase: "bow"|"fight"|"final_test"|"over", round, score, winner, reason}`. No contract change is needed.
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
- `vfx/spell-look` (18 commits ahead, not merged: it conflicts here in 9 files: docs/tech/knockback.md,
  scripts/creatures/creature_spells.gd, scripts/ordan/courtyard.gd, scripts/spells/{hit_queue,knockback,solid_pieces,spell_hits}.gd,
  tests/GATE.min, tests/GATE.txt) adds `scripts/spells/duel_spells.gd`: `DuelSpells.attach(court)` connects the PLAYER's
  `casting.cast` to `execute(ev: CastEvent)`, which plays every form as its physical spell through `SpellPresenter`
  (`play(d, form, opts)`, `opts_of(spec, from, to, extra)`, `charge_too`, `drop(fx)`; SpellFx already has a charged orb
  with `hold_frames` capped at `vfx.orb.auto_fire_s` 1.5). The duel core feeds `execute`; it never rebuilds the look.

### 1.7 Bots

- **No Ordan bot exists.** `scripts/fighter/bot.gd` is Wrecksmith's melee brain (swing marks), unusable.
- The drawing tool exists: `scripts/casting/recognizer/stroke_synth.gd` 1-37 (`StrokeSynth.draw(spec)`: symbols, ending,
  size, speed, dots, charge_s, beam_hold_s, noise 0..2, arc, hand, events, hz; seeded). `tests/test_ordan_casting.gd` 56-82
  shows a StrokeSynth stroke played through the real input sample by sample.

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
  its time runs on; no firing while the Ward is up; a severed wand arm makes it fizzle; a broken arm shakes the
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
  cancels the stroke at no mana cost.
- Ward (the empty hand's button): a pane in front of the camera covering head, chest and arms from the front; durability
  100; a plain Bolt costs 25-40; a great charged spell breaks it at once; while held no mana refill, walk 70%, the push
  through it is half; broken: the hand recoils, no Ward for 2.5 s; refills 20/s when not held; while held the mouse draws
  only counter-glyphs; to attack, release it; a hit on the arm from behind or the side passes it.
- Deflect: a counter-glyph finished within 0.7 s before the hit returns the spell toward the camera at 70% and refunds 50%.
- Jump (Space): in the air no dash and no Ward; a Bolt in the air throws you 1.5x.
- The final test after 60 s: "ה-Ward כבה וחידוש המאנה מוכפל" (also orbits off).

**Round controller** ("מצבים", "לולאות המשחק", "בדיקת חורים"):
- Duel: best of three rounds of 90 s ("במשחק: שני סיבובים"); the final test at 60 s.
- Round won by: the foe falls (dies: decap, bisect, brain, heart, bleed...), both his hands cut off, or fewer voxels lost
  when the time runs out. "בלי זריקה אל מחוץ לזירה (הזירה סגורה במחסום האקדמיה)": no ring-out in the courtyard;
  "זריקה מהמפה" counts in the deathmatch: the controller supports it for maps with drops.
- Between rounds 10 s with the decisive spell replayed from the loser's view; "בסיבוב הבא הגוף חוזר שלם".
- The bow: `duel.bow_timeout_s` 3 ("אישיות: קידה").
- Hitstop 40-60 ms offline; networked duels have NO hitstop (Guy, 18 Dec; bible 10.3).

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

1. A charged state between the release and the spell leaving the wand (Caster), the fire click, the 1.5 s auto-fire,
   aim re-taken at the fire, the Beam's hold-and-follow, the glyph shrinking into the tip, the orb shown through the VFX,
   the form reticle and fuse ring, charged rules (walk, no refill, no Echo, Ward blocks fire, arm loss fizzles).
2. A virtual controller on CasterInput so a bot presses the same buttons as a player (stub committed now).
3. The duel Ward (input, durability, broken, regen, seal, coverage hook, pane look through WardFx), the dash, the jump,
   the deflect, the two missing injuries (medium arm cut, leg limp) and "down for good" after a leg is off.
4. A round controller: phases, timer, final test, time win by voxels, ring-out, draws, best of three, reset by rebuilding
   the courtyard, the round-end beat, the match end, seeds per round, hitstop mode.
5. HUD v2 and its 16-language strings.
6. The bot: perception with human delays, a decision brain per tier, a hand that draws StrokeSynth strokes through the
   input, aiming with error and lead, Ward and dash use.
7. The duel's executor (DuelSpells) on this branch: it comes with `vfx/spell-look` (section 8, step 0).

---

## 4. The interfaces between the packages

All names below exist after this commit (stubs) unless marked *(A builds)* etc. A package may call another package's
public API only through these names; it never reaches into another package's private state.

### 4.1 CasterInput: the virtual controller (file owned by A; stub committed)

```
static func attach(w: Wizard, c: MagisterCam, human_ := true) -> CasterInput   # human_ false: a bot (no mouse, no capture, physics clock)
var human: bool
var walk_mods: Dictionary      # name -> factor on his walk, multiplied: A "charged" 0.7, B "ward" 0.7, B "limp" 0.85, C "bow" 0.0
var holds: Dictionary          # name -> true: no stroke begins, nothing fires: C "bow", C "round_over"
var move_axis: Vector2         # the bot's WASD (x right, y forward)
signal ward_button(down: bool) # the EMPTY hand's button (B)
signal dodge_pressed(dir: Vector3)   # Shift, the dash direction in the world, flat (zero: backwards) (B)
signal jump_pressed()          # Space (B)
func press(h: int)             # a hand's button down: the wand hand draws (A: fires a charged spell / taps an Echo); the empty hand: ward_button(true)
func unpress(h: int)           # its button up
func look(rel: Vector2)        # mouse motion: the camera turns, or the pen moves while drawing
func dodge() / jump()          # Shift / Space
func pen_to(p: Vector2) / cancel(reason) / swap_hand()   # existing
```
A rewires `_input` so the mouse and keys go through `press / unpress / look / dodge / jump`: one path for player and bot.

### 4.2 Caster and the charged spell (files owned by A; stubs committed)

```
signal cast(ev: CastEvent)                      # UNCHANGED meaning: the spell LEAVES THE WAND (DuelSpells.execute, CreatureDirector._cast, tests)
signal charged(ev: CastEvent)                   # a fired form was released and paid: the orb is at the tip (ev.charged_at)
signal charge_ended(ev: CastEvent, how: String) # "fired" | "auto" | "fizzled" | "dropped"
var charge: ChargedSpell                        # null when none; ChargedSpell {ev, hand, form, school, t0, view; left_s(now), frac_left(now)}
var preview: Dictionary                         # while drawing: {school, cost, debt, perfect} (C's quill)
const FREE_CANCEL := ["wand_lost", "held", "dodge", "round"]   # cancels with no price (B's dash cancels with "dodge")
static func is_fired_form(form) -> bool         # casting.fired_forms
func fire(at := {}) -> bool                     # (A builds) false when nothing is charged, DuelWard.held(w), or a hold is set
func drop_charge(how: String)                   # (A builds) C calls drop_charge("dropped") at the round's end
```
CastEvent new fields (A fills): `press_point`, `charged_at`, `fired_at`, `auto_fired`, `aim_fn: () -> Vector3` (the
point under the crosshair now), `held_fn: () -> bool` (the fire button still held). For a fired form `lock_point`,
`lock_normal`, `tip` and `aim_dir` are taken AT THE FIRE.

ManaPool (file owned by B): `var charged: bool` (stub committed: no refill while true). A sets it while a charge waits.

### 4.3 Combat systems (files owned by B; stubs committed for DuelWard, DuelDodge)

```
DuelWard.attach(w, ci, pool) -> DuelWard        # C attaches one per duellist (never in the trials)
DuelWard.of(w) -> DuelWard ; DuelWard.held(w) -> bool          # A: no stroke, no fire while held
ward.state() -> {up, hp, max, broken_left_s, sealed}            # C's Ward arc
ward.seal(on)                                                   # C at the final test
signals raised / lowered / struck(w, at, cost, hp_left) / broken
DuelDodge.attach(w, ci) ; DuelDodge.passing(f: Fighter) -> bool  # the spell paths skip a fighter that is passing (R3)
dodge.state() -> {charges, max, refill: [0..1]}                 # C's dash diamonds
signal dodged(w, dir)
CastBody.walk_k(w) -> float      # (B builds) the limp (injury.leg_cut_walk while a medium leg cut is open); B writes ci.walk_mods["limp"]
CastBody.injury_tremor(w, side)  # existing; B adds the medium arm cut; A shakes the charged reticle by it
Wizard.jump()                    # (B builds) one jump on the next step (Fighter input "jump"); B owns wizard.gd
```
B installs `Knockback.ward_check` / `Knockback.rune_ward_check` (knockback.gd 44-51) and keeps
`SpellPhysics.current.ward_hp[fighter]` in step with `DuelWard.hp` once `vfx/spell-look` is merged (read its `ward_log`
for the hits, drive `WardFx.hit/step` from it). Interim dodge pass-through: B sets `Fighter.untouchable` for the frames
(apply_hit and HitChips honour it) until R3 lands.

### 4.4 Round controller and HUD (files owned by C; stub committed for DuelMatch)

```
DuelMatch.start(parent, {mode: "bot", bot_tier: 1..5, seed: int, headless: bool, rounds_to_win: int}) -> DuelMatch
DuelMatch.current ; phase ("bow" | "fight" | "final_test" | "over" | "match_over") ; round_i ; score [a, b] ; clock ; court
signal phase_changed(phase, round_i)
signal round_ended({round, winner_slot (-1 draw), loser_slot, cause, time_s, voxels_lost: [a, b], score: [a, b]})
signal match_ended(winner_slot, score)
final_test() -> bool ; time_left() -> float ; round_msg() -> NetMsg.ROUND dict
RoundRules (C): wizard_out(w, cause) / round_over(winner_slot, loser_slot, cause) ; causes: the Fighter.died causes, "hands", "ring_out", "time", "draw"
RoundRules.voxels_lost(w) -> int   # (C builds) every body voxel he lost this round, a severed or missing part counted whole
```
Each round: C builds a fresh Courtyard (`build`, `spawn_duelists`, `play` for the player's slot 0), attaches
`DuelSpells.attach(court)` (spell-look), `DuelWard` and `DuelDodge` for both, and `DuelBot.attach(court, wizards[1], tier,
hash([seed, round_i]))` (D), connecting the bot's `caster.cast` to `DuelSpells.current.execute`. Bow: `holds["bow"]` and
`walk_mods["bow"] = 0` on both inputs for `duel.bow_timeout_s`. Final test at `duel.final_test_at_s`: both pools
`final_test = true`, `DuelWard.seal(true)`. Round end: `holds["round_over"]`, `caster.drop_charge("dropped")`, cancel
strokes with "round", the beat (`duel.round_end_slowmo_*`, offline only), `duel.between_rounds_s`, then the next round or
`match_ended` + `duel.match_end_s`. Hitstop: `SpellPresenter.director(court).feel.mode = FeelService.Mode.OFFLINE` for the
bot duel (networked: R5).

HUD v2 (C) reads only: `Caster.pool`, `Caster.preview`, `Caster.charge` (none: the fuse is A's reticle), `DuelWard.state()`,
`DuelDodge.state()`, `DuelMatch` (phase, clock, score), `Fighter.hit_taken` (the crescent). It writes nothing.

### 4.5 The bot (files owned by D; stub committed for DuelBot)

```
DuelBot.attach(court, w, tier, seed) -> DuelBot   # its own MagisterCam.attach(w, false) and CasterInput.attach(w, cam, false), Caster.attach(ci)
signal acted(entry) ; var history: Array          # the deterministic log of every decision ({t, what, ...})
```
What the bot may read (the "eyes", everything delayed by its tier's `reaction_s`, never below `bot.read_floor_s` after the
thing became visible): the foe's position and velocity; the foe's trace part colours (`WandTrace.part_color`, which are
set only once `casting.color_confidence` is reached: the moment a player sees the school), and its final shape after the
release (read right with `read_p`); the foe's charged orb (its school colour, the wand's direction: `Caster.charge.school`
and `wizard.tip()`); spells in flight as bodies in the world (positions and velocities); its own pool, Ward, dash and body.
What it may NOT read: the foe's `Stroke` samples, `RecognitionResult`, `SpellSpec` before it is visible, or any future
state. It acts only through the virtual controller (4.1). Package D's gate checks both rules.

---

## 5. The packages

### Package A: draw-then-aim and the caster flow

**Owns:** `scripts/ordan/caster.gd`, `caster_input.gd`, `cast_event.gd`, `magister_cam.gd`, `rune_crosshair.gd`,
`wand_trace.gd`, `wand_conduct.gd`, `scripts/duel/charged_spell.gd`, new `scripts/duel/charge_view.gd`, tests
`tests/test_duel_charge.gd`, `tests/test_duel_aim.gd`, `tests/test_duel_controller.gd`, `tests/casting/test_charge_rules.gd`.

**Builds:**
1. CasterInput: route the mouse and keys through the virtual controller; while charged the mouse turns the camera (not
   frozen), the wand's button fires (press) and, for a Beam, its hold is `held_fn`; a tap with no charge stays an Echo;
   `walk_mods["charged"] = casting.walk_speed_while_charged`; Shift / Space emit `dodge_pressed` / `jump_pressed`; the empty
   hand's button emits `ward_button`. A stroke may not begin while `DuelWard.held(w)` (except B's counter mode, R-B1).
2. Caster: at the release of a fired form pay (as today), make `charge`, emit `charged`, set `pool.charged`; keep the
   trace for the shrink; at `fire()` or after `casting.charge_max_s` (on the Caster's physics clock) re-take tip / lock /
   aim from `cam.aim_hit()` and `wizard.tip()`, set `fired_at` / `auto_fired`, emit `cast` and `charge_ended`. Instant forms
   (`casting.instant_forms`) leave at the release as today. Fizzle when the charge's hand is no longer there
   (`CastBody.hand_there`) or the wand left it. `drop_charge`. No Echo from the charged hand. Fill `preview` on each live read.
3. Beam: `aim_fn` = the crosshair point limited to `aim.beam_follow_deg_s` of turn per second from the last aim;
   `held_fn` = the button; an auto-fired Beam streams `aim.autofire_beam_s`.
4. The look, through the VFX only: the glyph shrinks into the tip (`WandTrace`, A's file); the orb is shown by
   `charge_view.gd` asking `SpellPresenter` (R2); the wand arm follows the crosshair (`wizard.aim_point` each step).
5. RuneCrosshair: the form reticle (dot+ticks, open ring, bar, small circle, up-chevron) morphing over
   `hud.reticle_morph_s`, the fuse ring (`hud.fuse_ticks` 12, `hud.fuse_r_px`, last `hud.fuse_flash_s` white) in the school
   colour, the world ghost (wall footprint, rune ground circle, arc trajectory) at `hud.ghost_alpha` on the caster's layer
   (MagisterCam.caster_layer); a broken wand arm shakes the reticle by `CastBody.injury_tremor`.

**Tuning (seeded, block `_duel_a`):** `casting.charge_max_s` 1.5, `casting.fired_forms`, `casting.instant_forms`,
`casting.walk_speed_while_charged` 0.7, `aim.beam_follow_deg_s` 120, `aim.autofire_beam_s` 0.6 *impl*,
`hud.reticle_morph_s`, `hud.fuse_ticks`, `hud.fuse_r_px`, `hud.fuse_flash_s`, `hud.ghost_alpha` *impl*.

**Gate tests:** `test_duel_charge` (each fired MVP form charges and each instant one leaves at the release, by drawing;
mana paid at the release and not at the fire; no refill while charged; walk x0.7; auto-fire at exactly
`casting.charge_max_s` on the physics clock to the crosshair point then; the click fires earlier; no Echo while charged,
a tap without a charge is an Echo; a dash keeps the charge; the wand hand cut off fizzles it; `DuelWard.held` blocks the
fire; the same strokes give the same CastEvents), `test_duel_aim` (the camera turns freely after the release; the fire
point is the crosshair hit at the fire, not at the press; an arc is decided at the draw; Beam `aim_fn` turns no faster than
120 deg/s and ends when `held_fn` goes false; the reticle's form per state), `test_duel_controller` (a stroke pressed and
drawn through `press/look/unpress` gives the same CastEvent as through the mouse; a `human = false` input ignores real
mouse events). Pure: `tests/casting/test_charge_rules.gd` (ChargedSpell timing, the form lists cover endings.json).
Must stay green: test_ordan_casting, test_ordan_mana, test_ordan_phase2_fixes, test_ordan_conducting, test_ordan_magister,
the trial suites (the trials share Caster: a Bolt there now waits for the click or 1.5 s).

**Acceptance demo:** a 1600x900 clip from the player's camera: a fire Bolt drawn, the glyph shrinking into the tip, the
orb humming, the camera turning freely to a walking dummy, the click, the hit; then a Bolt left to auto-fire at 1.5 s;
a Burst leaving at the release; a Wall's footprint ghost turning with the view; a Rune's ground circle; a Beam held and
swept across a column.

### Package B: combat systems

**Owns:** `scripts/duel/duel_ward.gd`, `scripts/duel/duel_dodge.gd`, new `scripts/duel/duel_deflect.gd`,
`scripts/ordan/cast_body.gd`, `scripts/ordan/wizard.gd`, `scripts/casting/grammar/mana_pool.gd`, and, after the
spell-look merge, the one-line dodge guard in `scripts/spells/spell_hits.gd` (if R3 is not taken by spell-look); tests
`tests/test_duel_ward.gd`, `tests/test_duel_dodge.gd`, `tests/test_duel_injuries.gd`, `tests/test_duel_deflect.gd`.

**Builds:**
1. DuelWard: up on `ward_button(true)` (not while drawing with that hand, not broken, not sealed, not airborne); faces the
   camera; covers what comes within `defense.ward_cover_deg` of its facing (a hit on the arm from behind or the side
   passes); durability from SpellPhysics' cost (25-40 a plain Bolt, a charge^2 x that a charged one) or, before the merge,
   `defense.ward_bolt_damage`; broken: recoil, `defense.ward_broken_s`; regen `defense.ward_regen_per_s` when lowered;
   `pool.ward_up`; `walk_mods["ward"] = defense.ward_walk`; sets `Knockback.ward_check` / `rune_ward_check`
   (`rune.ward_pitch_deg`); `seal()`; the pane drawn by `WardFx` (calls only its public `hit/step`, never edits it).
2. DuelDodge: `defense.dodge_m` in `defense.dodge_s` along `dodge_pressed`'s dir (an impulse program on the trunk, never a
   teleport), `defense.dodge_iframes_s` of `passing`, charges and recharge, a stroke cancelled with "dodge", not in the
   air, not under ice's root (`RuneTrap.takes(f).has("dodge")`).
3. Jump: `Wizard.jump()` from `jump_pressed` (Fighter's own jump); no Ward and no dash in the air.
4. Injuries: a medium cut on the casting arm (`injury.medium_cut_min`) shakes like a cracked bone until it clots; a medium
   leg cut limps at `injury.leg_cut_walk` until it clots; a severed leg leaves him down for the round, still casting.
5. Deflect (the last item; may slip to the next stage): while the Ward is held A's input draws counter strokes (R-B1);
   DuelDeflect reads them with the Recognizer and arms `defense.counter_window_s`; the return through SpellPhysics' deflect
   law (R4) at `defense.deflect_power`, refund `defense.deflect_mana_refund`.
6. Verify (tests, no new code expected) the mana, focus, failure, stance and cancel rules already built (section 1.1).

**Tuning (seeded, block `_duel_b`):** `injury.leg_cut_walk` 0.85, `injury.medium_cut_min` *impl*, `defense.dodge_s` *impl*,
`defense.ward_cover_deg` *impl*; existing `defense.*`, `focus.*`, `mana.*`, `injury.*`.

**Gate tests:** `test_duel_ward` (100; a medium Bolt costs 25-40; a great charged spell breaks it at once; 2.5 s broken;
20/s regen when lowered; no mana refill and walk 0.7 while held; the push through it is half; a shot from behind lands;
sealed in the final test; no stroke while held), `test_duel_dodge` (3 m +- tolerance; 0.3 s pass-through; 2 charges, 3 s
each; cancels a stroke at no mana; keeps a charged spell; not in the air; not under ice's root), `test_duel_injuries`
(each row of the injury table above, through real blows on a real body), `test_duel_deflect` (stretch). test_ordan_mana and
test_ordan_knockback stay green.

**Acceptance demo:** a clip: the Ward raised takes a Bolt (cracks), a charged great Bolt shatters it, 2.5 s without it; a
dash through a Bolt; a broken arm's line shaking; a limp; the final test sealing both Wards.

### Package C: round controller and minimal HUD

**Owns:** `scripts/duel/duel_match.gd`, `scripts/ordan/round_rules.gd`, `scripts/ordan/ordan_hud.gd`,
`scripts/ordan/spell_label.gd`, `scripts/ordan/courtyard.gd` (a small `reset`-free API only: C rebuilds, see 4.4),
`scripts/main.gd` (the entry `-- --duel-bot [tier] [seed]`), `i18n/catalog.json` and the 16 `i18n/<code>.json`, tests
`tests/test_duel_round.gd`, `tests/test_duel_match.gd`, `tests/test_duel_hud.gd`, and the HUD probe `tests/duel_hud_probe.gd`.

**Builds:**
1. DuelMatch per 4.4: bow (3 s, bells, 3-2-1), fight, final test at 60 s, over (the cause, the beat), between rounds 10 s
   (the replay itself is a later item: the kill cam; until then the decisive moment's camera holds), best of three, match
   end, seeds `hash([seed, round_i])`, hitstop mode, `round_msg()`.
2. RoundRules: every Fighter.died cause, "hands", "ring_out" (`duel.ring_out_below_m`), "time" by `voxels_lost` with
   `duel.time_tie_voxels`, simultaneous outs = "draw"; one path (Courtyard.lose kept as a thin compatibility caller).
3. HUD v2 (hud_hub.md B11 step 1): no focus bar; the quill with cost preview (from `Caster.preview`) and debt hatch; the Ward
   arc; the dash diamonds; the dial (ring over 90 s, final-test notch, pips, opacity, numerals in the last 10 s, round-start
   scale); the damage crescent; captions instead of world labels in the duel (SpellLabel policy: discoveries, mixtures,
   backfires, the first `hud.name_teach_casts`; trials and the academy keep world names); Victory / Defeat; the foe's name at
   the bow. The form reticle and fuse are A's.
4. Strings: "Victory", "Defeat", "Round", "Final test: Wards are sealed, mana flows twice as fast.", the bot tier names
   (D lists them in 4.5's data), in en + the 15 others; test_loc green.
5. Rounds rebuild the Courtyard (everything breaks, so a fresh map is the honest reset); bodies whole, mana and focus full.

**Tuning (seeded, block `_duel_c`):** `duel.between_rounds_s` 10, `duel.round_end_slowmo_s` / `_scale`, `duel.match_end_s`,
`duel.ring_out_below_m`, `duel.time_tie_voxels`, `duel.final_test_caption_matches`, `hud.low_mana`, `hud.quill_px`,
`hud.self_margin_px`, `hud.ward_arc_r_px`, `hud.dash_px`, `hud.dial_*`, `hud.calm_max`, `hud.centre_box`,
`hud.name_teach_casts`, `hud.caption_s`, `hud.dmg_offview_deg`, `hud.dmg_crescent_s`, `hud.fade_s`, `hud.foe_name_s`;
existing `duel.round_s` 90, `duel.final_test_at_s` 60, `duel.final_test_mana_regen` 2, `duel.bow_timeout_s` 3,
`duel.rounds_to_win` 2.

**Gate tests:** `test_duel_round` (each cause ends the round with the right winner and cause: decap, bisect, brain or
heart, bleed, hands, ring_out on a test floor with a drop, time by voxels, a tie draws; simultaneous = draw), `test_duel_match`
(bow locks casting and walking 3 s; the final test at 60 s doubles the refill and seals the Wards; best of three ends at 2;
the next round's bodies whole and pools full; the same seed gives the same round log; offline hitstop mode, networked none;
no charged spell or stroke survives a round end), `test_duel_hud` (calm budget <= 3 visible; nothing in the centre box but the
reticle; no focus bar; quill shows only when not full / drawing / low; Ward arc and dash diamonds states; dial opacity and
numerals timing; fade timing; no string clipped in 16 languages). Pure: tests/data/test_loc stays green.

**Acceptance demo:** a full best-of-three against a scripted dummy (then the bot once D lands), rendered from the player's
camera: bow, dial, a won round, the final test at 60 s (Wards sealed), a time-out round decided by voxels, the round-end beat,
Victory; and the match log.

### Package D: the bot

**Owns:** `scripts/duel/bot/` (`duel_bot.gd`, new `bot_eyes.gd`, `bot_brain.gd`, `bot_hand.gd`, `bot_aim.gd`), tests
`tests/casting/test_bot_brain.gd` (pure), `tests/test_duel_bot.gd`, probe `tests/duel_bot_ladder.gd` (not in the gate).

**Builds:**
1. DuelBot: its own MagisterCam (not current: draws no crosshair) and CasterInput (`human = false`) and Caster on its
   wizard; its Caster's `cast` connected to `DuelSpells.current.execute`.
2. BotEyes: perception per 4.5 with the tier's `reaction_s` and `bot.read_floor_s`; seeded.
3. BotBrain (pure, seeded): attack / defend / move each think tick from what the eyes give: choose school, form, size,
   charge, chains by tier repertoire (`bot.tiers`: schools, forms, chains, charge, echo); answer incoming spells with the
   Ward (`ward_p`) or a dash (`dodge_p`) or cover; keep range; feints (`feint_p`: start and cancel); aim at the wand arm
   (`aim_arms`) when the foe's arm is broken.
4. BotHand: `StrokeSynth.draw` with the tier's `noise` and `speed_k` (screen = the viewport), then `press`, every sample
   through `look` (pen motion) at its time on the physics clock, `unpress`; then, charged, aim and `press` to fire.
5. BotAim: turn its camera toward the target point (lead by `lead_k` x velocity x flight time) with Gaussian error
   `aim_error_deg`, the turn rate limited like a hand (no snap), then fire.
6. Tier names for the HUD and the hub (D lists them; C translates): Initiate, Student, Scholar, Magister, Archmage (the
   academy's ranks, DESIGN "דירוג").

**Tuning (seeded, block `_duel_d`):** `bot.levels` 5, `bot.default_tier` 2 *impl*, `bot.beginner_winrate` 0.5,
`bot.read_floor_s` 0.2 *impl*, `bot.tiers` *impl* (reaction_s, aim_error_deg, lead_k, noise, speed_k, think_s, read_p,
ward_p, dodge_p, feint_p, schools, forms, chains, charge, echo, aim_arms per tier).

**Gate tests:** `test_duel_bot` (every bot SpellSpec comes from `Recognizer.recognize` of a stroke it drew through
CasterInput: re-reading each CastEvent's stroke gives the same spec, and the count of casts equals the count of released
strokes; no bot action on a foe's cast before that cast became visible + `bot.read_floor_s`; at tier >= 3 it raises the Ward
or dashes against an incoming Bolt within its reaction; a bot-vs-bot round in the courtyard ends by a legal cause within
`duel.round_s`; the same seed gives the same `history`). Pure: `test_bot_brain` (the tier table's monotony: faster, more
accurate, wider repertoire up the tiers; reaction never under the floor; aim error distribution seeded and within its s.d.).
Probe (not gated, heavy): `duel_bot_ladder` runs N seeded bot-vs-bot rounds per adjacent tier pair: the higher tier wins more.

**Acceptance demo:** the player's camera against the tier-2 bot for a round (the bot's glyphs readable in the world, its
orb, its Ward and a dash), plus the ladder probe's table, plus the headless bot-vs-bot match log.

---

## 6. File ownership (no two packages edit the same file)

| File | Owner |
| --- | --- |
| scripts/ordan/caster.gd, caster_input.gd, cast_event.gd, magister_cam.gd, rune_crosshair.gd, wand_trace.gd, wand_conduct.gd; scripts/duel/charged_spell.gd, charge_view.gd | A |
| scripts/duel/duel_ward.gd, duel_dodge.gd, duel_deflect.gd; scripts/ordan/cast_body.gd, wizard.gd; scripts/casting/grammar/mana_pool.gd; (post-merge guard) scripts/spells/spell_hits.gd | B |
| scripts/duel/duel_match.gd; scripts/ordan/round_rules.gd, ordan_hud.gd, spell_label.gd, courtyard.gd; scripts/main.gd; i18n/* | C |
| scripts/duel/bot/* | D |
| data/tuning.json | shared: each package adds keys ONLY directly under its own marker (`_duel_a` .. `_duel_d`), never edits another's |
| tests/GATE.txt | shared: each package adds suites ONLY between its two marker comments |
| tests/GATE.min | nobody: the lead sets it from the measured ok count at the integration |
| scripts/contracts/* | nobody (a change needs the lead's OK and a separate "CONTRACT:" commit; none is planned) |
| scripts/ordan/vfx/*, scripts/spells/duel_spells.gd, spell_physics.gd, solid_pieces.gd, data/vfx*.json | not ours: requests R1-R5 |
| scripts/creatures/*, scripts/ordan/hub/* | not ours (the trials keep their own Ward; the hub's duel entry waits for ui/title-and-maker) |

Each package works on its own branch cut from `game/duel-core` after this commit: `game/duel-a`, `game/duel-b`,
`game/duel-c`, `game/duel-d`; the lead merges them back in the order of section 8.

## 7. The stubs committed with this plan

Behaviour-neutral (the existing suites see no change): CasterInput's virtual controller, `human`, `walk_mods`, `holds`,
`move_axis`, the three signals (4.1); Caster's `charged` / `charge_ended`, `charge`, `preview`, `FREE_CANCEL` (adds "dodge"
and "round", which nothing sends yet), `is_fired_form`, `fire` (returns false), `drop_charge` (4.2); CastEvent's seven
fields; `ManaPool.charged`; `ChargedSpell`; `DuelWard`; `DuelDodge`; `DuelMatch`; `DuelBot`; the tuning blocks; the
GATE.txt markers.

## 8. Order, dependencies and the parallel branches

0. **The lead merges `vfx/spell-look` into `game/duel-core`** once it is promoted (or at its last green commit), resolving
   the 9 conflicts by both sides; A's step 2 cannot feed a physical spell before it. Until then A tests `cast` with the
   placeholder, as the phase-2 tests do.
1. A, B, C and D start at once from this commit. D codes its brain, eyes and hand against the stubs (pure tests first) and
   runs its gate after A merges. C runs its rounds with scripted dummies before D lands.
2. Merge order back to `game/duel-core`: B (fewest touch points), A, C, D; the full gate (<= 8 suites a run) after each.
3. Then the acceptance demo of the whole: the player against the tier-2 bot, best of three, rendered.

**Requests to the parallel branches** (they own the files; the duel core calls the hooks):
- **R1 (vfx/spell-look, DuelSpells):** the Beam reads `ev.aim_fn` for its aim and ends when `ev.held_fn` turns false,
  draining the caster's pool per tick (ManaPool.drain); a second caster may connect its `cast` to `execute` (it already can).
- **R2 (vfx/spell-look, SpellPresenter):** an orb-only hook: `SpellPresenter.orb(d, spec, tip_fn: Callable) -> SpellFx`
  (gather + orb + hum held until `fire_orb(fx)` or `SpellPresenter.drop(fx)`), so A's `charge_view.gd` shows the charged
  orb and then hands over to `DuelSpells.execute` at the fire. Until it lands, charge_view plays the form with `charge_too`
  and `draw_only` and drops it at the fire.
- **R3 (spell physics owner):** the body sweeps (SolidPieces, EnergyBody, beam contact, area rays) skip a fighter for
  whom `DuelDodge.passing(f)` is true (the stub exists now).
- **R4 (spell physics owner):** the deflect: `SpellPhysics.ward_contact` asks `DuelDeflect.armed(f, school) -> Dictionary`
  ({aim: Vector3} or {}) and uses the deflect law of spell_physics.md 4.4.
- **R5 (VFX, FeelService):** a switch that turns the hitstop fully off for networked duels (Guy 18 Dec: none at all; today
  NETWORKED still freezes the picture).
- **R-B1 (inside the duel core, A for B):** while the Ward is held the wand's input draws a counter stroke: CasterInput
  gains `signal counter_released(stroke)` (A adds it; B listens). Only if B reaches the deflect.

## 9. Open questions for Guy

1. A charged spell when its 1.5 s run out while the Ward is held: fire anyway (the plan: it fires, the mana is never lost)
   or fizzle?
2. A time-out round with exactly equal voxels lost: a draw that nobody scores (the plan) or a fourth round?
3. The bot's tier names (the academy's ranks: Initiate, Student, Scholar, Magister, Archmage) and which tier a new player
   meets first (the plan: tier 2, aiming at "wins about half against a beginner").
4. Rounds rebuild the whole courtyard (the plan: the honest reset, since everything breaks); or keep the rubble between
   rounds as part of the match?
