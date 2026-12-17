extends Node
## The wand conducts the glyph (docs/DESIGN.md "היריב עדיין קורא את הקסם", Guy's decision; WandConduct): while the M and
## its flick are drawn through the real input path (Input.parse_input_event, the probe's timing: tests/ordan_magister.gd),
## the wand's tip traces the glyph small, the same way round as the glyph, through the physical arm; the wand keeps
## pointing roughly at the locked point; a thread of light runs from the tip to the pen's point and fades with the trace;
## released, the arm is back in its stance within half a second. The stroke itself is untouched (the probe's STROKE md5).

var t

## The probe's M and flick (tests/ordan_magister.gd GLYPH): px at 900 high from the crosshair, the time each is reached.
const GLYPH := [[0.0, Vector2(0, 0)], [0.22, Vector2(0, -210)], [0.44, Vector2(95, -80)], [0.66, Vector2(190, -210)], [0.88, Vector2(190, 0)],
	[0.98, Vector2(190, 0)], [1.10, Vector2(280, -75)]]
const HOLD := 0.15
## The md5 of the ordan_magister probe's STROKE lines (both strokes, "STROKE <json>\n" each) before the wand conducted:
## the conducting must not change a sample, a time or a point of them.
const PROBE_STROKE_MD5 := "07fe4d3b58eaf9815ade315dd248bec7"

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _court(lefty := false) -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	if lefty:
		c.caster.dominant_hand = Stroke.Hand.LEFT
	return c

func _done(c: Courtyard) -> void:
	if c.caster != null and c.caster.drawing:
		c.caster.release()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	c.queue_free()
	Physique.forced = ""

func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0

func _button(b: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)

func _motion(rel_vp: Vector2) -> void:
	if rel_vp.length_squared() < 1e-8:
		return
	var ev := InputEventMouseMotion.new()
	ev.relative = rel_vp * _win_k()
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)

## The glyph drawn the other way across (a mirrored M: it runs out to the wand hand's side instead of across the body).
static var mirror_x := false

static func glyph_at(s: float, k: float) -> Vector2:
	var p := _glyph_at(s, k)
	return Vector2(-p.x, p.y) if mirror_x else p

static func _glyph_at(s: float, k: float) -> Vector2:
	var prev: Array = GLYPH[0]
	for q: Array in GLYPH:
		if s <= float(q[0]):
			var span := float(q[0]) - float(prev[0])
			var u := 1.0 if span <= 0.0 else clampf((s - float(prev[0])) / span, 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			return (prev[1] as Vector2).lerp(q[1], u) * k
		prev = q
	return (GLYPH[GLYPH.size() - 1][1] as Vector2) * k

static func glyph_len() -> float:
	return float(GLYPH[GLYPH.size() - 1][0])


## Draws the M and the flick with the wand's button through Input (or, `bot`, straight into CasterInput.pen_to: no mouse),
## one move a frame, holds, lets go; records each frame while drawing: the tip and the hand on the glyph's plane, the pen's
## point on it (from its middle), the wand's angle off the locked point. `mid_hit` (a Callable) runs once halfway.
func _draw_m(c: Courtyard, bot := false, mid_hit: Callable = Callable(), delay := 0.0) -> Dictionary:
	var ci := c.caster
	var a: Wizard = c.wizards[0]
	var btn := MOUSE_BUTTON_LEFT if ci.dominant_hand == Stroke.Hand.LEFT else MOUSE_BUTTON_RIGHT
	var k := get_viewport().get_visible_rect().size.y / 900.0
	var rec := {"tip": [], "pen": [], "hand": [], "off_deg": [], "thread": [], "cancelled": false, "max_step": 0.0}
	if bot:
		ci.begin(ci.wand_hand())
	else:
		_button(btn, true)
	await _frames(1)
	var tr := ci.trace
	rec.trace = tr
	if delay > 0.0:
		await _frames(int(delay * Engine.physics_ticks_per_second))
	var prev := Vector2.ZERO
	var s := 0.0
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var hit_done := false
	var last_tip := Vector3.INF
	while s <= glyph_len() + 1e-6:
		var p := glyph_at(s, k)
		if bot:
			if ci.drawing:
				ci.pen_to(ci.pen + (p - prev))
		else:
			_motion(p - prev)
		prev = p
		await _frames(1)
		s += dt
		if not hit_done and mid_hit.is_valid() and s >= glyph_len() * 0.45:
			hit_done = true
			await mid_hit.call()
		if not ci.drawing:
			rec.cancelled = true
			break
		if tr == null or not is_instance_valid(tr) or tr.pts.is_empty() or a.held_wand() == null:
			continue
		var bx := tr.global_transform.basis.orthonormalized()
		var tip := a.tip()
		var hand := a.f.hand_world(a.wand_side())
		var q := tr.pts[tr.pts.size() - 1] - tr.crosshair   # (the pen's own path on the glyph: from where it started)
		var pen_l := Vector3(q.x, -q.y, 0.0) * tr.m_per_px
		rec.tip.append(Vector2(bx.x.dot(tip), bx.y.dot(tip)))
		rec.hand.append(Vector2(bx.x.dot(hand), bx.y.dot(hand)))
		rec.pen.append(Vector2(pen_l.x, pen_l.y))
		rec.off_deg.append(a.conduct.off_deg)
		rec.want = rec.get("want", [])
		rec.want.append(Vector2(bx.x.dot(a.conduct.off), bx.y.dot(a.conduct.off)))
		rec.thread.append(a.conduct.thread_core.visible)
		if last_tip != Vector3.INF:
			rec.max_step = maxf(rec.max_step, tip.distance_to(last_tip))
		last_tip = tip
	if ci.drawing:
		await _frames(int(HOLD * Engine.physics_ticks_per_second))
		if bot:
			ci.release()
		else:
			_button(btn, false)
		await _frames(1)
	rec.stroke = stroke_md5(ci.last_stroke) if ci.last_stroke != null else ""
	rec.stroke_d = ci.last_stroke.to_dict() if ci.last_stroke != null else {}
	return rec


## Pearson correlation of two series after removing their means.
static func corr(xs: Array, ys: Array) -> float:
	var n := mini(xs.size(), ys.size())
	if n < 3:
		return 0.0
	var mx := 0.0
	var my := 0.0
	for i in n:
		mx += float(xs[i])
		my += float(ys[i])
	mx /= n
	my /= n
	var sxy := 0.0
	var sxx := 0.0
	var syy := 0.0
	for i in n:
		var dx := float(xs[i]) - mx
		var dy := float(ys[i]) - my
		sxy += dx * dy
		sxx += dx * dx
		syy += dy * dy
	return sxy / sqrt(maxf(1e-12, sxx * syy))

static func comp(v: Array, axis: int) -> Array:
	var out := []
	for p: Vector2 in v:
		out.append(p.x if axis == 0 else p.y)
	return out

static func span(v: Array) -> float:
	if v.is_empty():
		return 0.0
	return float(v.max()) - float(v.min())


func _report(rec: Dictionary, what: String) -> Dictionary:
	var cx := corr(comp(rec.tip, 0), comp(rec.pen, 0))
	var cy := corr(comp(rec.tip, 1), comp(rec.pen, 1))
	var hx := corr(comp(rec.hand, 0), comp(rec.pen, 0))
	var hy := corr(comp(rec.hand, 1), comp(rec.pen, 1))
	var ax := span(comp(rec.tip, 0))
	var ay := span(comp(rec.tip, 1))
	var px := span(comp(rec.pen, 0))
	var py := span(comp(rec.pen, 1))
	var mo: float = rec.off_deg.max() if not rec.off_deg.is_empty() else 0.0
	print("   %s: tip corr x %.3f y %.3f (hand %.3f %.3f); tip figure %.3f x %.3f m (glyph %.2f x %.2f m); max off the lock %.1f deg; max tip step %.4f m/step; %d frames" % [what, cx, cy, hx, hy, ax, ay, px, py, mo, rec.max_step, rec.tip.size()])
	return {"cx": cx, "cy": cy, "ax": ax, "ay": ay, "max_off": mo}


## The probe's timing: the M starts DRAW_1 - LOCK_1 after the press (the arm still on its way up from the stance).
const PROBE_DELAY := 0.1

## The same draw with the conducting off (aim.conduct_scale 0): what the arm does by itself (rising to point the wand).
func _unconducted(lefty := false, delay := PROBE_DELAY) -> Dictionary:
	var keep: float = Tuning.f("aim.conduct_scale")
	(Tuning._table["aim.conduct_scale"] as Dictionary).value = 0.0
	var c := _court(lefty)
	await _steps(90)
	var rec := await _draw_m(c, false, Callable(), delay)
	(Tuning._table["aim.conduct_scale"] as Dictionary).value = keep
	_done(c)
	await _steps(2)
	return rec

static func minus(a: Array, b: Array) -> Array:
	var out := []
	for i in mini(a.size(), b.size()):
		out.append((a[i] as Vector2) - (b[i] as Vector2))
	return out

## Two strokes the same sample for sample: every point, time and field but `caster` (his own torso on the screen at the
## lock: Stroke.caster_screen, for a tail turned back at him), which the arm's own weight moving him may shift a little.
static func same_samples(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or a.size() != b.size():
		return false
	for k: String in a:
		if k != "caster" and JSON.stringify(a[k]) != JSON.stringify(b.get(k)):
			return false
	return true

static func stroke_md5(s: Stroke) -> String:
	return ("STROKE " + JSON.stringify(s.to_dict()) + "\n").md5_text()


func test_the_wand_tip_traces_the_glyph_small_through_the_arm() -> void:
	var c := _court()
	await _steps(90)
	var rec := await _draw_m(c, false, Callable(), PROBE_DELAY)
	_done(c)
	await _steps(2)
	var base := await _unconducted()
	var r := _report(rec, "conducting, the probe's timing")
	_report(base, "not conducting (the arm alone)")
	var part := {"tip": minus(rec.tip, base.tip), "pen": rec.pen, "hand": minus(rec.hand, base.hand), "off_deg": rec.off_deg, "max_step": 0.0}
	var rc := _report(part, "what the conducting adds")
	t.check(r.cx >= 0.8 and r.cy >= 0.8, "the tip's path on the glyph's plane follows the pen's (corr x %.3f, y %.3f)" % [r.cx, r.cy])
	t.check(rc.cx >= 0.8 and rc.cy >= 0.8, "and what the conducting adds to it does too (corr x %.3f, y %.3f)" % [rc.cx, rc.cy])
	t.check(rc.ax > 0.08 and rc.ax < 0.25 and rc.ay > 0.08 and rc.ay < 0.25, "the tip's figure is small, a hand's size (%.3f x %.3f m)" % [rc.ax, rc.ay])
	t.check(r.max_off <= Tuning.f("aim.conduct_max_off_deg"), "the wand keeps within %.0f degrees of the locked point throughout (%.1f)" % [Tuning.f("aim.conduct_max_off_deg"), r.max_off])
	t.check(rec.max_step < 0.025, "calm: the tip never jumps (%.4f m in a step at most)" % rec.max_step)
	t.check(not rec.thread.has(false) and rec.thread.size() > 100, "the thread is there all the while he draws")
	t.check(same_samples(rec.stroke_d, base.stroke_d), "the stroke is the same point for point, time for time, with the wand conducting or not")


## Locked and held a moment first (the arm already up on the point): the tip's own path is the glyph's, small.
func test_with_the_arm_already_up_the_tip_draws_the_glyph() -> void:
	var c := _court()
	await _steps(90)
	var rec := await _draw_m(c, false, Callable(), 0.5)
	var r := _report(rec, "conducting, the arm up first")
	t.check(r.cx >= 0.85 and r.cy >= 0.8, "the tip's path follows the pen's (corr x %.3f, y %.3f)" % [r.cx, r.cy])
	t.check(r.ax > 0.08 and r.ax < 0.3 and r.ay > 0.08 and r.ay < 0.3, "a small figure (%.3f x %.3f m)" % [r.ax, r.ay])
	t.check(r.max_off <= Tuning.f("aim.conduct_max_off_deg"), "near the locked point (%.1f deg)" % r.max_off)
	_done(c)


## The thread of light: from the tip to the pen's point on the glyph, in the trace's colour (its hook too), fading with it on
## the release and gone with it; grey on a cancel.
func test_the_thread_runs_from_the_tip_to_the_pen_and_fades_with_the_trace() -> void:
	var c := _court()
	await _steps(90)
	var a: Wizard = c.wizards[0]
	var ci := c.caster
	var cd := a.conduct
	t.check(not cd.thread_core.visible and not cd.tip_glow.visible, "no thread before a stroke")
	_button(MOUSE_BUTTON_RIGHT, true)
	await _frames(2)
	for i in 30:
		_motion(Vector2(3, -4))
		await _frames(1)
	var tr := ci.trace
	t.check(cd.thread_core.visible and cd.thread_halo.visible and cd.tip_glow.visible, "drawing: the thread and the tip's glow are there")
	t.check(cd.thread_core.get_parent() == cd and cd.thread_core.layers == 1 and cd.thread_core.top_level, "in the world (visual layer 1): the foe sees it")
	var xf := cd.thread_core.global_transform
	var end_a := xf * Vector3(0, -0.5, 0)
	var end_b := xf * Vector3(0, 0.5, 0)
	var pen_w := tr.world_of(tr.pts[tr.pts.size() - 1])
	t.check(end_a.distance_to(a.tip()) < 0.02 and end_b.distance_to(pen_w) < 0.02, "from the wand's tip (%.3f m) to the pen's point on the glyph (%.3f m)" % [end_a.distance_to(a.tip()), end_b.distance_to(pen_w)])
	t.check(cd.tip_glow.global_position.distance_to(a.tip()) < 0.02, "the glow on the tip")
	t.check(cd.thread_color().is_equal_approx(tr.color), "in the trace's colour")
	tr.set_trace_color(Color(1.0, 0.35, 0.1))
	await _frames(1)
	var tint: Color = (cd.thread_core.material_override as ShaderMaterial).get_shader_parameter("tint")
	t.check(Color(tint.r, tint.g, tint.b).is_equal_approx(Color(1.0, 0.35, 0.1)), "set_trace_color tints the thread too")
	_button(MOUSE_BUTTON_RIGHT, false)
	await _frames(int(0.2 * 120))
	var fade_mid: float = (cd.thread_core.material_override as ShaderMaterial).get_shader_parameter("fade")
	t.check(cd.thread_core.visible and fade_mid < 0.7 and fade_mid > 0.2, "released, it fades with the trace (%.2f at 0.2 s)" % fade_mid)
	await _frames(int(0.35 * 120))
	t.check(not is_instance_valid(tr) and not cd.thread_core.visible and not cd.tip_glow.visible, "gone with the trace")
	# Cancelled: grey, as the trace.
	_button(MOUSE_BUTTON_RIGHT, true)
	await _frames(2)
	for i in 10:
		_motion(Vector2(4, 2))
		await _frames(1)
	ci.cancel()
	await _frames(1)
	var grey := Color.hex((Tuning.i("trace.cancel_hex") << 8) | 0xff)
	tint = (cd.thread_core.material_override as ShaderMaterial).get_shader_parameter("tint")
	t.check(cd.thread_core.visible and Color(tint.r, tint.g, tint.b).is_equal_approx(grey), "cancelled, the thread turns grey with the trace")
	_button(MOUSE_BUTTON_RIGHT, false)
	await _frames(70)
	t.check(not cd.thread_core.visible, "and fades out")
	_done(c)


## Released, the arm goes back to the calm stance within half a second.
func test_released_the_arm_is_back_in_its_stance_within_half_a_second() -> void:
	var c := _court()
	await _steps(150)
	var a: Wizard = c.wizards[0]
	var rest_h := a.f.hand_world("R") - a.f.torso.global_position
	var rest_t := a.tip() - a.f.torso.global_position
	await _draw_m(c, false, Callable(), PROBE_DELAY)
	var settle := -1.0
	var h_at := 0.0
	var tip_at := 0.0
	for i in 120:
		await _frames(1)
		var dh := (a.f.hand_world("R") - a.f.torso.global_position).distance_to(rest_h)
		var dt_ := (a.tip() - a.f.torso.global_position).distance_to(rest_t)
		if dh < 0.04 and dt_ < 0.06:
			if settle < 0.0:
				settle = float(i + 1) / 120.0
		else:
			settle = -1.0
		if i == 59:
			h_at = dh
			tip_at = dt_
	print("   back in the stance %.3f s after the release; at 0.5 s the hand %.3f m and the tip %.3f m from where they rested" % [settle, h_at, tip_at])
	t.check(a.conduct.off.length() < 0.005 and a.aim_point == null, "the conducting is over (%.4f m left)" % a.conduct.off.length())
	t.check(h_at < 0.04 and tip_at < 0.06, "half a second after the release the hand (%.3f m) and the tip (%.3f m) are back where they rested" % [h_at, tip_at])
	t.check(settle >= 0.0 and settle <= 0.5, "settled within 0.5 s (%.3f s)" % settle)
	_done(c)


## A left-hander's wand is in his left hand: the same motion, from the left arm (the right one keeps still). At the probe's
## timing his arm is still coming up onto the point as the M starts, as a right-hander's is: what the conducting adds is the
## glyph; with the arm up first, the tip's own path is.
func test_a_left_hander_conducts_with_his_left_hand() -> void:
	var c := _court(true)
	await _steps(90)
	var a: Wizard = c.wizards[0]
	t.eq(a.wand_side(), "L", "the wand in his left hand")
	var r_hand0 := a.f.hand_world("R") - a.f.torso.global_position
	var rec := await _draw_m(c, false, Callable(), PROBE_DELAY)
	var r_moved := (a.f.hand_world("R") - a.f.torso.global_position).distance_to(r_hand0)
	_done(c)
	await _steps(2)
	var base := await _unconducted(true)
	var r := _report(rec, "left hand, the probe's timing")
	var part := {"tip": minus(rec.tip, base.tip), "pen": rec.pen, "hand": minus(rec.hand, base.hand), "off_deg": rec.off_deg, "max_step": 0.0}
	var rc := _report(part, "left hand, what the conducting adds")
	t.check(rc.cx >= 0.8 and rc.cy >= 0.8, "what the conducting adds to the left wand's tip follows the pen (corr x %.3f, y %.3f)" % [rc.cx, rc.cy])
	t.check(rc.ax > 0.06 and rc.ax < 0.25 and rc.ay > 0.06 and rc.ay < 0.3, "a small figure (%.3f x %.3f m)" % [rc.ax, rc.ay])
	t.check(r.max_off <= Tuning.f("aim.conduct_max_off_deg"), "near the locked point (%.1f deg)" % r.max_off)
	t.check(rec.max_step < 0.025, "calm (%.4f m in a step at most)" % rec.max_step)
	t.check(r_moved < 0.08, "the empty right hand stays by his side (%.3f m)" % r_moved)
	t.check(same_samples(rec.stroke_d, base.stroke_d), "the stroke is the same with the wand conducting or not")
	c = _court(true)
	await _steps(90)
	var up := await _draw_m(c, false, Callable(), 0.8)
	var ru := _report(up, "left hand, the arm up first")
	t.check(ru.cx >= 0.8 and ru.cy >= 0.8, "with his arm up first the left tip's own path follows the pen (corr x %.3f, y %.3f)" % [ru.cx, ru.cy])
	t.check(ru.max_off <= Tuning.f("aim.conduct_max_off_deg"), "near the locked point (%.1f deg)" % ru.max_off)
	_done(c)


## The wand's forearm cracked (fair blows, as Wrecksmith's arm-crack test): the arm still conducts, calmly and within
## bounds (the arm's own sag is Fighter's; the recognizer's tremor is phase 2's).
func test_with_the_wand_forearm_cracked_the_motion_stays_bounded() -> void:
	var c := _court()
	await _steps(60)
	var a: Wizard = c.wizards[0]
	var fo: VoxelPart = a.f.arm.R.fore
	var k := 0
	while fo.fracture == 0 and k < 40:
		fo.hp = 1000.0
		var gt := fo.global_transform
		var bz := gt.basis.orthonormalized() * Vector3(0, 0, 1)
		a.f.apply_hit(fo, {"impulse": 19.0, "type": "blunt", "hardness": 0.9, "heavy": 0.0, "point": gt * Vector3(0, 0, fo.half_ext.z), "dir": -bz})
		await _steps(3)
		k += 1
	t.check(fo.fracture >= 1, "the forearm's bone is cracked (level %d after %d blows)" % [fo.fracture, k])
	await _steps(int((Fighter.ARM_CRACK_GRACE + 0.3) * 120))
	if a.held_wand() == null or not a.f.alive or a.f.state != "stand":
		t.check(false, "(he dropped the wand or fell: %s)" % a.f.state)
		_done(c)
		return
	var rec := await _draw_m(c, false, Callable(), PROBE_DELAY)
	var r := _report(rec, "forearm cracked (level %d)" % fo.fracture)
	t.check(rec.max_step < 0.04, "no flail: the tip never jumps (%.4f m in a step)" % rec.max_step)
	t.check(r.ax < 0.35 and r.ay < 0.35, "the tip's figure stays small (%.3f x %.3f m)" % [r.ax, r.ay])
	t.check(r.cx > 0.5 or fo.fractured, "it still conducts, more weakly (corr x %.3f)" % r.cx)
	_done(c)


## The wand's forearm cut off in the middle of the M: the stroke is cancelled (step 2's rule), the conducting stops and
## the thread goes with the trace, and nothing errors.
func test_the_wand_forearm_severed_mid_stroke_cancels_and_the_conducting_stops() -> void:
	var c := _court()
	await _steps(60)
	var a: Wizard = c.wizards[0]
	var ci := c.caster
	var can := []
	ci.stroke_cancelled.connect(func(s: Stroke, at: Vector3) -> void: can.append(s))
	var cut := func() -> void:
		var fo: VoxelPart = a.f.arm.R.fore
		var k := 0
		while a.f.weapons.get("R") != null and k < 16:
			fo.hp = 1000.0
			var side := (fo.global_position - a.f.torso.global_position)
			side.y = 0.0
			side = side.normalized().rotated(Vector3.UP, float(k) * 2.4)
			var p := fo.global_position + side * (maxf(fo.half_ext.x, fo.half_ext.z) + 0.02)
			a.f.apply_hit(fo, {"impulse": 30.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": -side, "blast": p, "blast_r": 0.14, "blast_power": 40.0, "blast_radius": 1.0})
			k += 1
			await _steps(3)
	var rec := await _draw_m(c, false, cut, PROBE_DELAY)
	t.check(rec.cancelled and can.size() == 1 and not ci.drawing, "the stroke is cancelled with the wand gone")
	await _steps(10)
	t.check(a.conduct.tip_offset() == Vector3.ZERO and a.aim_point == null, "the conducting stops")
	t.check(not a.conduct.thread_core.visible and not a.conduct.tip_glow.visible, "no thread without a wand")
	var m := a.drive_input()
	t.check(m.has("main") and m.has("off"), "his arms are told the stance again")
	await _steps(60)
	t.check(not a.conduct.thread_core.visible, "nor after")
	_done(c)


## A bot (no mouse: its pen straight into CasterInput.pen_to) gets the same motion from the same samples.
func test_a_bot_draws_the_same_motion() -> void:
	var runs := []
	for bot in [false, true]:
		var c := _court()
		await _steps(90)
		runs.append(await _draw_m(c, bot, Callable(), PROBE_DELAY))
		_done(c)
		await _steps(2)
	var worst := 0.0
	for i in mini(runs[0].tip.size(), runs[1].tip.size()):
		worst = maxf(worst, (runs[0].tip[i] as Vector2).distance_to(runs[1].tip[i]))
	print("   the bot's tip from the mouse's: %.6f m at most, %d / %d samples" % [worst, runs[1].tip.size(), runs[0].tip.size()])
	t.check(runs[1].tip.size() == runs[0].tip.size() and worst < 0.005, "a bot drawing the same samples moves the wand the same (%.5f m apart at most)" % worst)
	var r := _report(runs[1], "bot")
	t.check(r.cx >= 0.8 and r.cy >= 0.8, "the bot's wand conducts (corr x %.3f, y %.3f)" % [r.cx, r.cy])
	# (The bot's stroke has one more sample at its start - its pen standing a frame on the crosshair - so the samples are
	# not one for one; the pen's path is the same, and what it reads is.)
	var rz := Recognizer.new()
	var g0 := rz.recognize(Stroke.from_dict(runs[0].stroke_d))
	var g1 := rz.recognize(Stroke.from_dict(runs[1].stroke_d))
	var s0 := ",".join(g0.glyphs.map(func(g: RecognitionResult.Glyph) -> String: return g.symbol)) + "/" + g0.ending
	var s1 := ",".join(g1.glyphs.map(func(g: RecognitionResult.Glyph) -> String: return g.symbol)) + "/" + g1.ending
	t.check(s0 == s1 and not g0.glyphs.is_empty(), "and its stroke reads the same (%s, %s)" % [s0, s1])


## The ordan_magister probe's two strokes before the wand conducted (the M and the flick standing, then walking): their
## `caster` (his torso on the screen at the lock: a physical arm moves his trunk a little, most as he walks) - the rest of
## both, point for point, is to stay.
const PROBE_CASTERS_WAS := ["[687.536315917969,1328.17272949219]", "[695.867614746094,1336.46789550781]"]

## Runs the conducting probe (tests/ordan_conducting.gd: ordan_magister's very strokes through the real mouse path, plus the
## conducting's CONDUCT lines) twice as its own process (as tools/gate.sh would run it): the two runs print the very same
## lines (deterministic); the strokes are the ones the probe drew before the wand conducted, point for point and time for
## time (PROBE_STROKE_MD5 with the strokes' casters as they were); and they read the same.
func test_the_probes_strokes_are_unchanged_and_every_run_is_the_same() -> void:
	var outs := []
	for i in 2:
		var out := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "120", "--path", ProjectSettings.globalize_path("res://"), "--", "--probe", "ordan_conducting"], out, true)
		outs.append({"code": code, "lines": _lines("".join(out))})
	var a: Array = outs[0].lines
	var b: Array = outs[1].lines
	var strokes := a.filter(func(l: String) -> bool: return l.begins_with("STROKE "))
	var conducts := a.filter(func(l: String) -> bool: return l.begins_with("CONDUCT "))
	print("   probe: %d lines, %d STROKE, %d CONDUCT (exit %d, %d)" % [a.size(), strokes.size(), conducts.size(), outs[0].code, outs[1].code])
	t.check(outs[0].code == 0 and outs[1].code == 0 and conducts.size() > 40, "the probe ran through, conducting (%d CONDUCT lines)" % conducts.size())
	t.check(a == b, "two runs print the very same lines: the strokes and the wand's every step (deterministic)")
	t.eq(strokes.size(), 2, "two strokes")
	if strokes.size() != 2:
		return
	var as_was := ""
	var rz := Recognizer.new()
	for i in 2:
		var d: Dictionary = JSON.parse_string((strokes[i] as String).substr(7))
		var c_now := Vector2(float(d.caster[0]), float(d.caster[1]))
		var c_was: Array = JSON.parse_string(PROBE_CASTERS_WAS[i])
		var shift := c_now.distance_to(Vector2(float(c_was[0]), float(c_was[1])))
		as_was += _caster_re().sub(strokes[i] as String, "\"caster\":" + PROBE_CASTERS_WAS[i]) + "\n"
		print("   stroke %d: the caster now %s, %.2f px from where it was" % [i, JSON.stringify(d.caster), shift])
		t.check(shift < 4.0, "stroke %d: his torso on the screen at the lock within a few px of where it was (%.2f px)" % [i, shift])
		# And the stroke reads the same as it did with the caster where it was.
		var d_was := d.duplicate(true)
		d_was.caster = c_was
		var r_now := rz.recognize(Stroke.from_dict(d)).to_dict()
		var r_was := rz.recognize(Stroke.from_dict(d_was)).to_dict()
		t.check(JSON.stringify(r_now) == JSON.stringify(r_was), "stroke %d reads the very same (%s)" % [i, JSON.stringify(r_now).left(120)])
	print("   the strokes' md5 with their casters as they were: %s" % as_was.md5_text())
	t.eq(as_was.md5_text(), PROBE_STROKE_MD5, "the same strokes as before the wand conducted, point for point and time for time")

static func _caster_re() -> RegEx:
	var re := RegEx.new()
	re.compile("\"caster\":\\[[^\\]]*\\]")
	return re

static func _lines(s: String) -> Array:
	var out := []
	for l in s.split("\n"):
		if l.begins_with("STROKE ") or l.begins_with("CONDUCT ") or l.begins_with("LOG "):
			out.append(l.strip_edges(false, true))
	return out



## Released (a left hand's M) or cancelled mid-stroke (a right hand's), he turns back from the locked point to the camera's
## way gently (WandConduct.body_yaw, aim.settle_turn_deg_s): his turn no longer carries the wand hand over the world fast
## enough for Fighter's swing read (the arm thrown out on a straight arm and back only 0.8 s after: the verifier's left Z/M
## and cancel). No swing is held after the release, the arm is back in its stance within half a second, and he does come
## round to the camera's way.
func test_released_or_cancelled_he_turns_back_gently_and_the_arm_is_not_thrown_out() -> void:
	for case in ["left release", "right cancel"]:
		var lefty: bool = case == "left release"
		var c := _court(lefty)
		await _steps(150)
		var a: Wizard = c.wizards[0]
		var ws := a.wand_side()
		var rest_h := a.f.hand_world(ws) - a.f.torso.global_position
		var rest_t := a.tip() - a.f.torso.global_position
		if lefty:
			await _draw_m(c, false, Callable(), PROBE_DELAY)
		else:
			_button(MOUSE_BUTTON_RIGHT, true)
			await _frames(int(0.4 * Engine.physics_ticks_per_second))
			for i in 40:
				_motion(Vector2(5, -3))
				await _frames(1)
			c.caster.cancel()
			_button(MOUSE_BUTTON_RIGHT, false)
		var yaw_at := a.f.yaw
		var swung := 0
		var settle := -1.0
		var max_rate := 0.0
		var yaw_was := a.f.yaw
		for i in 120:
			await _frames(1)
			swung += 1 if float(a.f.swing_hold[ws]) > 0.0 else 0
			max_rate = maxf(max_rate, rad_to_deg(absf(angle_difference(yaw_was, a.f.yaw))) * Engine.physics_ticks_per_second)
			yaw_was = a.f.yaw
			var dh := (a.f.hand_world(ws) - a.f.torso.global_position).distance_to(rest_h)
			var dt_ := (a.tip() - a.f.torso.global_position).distance_to(rest_t)
			if dh < 0.04 and dt_ < 0.06:
				if settle < 0.0:
					settle = float(i + 1) / 120.0
			else:
				settle = -1.0
		var turned := rad_to_deg(absf(angle_difference(yaw_at, a.f.yaw)))
		var left := rad_to_deg(absf(angle_difference(a.f.yaw, a.face_yaw)))
		print("   %s: turned back %.1f deg at most %.0f deg/s; swing held %d steps; settled %.3f s; %.2f deg from the camera's way after 1 s" % [case, turned, max_rate, swung, settle, left])
		t.check(max_rate <= Tuning.f("aim.settle_turn_deg_s") + 1.0, "%s: turned back gently (%.0f deg/s)" % [case, max_rate])
		t.check(swung == 0, "%s: no swing held after it (%d steps)" % [case, swung])
		t.check(settle >= 0.0 and settle <= 0.5, "%s: the arm back in its stance within 0.5 s (%.3f s)" % [case, settle])
		t.check(left < 0.5, "%s: and he is round to the camera's way (%.2f deg off)" % [case, left])
		_done(c)
		await _steps(5)
