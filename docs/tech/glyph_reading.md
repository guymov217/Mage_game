# Glyph reading: sloppy strokes never become a different spell, and every cast is named

Design for Guy's playtest report of 23 December 2026:

> "I suspect there are inaccuracies when a player casts spells, ones that make other similar spells happen. For example
> RAY and BOLT keep getting mixed up because a player does not draw them perfectly. Also the attack that was cast is not
> always written."

This page covers both halves: (A) reading strokes so imperfect drawing gives the intended spell or an honest, named
weaker one, and (B) naming every cast. The lobby-guidance part of the report is a separate track and is not covered here.
The measurements come from the probe committed in 42347a78 (`tests/casting/human_hand.gd`,
`tests/casting/glyph_confusion_probe.gd`). Section 9 says what is built, what was changed on the way and why; where it
and the sections above disagree, section 9 is what the code does.

The rules this design keeps: DESIGN "כשל הטלה" (failure is part of the fun; confidence bands clean / mixture /
crumble / backfire), DESIGN "סיכונים" (a crooked drawing never produces nothing), draw-then-aim, Guy's read decision (the
foe reads the drawn glyph at 15% of the screen height), docs/style/hud_hub.md A5 and A8 (spell names, caption size), no
Hebrew in game text, 16 languages in the same change, and numbers only in data/tuning.json.

---

## 1. What the probe found

The probe used 17 launch symbols × 11 endings × 20 strokes per level, read the way the Caster reads them. The rows are
level 0.5 (careful), level 1.0 (typical) and level 1.5 (sloppy). Data is in the probe output. Run it again with
`glyph_confusion_probe.gd -- <out> all 20 7`.

| level | glyph and ending right | wrong reads | **wrong and CLEAN** | glyph wrong and CLEAN | ending wrong and CLEAN |
|---|---:|---:|---:|---:|---:|
| 0.5 | 86.9% | 13.1% | **5.7%** | 1.1% | 5.5% |
| 1.0 | 77.2% | 22.8% | **8.9%** | 1.6% | 8.4% |
| 1.5 | 61.7% | 38.3% | **13.0%** | 3.3% | 11.8% |

**The key finding: Guy's complaint is about endings, not glyphs.** When the glyph is misread, the existing ambiguity
penalty (`Recognizer._glyph`: `casting.ambiguity_gap`, `ambiguity_slope`) usually lowers confidence into mixture or
crumble. At level 1.0, 87% of glyph misreads are not clean, so DESIGN's failure system is already working on them. A
misread **ending** has no failure system at all. `res.ending` is chosen by a hard argmax in `_final_part` and
`_classify_tail`. `ending_confidence` never feeds `quality`, so a wrong form is cast as a CLEAN spell. At level 1.0:

- Bolt: 91 of 340 strokes had the wrong ending. 61 of those were CLEAN: burst 34, raise 26, beam 14, rune 6, wall 5,
  mark 5.
- Beam: 101 of 340 had the wrong ending. 47 of those were CLEAN: burst 63, raise 16, bolt 12, wall 5.

The two halves of the fix follow from this:

1. Read endings much better (section 3). Each root cause the probe found gets its own fix.
2. Give endings a confidence that joins DESIGN's failure bands (section 2, D1). A form the reader is not sure of comes
   out weaker and is named as such. It is never cast as a confident other spell.

---

## 2. Decisions

### D1. An unclear reading gives a weaker spell, named, never a confident different one (chosen)

Three outcomes were considered for a stroke the recognizer cannot read with confidence:

| option | verdict | why |
|---|---|---|
| Silent best guess (today) | rejected | This is the bug Guy reported: a CLEAN spell of another form. |
| "Unclear, redraw": nothing is cast and the player is asked to draw again | rejected | DESIGN "סיכונים": "a crooked drawing never produces nothing". A free redraw also has no price, so a sloppy player spams retries. In a duel it costs a full draw time at the worst moment and gives the opponent a free window. |
| Visible fizzle: mana is paid and nothing comes out | rejected | It breaks the same rule ("never nothing"). It also punishes harder than DESIGN's own crumble. |
| **Crumble of the most likely reading, named with the reason** | **chosen** | It is DESIGN's own band for an unsure cast: "0.3 to 0.45: crumble, half effect, full cost". The player gets the spell they most probably meant, at half power, and the HUD says why ("Crumbled · unclear ending"). Sloppy drawing has a cost that can be seen, and the cast is never silently a different spell. |

How it works:

- The recognizer reports `RecognitionResult.unclear`, a bit set with `UNCLEAR_ENDING`, together with
  `ending_runner_up` and `ending_margin` (section 5).
- `Recognizer._quality` caps `quality` at `CRUMBLE` when `UNCLEAR_ENDING` is set and the glyph alone would give CLEAN or
  MIXTURE. A glyph that is already in the crumble or backfire band keeps its band.
- The glyph side keeps DESIGN's table as it is. Two close symbols still give a MIXTURE (DESIGN: "שני סמלים קרובים:
  תערובת", which a player records as a discovery). The glyph part (section 3.3) only works to make sure a misread is
  never CLEAN.

**Bolt and Beam are the exception: there is no unclear band between them.** They differ only by the hold, and the
player gets a visible cue the moment the hold counts (A1). The player always knows before releasing, so no guess is
needed and no crumble is charged.

Focus and mana are not touched. The crumble price is the existing one (`quality.crumble_power` 0.5, full cost).

### D2. Endings are read against the forms the context allows (chosen)

The duel allows only `duel.forms` (burst, bolt, beam, wall, rune, nova). A sloppy Bolt read as Raise, Imbue or Mark is a
refused crumble today: mana is paid, no spell comes out, and the message reads "That form has no power in a duel yet.".
At level 1.0 that happens to 9.4% of Bolts and 5.6% of Beams.

The recognizer gets `opts.forms`: the forms that work in this context. `Caster.read_opts` fills it from
`Caster.unavailable_forms` and `form_allowed`, and the trials and lessons fill it from their own lists.

- A form not in the list is read only from its **core**, a clearly deliberate drawing:
  - a Raise or Rune within `ending.prior_core_deg` of vertical;
  - an Imbue whose return leg is at least `ending.prior_hook_min` of the glyph diagonal;
  - a Mark whose dip is followed by a rise at least 1.5 times as long.
- Inside the core, the form is still read and still refused with its name (B3), so the player learns that it has no
  power there.
- Outside the core, the stroke goes to the nearest allowed form, usually Bolt.

This is the same mechanism as `opts.symbols`, which restricts glyphs to the symbols the caster knows. It never makes
reading stricter for a form the context does allow.

### D3. Your own cast is always named (chosen; changes the A5 default)

hud_hub.md A5 lists a setting "Spell names: off / discoveries (default) / always", but it was never implemented. In a
duel, captions stop after the 5th clean cast of a combination. This design:

- implements the setting;
- makes **always** the default, because Guy's playtest asks for it;
- keeps the caption small and in A5's own slot (section 4).

"Off" still shows outcome reasons such as fizzles and refusals, because those report rules, not names.

### D4. The foe's cast name: practice only (Guy's decision, 24 December 2026)

The foe's spell name is shown **in practice and nowhere else**, and there is no player setting for it.

- **Shown:** an offline practice fight against a bot (the training dais, a tower rival's lesson, the demo's bout,
  `--duel-bot`) and the school lab.
- **Never:** the hub's own duels, chapter duels, the final exam, ranked, tournaments, every networked fight (a private
  practice room against people too), co-op, rooms of more than two, and any kind of fight nobody listed.
- One place decides it: `scripts/duel/fight_kind.gd`. A kind that is not in its list hides the name.
- In the shown fights the name stands small beside the foe's glyph (B7), never on the glyph or on him.

This replaces A5.1's "no names, ever" for practice only; in a real fight reading the glyph is still the skill.

---

## 3. Part A: reading

### 3.1 Bolt and Beam (Ray)

**A1. A Beam needs a hold the player can see, well clear of a normal release.**

- *Problem.* `casting.beam_hold_s` is 0.35 s (impl), which is inside human release timing. Players who "flick, stop,
  release" deliberately land on that edge. Every probe Bolt→Beam error had a hold between 0.35 and 0.51 s. No probe
  Bolt had a hold of 0.55 s or more.
- *Change.*
  - Set `casting.beam_hold_s` to **0.55** (still impl). The probe sweep sets the final value between 0.5 and 0.6.
  - Add a **commit cue** at the trace's head. After a stroke ends in a straight, fast run (the "flick armed" test
    below), a hold ring fills around the pen over `beam_hold_s`.
  - When the ring is full, it snaps into the Beam reticle's open ring, a soft tone plays, and the trace's last segment
    brightens like a comma flash (`trace.comma_flash_*`). From then on the stroke is a Beam.
  - Releasing before the ring is full gives a Bolt.
  - The cue is part of the world trace, not the HUD. The foe sees the same commit on the 15%-scale glyph, which helps
    him read the spell.
- *Flick armed* is a cheap check in `CasterInput`, run every frame while the pen is still: the last 0.12 to 0.35 s of
  movement has chord/arc ≥ `ending.tail_straightness` and a speed at least `ending.speed_jump` times the stroke's median.
  It only decides whether the ring is shown. The recognizer still decides the form.
- *Where.*
  - `scripts/ordan/caster_input.gd`: new `flick_armed()` and `beam_hold_progress()`.
  - `scripts/ordan/wand_trace.gd`: new `hold_ring(progress)` and `commit_flash()`, which reuse the comma blink.
  - `scripts/creatures/trial_view.gd` `_live_pause` / `_hold_ring`: the trials' existing lesson ring. Move it to
    `WandTrace` so there is one ring everywhere.
  - `data/tuning.json`: `casting.beam_hold_s` and the new `trace.hold_ring_*` (look, impl).
- *Cost.* A Beam takes about 0.2 s longer to start. It is a channel spell, so the extra time is small. If Guy finds it
  slow, the fallback is 0.5 s, which the probe already shows is clear of the release distribution apart from one
  0.51 s outlier.

**A2. A hold survives a real hand (slip, drift, mouse sensitivity).**

- *Problem.* The hold ends on any movement outside a box of `casting.twitch_max_frac` × height (0.006, 5.4 px at 900).
  The box is the same at every draw sensitivity.
  - A slip of 6 px cuts Beam reads to 26–35%, and a slip of 8 px to 9–29%.
  - A drift of 30 px/s gives 17 Beams of 34, and 60 px/s gives none.
- *Change.*
  - Stroke gets a new field `draw_gain`: the mouse draw sensitivity, 0.5–2.0, sent with the stroke (section 5).
  - **Only in the final still run** (after the last real movement), the box becomes
    `max(casting.twitch_max_frac, casting.hold_box_frac) × h × max(1, draw_gain)`. `hold_box_frac` starts at 0.012.
  - A drift slower than `casting.hold_drift_frac_s` (0.06 h/s) counts as still.
  - **One slip** is absorbed when all of these hold:
    - it is a moving run of at most `casting.hold_slip_frac` × h (0.025);
    - it lasts at most `casting.hold_slip_max_s` (0.15 s);
    - stillness of at least `casting.hold_slip_still_s` (0.1 s) comes before and after it;
    - it is shorter than half of `ending.tail_min_frac` × the last part's bbox diagonal. A deliberate small flick after
      a stop is never a slip.
    The pen re-anchors where the slip ends, and the hold time runs on across the slip.
  - Interior stops (dots, commas, charges) keep today's rule, so dots and commas cannot regress.
- *Where.*
  - `scripts/casting/recognizer/stroke_features.gd`:
    - `_absorb_twitches()`: the box for the trailing run, and the drift rule.
    - new `end_slips() -> Array`: candidate slips {k0, k1, len, dur}.
    - new `merge_end_slip(i)`: recomputes `last_k` and `final_hold`.
  - `Recognizer.recognize()`: calls `merge_end_slip` once the part's bbox is known.

**A3. A slip after a long stop is the hold, not a charged Burst.**

- *Problem.* Flick, then ≥ 0.4 s still, then a slip shorter than `SETTLE_FRAC`. `_is_tail_only` accepts the slip as the
  ending tail, so the stop becomes a charge stop. `_final_with_charge` then reads glyph+flick as one glyph and never
  looks for a flick inside it. The result is a charged Burst, often of the wrong symbol: with a slip at 0.45 s or later,
  26–33 of 34 strokes became a Burst.
- *Change.* In `recognize()`, when the charge stop's `after` is a settle (`len < SETTLE_FRAC × h`):
  - Run `_final_part(f, k0, stop.k0 − 1)`, which looks for flicks as usual.
  - If that finds a straight-flick ending (bolt, beam, wall, rune, raise), take it. The stop's duration, plus the settle
    and the trailing hold, is its final hold, so A1's threshold decides between Bolt and Beam.
  - Otherwise keep today's `_final_with_charge` result. Charged Bursts do not change.
- *Where.* `Recognizer.recognize()`, the "commas vs charge" block, and `_final_with_charge()`.

**A4. A real flick is not swallowed into a Burst (the strong-flick rule).**

- *Problem.* A cut wins only if `conf(glyph) + bias×cue ≥ conf(whole) + min_gain + (1−cue)×nocue_gain`. When the glyph
  is sloppy it scores low, and the glyph plus the flick can match some other symbol almost as well. The flick is then
  lost: 20 of the 31 Beam→Burst cases without a slip also misread the glyph.
- *Change.* The decision uses the **strongest distinguishing feature: does the final straight run belong to a symbol's
  template?**
  - New `Recognizer._tail_evidence(tpts, gpts, vs, cut_kind) -> float` (0..1). It combines:
    - straightness;
    - length / glyph diagonal;
    - speed-up over the glyph (`speed_cue`);
    - how far the tail **leaves the glyph's bbox**, out to 0.15 diag;
    - the corner at the cut.
  - A tail with evidence ≥ `ending.strong_tail` (0.7) is a **strong flick**. For a strong flick the bar changes to
    `sc ≥ conf0 − ending.strong_slack` (0.04): the cut wins unless it makes the glyph clearly worse.
  - *Guard against a real Burst:* the whole-part reading keeps today's bar when its symbol's template **itself ends in
    a straight run** at least 0.7 times as long, relative to the whole, as the tail. Examples: a Z's last bar, a barb's
    stinger, a two-bars stroke.
    - New `GlyphBank.end_run_frac(symbol) -> float`, computed once from the templates and cached.
    - With this guard, a Z drawn whole is still a Burst, while an eye plus a flick no longer reads as a "Z".
- *Where.* `Recognizer._final_part()`, at the hypothesis loop's acceptance test (`sc >= conf0 + _min_gain + extra`);
  new helpers in `recognizer.gd` and `glyph_bank.gd`.
- *Ending margin.* `_final_part` records the best score per ending (burst included) in `ending_scores`. The ending
  margin is `best − best of a different ending`. If it is below `ending.unclear_margin` (start at 0.02) and the
  strongest feature of that pair (table below) is also inside its dead band, `unclear |= UNCLEAR_ENDING` (D1).

  | pair | strongest feature | dead band |
  |---|---|---|
  | flick vs none (bolt/beam/wall/rune/raise vs burst) | tail evidence | 0.55–0.7 |
  | bolt vs wall/rune/raise | flick angle (A6) | `ending.angle_dead_deg` |
  | bolt vs beam | final hold | none (A1 cue) |
  | imbue vs rune/bolt | hook out-leg and turn (A7) | out-leg 0.05–0.08 diag |
  | mark vs bolt/burst | dip/rise ratio and corner (A8) | ratio 1.1–1.5 |
  | nova vs burst | closing-loop sweep and enclosure (A9) | sweep 300–330° |
  | tether/orbit vs burst | final-loop sweep | ±15° around `ending.*_sweep_deg` |

**A5. A recoil at the end of a flick is cut off.**

- *Problem.* A fast mouse flick often ends in a small rebound curl, and the tail-straightness tests then reject the whole
  flick.

  | flick | Burst reads, of 34 |
  |---|---:|
  | clean | 3 |
  | curl | 9 |
  | rounded corner + curl | 10 |
- *Change.* New `Recognizer._trim_recoil(tail, vs) -> PackedVector2Array`. It drops the last stretch of the tail when
  all of these hold:
  - it is at most `ending.recoil_max_frac` (0.12) of the tail's length and at most 0.04 h;
  - it turns at least `ending.recoil_min_turn_deg` (60°) away from the flick;
  - it is drawn while the pen is slowing down (speed falling over the last 80 ms).
  Then `_classify_tail` runs on the trimmed tail. The recoil is capped well below an Imbue's return leg
  (`_tail_min × gdiag × 0.8`), so Imbue is not affected. The trim runs only before the straight-flick tests, after the
  hook (imbue), tick (mark) and loop (tether/orbit) tests.
- *Where.* `Recognizer._classify_tail()`.

**A6. Wider Bolt angle band, with dead bands and the context prior.**

- *Problem.* The Bolt band is about 20°–60°. At level 1.0, 26 of the 340 Bolts were read as Raise, at directions of
  61–79° and 109–120°. At 15°, 23 of 34 flicks became Walls.
- *Change.*
  - `ending.vertical_cone_deg`: 30 → **20**. `ending.wall_max_angle_deg`: 20 → **16**. Starting values; the sweep sets
    the final ones.
  - New `ending.angle_dead_deg` (4°): inside 4° of a band edge, the flick is a **Bolt**. Wall, Rune and Raise need a
    clear direction; anything in between is the general missile.
  - The context prior from D2 (`ending.prior_core_deg` 12°) applies on top.
  - The bands stay mirror-symmetric (`absf(ang)` tests), so a left-handed up-left flick reads the same.
  - Estimate from the level-1.0 data: Bolt→Raise drops from 7.6% to about 1.5%. In a duel, where the prior applies, it
    drops to about 0.3%.
  - For the intended forms, spread about ±8°: Raise→Bolt about 0.3%, Wall→Bolt about 1%.
- *Where.* `Recognizer._classify_tail()`, the angle block. `data/endings.json`: band text. `data/tuning.json`: keys.
- *Lessons.* Wherever the lessons draw a Bolt diagram, it is drawn at 40°, so the teaching matches the middle of the band.

### 3.2 The other forms

**A7. Imbue vs Rune: a hook that stands replaces the stab at its tip.**

- *Problem.* The Imbue's return leg points at the caster, who is at the bottom centre of the screen, so it points
  straight down. That is the Rune's direction. With a short out-leg, the cut at the hook's tip reads as a clean Rune
  (sweep 9: about half of the strokes).
- *Change.*
  - New `Recognizer._hook_pass(hyps, …)`, the same pattern as `_tick_pass`: when an `imbue` hypothesis stands, drop the
    `rune`/`bolt` hypotheses whose cut is within 4% of the length of the hook's apex.
  - Lower the hook's minimum out-leg from 0.08 to `ending.imbue_min_out_frac` (0.05) × the glyph diagonal.
  - Give the hook a cue floor of `ending.lead_cue`.
- *Where.* `recognizer.gd`: `_final_part()` (call it after `_tick_pass`) and `_classify_tail()` (hook block).

**A8. Mark vs Bolt and Burst: the tick's shape is its cue.**

- *Change.*
  - When the tick's rise is at least 1.1 times its dip and the turn is at least 90°, give the tick `cue_floor` =
    `ending.lead_cue`. Then its corner competes with the flick cut at the rise instead of losing to it.
  - In the duel, Mark is not allowed, so it is read only from its core (D2).
- *Where.* `Recognizer._mark_of()`.

**A9. Nova vs Burst: find the ring from the end of the stroke.**

- *Problem.* `_nova_cut` takes its centre from the first 40% of the stroke's length and stops walking back at any point
  closer than 0.75 r. Long glyphs and off-centre rings break this. Even a perfect circle reads as Nova only 65–80% of
  the time.
- *Change.*
  - New `Recognizer._closing_loop(pts) -> {k0, centre, r}`. It walks back from the end of the stroke to the first
    self-intersection, or to the nearest approach under 0.25 r for a ring left open, and takes the centre from **that
    loop's own centroid**.
  - Accept a sweep ≥ `ending.nova_sweep_deg` with a closing gap ≤ 0.25 r.
  - Keep the roundness and clearance tests, and DESIGN's 80%-enclosure fallback ("לולאה סוגרת שמכילה לפחות 80% מהסמל").
  - Every rejection writes a `nova_why` debug reason, which today happens for only 46 of 139 failures, so the next probe
    run can name the rest.
- *Where.* `Recognizer._nova_cut()` and `_held_nova()`.

**A10. Tether and Orbit: the same rules on the network form and on full resolution.**

- At full resolution these read worse: Tether 77%, Orbit 67%.
- After A11, both forms must read the same, within 1%. The probe's `PROBE_FULLRES=1` run is the check.
- If they still differ, set the loop sweeps from the sweep data, not from the network form alone.

### 3.3 The stroke and the glyphs

**A11. The network form keeps the motion (contract change).**

- *Problem.* `Stroke.to_net` keeps 64 samples evenly by sample count. Tremor events from a still hand during the dwell
  push out the last moving samples of the flick. A fake stop and a late movement follow, so the final hold reads as
  about 0 and the flick is lost.
- *Change.* `to_net(n)` picks samples in three steps:
  1. **Required:** the first and last sample, the last sample before and the first after every still gap longer than
     `GAP_FRAMES` input intervals, and the last sample farther than the hold box from the final position (the flick's
     end).
  2. Still runs (inside the twitch box) shrink to their two ends, with their times kept.
  3. The remaining slots are filled evenly **by arc length**.

  The size on the wire stays the same (64 × 3 ints). `from_net` does not change.
- *Net.* Both sides read the network form, so this changes what the host re-reads. Raise `Net.PROTOCOL` from 2 to 3 so
  that old and new builds never play each other (the version string already includes it).

**A12. "Eye", "two bars", "X" and "claws" stop attracting misreads (structure rules).**

- *Problem.* "Eye" is a lens with a pupil circle drawn inside it, so its point cloud covers the middle and the rim of
  its box, and nearly any sloppy cloud comes close. Its only structure rule today is "a pointed lens".
- *Change.*
  - Add features to `GlyphStructure`:
    - `F_END_IN`: the distance from the last point to the centroid, over the diagonal. Eye ends inside, at its pupil.
    - `F_NEST`: whether a closed turn lies inside the line's own outer hull. Eye has a pupil; a heart, drop or triangle
      has no inner loop.
    - `F_XCOUNT`: the number of self-crossings. A star has 5, infinity 1, eye 0 or 1.
    - `F_INFLECT`: sign changes of the turning, with hysteresis. A wave has 3 or more.
  - New contradiction rules:

  | symbol | contradicted when | pairs it fixes (rate at level 1.0) |
  |---|---|---|
  | eye | no nested loop, or the line ends outside the middle (`F_NEST`, `F_END_IN`) | star 8.2%, wave 7.3%, barb 5.9%, infinity 5.0%, heart 5.0%, hourglass 4.5%, crescent, triangle and drop 4.1%, Z 3.2%, M 3.2% |
  | M | a crossing (`F_XCOUNT` ≥ 1) or the end near the start | star 6.4%, hourglass 3.2% |
  | omega | feet that never turn out (already) or the end near the start | horseshoe 6.4%, square 5.5%, heart 4.1% |
  | Z | `F_XCOUNT` = 0 and no near-closure (hourglass's crossing is real) | hourglass 5.9%, wave 5.0% |
  | spiral | `F_NEST` without a monotonic radius | heart 4.5% |
  | C | the end close to the start | omega 3.6%, drop 3.6% |
  | two_bars, X, claws (academy) | rules from the pair-feature tool below | horseshoe, barb, M and star→two_bars; infinity→X 11.4%; star→claws 9.1% |

  - **How each rule is chosen:** new `tests/casting/glyph_pair_features.gd`, a tool and not a gate. For every pair above
    3%, it reads the probe CSV strokes again, computes every `F_*` feature, and ranks the features by how well they
    separate the two classes (overlap of the two distributions). It writes the best feature and a threshold at the
    midpoint of the gap. A rule is kept only if:
    - it contradicts at most 1% of the symbol's own templates and of its level-0 HumanHand strokes;
    - `test_recognizer` stays green.
- *Where.*
  - `scripts/casting/recognizer/glyph_structure.gd`: `features()` and `contradictions()`.
  - `data/tuning.json`: new `structure.*` keys (impl).
  - The rules apply through the existing `casting.structure_weight` penalty path.

**A13. Rotation-tolerant second look (only when unsure).**

- *Problem.* Glyph accuracy is 71% when the glyph is tilted more than 20°.
- *Change.*
  - When the top reading is below `quality.clean_min` or its gap is below `casting.ambiguity_gap`, `_search` runs again
    with the cloud rotated by ±`glyph.rot_search_deg` (start at 18°). The winner is the best score minus
    `glyph.rot_penalty` × |angle|/18°.
  - The pairs this must not merge (C and horseshoe, which are 90° apart, are fine) are checked by the build-time pair
    test with the rotation on.
  - It costs 2 extra searches, only on unsure strokes: about 15% at level 1.0, at about 3 ms each.
- *Where.* `Recognizer._search()` and its callers; `QPointRecognizer` gets `rotate_cloud(cloud, deg)`.

**A14. Smoothing for the glyph match only.**

- *Problem.* Small glyphs (under 0.12 of the screen height: 82%) and 50% sensitivity (82%) suffer from 8–11 Hz tremor
  and whole-count steps.
- *Change.*
  - Before `_search`, smooth the glyph points with a 25 ms Savitzky-Golay window in time (`glyph.smooth_s`).
  - Stops, holds, tails and every timing feature use the raw samples, as today.
- *Where.* `Recognizer._search()` input. `StrokeFeatures.path()` keeps `pts` raw and adds `pts_smooth`.

**A15. Personal templates from the lessons (DESIGN "כיול אישי").**

- `Recognizer.add_player_template` exists but is not fed.
- The academy's first lessons record each player's clean drawings of each symbol: up to 3 per symbol, only drawings read
  CLEAN with a gap of at least 0.15 to the runner-up, stored in the save.
- These templates are used everywhere **except ranked, league and cup** (fairness), in line with DESIGN's "רק הבונוסים
  מתהדקים בדירוג".
- *Where.* `scripts/ordan/hub/academy_session.gd` (save), lesson scripts (record), and `Caster` setup (load).

### 3.4 Input devices

- **Mouse sensitivity (both mappings, aim and draw):** draw gain is part of the stroke (A2) and is one of the probe's
  sweep axes (50/100/200%). Aim sensitivity never touches the stroke.
- **Poll rate:** sweep axis 125/500/1000 Hz. A11 makes the network form independent of the poll rate.
- **Left-handed:** every ending test is mirror-symmetric. A new test reads each probe stroke mirrored (x → W − x, with
  `hand` and `dominant_hand` set LEFT) and requires the same ending. The glyph may come out MIRRORED by design.
- **Gamepad:** `opts.gamepad` keeps its thresholds (`casting.gamepad_threshold_scale`). A stick at rest is perfectly
  still, so A1 and A2 hold trivially. The hold ring shows the same way. The Bolt/Beam hold sweep also runs with
  `gamepad = true`.

---

## 4. Part B: the cast name

Today's gaps are in the coverage audit: the probe output's `cast_name_coverage.md`. Each one is fixed below.

| # | gap today | fix |
|---|---|---|
| 1 | Duel captions stop after 5 clean casts of a combination | B1 |
| 2 | Charged forms are named only when fired | B2 |
| 3 | A refused form is never named | B3 |
| 4 | Fizzles have no text | B4 |
| 5 | One caption line, replaced by any other caption | B5 |
| 6 | The world label is cleared at the next stroke | B6 |
| 7 | Foe and bot casts are never named | B7 (practice only: D4) |
| 8 | Co-op shared spell may show the name from before the mix | B8 |

**B1. Setting "Spell names" (off / discoveries / always, default always).**

- `SpellLabel.caption_kind(ev, seen, record, mode)` takes the mode:
  - **always:** returns "spell" for every clean cast. The "discovery", "mixture" and "backfire" kinds keep their own
    tags.
  - **discoveries:** today's rule.
  - **off:** returns "" except for the outcome kinds in B3 and B4.
- The pref is stored next to the mouse prefs (`academy_session.gd`) and set in the settings list (hud_hub.md "Settings").

**B2. Charged forms are named at the charge.**

- `OrdanHud` connects `caster.charged`. The cast line shows at once (the name is fixed at release, because
  `Grammar.compose` runs then) and stays until `charge_ended` + `hud.cast_line_after_fire_s` (1.0 s).
- In world modes, `Caster._charge` also spawns the `SpellLabel` over the hat.
- `cast` stays as it is (it still drives the executor). The HUD skips the second caption for an event it has already
  named, keyed by event id.

**B3. A refused form is named.**

- `_on_refused` builds the line `<Form>  ·  That form has no power in a duel yet.`:
  - `<Form>` is `Loc.t(form.capitalize())`, the same form noun the trials already use (`creature_director._refused`);
  - the form comes from `ev.get_meta("unavailable_form")`, or `ev.spec.form` for a paid refusal.
- `OrdanHud.duel_notice` adds `"form"` so a guest's notice names it in **the guest's** language.

**B4. Every fizzle has a line and a look.**

- `Caster.fizzled` gets a reason: `signal fizzled(stroke, lock_point, reason: String)`. The reasons are:
  - `"unreadable"`: `Grammar.compose` returned null;
  - `"no_echo"`: an Echo with nothing to repeat;
  - `"wand_lost"`: `drop_charge("fizzled")` when the arm or wand is lost;
  - `"round_end"`: `drop_charge("dropped")`.
- The HUD's cast line shows `Fizzled  ·  <reason line>`.
- In the world, the trace greys and crumbles from the head (the existing cancel greying plus ash sparks) with a short
  fizz sound. The foe sees the same trace, with no text.
- Mana is unchanged (the existing rules).

**B5. Two caption slots: a cast line and a notice line.** (The cast line's place and size were changed at review: B9.)

- **Cast line:** the spell name, with an outcome word when the cast was not clean:
  `Fire Bolt  ·  Crumbled`, `· Mixture`, `· Backfire`, `· Unclear ending`, or `Fizzled · …`.
  - The name is drawn in the school colour, lightened as in `SpellLabel`, with a dark outline. The outcome word uses
    the caption's neutral colour.
  - It sits where the "spell" caption sits now: above the self cluster (`_quill_rect`, `hud.caption_above_frac`),
    left-aligned, at `hud.caption_px` (A8: 16.7 px at 900).
  - **One line.** In every language, a name plus an outcome word must fit within `hud.caption_max_w_frac`; the test
    checks it.
  - Timing (`hud.caption_s`, changed from [0.3, 1.2]):

    | cast | appears | stays |
    |---|---|---|
    | instant form | 0.3 s after release | 1.8 s |
    | charged form | at the charge | B2 |
    | Beam | at the charge | while it streams, plus 0.5 s |
- **Notice line:** refusal reasons, round, verdict, final test and guide, as today. It sits **above** the cast line.
- The two never replace each other.
  - The school lab's rule that a refusal or verdict suppresses the name is removed.
  - Only a new cast replaces the cast line.
- Together they take at most 3 lines (cast 1, notice 2). That stays inside A5's slot and nothing else is added: no new
  panel, icon or history.

**B6. The academy world label lasts.**

- `Caster._on_started` no longer calls `SpellLabel.clear`.
- While a new stroke is being drawn, the label dims to `name_label.drawing_alpha` (0.4) so it does not compete with the
  trace.
- The next cast's label replaces it (`spawn` already clears).
- `name_label.above_head_m` drops from 0.62 to 0.45 so the label stays in frame in the over-the-shoulder view.

**B7. The foe's cast, in practice (D4).**

- New `foe_name_tag.gd` (a screen label):
  - placed beside the foe's drawn glyph, on the side away from him, or under both when there is no room;
  - fixed size `name_label.foe_px` (22 px at 900);
  - the foe's school colour, lightened;
  - fades with the trace.
- The name comes from `SpellNames.of(spec, my_language)`: the reader's language, built from parts.
  - Networked: from the host's cast message, which carries the spec parts.
  - Bots: from the local event.
- A foe's crumble, mixture or backfire shows the same outcome word.
- A foe's fizzle shows no text; the trace crumbles.
- Nothing appears over his head: A5's "never over his head" still holds. The tag belongs to the glyph that is already
  shown at 15%.
- *Where:* `scripts/ordan/spell_label.gd` (new class next to it) and `DuelMatch` (connects the foes' `cast` signals).

**B8. Co-op: name the spell after the mix.**

- `_pending_caption` stores the **event**, not its text. The text is read from `ev.name_local` when the line shows,
  0.3 s later, after `TeamCast` has renamed the event.
- `TeamCast` emits `renamed(ev)`. If the line is already showing, the HUD refreshes it.

**Localisation.** The new strings are listed below.

| group | strings |
|---|---|
| outcomes | "Crumbled", "Mixture", "Backfire", "Unclear ending" |
| fizzles | "Fizzled", "The line could not be read", "Nothing to repeat", "The charge was lost with the wand", "The charge faded as the round ended" |
| settings | "Spell names", "Off", "Discoveries", "Always" |

- Every string goes into `i18n/catalog.json` and all 16 language files in the same change. `test_loc` fails on a gap.
- Spell names stay built from translated parts (`SpellNames`). Glyphs are never translated, and no Hebrew appears.
- Fonts: CJK and Thai fit at the same pixel size (A8). `test_duel_hud` checks the one-line fit for the longest name
  plus "Unclear ending" in all 16 languages.

---

## 5. Contract and data changes

- `scripts/contracts/recognition_result.gd`:
  - new `ending_runner_up: String`;
  - new `ending_margin: float`;
  - new `unclear: int`, a bit set (`UNCLEAR_GLYPH = 1`, `UNCLEAR_ENDING = 2`);
  - all three added to `to_dict`.
- `scripts/contracts/stroke.gd`:
  - new `draw_gain: float = 1.0`, sent on the wire as `"g"`;
  - `to_net` gets motion-preserving resampling (A11);
  - `from_net` reads `"g"`, with 1.0 when it is missing.
- `scripts/net/net.gd`: `PROTOCOL` 2 → 3.
- Caster signal: `fizzled(stroke, lock_point, reason)`. Update every connection (`grep -rn "fizzled.connect"`).
- `data/tuning.json`, every key with `impl: true` and its doc section:
  - **changed:** `casting.beam_hold_s` 0.55; `ending.vertical_cone_deg` 20; `ending.wall_max_angle_deg` 16;
    `hud.caption_s` [0.3, 1.8]; `name_label.above_head_m` 0.45;
  - **new:**
    - `casting.hold_box_frac`, `casting.hold_drift_frac_s`, `casting.hold_slip_frac`, `casting.hold_slip_max_s`,
      `casting.hold_slip_still_s`;
    - `ending.strong_tail`, `ending.strong_slack`, `ending.unclear_margin`, `ending.angle_dead_deg`,
      `ending.prior_core_deg`, `ending.prior_hook_min`, `ending.recoil_max_frac`, `ending.recoil_min_turn_deg`,
      `ending.imbue_min_out_frac`;
    - `glyph.rot_search_deg`, `glyph.rot_penalty`, `glyph.smooth_s`;
    - `structure.*` (A12);
    - `trace.hold_ring_*`;
    - `hud.cast_line_after_fire_s`;
    - `name_label.drawing_alpha`, `name_label.foe_px`.
- `data/endings.json`: band descriptions (A6) and the Beam rule ("hold until the ring closes").
- DESIGN (Hebrew, the source of truth). Propose to Guy two lines for "כשל הטלה":
  - a form read without confidence comes out as a crumble with its reason;
  - the Beam's hold has a visible ring.

  Until he accepts them, they live here and in tuning as impl.

---

## 6. Tests

### 6.1 New gate suites

These go in `tests/casting/`, are registered in `tests/GATE.txt`, and update `tests/GATE.min`. They use HumanHand with
fixed seeds and small n, so the run stays quick.

| suite | what it proves |
|---|---|
| `test_beam_hold` | Release dwell ≤ 0.45 s → Bolt in 100% of 34 strokes. Hold ≥ `beam_hold_s` + 0.1 s → Beam ≥ 97%. Slip 6 and 8 px at 0.2 s and 0.6 s, drift 30 px/s, sensitivity 50/100/200%, with `gamepad` on and off: Beam ≥ 95%, Burst ≤ 1%. |
| `test_settle_hold` | A3: flick, 0.45–0.8 s stop, slip under `SETTLE_FRAC` → Bolt or Beam by hold, never Burst. Glyph, stop, settle with no flick → still a charged Burst, as before. |
| `test_flick_recoil` | A5: clean, curl and rounded-corner+curl flicks at 45° with a quick release: Burst ≤ 1 of 34 each. An Imbue's hook is never trimmed (Imbue reads unchanged on `test_new_forms`' strokes). |
| `test_ending_bands` | A6/D2: angle sweep 0–180° in 2° steps, as a matrix of (context: duel / academy) × (mirrored: no / yes). It checks the bands, the 4° dead band and the core cones. Mirrored and plain must agree. |
| `test_hook_vs_stab` | A7: Imbue out-leg sweep 0.05–0.3 → Imbue ≥ 97%. Real Rune stabs stay Rune ≥ 98%. |
| `test_nova_ring` | A9: circles of radius 0.9–1.6 × half-diagonal, aspect 1.0–1.4, gap 0–0.25 r, off-centre up to 0.3, around every launch symbol → Nova ≥ 97%. Spirals are never Nova. |
| `test_net_parity` | A11: every probe stroke at level 1.0 gives the same ending and the same glyph from `to_net` and from full resolution in ≥ 99% of cases. The eye-glyph Bolt with a 0.19 s dwell (from `dbg/`) is a fixed case. |
| `test_glyph_attractors` | A12: the level-1.0 pair table. Every listed pair below 3%. Every template still reads as its own symbol at clean confidence. |
| `test_reading_targets` | The acceptance gate (6.3) on a reduced matrix: 17 symbols × 11 endings × 4 strokes at levels 0 and 1.0, seed 7. Under 6 s. |
| `test_cast_caption` | B1–B5, B8. A duel is driven through each path and the test checks the cast line's text and slot: instant, charged (named at the charge, stays until fire + 1 s), Beam, refused (form named), each of the four fizzle reasons, Echo, mixture, backfire, unclear ending, co-op mix (name after the mix), the guest's notice (the guest's own language). A verdict or refusal never removes the cast line. |
| `test_cast_caption` (D4, B7) | Shown in practice and the school lab, hidden in every other kind of fight and in an unlisted one. Clear of the glyph and the foe. The reader's language. |

### 6.2 Existing suites that must stay green

- In `tests/casting/`: `test_recognizer`, `test_recognizer_r2`, `test_new_forms`, `test_failure_bands`,
  `test_charge_rules`, `test_charged_nova`, `test_heart_flick`, `test_square_flick`, `test_held_hook`,
  `test_hand_tremor`, `test_stroke_anatomy`, `test_blades`, `test_bot_brain`, and the StrokeSynth / PenHand corpora they
  use. These are the "players who already draw well": **no case that passes today may fail**. A tuning change that
  breaks one is rejected or the case is adjusted, and the reason is written in the commit.
- `test_spell_names`, `test_loc`, `test_duel_hud` (one-line fit in 16 languages), then the full gate.

### 6.3 Acceptance targets (`glyph_confusion_probe.gd`, full run, 20 strokes per cell)

| measure | target |
|---|---|
| level 0 (good drawings): glyph and ending right | ≥ 98% |
| level 0.5: glyph and ending right | ≥ 95% |
| level 1.0: every confusable pair, glyph or ending, any quality | < 3% |
| level 1.0: Bolt↔Beam, each way | < 1% |
| level 1.0: **wrong and CLEAN** (the cast is silently another spell) | < 1.5% (today 8.9%) |
| level 1.5: wrong and CLEAN | < 4% (today 13.0%) |
| `unclear` share at level 1.0 | ≤ 5% (more would punish too much: tune `ending.unclear_margin` down) |
| 28-symbol academy set, level 1.0: every pair | < 3% |
| full resolution vs network form | within 1% on every row |
| mirrored strokes | the same ending in 100% of cases |
| read time | median ≤ 4 ms, 99th percentile ≤ 12 ms per stroke (`last_us`) |

**Probe changes needed:**

- `human_hand.gd`: a Beam's hold follows the cue: the hold ends at `beam_hold_s` + a reaction time from a log-normal
  with median 0.22 s and range 0.12–0.45 s. An `ignore_cue` fraction measures hands that do not wait for it.
- Also in `human_hand.gd`: `mirror` and `gamepad` spec keys.
- The probe writes the outcome class of every stroke: right, weak, unclear, wrong-clean, wrong-weak. `summary.md`
  reports them per level.

### 6.4 Visual check

One rendered clip goes to the HUD/effects critic, following the critic rules in CLAUDE.md:

- the Beam hold ring closing and snapping into the reticle, at the player's view and at the foe's 12 m view;
- the cast line during a charged Bolt, a refused Rising, a wand-lost fizzle and an unclear crumble.

The critic judges readability in 0.5 s, clutter against A5, and colour-blind modes. Its findings are fixed and the clip
judged again until it passes.

---

## 7. Order of work

Each step is one commit on `game/glyph-reading-and-cast-names-2026-12-23`, with its tests, and the probe is run again
after each recognition step.

1. A11 (network form, PROTOCOL 3) and the probe changes (6.3). The baseline is measured again first, so every later step
   is measured on honest data.
2. A2 (hold box, slip, drift; Stroke.draw_gain), A3 (settle after a stop), A1 (0.55 s, hold ring, commit cue).
   → `test_beam_hold`, `test_settle_hold`. **This step fixes Guy's Ray/Bolt report.**
3. A5 (recoil), A4 (strong flick, ending margin), D1 (`unclear` → crumble).
4. A6 and D2 (angle bands, context prior), A7 (hook), A8 (tick).
5. A9 (Nova), A10 (Tether/Orbit parity).
6. B1–B6 and B8 (own cast always named; two slots; fizzles; refusals) plus every string in 16 languages.
7. A12 (structure rules from the pair-feature tool), A13 (rotation), A14 (smoothing), A15 (personal templates).
8. B7, in practice only (Guy answered D4 on 24 December 2026): built with step 6.
9. The full probe run, the full gate, the clip and critic, then integration. Update `docs/tech/CONTINUE.md`.

Steps 2 and 6 are what Guy will feel first. They can go to an integration build before steps 7 and 8.

## 8. Open questions for Guy

1. **D4:** should the foe's spell name show? **Answered: in practice, and nowhere else (Guy, 24 December 2026).**
2. **A1:** is 0.55 s to start a Ray acceptable with the ring cue, or should it be 0.5 s? **Answered: 0.55 s (Guy,
   24 December 2026).**
3. **D1 wording in DESIGN:** may "a form read without confidence comes out as a crumble with its reason" go into
   "כשל הטלה"?

## 9. What is built, and what changed on the way

Every number below is the probe's own (`glyph_confusion_probe.gd -- <out> matrix 20`, seed 7, 340 strokes per ending and
level). The probe draws a Beam twice with the same hand: `beam` holds as long as it feels like (0.4 to 1.0 s, blind to
the ring) and `beam_cue` lets go a reaction time (median 0.22 s) after the ring closes. Only `beam` counts in the totals.

### Step 1: the network form (A11, `Stroke.net_samples`)

- **Rests shrink to their two ends**, as designed. A rest is a run inside `casting.twitch_max_frac` for 0.12 s or more; its
  ends are the first and last sample near the run's middle, because the box also holds the last steps of the flick into
  it. A long gap in the reports is a rest too.
- **The moving line is sampled evenly by report, not by arc length.** Arc length was built and measured: it leaves a slow
  corner so sparse in time that the reader takes it for a pause, and three casting suites failed (tether and omega).
- **"Within 1% of full resolution" is dropped as a target.** Full resolution reads *worse* than the network form (73.4%
  against 76.7% at level 1.0 before the change), because the recognizer was tuned on the network form, and nothing in the
  game reads at full resolution. `test_net_parity` checks what matters instead: the wire form of a wire form is itself
  (the caster and the host read the same numbers), and a rest keeps its length at any poll rate and tremor.
- The new casting suites run in `tests/run_suites.gd`, which finds them by itself. `tests/GATE.txt` lists only the
  physics gate's scenes, so they are not added there.
- `Stroke.draw_gain` is not added (A2 says why).

### Step 2: Bolt and Beam (A1, A2, A3)

- **`casting.beam_hold_s` is 0.55 s: Guy's decision, 24 December 2026.** Step 2 was first committed at 0.5 s. Both read
  every probe Bolt that is released as a Bolt (0.35 s swapped 2.9% of them at level 0.5, 3.8% at level 1.0). The price of
  0.55 s falls on a hand that ignores the ring and holds 0.4 to 1.0 s: a hold it ends before 0.55 s is a Bolt. A hand that
  watches the ring pays nothing (`beam_cue`). Two trial lessons said "hold for 0.5 s"; they now say to hold until the ring
  closes, in all 16 languages, so no text carries the number.
  Measured again on 25 December with a hand that waits for the ring (`beam_cue`, 204 strokes a level): 197 right at level
  0.5 and 182 at level 1.0. The lost ones are spread over the glyph and the flick (a steep flick held on is a charged Raise,
  4 of 204), with no single cause left, so nothing was changed.
- **The ring asks the recognizer.** The design had a cheap "flick armed" test in `CasterInput`. It would show the ring
  after a square's or a Z's last side, where a release is a charged Burst, so `Caster._hold` reads the stroke once per rest
  (`casting.hold_look_s` into it, about 5 ms) and fills the ring from the recognizer's own clock
  (`StrokeFeatures.final_hold`). The ring is therefore full exactly when the release is a Beam (`test_beam_hold`).
- **Two rings, one state.** `CasterInput.hold_k` drives the world ring (`WandTrace.hold_ring`, which the foe sees) and a
  small one round the player's own pen (`RuneCrosshair.hold`), because the player's eye is on the pen and the line in the
  world is off to the side. A guest gets the host's progress in the pose (`DuelPose`, `line[8]`). The trials' own Beam ring is
  gone (`trial_view._live_pause` keeps the comma's).
- **A2 is one pass, `StrokeFeatures._settle_end`**, run before the stops are read, instead of `end_slips` and
  `merge_end_slip`. The button's own jerk at the release counts as the slip. A drift must also be slow for this stroke
  (twice `casting.pause_speed_rel` of its pace), so a very slow, careful line is not taken for a hold.
- **`Stroke.draw_gain` is not added.** With the flat box the hold survives 6 and 8 px slips and a 30 px/s drift at 50%, 100%
  and 200% sensitivity alike, so the contract, the pen's commands and the replays need no new field.
- A3 is as designed, with the flick search only for a rest followed by a settle.

### Step 3: flicks lost in a Burst (A5, A4, D1)

- **A5 is `Recognizer._recoil_at`**, on the whole part before its last straight run is looked for and again in
  `_classify_tail`. It measures the recoil against the straight line that leads into it, not against the whole tail, so it
  works before the tail is known. The "pen is slowing down" test is dropped: the wire form keeps too few samples of a
  recoil to time it, and the size and the turn were enough (no Burst lost at any level).
- **A4 is a sliding bar, not a fixed one.** The design let a tail with evidence of 0.7 or more win within 0.04 of the
  whole glyph. Measured on 22,440 probe strokes, evidence and score trade against each other: a long flick that leaves
  the glyph's box may score a little less than the whole, a short one inside it must score clearly more. `_flick_need` is
  that trade: `ending.strong_base` less what the flick leaves the box, its speed-up and its length, more when the whole
  line reads well as a glyph (`strong_whole`) or the flick closes it (`strong_closes`). The terms were found on seed 7
  and checked on seed 11, then rounded. The corner at the cut and the tail's straightness are left out: neither told a
  flick from a glyph's last line.
- **The template guard (`GlyphBank.end_run_frac`) is not built.** The whole line's own score (`strong_whole`), and how
  nearly it comes back to its own start (`strong_home`: an hourglass's last line), do its
  work: a Z drawn whole scores high as a Z.
- **D1: `UNCLEAR_ENDING` is set by the distance to that bar** (under `ending.unclear_margin`, 0.02), for a flick against no
  flick. The other pairs in A4's table have no unclear band: a flick inside a band's edge is a Bolt (A6), and Bolt and Beam
  are told apart by the ring. `UNCLEAR_GLYPH` is reserved in the contract and not set: two close symbols already come out
  as a mixture.
- A quality test held that a spell's quality is always its glyph's confidence band; it now allows the crumble of an unsure
  form.

### Step 4: bands, the forms with power, hooks and ticks (A6, D2, A7, A8)

- **A6: the cones are narrower (24° from vertical, 18° from level), and there is no dead band.** A flick outside them is a
  Bolt, so a sloppy diagonal has more room; an "unclear" strip between them only turned good Bolts into crumbles. At level
  1.0 the right Bolts go from 82% to 91%, Runes and Raises lose 1 to 2 points, still above where they began. At level 1.5
  Runes end 3 points below where they began: a stab that leans by more than 24° is read as a Bolt.
- **D2 is as designed**: `opts.forms`, from `Caster.forms_here()`. Forms a party gives power to (an earth spring) count
  as having it. Read with the duel's forms, 93% of the level 1.0 Bolts are Bolts.
- **A7: a hook does not simply beat the stab down from its tip.** That rule cost a third of the real Runes, since a glyph
  whose last line rises into a stab has the same shape. The glyph decides: where it reads clearly better without the way
  out (`ending.hook_clear_margin`), the stab is dropped; else both stand and the scores choose. The way out must be
  `ending.imbue_min_out_frac` (0.12) of the glyph. The cue floor for hooks is not added, for the same reason.
  Many hooks still lost had no cut at all: the way out ran on from the glyph's last line without a corner. Two cuts at a
  hook's own length before its tip (`ending.hook_out_fracs`) find some of them, where the glyph reads clearly better without
  that line and the pen did not speed up only at the tip: right Imbues go from 77% to 80% at level 0.5 and from 71% to 75%
  at level 1.0, at no cost to the Runes. Without those two conditions the gain was twice that, and squares lost their
  Runes. (Its own commit, after step 5.)
- **A7, second pass (24 December, `_deep_hook`).** Of 83 Imbues lost in 408, 67 had no hook among the readings left: the
  speed rule above had dropped it. The line itself decides better than the pen's speed. The glyph is read at the tip and
  again 0.3 and 0.4 diagonals before it (`ending.hook_deep_fracs`). A glyph that was whole reads better the more of the
  line goes; a glyph that needed the line falls apart. A mean gain of `ending.hook_deep_gain` (0.045) makes it a hook.
  On strokes of another hand (`glyph_confusion_probe.gd -- <out> matrix 10 77`, 170 a row), right Imbues go from 79% to
  88% at level 0.5, 76% to 84% at 1.0 and 57% to 63% at 1.5; Runes lose 0, 1 and 1 stroke of 170.
- **A8, second pass (25 December, `_deep_tick`).** A dip that runs on from the glyph's last line gives no sign of where the
  tick starts, so no Mark was even proposed. As with the hook, the glyph is read down to the tick's corner and again 0.1 to
  0.25 diagonals before it (`ending.mark_deep_fracs`); where it reads `ending.mark_deep_gain` (0.05) better without the dip,
  the tick stands. A flick is longer than such a rise (`ending.mark_deep_max_rise`, 0.4). It is asked only when no other tick
  was found and the place gives Mark power. On 1,020 strokes of another hand right Marks go from 171 to 181 of 204; no Bolt,
  Raise, Beam or Burst changed. **Still lost:** about one in nine, mostly a C or an eye whose dip reads as its own last line.
- **A8 is a cue floor for a plain tick** (a corner of 90° or more, a rise of 1.1 dips or more). It is worth about a point.
- The commit of step 3 (`e5c64e11`) went out with the first draft of this step in it, the one that cost the Runes. The
  commit of step 4 replaces that draft; the numbers given for step 3 were measured without it.

### Step 5: Nova (A9); A10 is not built

- **A9 looks for the ring twice.** First as before, about the middle of the stroke's first two fifths; where that finds
  none, about the ring's own middle (`_ring_centre`), so a short glyph in a long ring and a ring off its centre are seen.
- **The cut was the larger fault.** A full turn back from the stroke's end is already on the ring, so the way out to it was
  left on the glyph and spoiled it. `_ring_starts` also tries the sharpest turn and the point nearest the middle before it.
- **A spiral's own outer turn is not a ring**: `_curls_on` leaves out a cut where the line only goes on curling the way it
  came. A Nova drawn round a C in the same sense, with no corner, can be lost to this.
- Right Novas: 65% to 85% at level 0.5 and 50% to 73% at level 1.0 in the probe. The 97% asked of the test's clean rings is
  not met: 6 of its 102 clean rings are missed, and the test allows 7.
- **A9, second pass (25 December, `_ring_pass`), for the three forms that end in a loop.** The way out from the glyph to the
  loop belongs to neither, so the loop cannot say where it begins; many lost strokes had a cut, but a wrong one, and the
  rest had none. Now each cut from 0.16 to 0.8 of the stroke (`ending.nova_deep_cuts`) whose tail has the shape of a Nova, a
  Tether or an Orbit is read (`_loop_form`; a Tether's lead needs no cue of its own here), and the best glyph stands if it
  reads `ending.nova_deep_gain` (0.05) better than the whole line and than every other cut. Read with their own glyph, of 153
  fresh strokes each (levels 0.5 and 1.0): Nova 106 to 138, Tether 125 to 136, Orbit 130 to 146. Of 990 strokes with other
  endings three are read another way, and all three were wrong before; in an earlier set of 918 one spiral Burst became a Nova.
  A glyph with a small modifier loop on its last line has a lasso's shape. So a Tether whose glyph is the whole line's own
  symbol must read `ending.tether_deep_gain` (0.25) better, and no loop form stands under `ending.nova_deep_floor` (0.7).
  Without these two, 6 of 51 looped glyphs became Tethers. A line that only curls on (a spiral) is neither a Nova nor a Tether.
- **A10 is cut.** Read at full resolution, Tether, Orbit and Nova are still 5 to 20 points worse than on the network form.
  Nothing in the game reads at full resolution (the option serves the probe), so no player meets it.

### Step 6: the cast is always named (part B), and the foe's in practice (D4)

- **B1:** the setting's three modes work (`OrdanHud.name_mode`, pref `spell_names` in "settings") and "always" is the
  default. **The row in the settings list is not built**: that list lives in the academy session, which was being rebuilt
  at the time. Its strings ("Spell names", "Off", "Discoveries", "Always") are translated and wait for it.
- **B2 to B6 and B8 are as designed.** A lost charge says why through the Caster's `charge_ended`, not through two more
  `fizzled` reasons, since that signal already told the two apart. B8 needs no new signal: the line follows the event's
  own name, and a partner's spell joining it renames the line.
- **The host tells a guest of a charge and of a fizzle** in the same private notice that names his casts, so the guest's
  line behaves like the host's.
- **The foe's tag is a screen label, not a `Label3D`,** so that it can be kept clear of both the glyph and the foe whatever
  the angle. It lives in `test_cast_caption` with the rest.
- **A hold cut short breaks its ring** (added to A1 at review): a flick held for 60% of `casting.beam_hold_s` or more and let go
  before the ring closes leaves the ring broken where it was, as full as it got, for `trace.hold_cut_s`. The foe sees it
  too. A player who does not wait for the ring still gets a Bolt: at level 1.0 a hand that watches the ring gets its Beam
  94% of the time, one that guesses 74%.
- **The hold ring is twice the size first built** (`hud.hold_ring_r_px` 24, `trace.hold_ring_r_m` 0.13): seen in the film, a
  ring the size of a reticle was lost beside a torch.
- **B9, the name stands by the wizard** (added at review: in the film the cast line, 16.7 px above the mana bar, was too easy to
  miss). One rule, `scripts/ordan/name_spot.gd`, places both the campaign's label in the world and the duel's line on the
  caster's own screen, at one size (`name_label.px` 30) and in the school's colour: over his hat; when that would cover the
  aim point, a foe, a foe's name tag or a glyph being drawn, left of his head, right of it, or across his back. It keeps its place
  while that is clear. In a duel the note ("Unclear ending") stands beside the name at `name_label.note_px` 22, or
  under it when the two are wider than `name_label.max_w_frac` of the screen. Only his own screen shows it. The campaign's
  label drifts up as before, now only as far as the aim point allows. Longest names (two schools, reversed, Great) at 900 px
  high: Ukrainian 659 px, Russian 637, Polish 606, German 575, English 457, Thai 450; `test_cast_caption` holds them to
  45% of the width.

### Step 7: signs that no hurried hand turns into another sign (A16, Guy, 25 December; back in the game on 30 December)

Guy drew Fire and Space came out. An M whose first or last leg is lost (the button pressed late or let go early) is an N, and Space was an N.

- **Four signs are drawn anew.** Space (`two_bars`) is two stairs, Gravity (`X`) an anchor, Beasts (`claws`) a head with two horns, Size (`less_than`) a
  small bow over a big one. The ids stay: saves, pair tables and tests carry them. All are one stroke without going back over a line
  (`test_one_stroke_glyphs`): the anchor goes down the shaft, up its left arm, and back across the shaft a little above the foot.
- **The seven of Animation stands steeper** (its foot at 0.66 of the bar, it was 0.38): Lightning is that seven and a bar, and lost its bar to the flick.
- **What a line is made of.** `GlyphStructure` also counts strokes up and down, strokes left and right and crossings, and measures the gap, the turning and the
  aspect. `data/glyph_profiles.json` holds the range of each for every sign, one row for each way it may be drawn (the older plus, T, Y and eye stay
  readable). A sign whose range the line leaves loses up to `casting.structure_weight`.
- **Gone with the old signs:** the special cases for them in `recognizer.gd` (the second look at Fire against Space, the shallow bars, the five teeth), 298 lines.
- **Both sides must read alike,** so `Net.PROTOCOL` is 4. An older build is turned away at the door, as for any version.

After a change to a shape: `tools/gen_glyphs.gd`, then `tests/casting/glyph_profiles.gd`, then `tests/casting/school_confusion_probe.gd`.

Measured with 75 scripted strokes a sign a level (Burst, Bolt and Beam), the same hands before and after. "Lost leg" is a hand that starts late and lets go early.
"Pairs over 5%" counts the ordered pairs of signs where the first is read as the second in more than 5% of its strokes.

| Hand | right, before | right, after | Fire read as Space, before | after | pairs over 5%, before | after |
|---|---|---|---|---|---|---|
| 0.5 careful | 97.3% | 99.5% | 1.3% | 0% | 3 | 0 |
| 1.0 typical | 89.7% | 96.6% | 5.3% | 0% | 12 | 3 |
| 1.5 hurried | 75.5% | 89.4% | 10.7% | 0% | 44 | 13 |
| 2.0 scrawl | 64.2% | 82.7% | 10.7% | 2.7% | 72 | 26 |
| 1.5 with a lost leg | 42.9% | 56.3% | 25.3% | 2.7% | 114 | 77 |

**Still confused at the typical hand:** Necromancy read as Light 9.3%, Time as Lightning 6.7%, Animation as Water 5.3%. Under half of those (7 of 16) come out as a clean cast of the wrong school.

**Three rules by structure** (`GlyphStructure.contradictions`). Fire without a leg stopped reading as Space and began reading as Nature: 22 of 75 before the rule, 9 after, and as
Fire 40 before, 45 after. A Y comes back up to the middle the way it went down (`structure.y_fork`), an M does not. The steeper seven was read as Water by a hurried hand more often than
the old one (9% to 13%, and right 81% to 75%). A wave lies on both sides of the line from its start to its end, a seven on one (`structure.wave_sides`, only for a line with a sharp corner):
now 5% as Water and 83% right. The price: a Water that has lost a part of itself reads as Water 57 times of 75, it was 67. A leaf on its stem has an end that hangs low, horns do not (`structure.horn_tips`).
An eye is wider than high and its line does not end at the very bottom (`structure.eye_round`, `structure.eye_tips`): that was a Light with a ring round it.

**Beasts both ways round.** The circle of the head may be drawn back against the way the horn came, as the book shows it, or on the way the hand already moves. The two give the same
finished picture, so there is no second set of templates (`GlyphShapes.SAME_OUTLINE`, `QPointRecognizer.set_other_way`): only the corners and the way round are compared with
both. Before, the flowing way backfired. 150 freehand strokes that do not come from the drawing in the data, levels 0.5 to 1.5, from the left horn and from the right: read as
Beasts 150 and 149 times the flowing way, none backfiring, and 150 and 149 times the way of the book, two of each backfiring.

**A ring straight on from a crossed sign.** A Nova round a Light can run on from the last bar with no cut of its own, and was then taken for one curl with the sign. `_crossed_ring_exit`
accepts it when the ring itself is whole and the sign has two sharp elbows and crossing bars. Size and Light in a Nova, 200 hands: 192 whole casts with the old Size, 190 with the new one before this, 198 after.

**A returning player.** His hand knows the old signs, and most of them are still read, as something else: the old Space N as Fire or Nature, the old Gravity X as Fire, Light or Nature, the old Size as a clean
Animation. The page of his book that holds his old stroke shows the sign as it is drawn now, marked "New glyph", until he has cast it (`Grimoire.redrawn`). The old signs are not taken as the
new ones: two of them are the very lines this change was made to keep apart.
Beam and Bolt were never exchanged by a hand that watches the ring, before or after. These are scripted hands. A person has not drawn the new signs yet.
The profiles without the new signs left Fire read as Space at 24% with a lost leg, so the shapes had to change. All 756 ordered pairs with 4 endings each at a
light noise: both signs right in 2992 of 3024 (`tests/casting/pair_chain_probe.gd`).

**A full-length Imbue hook** (`Recognizer._long_hook`). With a rounded tip the box of a hook passes `ending.imbue_max_size_frac` though neither leg does, and what was
left was a stab from the tip with the leg out counted to the sign. A way back of 0.75 of the sign, second in a chain after five first signs, 25 hands each: Space
99 of 125 right before and 118 now, Gravity 93 and 125, Size 95 and 123. Of 7392 strokes with every sign, ending and place, one changed, and it was put right.
A second sign can also end level with the wizard and well to his side, where straight down is no longer within `ending.imbue_aim_deg` of his body. There
the way back is measured against the direction he has from the crosshair. In the game's own window, Space after four first signs with a way back of 0.55 and 0.75:
39 of 96 right before and 93 now; Gravity 89 and 96; Size 94 and 96; Beasts 96 and 96. The same 7392 strokes read as they did.
