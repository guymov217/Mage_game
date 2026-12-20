class_name Caster
extends Node
## The casting pipeline of one wizard (docs/DESIGN.md "מערכת ההטלה: ההנפה היא הקלט", "מהלך הטלה", "דקדוק הקסמים"):
## build steps 3 and 4 wired into the game. One per wizard, on his stroke source (CasterInput for the player; a bot will
## draw through the same signals).
##   While drawing (stroke_started .. release): every casting.live_read_s, when the pen has moved, Recognizer.live() reads
##   the part drawn since the last comma (~0.6 ms). Once the same school leads casting.live_stable_reads times in a row above
##   casting.color_confidence (or once above casting.live_sure_confidence), the trace's current part takes that school's
##   colour (data/schools.json); white-gold before.
##   The trace is in the world: the foe sees the same colour. A stop of casting.comma_pause_s blinks the line (trace.flash)
##   and starts a new part (the next glyph of a chain, or the ending after a charge): a chain reads in two colours; a part
##   that is still a straight flick keeps the previous part's colour (an ending is its glyph's own).
##   At the release (stroke_released): the whole stroke is one cast (glyph, dots, comma, second glyph, loops, charge,
##   ending, beam hold: the recognizer's stroke anatomy). Recognizer.recognize reads it, Grammar.cast composes the SpellSpec
##   (paying the ManaPool, remembering it in the CastContext), the trace's parts take their final glyphs' colours, and
##   `cast` is emitted with a CastEvent (spec, the RecognitionResult(s), the lock point, the wand's tip, the aim) for the
##   spell's execution (build step 5). Until then the release shows a placeholder: a flash at the wand's tip in the school
##   colour (CastFlash, no damage) and the spell's name above the caster in the player's language (SpellLabel, SpellNames).
##   A cancelled stroke casts nothing (CasterInput greys its trace). An Echo with nothing to repeat `fizzles`.
##   An Echo (a tap) is paid and recorded at the tap, but its repeated glyph shows in the world for casting.echo_preview_s
##   before `cast` goes out ("גם Echo מראה את הסמל שלו לפני שהוא יוצא"; CastEvent.out_time).
## Build step 7 ("מאנה, ריכוז וסיכון", "כשל הטלה", "פציעות משנות את ההטלה", "הטלה מעבר לשרביט": עמידה, ביטול):
##   MANA and FOCUS: his ManaPool steps on the physics clock (mana refills mana.regen_per_s from mana.regen_delay_s after a
##   cast; focus refills while he is not drawing and drains while he is); the release pays the SpellSpec's cost. Short of
##   mana the spell still goes out and the shortfall opens a bleeding wound on the casting forearm (blood.debt_*); at zero
##   mana a small Burst is the spark, paid in focus (Grammar). A blow drains focus by its damage (focus.hit_*), a fall
##   by focus.fall_drain; low focus shakes the line (CasterInput.tremor_frac).
##   FAILURE by the reading's confidence (Recognizer + Grammar: clean / mixture / crumble / backfire): the placeholder shows
##   it (CastFlash: a mixture in its two schools' colours, the trace too; a crumble small with falling crumbs; a backfire
##   bursting back on his wand, which loses wand.backfire_voxels; a perfect cast a white ring).
##   CANCEL: the middle button or Esc pays (1 - casting.cancel_mana_refund) of what the stroke drawn so far would have cost
##   and casting.cancel_focus_cost focus ("הקסם מתבטל ו-30% מהמאנה חוזרים", "כל ביטול עולה ריכוז"); the wand lost from the
##   hand costs nothing. `cancelled` tells what it cost.
##   STANCE at the release (CastBody.stance: standing / running / airborne) and his velocity go to the grammar.
##   INJURIES (CastBody): a cracked or broken casting arm shakes the line; a blow to the head makes the reading stricter
##   for injury.head_hit_s; bleeding slows focus; burning costs focus. A cut-off wand hand drops the wand and the other
##   hand catches it after casting.one_hand_catch_s (it casts from then on, as the off hand if it is); both hands gone:
##   `hands_lost` (the round is lost) and no stroke begins.
## The live game reads only the MVP's schools' symbols (data/schools.json mvp: "אסכולות: אש, מים, אדמה, אוויר, קרח,
## טלקינזיס"), so a mixture is always of two of them.
## Deterministic on the physics clock: the same strokes give the same specs (tests/test_ordan_casting.gd, test_ordan_mana.gd).

signal cast(ev: CastEvent)
signal fizzled(stroke: Stroke, lock_point: Vector3)
signal live_read(part: int, reading: Dictionary)
signal cancelled(stroke: Stroke, info: Dictionary)   ## {reason, mana_lost, focus_cost, estimate: SpellSpec or null}
signal hands_lost(wizard: Wizard)                     ## both hands gone: he cannot cast, the round is his loss
# (duel core stub, docs/tech/duel_core.md section 4; package A owns this file: draw-then-aim). `cast` keeps its meaning for
# every listener (DuelSpells.execute, CreatureDirector._cast, tests): the spell LEAVES THE WAND. A fired form (Bolt, Beam,
# Wall, Rune, Raise, Mark, Tether: casting.fired_forms) is paid and charged at the release (`charged`) and leaves at the
# fire click or by itself after casting.charge_max_s; an instant form (Burst, Nova, Imbue, Orbit) leaves at the release.
signal charged(ev: CastEvent)                         ## released, paid, the orb at the tip (ev.charged_at): free aim begins
signal charge_ended(ev: CastEvent, how: String)       ## "fired" | "auto" | "fizzled" (wand arm or wand lost) | "dropped" (round over)

var wizard: Wizard
var input: CasterInput
var recognizer: Recognizer
var ctx: CastContext
var pool: ManaPool
var show_placeholder := true        ## the flash and the name (off for silent tests)
var language := ""                  ## the name's language ("" = the player's, Loc.code())
var last_event: CastEvent
var events: Array[CastEvent] = []   ## every cast of this wizard (tests, replays)
var clock := 0.0                    ## physics time since attached
# live reading
var part := 0                       ## the trace part being drawn (0 = the first glyph)
var part_schools: Array[String] = []   ## the school each part was coloured with ("" = not yet)
var live_reads := 0
var live_us_total := 0
var live_us_max := 0
var last_reading: Dictionary = {}
var symbols: Array = []             ## the symbols his strokes are read against (the MVP's schools')
var last_cancel: Dictionary = {}
var head_hit_until := -1.0          ## the clock until which a blow to his head makes the reading stricter
var lost_hands := false
var ink_penalty := 0.0
var leech_penalty := 0.0
var focus_hits := 0                 ## blows that cost him focus (tests)
var velocity_avg := Vector3.ZERO   ## his velocity along the floor, smoothed over his gait (casting.velocity_avg_s)
## (duel core stub) the spell charged at his wand tip, waiting for the fire click (null: none). Package A.
var charge: ChargedSpell
## (duel core stub) while drawing, what releasing now would cost (the HUD's quill preview, package C reads it):
## {"school": String, "cost": float, "debt": float, "perfect": bool}; {} when nothing is read yet. Package A fills it.
var preview: Dictionary = {}
## Cancel reasons that cost nothing (nothing was chosen): the wand lost, a rune's hold, a dash (DESIGN "זינוק באמצע ציור
## מבטל את הציור בלי עלות מאנה"), the round's end.
const FREE_CANCEL := ["wand_lost", "held", "dodge", "round"]
var _was_down := false
var _catch_t := -1.0
var _lead := ""
var _lead_n := 0
var _next_read := 0.0
var _read_size := 0
var _paused := false
var _last_stroke: Stroke              ## the stroke of his last cast that was not an Echo (what an Echo shows before it goes out)
var _last_trace_result: RecognitionResult
var _pending: Array = []              ## Echoes shown and waiting to go out: [{ev, due, trace}]


## A caster for `ci`'s wizard: listens to its strokes.
static func attach(ci: CasterInput) -> Caster:
	var c := Caster.new()
	c.name = "Caster_" + ci.wizard.name
	c.input = ci
	c.wizard = ci.wizard
	c.recognizer = Recognizer.new()
	c.ctx = CastContext.new()
	c.pool = ManaPool.new()
	c.symbols = mvp_symbols()
	if c.wizard.f != null:
		c.wizard.f.hit_taken.connect(c._on_hit)
	ci.stroke_started.connect(c._on_started)
	ci.stroke_released.connect(c._on_released)
	ci.stroke_cancelled.connect(c._on_cancelled)
	ci.add_child(c)
	return c


## The symbols of the MVP's schools (data/schools.json mvp), in the schools' order.
static func mvp_symbols() -> Array:
	var out: Array = []
	var f := FileAccess.open("res://data/schools.json", FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	if d is Dictionary:
		for sc: Dictionary in d.get("schools", []):
			if bool(sc.get("mvp", false)):
				out.append(String(sc["symbol"]))
	return out


## What the recognizer is told about him now (the symbols he may draw, a ringing head).
func read_opts() -> Dictionary:
	var o := {}
	if ink_penalty > 0.0 or leech_penalty > 0.0:
		o["ink"] = ink_penalty
		o["leech"] = leech_penalty
	if not symbols.is_empty():
		o["symbols"] = symbols
	if head_hit():
		o["head_hit"] = true
	return o


func head_hit() -> bool:
	return clock < head_hit_until


func _physics_process(dt: float) -> void:
	clock += dt
	pool.drawing = input != null and input.drawing
	pool.bleeding = CastBody.bleeding(wizard)
	pool.step(dt)
	_echo_out()
	if wizard != null and is_instance_valid(wizard):
		wizard.set_mana_glow(pool.mana / maxf(Tuning.f("mana.max"), 1e-6))   # mana reads at the wand's tip
	if wizard == null or wizard.f == null:
		return
	# a fall costs focus once, as he goes down
	var down: bool = wizard.f.state == "down"
	if down and not _was_down:
		pool.fall()
	_was_down = down
	velocity_avg = velocity_avg.lerp(CastBody.velocity(wizard), clampf(dt / maxf(Tuning.f("casting.velocity_avg_s"), 1e-3), 0.0, 1.0))
	# the hand shakes the line: low focus, and the casting arm's bones (half of it filtered: "המזהה מסנן חצי מהרעד")
	if input != null:
		var side := CastBody.side_of(input.stroke.hand) if input.drawing and input.stroke != null else wizard.wand_side()
		input.tremor_frac = (pool.tremor_amplitude() + CastBody.injury_tremor(wizard, side)) * (1.0 - Tuning.f("injury.tremor_filter"))
	_hands(dt)


## A cut-off wand hand: the wand fell; the hand that is left catches it after casting.one_hand_catch_s ("השרביט נופל
## והקוסם תופס אותו ביד שנשארה תוך 0.5 שניות"). Both hands gone: he cannot cast and the round is lost.
func _hands(dt: float) -> void:
	var f := wizard.f
	if not lost_hands and CastBody.hands_left(wizard) == 0:
		lost_hands = true
		if input != null:
			input.can_cast = false
			if input.drawing:
				input.cancel("wand_lost")
		hands_lost.emit(wizard)
		return
	if lost_hands or wizard.held_wand() != null:
		_catch_t = -1.0
		return
	var w: Weapon = wizard._wand
	if w == null or not is_instance_valid(w) or w.holder != null:
		return
	# it fell from a hand that is gone (cut off, or hanging by a strip: Fighter.hang lets go too)
	if w.last_side == "" or CastBody.hand_there(wizard, w.last_side):
		return
	var keep := ""
	for sd: String in ["R", "L"]:
		if CastBody.hand_there(wizard, sd) and not f.arm_broken(sd) and f.weapons.get(sd) == null:
			keep = sd
	if keep == "":
		return
	if _catch_t < 0.0:
		_catch_t = 0.0
	_catch_t += dt
	if _catch_t >= Tuning.f("casting.one_hand_catch_s"):
		_catch_t = -1.0
		if f.pick_up(keep, w):
			for sd: String in f.fell_with_arm.keys():
				if f.fell_with_arm[sd] == w:
					f.fell_with_arm.erase(sd)



## A blow landed on him: focus drains by how hard it was ("ריכוז ... פגיעות"); one to the head makes the reading
## stricter for injury.head_hit_s ("מכה בראש: הקו מטושטש, והמזהה פחות סולח ל-15 שניות").
func _on_hit(_f: Fighter, res: Dictionary) -> void:
	var dmg := float(res.get("dmg", 0.0))
	var removed: Array = res.get("removed", [])
	if not (dmg > 0.0) and removed.is_empty() and not res.has("cracked") and not res.has("fractured"):
		return
	var rng := Tuning.arr("focus.hit_severity")
	var sev := clampf(dmg / maxf(Tuning.f("focus.hit_ref_dmg"), 1e-6), float(rng[0]), float(rng[1]))
	pool.hit(sev)
	focus_hits += 1
	if String(res.get("part_name", "")) == "head":
		head_hit_until = clock + Tuning.f("injury.head_hit_s")


func _process(_dt: float) -> void:
	if input != null and input.drawing and input.stroke != null and input.trace != null and is_instance_valid(input.trace):
		input.trace.set_blur(1.0 if head_hit() else 0.0)   # "מכה בראש: הקו מטושטש"
		_live()


func _on_started(_hand: int, _lock: Vector3) -> void:
	part = 0
	part_schools = [""]
	_lead = ""
	_lead_n = 0
	_next_read = 0.0
	_read_size = 0
	last_reading = {}  # No live glyph until this stroke has been recognized.
	_paused = false
	pool.begin_draw()
	SpellLabel.clear(wizard)   # the last spell's name goes as the next stroke begins


## The live reading and the comma's blink, once a frame while drawing.
func _live() -> void:
	var s := input.stroke
	var tr := input.trace
	var t := input.stroke_time()
	var last_t := s.times[s.times.size() - 1]
	# a stop of a comma's length: the line blinks and what comes next is a new part
	if t - last_t >= Tuning.f("casting.comma_pause_s"):
		if not _paused:
			_paused = true
			tr.flash()
			var np := tr.mark_part()
			if np != part:
				part = np
				part_schools.append("")
				_lead = ""
				_lead_n = 0
	else:
		_paused = false
	if t < _next_read or s.size() <= _read_size:
		return
	# the part drawn so far (the trace's own samples, screen px): long enough to read, and is it still a straight flick?
	var from: int = tr.part_starts[mini(part, tr.part_starts.size() - 1)]
	var length := 0.0
	for k in range(from + 1, tr.pts.size()):
		length += tr.pts[k].distance_to(tr.pts[k - 1])
	if length < Tuning.f("casting.live_min_len_frac") * s.screen_height():
		return
	_next_read = t + Tuning.f("casting.live_read_s")
	_read_size = s.size()
	var chord := tr.pts[tr.pts.size() - 1].distance_to(tr.pts[from])
	var straight := chord >= Tuning.f("casting.live_tail_straightness") * length
	if straight:
		# a flick (or the first stroke of a Z, a square's side): not a glyph yet; after a comma it is its glyph's ending
		if part > 0 and part_schools[part] == "" and part_schools[part - 1] != "":
			tr.set_part_color(part, tr.part_color(part - 1))
		return
	var t0 := Time.get_ticks_usec()
	var r := recognizer.live(s, read_opts())   # the symbols he may draw: the trace never takes a school he cannot cast
	var us := Time.get_ticks_usec() - t0
	live_reads += 1
	live_us_total += us
	live_us_max = maxi(live_us_max, us)
	last_reading = r
	live_read.emit(part, r)
	var sch := String(r.get("school", ""))
	if sch != "" and float(r.get("confidence", 0.0)) >= Tuning.f("casting.color_confidence"):
		if sch == _lead:
			_lead_n += 1
		else:
			_lead = sch
			_lead_n = 1
	else:
		_lead_n = 0
	var sure := _lead_n >= 1 and float(r.get("confidence", 0.0)) >= Tuning.f("casting.live_sure_confidence")
	if (_lead_n >= Tuning.i("casting.live_stable_reads") or sure) and part_schools[part] != _lead:
		part_schools[part] = _lead
		tr.set_part_color(part, school_color(_lead))


## A school's colour (data/schools.json; colour-blind safe: tools/palette_check.py).
static func school_color(id: String) -> Color:
	var c := String(Grammar.school(id).get("color", ""))
	return Color.html(c) if c != "" else Color.WHITE


## A dropped stroke: the doc's cancel (the middle button, or Esc) pays (1 - casting.cancel_mana_refund) of what the stroke
## drawn so far would have cost and casting.cancel_focus_cost focus; a wand lost from the hand, or a rune's control that takes
## his drawing ("held"), costs nothing.
func _on_cancelled(s: Stroke, _lock: Vector3) -> void:
	pool.drawing = false
	var reason := input.cancel_reason if input != null else "button"
	var info := {"reason": reason, "mana_lost": 0.0, "focus_cost": 0.0, "estimate": null, "time": clock}
	if not FREE_CANCEL.has(reason):   # (a lost wand, a rune's hold, a dash, the round's end drop it: nothing was chosen, no price)
		var est := estimate(s)
		var f0 := pool.focus
		info["mana_lost"] = pool.cancel(est)
		info["focus_cost"] = f0 - pool.focus
		info["estimate"] = est
	last_cancel = info
	cancelled.emit(s, info)


## What `s` would cast if it were released now (read and composed, nothing paid or remembered); null for nothing.
## A stroke that has not left the press (what the release would read as an Echo tap) is nothing yet: the cancel is a
## feint of a spell being DRAWN ("הקסם מתבטל ו-30% מהמאנה חוזרים"), so a press the player thinks better of costs no
## mana (it still costs the cancel's focus).
func estimate(s: Stroke) -> SpellSpec:
	if s == null or s.size() < 2:
		return null
	var r := recognizer.recognize(s, read_opts())
	if r.echo:
		return null
	_fill_ctx(s, r)
	pool.sync(ctx)
	return Grammar.compose(r, ctx)


func _fill_ctx(s: Stroke, _r: RecognitionResult) -> void:
	ctx.now = clock
	ctx.hand = s.hand
	ctx.dominant_hand = s.dominant_hand
	ctx.stance = CastBody.stance(wizard, velocity_avg)
	ctx.caster_velocity = velocity_avg if ctx.stance == CastContext.RUNNING else Vector3.ZERO
	ctx.burning = CastBody.burning(wizard)
	ctx.bleeding = pool.bleeding
	ctx.head_hit = head_hit()


## The release: the stroke is one cast.
func _on_released(s: Stroke, lock: Vector3) -> void:
	pool.drawing = false
	var t0 := Time.get_ticks_usec()
	var r := recognizer.recognize(s, read_opts())
	var us := Time.get_ticks_usec() - t0
	var tip := wizard.tip()
	var aim := lock - tip
	aim = aim.normalized() if aim.length() > 0.01 else Vector3(sin(wizard.face_yaw), 0.0, cos(wizard.face_yaw))
	_fill_ctx(s, r)
	ctx.aim_dir = aim
	var repeated := ctx.last_result
	var mana0 := pool.mana
	var focus0 := pool.focus
	var spec := Grammar.cast(r, ctx, pool)
	if spec == null:
		fizzled.emit(s, lock)
		return
	var ev := CastEvent.new()
	ev.caster = wizard
	ev.slot = wizard.slot
	ev.spec = spec
	ev.result = r
	ev.results = [r]
	if r.echo and repeated != null:
		ev.results.append(repeated)
	ev.stroke = s
	ev.lock_point = lock
	ev.lock_normal = input.lock_normal
	ev.tip = tip
	ev.aim_dir = aim
	ev.hand = s.hand
	ev.time = clock
	ev.recognize_us = us
	ev.name_local = SpellNames.of(spec, language)
	ev.mana_before = mana0
	ev.mana_after = pool.mana
	ev.focus_before = focus0
	ev.focus_after = pool.focus
	ev.stance = ctx.stance
	ev.velocity = ctx.caster_velocity
	ev.blood_debt = spec.blood_debt
	if spec.blood_debt > 0.0:
		ev.wound_bleed = _debt_wound(s.hand, spec.blood_debt)
	if bool(Grammar.extras(spec).get("wand_damage", false)):
		ev.wand_voxels_lost = _chip_wand()
	_final_colors(r, spec)
	last_event = ev
	events.append(ev)
	if r.echo and repeated != null:
		# an Echo shows its glyph above the wand for casting.echo_preview_s before it goes out ("גם Echo מראה את הסמל שלו
		# לפני שהוא יוצא", "מהירות בלי לאבד את הקסם"): the foe always reads what is coming. Paid and committed now.
		ev.out_time = clock + Tuning.f("casting.echo_preview_s")
		_pending.append({"ev": ev, "trace": _echo_preview(lock)})
		return
	ev.out_time = clock
	_last_stroke = s
	_last_trace_result = r
	_go_out(ev)


## The spell leaves the wand: the placeholder (flash and name) and `cast`.
func _go_out(ev: CastEvent) -> void:
	var spec := ev.spec
	if show_placeholder and wizard.get_parent() != null:
		CastFlash.spawn(wizard.get_parent(), ev.tip, spec.color, spec.size_class, ev.aim_dir, flash_look(spec))
		SpellLabel.spawn(wizard, ev.name_local, spec.color, language)
	cast.emit(ev)


## The repeated spell's glyph, redrawn in the world where he draws (the trace's place in front of the wand), in its final
## colours, held until the Echo goes out.
func _echo_preview(lock: Vector3) -> WandTrace:
	if _last_stroke == null or wizard.get_parent() == null:
		return null
	# (not WandTrace.start: nothing is being drawn, so the wand does not conduct it and no thread runs to a pen)
	var tr := WandTrace.new()
	tr.name = "EchoGlyph"
	wizard.get_parent().add_child(tr)
	tr.begin(wizard, lock, _last_stroke)
	tr.centre_px = tr.box_centre()
	tr.flash()
	if _last_trace_result != null:
		for i in tr.part_count():
			var g: RecognitionResult.Glyph = _last_trace_result.glyphs[mini(i, _last_trace_result.glyphs.size() - 1)] if not _last_trace_result.glyphs.is_empty() else null
			var sch := Grammar.school_of(g) if g != null else ""
			if sch != "":
				tr.set_part_color(i, school_color(sch))
	return tr


## Echoes whose preview is over go out (from the wand where it is now).
func _echo_out() -> void:
	while not _pending.is_empty() and clock + 1e-6 >= float((_pending[0]["ev"] as CastEvent).out_time):
		var p: Dictionary = _pending.pop_front()
		var ev: CastEvent = p["ev"]
		if wizard != null and is_instance_valid(wizard):
			ev.tip = wizard.tip()
			var aim := ev.lock_point - ev.tip
			if aim.length() > 0.01:
				ev.aim_dir = aim.normalized()
		var tr: WandTrace = p["trace"]
		if tr != null and is_instance_valid(tr):
			tr.release()
		_go_out(ev)


## (duel core stub) Whether `form` waits charged at the tip for the fire click (casting.fired_forms) or leaves at the release.
static func is_fired_form(form: String) -> bool:
	return (Tuning.arr("casting.fired_forms") as Array).has(form)


## (duel core stub, package A) Fire the charged spell at the point under his crosshair (or `at`: {point, normal}): `cast`
## goes out from where the tip is now. False when nothing is charged or he may not fire by hand (his Ward up, a hold).
## The auto-fire at casting.charge_max_s is NOT this check (Guy, 20 Dec): it leaves under a held Ward too, and the spell
## never strikes its own caster's pane or body (docs/tech/duel_core.md 4.2).
func fire(_at: Dictionary = {}) -> bool:
	return false


## (duel core stub, package A) The charged spell is gone without leaving (the round ended: "dropped"; his wand arm cut off:
## "fizzled"). Its mana stays paid.
func drop_charge(_how: String) -> void:
	pass


## An Echo shown and not yet gone out (tests, the HUD).
func echo_pending() -> bool:
	return not _pending.is_empty()


## The release shows what was read: each part of the trace in its glyph's colour (a part past the last glyph, the
## ending after a charge, in the last glyph's). A mixture's line runs from its school's colour into the runner-up's.
func _final_colors(r: RecognitionResult, spec: SpellSpec = null) -> void:
	var tr := input.last_trace
	if tr == null or not is_instance_valid(tr) or r.glyphs.is_empty():
		return
	for i in tr.part_count():
		var g: RecognitionResult.Glyph = r.glyphs[mini(i, r.glyphs.size() - 1)]
		var sch := Grammar.school_of(g)
		if sch != "":
			tr.set_part_color(i, school_color(sch))
	if spec != null and spec.quality == RecognitionResult.Quality.MIXTURE and spec.payload != "" and spec.payload != spec.subject:
		tr.set_part_gradient(0, school_color(spec.subject), school_color(spec.payload))


## How the placeholder flash shows the cast: the second school (a mixture's or a chain's payload), the quality, perfect.
static func flash_look(spec: SpellSpec) -> Dictionary:
	var look := {"quality": spec.quality, "perfect": spec.perfect}
	if spec.payload != "" and spec.payload != spec.subject:
		look["second"] = school_color(spec.payload)
	return look


## Casting in debt ("הטלה בחוב"): the shortfall opens a bleeding wound on the casting forearm, through Wrecksmith's own
## bleeding (VoxelPart.bleed; it clots and drains his blood as any wound does). Returns the bleed opened.
func _debt_wound(hand: int, debt: float) -> float:
	var side := CastBody.side_of(hand)
	if wizard.f == null or not wizard.f.arm.has(side):
		return 0.0
	var fore: VoxelPart = wizard.f.arm[side].fore
	if fore == null or not is_instance_valid(fore) or fore.severed:
		return 0.0
	var b := debt * Tuning.f("blood.debt_bleed_per_mana")
	fore.bleed += b
	# the wound on the outside of the forearm (the alive voxel farthest out along its local x)
	var lps := fore.local_positions()
	var best := Vector3.ZERO
	var bx := -INF
	for i in lps.size():
		if fore.alive[i] and lps[i].x > bx:
			bx = lps[i].x
			best = lps[i]
	fore.wound(best, Tuning.f("blood.debt_wound_m"), "blood")
	return b


## A backfire ("תקלה בקצה השרביט: ... והשרביט מאבד ווקסלים"): the wand's tip loses wand.backfire_voxels, never below
## wand.min_voxels. Returns how many came off.
func _chip_wand() -> int:
	var w := wizard.held_wand()
	if w == null:
		return 0
	var n := mini(Tuning.i("wand.backfire_voxels"), w.alive_count() - Tuning.i("wand.min_voxels"))
	var gone := 0
	for k in maxi(n, 0):
		var top := -1
		var ty := -INF
		for i in w.vox.size():
			if w.alive[i] and float(w.vox[i][1]) > ty:
				ty = float(w.vox[i][1])
				top = i
		if top < 0:
			break
		w.remove_voxels([top])
		gone += 1
	return gone
