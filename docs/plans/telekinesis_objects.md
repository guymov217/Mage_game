# להרים ולזרוק רהיטים בטלקינזיס

30 בדצמבר 2026 · לגיא · שתי דקות קריאה. למממשים יש מפרט באנגלית מתחת לקו.

**מה תראה.** היריב מתחבא מאחורי ארון. אתה יורה בו Bolt של טלקינזיס, כמו תמיד, ופוגע בארון. הארון חורק, עולה לאט באוויר ונשאר תלוי בתוך טבעת סגולה. היריב נשאר כרוע בלי מחסה ומרים את הראש. הארון מסתובב אליו, הטבעת נסגרת, והארון עף עליו ומתפרק לקרשים, לספרים ולדפים.

**איך עושים את זה.** אין כפתור חדש ואין סימן חדש. מה שה־Bolt פוגע בו, הוא מרים. בזמן שהרהיט תלוי אתה מזיז את המבט, והוא עף לאן שאתה מסתכל. אם לא תזיז כלום, הוא יעוף ישר קדימה. שולחן עולה מהר ועף מהר. ארון כבד ואיטי, וסימן קטן לא יצליח להרים אותו: הוא רק ירעד, ומדף ייפול ממנו. הטווח קצר, בערך שלושה עד שישה מטרים, ולכן הרהיט המסוכן הוא זה שעומד ליד היריב.

**איך עונים.** רואים את זה בא: בין ההרמה למכה עוברת בערך שנייה. אפשר לזוז הצידה, לזנק, להרים Ward שהרהיט יתנפץ עליו, או לפוצץ אותו באוויר בפגיעה טובה אחת. בשלב השני אפשר גם לחטוף אותו: יורים בו טלקינזיס משלך, הטבעת עוברת לצבע שלך, ועכשיו הוא שלך.

**מה מצחיק כשזה משתבש.**

- זרקת ארון על קיר ממטר וחצי, ואתה עומד בגשם הספרים.
- כיוונת רחוק מדי. השולחן יוצא בדרמה גדולה ומתרסק לרגליו של מישהו שלא זז.
- פגעו בך באמצע ההרמה. השולחן צונח, מאבד ספל אחד ונשאר לעמוד שם כאילו זו הייתה הכוונה.
- מישהו קפץ על השולחן כדי לירות מלמעלה. הוא עולה איתו כמו במעלית, ואז השולחן עוזב בלעדיו.

**צריך גם להוסיף רהיטים.** היום הם עומדים מאחורי השחקנים, רחוק מדי מהיריב. נציב כמה באמצע החצר, ליד המזרקה.

זה תכנון מקריאת הקוד. עוד לא הרצתי כלום, ולכן אין לי הוכחה שזה מצחיק. קודם בונים שולחן אחד, מצלמים, ובודקים אם אנשים צוחקים.

---

# Stage 1 as built (1 January 2027)

Built for every liftable piece of every social room, not only the tea table: `scripts/duel/party_heave.gd` (rule), `party_heave_fx.gd` (ring, notches, tether, corner marks), numbers in `party.heave`. Where the text below differs, this holds.

- **Places.** `PartyFurnish.WITHIN` puts pieces into the courts themselves, for the seat counts where a free spot was found.
- **Measured** (`tests/measure_heave.gd`, solid Bolts, 7 rooms, 2 to 8 seats, the rival standing, walking, hiding or turning): 123 tries, 103 lifts; 61 met a man (49 the one aimed at, 12 another), 23 another prop, 18 stone. Grip to burst 0.76 to 1.71 s, middle 1.25 s. Throws flew 1.0 to 9.2 m, middle 4.0 m. Felled men stood again after 1.96 to 2.42 s. Worst wound 21.3 N s and 182 cells; nobody died, nothing came off.
- **Changed from the start values.** The blow into itself is 48 to 76 N s, so that it comes apart whole. A wound from furniture hardly bleeds (`bleed`): with the ordinary bleeding five tables in ten seconds bled a man to death. Parts and legs that are bad already are only marked. Who lies wedged in a wall's hole is drawn out (`free_s`).
- **On the wire already** (`heave` rows, and `again` for who comes back). `DuelArenas.VERSION` must go up by one at the join: new props and a new row.
- **Aim.** The ray also leaves out what hangs between the lens and the thrower's own back (a court's sign): before that, a table in the greenhouse flew backwards over his head.
- **The older furniture throws** change by some tenths of a metre a second, and in which shin meets the table, with the extra pieces in the court and without them, with the rule's node and without it, in no one direction (12 throws from 4 stands): the solver's order, not a fault of the rule. Those suites build the court without the pieces.
- **Not built:** taking it back (stage 2), the mark at the screen's edge, fading the held thing for its holder, bots that answer, the light stool.

---

# Specification

Read at `f84c9135` (`check`) and in the uncommitted furniture branch (`join`, `game/party-furniture-2026-12-30`). **Nothing was run.** Every number is a starting value, unmeasured. "(calc)" means computed from `data/tuning.json`. Names marked NEW do not exist.

## 1. The rule

**A plain Telekinesis Bolt that strikes a liftable thing lifts it instead of hitting it, and the thing goes where the caster looks when the ring closes.** A wizard hit directly behaves as today. Nothing else in this item adds an ability.

| Step | What happens | Start value |
| --- | --- | --- |
| Grip | The bolt is spent on contact. No damage. The thing's hit points are held to a low value, so one good blow bursts it | 20 hp, about 14.2 N s to break (calc) |
| Rise | Straight up where it stood, eased. It stops under anything solid | 0.9 m in 0.3 s |
| Hang | Still and silent in one closed ring. It turns slowly to face where the caster looks (the table narrow end first, the cabinet face first) | `clamp(0.5 + 0.0055 x kg, 0.55, 0.9)` s in all, turn at most 180 deg/s |
| Lock | The host reads the aim **once**. The ring closes. From here the line is fixed and visible | last 0.2 s of the hang |
| Throw | One ballistic arc toward the aim point. No homing, no correction, no spin | `v = min(9, sqrt(2 x 57 x p0 / kg))` flat, up speed 0.8 to 3.5 m/s |
| End | A thrown thing **always bursts** at its first contact, floor included, through its own staged collapse | blow into itself `clamp(0.2 x kg x v, 40, 60)` N s |

`p0` is the bolt's momentum at spawn (`SolidPieces.Piece.p0`), so size, charge and stroke speed already pay for the throw. Below `v = 4` the thing does not lift.

**Aim.** The ray ignores the held thing, so the player can aim at the man behind the table. A point on the floor is raised by 0.9 m, and a point nearer than 2.5 m gives only a direction. A player who never moves the mouse therefore gets a useful throw, straight on. That is most first tries, so it must be a splendid smash.

**One hand, one thing.** Walking and drawing stay allowed during the hang. Releasing another spell or raising Ward opens the hand. So does losing his footing, dying or leaving.

**An opened hand drops it.** It falls straight down, loses one small piece, and stands there with its own hit points back (less what it lost). It is cover in a new place. If a solid thing or a missing floor is under it, it bursts instead. As long as it has hardly begun to fall (`touch[0]`, 2.6 m/s) it only moves aside whom it touches and stands; faster, it strikes whoever is under it. Who stands on it rides it down and sways. (Lead, 2 January:) in the last `lock_s`, when the throw is decided, nothing opens the hand any more: a holder who falls or dies then still throws. A thing that something keeps whole (an alchemist's lock) against its own blow falls and stands where it struck; it never hangs.

**Limits.** One held thing per caster and two off the floor per room. No grip in the first 2 s of a round. A hard end 3 s after a grip or takeover: whatever is still up bursts.

**A refusal is shown, never silent.** The ring appears open, snaps and falls away, and the bolt then lands as the ordinary blow it is today. Reasons: too heavy for this drawing, the caster stands on it, it is burning, the room limit, the first 2 s, no free hand (he let the Bolt fly and raised his Ward, or fell, before it arrived), and the thing is held already (the Bolt then breaks it). The ring stays where the thing was, also when the blow breaks it at once. The ordinary blow already knocks off the shelf with its book, or a cup.

### Weight classes (calc)

| Thing | kg | Medium bolt (15.8 N s) | Small (8.8) | Large (28.2) | Hang | Reach, medium bolt |
| --- | --- | --- | --- | --- | --- | --- |
| Stool, later, needs art | about 8 | 9.0 m/s | 9.0 | 9.0 | 0.55 s | 4.7 to 8.2 m |
| Tea table, 14 joints | 36.8 | 7.0 m/s | 5.2 | 9.0 | 0.70 s | 3.6 to 6.4 m |
| Study cabinet, 24 joints | 72.2 | 5.0 m/s | refused | 6.7 | 0.90 s | 2.6 to 4.6 m |
| Masonry, columns, statues | - | never lifts | never | never | - | ordinary blow, as today |

Weight comes from `party.furniture_kg` summed over the joints still on it. Never from litres x density: these voxels are solid and would give a false weight. The short reach is the main brake on throwing furniture all day. If throws are rare, add furniture, not reach.

### What it does to a wizard

- **One wizard at most.** It bursts on him and stops. The man beside him gets rubble, not a second blow.
- **Standing and unguarded:** he always goes down, for the ordinary 1.2 s. Never the "fly" tier. The wound is `min(26, 4 x v)` N s, blunt, nothing severs.
- **`Knockback.guarded`** (down, rising, just up, gripped): the ordinary nudge, no wound, no new fall timer. The smash still happens in full.
- **Open-arena protection** (`PartyRules.shielded`) or `untouchable`: it bursts on him and he feels nothing.
- **The thrower is not exempt.** If he is on the line, it hits him by the same law.
- **A man standing on it** rises with it and may jump off. At the throw his floor leaves. He drops and is not felled by this item.

### Answers

| Answer | How it works here | Check at 3 m, table (calc) |
| --- | --- | --- |
| Step aside | The line is fixed at the lock and does not follow him | visible for 0.2 + 0.43 = 0.63 s; walking clear of it takes about 0.32 s at 2.1 m/s |
| Dash | It **moves him** 3 m in 0.25 s. A dash does not make furniture pass through him: `duel_dodge.gd` says debris still lands | leaves the line even after release |
| Ward | From the front it bursts **on the pane**. Cost `SpellContact.ward_cost` (40 of 100). He keeps his feet with half the push | sides and back stay open, as with spells |
| Cover | Columns, walls and other furniture stop it | - |
| Break it | Any one blow of about 14.2 N s, while it hangs or flies | a medium bolt carries 15.8 N s; what reaches the wood must be measured |
| Take it (stage 2) | Your own Telekinesis Bolt on it | needs a full new hang |
| Hit the caster | Off his feet means it drops | - |

In a social round the final test starts at 30 s (`party.final_test_at_s`) and seals the Ward. From then the other answers must be enough. Test that case by itself.

### Stage 2: taking it back

The last hand wins and gets a **full** new hang. Each takeover knocks off one small piece (`PartyFurniture.FIRST`: cup, then saucer), so everybody can count. Two takeovers per thing; the third Telekinesis Bolt bursts it. Each wizard may grip it once until it lands, and his own second bolt is an ordinary blow.

## 2. How it is built: a moved prop, no second body

Both designs carried the prop on a temporary `RigidBody3D`. This specification does **not**. Since every throw ends at its first contact, the solver has nothing to decide during the flight. The `Breakable` itself is moved along a plain gravity arc and swept ahead of each step. It becomes many real bodies the moment it touches something.

What that removes: copied shapes that go stale when a leg falls off, two bodies overlapping at the burst, the solver pushing a man on top of `_push`, and a guest arc that differs from the host's. The prop keeps its `pid`, hit points, wire index, `struck`, `_let_go` and `FurnitureMess`. `SolidPieces.breakable_of` finds it unchanged.

Not used: `Breakable.fall_whole`. For this furniture it copies only the table top, weighs an intact table at 0.3 kg, skips the staged collapse, and makes the guest's table vanish through `gone`.

### Files

| File | Change |
| --- | --- |
| NEW `scripts/duel/party_heave.gd` | Everything below. A Node `PartyHeave` under the court, so it is freed with the round |
| `scripts/spells/solid_pieces.gd` | NEW `var prop_grip: Callable`, asked in the contact step |
| `scripts/duel/party_throw.gd` | NEW `may_throw(m, slot)`: the room and caster half of `eligible`, called by both |
| `scripts/ordan/maps/party_furniture.gd` | NEW `kg()`, `boxes()` (its `SOLIDS`), `fresh_mess()` |
| `scripts/ordan/maps/party_furnish.gd` | `_undermined` ignores a piece that has moved; more places (section 4) |
| `scripts/duel/duel_match.gd` | `_next_round`: attach it in the `opts.party` block |
| `scripts/duel/duel_world.gd`, `duel_arenas.gd` | The network step only |
| `data/tuning.json` | NEW `party.heave` and `heave` in `party.fun` (added in `fun2`, read by `PartyRules.gag`) |

### `party_heave.gd`

State per thing: `{b, slot, by: {slot: true}, phase, t, from, yaw, v, hp_before, takeovers, riders}`.

1. **`grip(p, b, at) -> bool`**, installed as `SolidPieces.prop_grip`. Accept only `school == "telekinesis"`, `form == "bolt"`, no `mix`, `unique_pair`, `mark_motion`, `fixed_throw` or `school_trial`; `b` in `party_furniture`; `b.structure == null`, `b.node < 0`, not `topples`; `PartyRules.gag("heave")` and `PartyThrow.may_throw`. It also refuses `transmute_locked` and burning props.
   The call goes beside `var brk := breakable_of(col)`. If it accepts: skip `add_breakable` and `contact_prop`, let `energy_contact` draw the contact, then set `p.state = GONE`. A force bolt has one bounce, so without this one cast could lift the table and then grip the man behind it. Later copies from the same cast are ignored, not counted as blows. With the callable unset, every other room runs today's path.
2. **`_lift`**: save `hp`, set `hp = min(hp, 20)`, call `fresh_mess()`. The mess is one per prop and its 5.5 s clock starts at the first joint lost, so an old one would sink the pieces half a second after the smash. Put the body in kinematic mode with `PhysicsServer3D.body_set_mode(b.get_rid(), BODY_MODE_KINEMATIC)`, so contacts know it moves. Keep `LAYER_WORLD`: it is still cover, a target and a floor.
3. **`_hang(dt)`**: rise, turn, and re-check `may_throw` and `caster.f.state == "stand"` every step. `Caster.cast` and `DuelWard.raised` of the holder also call `_drop`.
4. **`_lock`**: `m.casters[slot].aim_at()`. If its collider is `b`, cast again from the hit point along `sight_dir` with `b` excluded. Then `t = flat distance / v`, `up = clamp(dy / t + 4.9 t, 0.8, 3.5)`. Record the riders (`f._ground_ray(...)` collider is `b`).
5. **`_fly(dt)`**: at release set `collision_layer = Breakable.LAYER_RUBBLE`. A wizard's parts and ground ray do not see that layer, so the solver never pushes him and a rider simply loses his floor. Bolts and the aim ray still see it. Each step, before moving, `cast_motion` the boxes of `SOLIDS` (6 for the table, 3 for the cabinet) along the step on `LAYER_WORLD | LAYER_BODY`, excluding itself and its riders. Move to the safe fraction of the first contact, then `_meet`. Loose rubble does not stop it, but a piece marked `cover` (a fallen column's stump) does.
6. **`_meet(hit)`**, in this order:
   - *Wizard, warded* (`DuelWard.covers(of, v)`): `SpellPhysics.pane`, `DuelWard.take(of, ward_cost(kg x v), at, "telekinesis")`, `_push` with half the momentum and `warded = true`.
   - *Wizard, open*: `m.credit(victim, slot)` first, then `Knockback._push`, then `apply_hit` with `nosever` and `SpellHits.damage_scale`. **The order matters.** `_strike_wizards` calls `fall` first, and `_push` then finds him `guarded` and lying and moves him at most 0.5 m/s. Here `_push` must do the felling: `P = clamp(shared momentum, 3.6 x M, 4.5 x M)`, above `knockback.hit_down_dv` (3.5). The shared momentum alone gives 2.7 m/s for both pieces (calc), which would only stagger him, so at medium power he gets the lower bound.
   - *Another standing prop* (the test in `FurnitureMess._may_strike`): `struck` once with at most `party.furniture_chain_max_J` (40), `chain_struck` set on both, so nothing chains further.
   - *Masonry*: no blow. A wall blow of 50 to 70 N s could open the building.
   - Always last: `b.struck(at, J, v.normalized())`. It emits `hit` before the collapse, which marks the blow as lethal for the wire. Never call `collapse` directly.
   - For 0.25 s take `LAYER_BODY` off the new pieces' mask. Otherwise 14 pieces born touching a man push him past every cap.
7. **`_drop`**: the same arc with no speed, still on `LAYER_WORLD`. On clear floor: `struck` with `J_MIN`, static mode, hit points restored, the new tile's `broke` connected.
8. **End of everything**: round over, court freed, caster gone, 3 s limit, or below the floor. Each has one exit, drop or burst. Nothing stays half held.

**Physics probe before anything else.** Kinematic mode on a `StaticBody3D` node is what `AnimatableBody3D` does by type, but this prop cannot change type, and Jolt's behaviour with a man on it or leaning on it is not proven here. If the probe fails, try `constant_linear_velocity` on the static body. If that fails, drop the elevator joke, not the feature.

### Look and sound

- **Telekinesis is a closed, still ring with a dark heart.** No wind, streaks, swirl or dust dragged along. Air never holds and never closes a ring. Build it with `VoxelShape.cube` and the school's palette, as `TetherFx` draws its grips.
- **Who did it.** The ring carries the holder's hat colour (`WizardLook.hat_color`) and as many notches as his seat number, so it reads in greyscale. A small copy sits at his wand tip through the hang, and his wand arm stays raised toward the thing. Reuse the pose of a charged spell if it fits; I did not check it.
- **The victim looks at it.** Heads of living wizards within 5 m turn to it, without touching their view or controls. `Fighter.gaze` exists but is skipped when the input carries `look`, so check that path.
- **Sound at the thing itself:** a grip tick, a wooden creak (deeper with weight), a low whump at release. The rest is the smash's own.
- **Off-screen warning:** one steady mark at the screen edge toward a held or flying thing that could reach you. No flashing.
- **Hint:** with a Telekinesis Bolt ready and a liftable thing under the crosshair, thin corner marks appear on it. This also explains why a bolt meant for a man took the table in front of him.
- **The caster's view:** a thing that fills the middle of his own screen fades for him only.
- **Reduced motion** (`court.prefers_reduced_motion()`): no rattle, no camera shake, a static ring that closes in one step, fewer pages. Timing and results are identical.

The smash itself belongs to the furniture collapse and the smash work in `fun3`. This item only gives it the right place, speed and direction.

## 3. Network (after the offline film is approved)

One new family, three rows for a throw and one more per takeover:

`["heave", prop index, phase, slot, position, yaw, velocity]`, phase `lift`, `throw` or `end`.

- `throw` is sent **at the lock**, 0.2 s before release, which hides ordinary delay. `end` is sent just before the final `hit` row, so the burst is in the right place. A drop that stands is `end` with zero velocity and no lethal `hit`.
- The guest animates the rise and the arc itself. It strikes nobody and stops its picture at the first solid thing. During the hang it may turn the thing by the holder's camera yaw, which every seat already receives.
- Queue it in `DuelWorld._pending`, not `_slams`: `drain` alternates those queues, and the order against `hit` must hold. Connect it in `bind`, as `PartySlide` is.
- `_valid`: party room, index in range and in the furniture group, seat in range, finite position inside the court, finite yaw, speed at most 12. At most 8 `heave` rows in a batch.
- Take the next free `DuelArenas.VERSION` **at merge**. It is 8 in `join`, and `apply` rejects a whole batch on one unknown row.
- Not checked: whether a player who reconnects into a new court gets the place of a moved prop. If not, a drop bursts in networked rooms. `DuelArenas.layout` hashes every prop's position, so also check that it is never compared after a drop has moved one.

## 4. Where the furniture stands

Today the only furniture is two tables and two cabinets at x = 7.75, behind the starts at x = 6. Your own table is about 14 m from the rival. **The throw cannot be judged like this, so placement is step 1.**

Keep the four pieces, since `test_party_furniture` uses them. Add, mirrored as always by `PLACES`:

- a tea table at `(0, 0, 3.9)` and its twin, between the columns on both sides of the fountain, 7.2 m from both starts;
- a cabinet at `(4.9, 0, 3.9)` and its twin, 4.1 m from the nearer start.

Skip an added piece that stands within 2.5 m of any spawn of this seat count; the spawns are set before `populate`, so every peer decides alike. The first `clear_lane` tests and film cameras may cross these places: check them. This changes the room's fingerprint (`DuelArenas.layout`).

Eight pieces is a guess at "enough". Measure: at least 3 of 8 still usable after 20 s with two players. In the open arena there are no new rounds, so lost furniture does not come back. Count first, then decide on returns.

## 5. Tuning (NEW, one key, all unmeasured)

`party.heave = {J_per_Ns: 57, v_max: 9, v_min: 4, rise_m: 0.9, rise_s: 0.3, hang_s: [0.5, 0.0055, 0.55, 0.9], lock_s: 0.2, turn_deg_s: 180, up_mps: [0.8, 3.5], floor_aim_m: 0.9, aim_min_m: 2.5, hp_held: 20, self_J: [0.2, 40, 60], push_dv: [3.6, 4.5], wound_J: [4, 26], opening_s: 2, in_air: 2, life_s: 3, takeovers: 2, spawn_clear_m: 2.5}`

## 6. Build steps

Start after the furniture (`join`) and the smash (`fun3`) are merged, and after `fun1` and `fun2`, which edit the same lines of `knockback.gd`. One owner for `solid_pieces.gd`, `party_furniture.gd` and `duel_world.gd`.

1. **Placement and probe.** Add the mid-court pieces. Move a table up, sideways and down by script with a man standing on it, one leaning on it and one beside it. Print his speed and height. *Go on only if nobody is thrown.*
2. **Grip, rise, lock, throw, burst.** Offline, the tea table only, behind `gag("heave")` and `not m.networked`. A plain ring. Print mass, `p0`, `v`, reach.
3. **Meeting a wizard.** Guarded, shielded, Ward on the pane, the thrower himself, credit. Print his speed and the time from contact to standing.
4. **Every ending.** Drop and stand, refusals, limits, 3 s, round over, `_undermined`, old mess.
5. **What is seen and heard.** Ring colour and notches, wand-tip ring, arm, heads, creak, hint, edge mark, reduced motion.
6. **Film and decide** (section 8). *Stop here if it is not funny.*
7. **The cabinet.** Weight is visible only with two different things.
8. **Taking it back.**
9. **Network rows.**
10. **Bots.** I found nothing about furniture in `scripts/duel/bot`. Feed a held or flying thing into `BotBrain.defend` as an aimed threat, with the ordinary reaction delay, so a bot sometimes answers too late.
11. **A light stool** through `tools/gen_furniture_art.py`, then the other social maps.

**First slice = steps 1 to 6:** courtyard, tea table, two seats, one machine. Ward, guard and shooting it down are inside the slice, because without them the throw is unfair and cannot be judged. The cabinet is step 7 even though its film is the best one: prove the mechanism on the simpler piece.

## 7. Tests: NEW `tests/test_party_heave.gd`

Add it to `tests/GATE.txt` and raise `tests/GATE.min` by its number of tests. Use real `SpellPhysics.bolt` bodies and real aim packets, as `test_party_throw._shot` does. Never set a contact or a speed.

1. A quarter turn of the camera during the hang changes the throw by a quarter turn. A turn after the lock changes nothing.
2. No mouse movement: it goes on along the first aim, not into the floor.
3. No Ward, Ward in front, Ward at the side: three different results, on the same seed.
4. A sidestep and a dash after the lock each leave the line at 3 m.
5. One ordinary medium bolt bursts it, hanging and flying. If it does not, lower `hp_held`.
6. A guarded man gets no wound and no longer down time. A free man is felled once, and stands within 0.2 s of a plain wall throw.
7. A table over two men strikes one. The thrower on the line is hit. Credit goes to the thrower.
8. A cup knocked off 5 s earlier, then a throw: all remaining joints are present 2 s after the smash and none hangs in the air.
9. A thing missed into a wall: no wall block loses a hit point.
10. Every opened hand: another spell, Ward, a blow on the caster, his death, his leaving. It stands, or bursts if a man is under it.
11. Its old floor tile breaks after it moved: nothing happens to it. A throw on the last step of a round leaves nothing behind.
12. Refusals: small drawing on the cabinet, caster on the table, burning table, third thing, first 2 s. Each shows its cue and lands today's blow.
13. Live bodies stay at or under `debris.live_max` (32). One table and one cabinet are 38 joints, so two bursts together go over; if pieces freeze in mid-air, delay the second ring by 0.4 s.
14. The same bolt in a ranked, exam, coop and non-party room gives exactly today's result, gag on or off (extend `test_fun_gate`).
15. Network: the guest's burst is within 0.3 m of the host's under delay; a malformed row is refused; an older version is refused.

Re-run `test_party_furniture`, `test_party_throw`, `test_party_slam_wire`, `test_fun_gate`.

## 8. Film list

Live capture from the side. **Not the round replay:** it does not hold a moving prop yet, and would show a man flattened by nothing or a finished table waiting at the burst point. When this item meets `replay_loose.gd`, record the held `Breakable` like a held wand and mark its pieces hidden until they are born.

Same start, seeded, 6 to 10 s each:

1. The table bursts on the rival, his hat lands last.
2. Thrown at a wall from too close: the caster stands in it.
3. Too short: it dies at the feet of a man who did not move.
4. It bursts on a Ward.
5. Broken in the air by an ordinary bolt.
6. Caster hit during the hang: it drops and stands.
7. The elevator: a man on the table rises, and it leaves without him.
8. With the cabinet: his cover walks away, and he looks up at it. **This is the clip to aim for.**
9. With taking back: the ring changes colour, both men look at the table, it comes back.
10. Three wizards: it misses its target and takes out the third.

**Pass:** five people who do not know the game, muted, phone width, one viewing. Four of five say who threw it and what he threw, and at least one of the first six takes makes most of them laugh. They can also say what the victim could have done. If only the smash is enjoyed, lengthen the hang before adding anything.

**One variant to film, not to build in:** the teapot alone stays in the ring for half a second after the smash, as if the hand forgot it, then drops.

**Dominance check, after step 9:** 20 rounds throwing only furniture against 20 rounds of ordinary play. Raise the alarm if furniture alone wins over 55%, or gives over a third of the knockouts.

## 9. Left out, and why

| Left out | Why |
| --- | --- |
| Carrying a thing with the Ray, and the tug of war | It hides the crosshair, is a shield, a ram and a roof at once, gives no warning before the blow, and needs steady position rows |
| Burst, Nova, Wall, Rune, Raise, Imbue on furniture | One rule teaches itself; eight do not. Burst would look like Air |
| A rigid body in flight | Section 2. It returns only if things must bounce or slide |
| A thrown table that lands whole on its feet | A good joke, but it needs sliding and a second outcome. The dropped table already gives it |
| The pot left behind as the default | It reaches the floor together with the smash, in another place, and leaves the collapse without its ending |
| Severed hands, hats, wands and rubble as ammunition | The slap from your own hand is stage 5 of the fun plan. Those are loose bodies, not Breakables, and need another grip |
| Statues, columns, wall blocks | Structure. Moving them changes the support graph |
| 19 m/s, from the older game | A joke becomes a projectile, with no time to answer |
| Ranked, cup, teams, coop, exams, campaign | Unchanged for now |
| New magic items | Guy, 30 December: not now |

## 10. What could still make this fail

- **Rarity.** Fewer than one furniture throw in three rounds is decoration, not a mechanic. Count it with `fun_census`.
- **Lost cover.** Whoever draws Telekinesis first may strip the court for everyone.
- **Stacked loss of control.** This item asks `guarded` everywhere, but bells and pulses do not. Measure throw, then table, then bell: no more than 3 s without control in any 10 s.
- **For the furniture owner, seen while reading:** `FurnitureMess._sweep` stops `_physics_process`. A piece still waiting in `_late` at that moment keeps `gravity_scale = 0` and hangs in the air. It needs a flush of `_late` before the sweep.
