extends Node
## Independent verification of the conducting wand (WandConduct): the verifier's OWN strokes through the real input path
## (Input.parse_input_event into CasterInput), not the builder's M: a circle, a Z, a fast sloppy M, a tiny glyph, a huge
## one, left-handed, while walking, a hit to the wand arm mid-stroke, a cancel mid-stroke, a release in the press's frame,
## and a determinism rerun. Measures: the tip's path on the glyph's plane against the pen's (correlation of x and y after
## removing the means), the tip's figure, the wand's angle off the locked point (the conductor's own and an independent
## one from the hand), jitter (the tip's speed spikes and its largest step-to-step change of velocity), and the settle time.

var t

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

func _key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)


## Piecewise-linear polyline (px at 900 high from the crosshair, y down) walked in `dur` seconds at constant speed.
static func poly_at(pts: Array, u: float) -> Vector2:
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i] as Vector2).distance_to(pts[i - 1])
	var want := clampf(u, 0.0, 1.0) * total
	for i in range(1, pts.size()):
		var seg := (pts[i] as Vector2).distance_to(pts[i - 1])
		if want <= seg or i == pts.size() - 1:
			return (pts[i - 1] as Vector2).lerp(pts[i], clampf(want / maxf(seg, 1e-6), 0.0, 1.0))
		want -= seg
	return pts[pts.size() - 1]

const M := [Vector2(0, 0), Vector2(0, -210), Vector2(95, -80), Vector2(190, -210), Vector2(190, 0)]
const Z := [Vector2(0, 0), Vector2(200, 0), Vector2(0, 200), Vector2(200, 200)]

static func shape_at(kind: String, u: float) -> Vector2:
	match kind:
		"circle":
			var a := u * TAU
			return Vector2(sin(a), 1.0 - cos(a)) * 120.0 * Vector2(1, -1)
		"z":
			return poly_at(Z, u)
		"m":
			return poly_at(M, u)
		"sloppy_m":
			var p := poly_at(M, u)
			return p + Vector2(sin(u * 53.0) * 14.0, cos(u * 41.0) * 11.0)
		"tiny":
			return poly_at(M, u) * 0.18
		"huge":
			return poly_at(M, u) * 2.4 - Vector2(200, -150)
	return Vector2.ZERO


## Draws `kind` in `dur` s through the mouse (one move a physics frame), `delay` s after the press, then holds `hold` s
## and lets go (or `end`: "cancel" = ci.cancel()). Records per frame: tip and hand on the glyph's plane, the pen's point,
## angles, steps. `mid` (Callable) runs once at half the stroke.
func _draw(c: Courtyard, kind: String, dur: float, delay := 0.4, hold := 0.1, end := "release", mid: Callable = Callable()) -> Dictionary:
	var ci := c.caster
	var a: Wizard = c.wizards[0]
	var btn := MOUSE_BUTTON_LEFT if ci.dominant_hand == Stroke.Hand.LEFT else MOUSE_BUTTON_RIGHT
	var k := get_viewport().get_visible_rect().size.y / 900.0
	var rec := {"tip": [], "pen": [], "off_deg": [], "ang_hand": [], "vel": [], "cancelled": false, "max_step": 0.0, "max_dv": 0.0}
	_button(btn, true)
	await _frames(1)
	var tr := ci.trace
	rec.lock = ci.lock_point
	await _frames(int(delay * 120))
	var prev := Vector2.ZERO
	var n := int(dur * 120)
	var last_tip := Vector3.INF
	var last_v := Vector3.INF
	var mid_done := false
	for i in n + 1:
		var p := shape_at(kind, float(i) / float(n)) * k
		_motion(p - prev)
		prev = p
		await _frames(1)
		if not mid_done and mid.is_valid() and i >= n / 2:
			mid_done = true
			await mid.call()
		if not ci.drawing:
			rec.cancelled = true
			break
		if tr == null or not is_instance_valid(tr) or a.held_wand() == null:
			continue
		var bx := tr.global_transform.basis.orthonormalized()
		var tip := a.tip()
		var hand := a.f.hand_world(a.wand_side())
		var q := tr.pts[tr.pts.size() - 1] - tr.crosshair
		rec.tip.append(Vector2(bx.x.dot(tip), bx.y.dot(tip)))
		rec.pen.append(Vector2(q.x, -q.y) * tr.m_per_px)
		rec.off_deg.append(a.conduct.off_deg)
		if float(a.f.swing_hold[a.wand_side()]) > 0.0:
			rec.swing = int(rec.get("swing", 0)) + 1
		rec.ang_hand.append(rad_to_deg((tip - hand).normalized().angle_to((ci.lock_point - tip).normalized())))
		if last_tip != Vector3.INF:
			var v := (tip - last_tip) * 120.0
			rec.vel.append(v.length())
			rec.max_step = maxf(rec.max_step, tip.distance_to(last_tip))
			if last_v != Vector3.INF:
				rec.max_dv = maxf(rec.max_dv, (v - last_v).length())
			last_v = v
		last_tip = tip
	if ci.drawing:
		await _frames(int(hold * 120))
		if end == "cancel":
			ci.cancel()
		else:
			_button(btn, false)
		await _frames(1)
	return rec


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
		sxy += (float(xs[i]) - mx) * (float(ys[i]) - my)
		sxx += (float(xs[i]) - mx) * (float(xs[i]) - mx)
		syy += (float(ys[i]) - my) * (float(ys[i]) - my)
	return sxy / sqrt(maxf(1e-12, sxx * syy))

static func comp(v: Array, axis: int) -> Array:
	var out := []
	for p: Vector2 in v:
		out.append(p.x if axis == 0 else p.y)
	return out

static func span(v: Array) -> float:
	return 0.0 if v.is_empty() else float(v.max()) - float(v.min())

## Best correlation over a lag of 0..lag_max frames (the arm follows late): returns [corr, lag].
static func lag_corr(tip: Array, pen: Array, lag_max: int) -> Array:
	var best := -2.0
	var bl := 0
	for L in lag_max + 1:
		if pen.size() - L < 10:
			break
		var c := corr(tip.slice(L), pen.slice(0, pen.size() - L))
		if c > best:
			best = c
			bl = L
	return [best, bl]

static func median(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return float(s[s.size() / 2])

func _report(rec: Dictionary, what: String) -> Dictionary:
	var cx := corr(comp(rec.tip, 0), comp(rec.pen, 0))
	var cy := corr(comp(rec.tip, 1), comp(rec.pen, 1))
	var lx: Array = lag_corr(comp(rec.tip, 0), comp(rec.pen, 0), 24)
	var ly: Array = lag_corr(comp(rec.tip, 1), comp(rec.pen, 1), 24)
	var ax := span(comp(rec.tip, 0))
	var ay := span(comp(rec.tip, 1))
	var px := span(comp(rec.pen, 0))
	var py := span(comp(rec.pen, 1))
	var mo: float = rec.off_deg.max() if not rec.off_deg.is_empty() else 0.0
	var mh: float = rec.ang_hand.max() if not rec.ang_hand.is_empty() else 0.0
	var med := median(rec.vel)
	var vmax: float = rec.vel.max() if not rec.vel.is_empty() else 0.0
	var spikes := 0
	for i in range(1, rec.vel.size() - 1):
		if float(rec.vel[i]) > 2.5 * maxf(float(rec.vel[i - 1]), float(rec.vel[i + 1])) and float(rec.vel[i]) > 0.3:
			spikes += 1
	print("   V %s: corr x %.3f y %.3f (best lag x %.3f@%d y %.3f@%d fr); tip figure %.3f x %.3f m (pen on glyph %.2f x %.2f m); off-lock max %.1f deg (hand-based %.1f); tip speed median %.2f max %.2f m/s, max step %.4f m, max dv %.2f m/s/step, spikes %d; swing-hold frames while drawing %d; %d frames%s" % [what, cx, cy, lx[0], lx[1], ly[0], ly[1], ax, ay, px, py, mo, mh, med, vmax, rec.max_step, rec.max_dv, spikes, int(rec.get("swing", 0)), rec.tip.size(), " CANCELLED" if rec.cancelled else ""])
	return {"cx": cx, "cy": cy, "lx": lx[0], "ly": ly[0], "ax": ax, "ay": ay, "max_off": mo, "max_hand": mh, "spikes": spikes, "max_step": rec.max_step, "max_dv": rec.max_dv}


## Rest pose (relative to the torso) and time to return there after the stroke ends.
func _settle(c: Courtyard, rest_h: Vector3, rest_t: Vector3, side := "R") -> Array:
	var a: Wizard = c.wizards[0]
	var settle := -1.0
	var at05 := [0.0, 0.0]
	var swing := 0
	for i in 150:
		await _frames(1)
		if float(a.f.swing_hold[side]) > 0.0:
			swing += 1
		var dh := (a.f.hand_world(side) - a.f.torso.global_position).distance_to(rest_h)
		var dt_ := (a.tip() - a.f.torso.global_position).distance_to(rest_t)
		if dh < 0.04 and dt_ < 0.06:
			if settle < 0.0:
				settle = float(i + 1) / 120.0
		else:
			settle = -1.0
		if i == 59:
			at05 = [dh, dt_]
	return [settle, at05[0], at05[1], swing]


func _one(kind: String, dur: float, lefty := false, delay := 0.4) -> Dictionary:
	var c := _court(lefty)
	await _steps(150)
	var a: Wizard = c.wizards[0]
	var side := a.wand_side()
	var rest_h := a.f.hand_world(side) - a.f.torso.global_position
	var rest_t := a.tip() - a.f.torso.global_position
	var rec := await _draw(c, kind, dur, delay)
	var r := _report(rec, "%s %.2fs%s delay %.1f" % [kind, dur, " LEFT" if lefty else "", delay])
	var st := await _settle(c, rest_h, rest_t, side)
	print("     settle %.3f s; at 0.5 s hand %.3f m tip %.3f m off rest; Fighter swing-hold frames after the release %d" % st)
	r.settle = st[0]
	r.h05 = st[1]
	r.t05 = st[2]
	r.rec = rec
	_done(c)
	await _steps(2)
	return r


func test_v_circle() -> void:
	var r := await _one("circle", 1.2)
	t.check(r.lx >= 0.8 and r.ly >= 0.8, "circle: tip follows the pen (lagged corr %.3f %.3f)" % [r.lx, r.ly])
	t.check(r.max_off <= Tuning.f("aim.conduct_max_off_deg") + 0.5, "circle: within the bound (%.1f)" % r.max_off)
	t.check(r.settle >= 0.0 and r.settle <= 0.5, "circle: settled %.3f" % r.settle)

func test_v_z() -> void:
	var r := await _one("z", 0.9)
	t.check(r.lx >= 0.8 and r.ly >= 0.8, "Z: tip follows the pen (lagged corr %.3f %.3f)" % [r.lx, r.ly])
	t.check(r.max_off <= Tuning.f("aim.conduct_max_off_deg") + 0.5, "Z: within the bound (%.1f)" % r.max_off)

func test_v_fast_sloppy_m() -> void:
	var r := await _one("sloppy_m", 0.45)
	t.check(r.max_step < 0.025, "fast sloppy M: no jump (%.4f)" % r.max_step)
	t.check(r.max_off <= Tuning.f("aim.conduct_max_off_deg") + 0.5, "fast M: within the bound (%.1f)" % r.max_off)
	t.check(r.settle >= 0.0 and r.settle <= 0.5, "fast M: settled %.3f" % r.settle)

func test_v_tiny() -> void:
	var r := await _one("tiny", 0.6)
	t.check(r.ax < 0.08 and r.ay < 0.08, "tiny: a tiny figure (%.3f x %.3f)" % [r.ax, r.ay])

func test_v_huge() -> void:
	var r := await _one("huge", 1.4)
	t.check(r.ax < 0.4 and r.ay < 0.4, "huge: amplitude clamped (%.3f x %.3f)" % [r.ax, r.ay])
	t.check(r.max_off <= Tuning.f("aim.conduct_max_off_deg") + 0.5, "huge: within the bound (%.1f)" % r.max_off)
	t.check(r.settle >= 0.0 and r.settle <= 0.5, "huge: settled %.3f" % r.settle)

func test_v_left_circle_and_z() -> void:
	var r := await _one("circle", 1.2, true)
	t.check(r.lx >= 0.8 and r.ly >= 0.8, "left circle: follows (lagged %.3f %.3f)" % [r.lx, r.ly])
	t.check(r.settle >= 0.0 and r.settle <= 0.5, "left circle: settled %.3f" % r.settle)
	var z := await _one("z", 0.9, true)
	t.check(z.lx >= 0.8 and z.ly >= 0.8, "left Z: follows (lagged %.3f %.3f)" % [z.lx, z.ly])
	t.check(z.max_off <= Tuning.f("aim.conduct_max_off_deg") + 0.5, "left Z: within the bound (%.1f)" % z.max_off)
	t.check(z.settle >= 0.0 and z.settle <= 0.5, "left Z: settled within 0.5 s of the release (%.3f s; %.3f m off at 0.5 s)" % [z.settle, z.h05])

func test_v_m_probe_timing() -> void:
	# the M drawn straight after the press (as a player does): the arm rising and conducting at once
	var r := await _one("m", 0.9, false, 0.05)
	t.check(r.max_step < 0.025, "M at once: calm (%.4f)" % r.max_step)
	var l := await _one("m", 0.9, true, 0.05)
	t.check(l.max_step < 0.025, "left M at once: calm (%.4f)" % l.max_step)
	t.check(l.settle >= 0.0 and l.settle <= 0.5, "left M at once: settled within 0.5 s of the release (%.3f s; %.3f m off at 0.5 s)" % [l.settle, l.h05])

func test_v_walking() -> void:
	var c := _court()
	await _steps(150)
	_key(KEY_D, true)
	await _steps(60)
	var rec := await _draw(c, "circle", 1.2, 0.3)
	_key(KEY_D, false)
	var r := _report(rec, "circle while walking right")
	t.check(r.lx >= 0.7 and r.ly >= 0.7, "walking: still follows (lagged %.3f %.3f)" % [r.lx, r.ly])
	t.check(r.max_off <= Tuning.f("aim.conduct_max_off_deg") + 0.5, "walking: within the bound (%.1f)" % r.max_off)
	_done(c)

func test_v_hit_mid_stroke() -> void:
	var c := _court()
	await _steps(150)
	var a: Wizard = c.wizards[0]
	var hit := func() -> void:
		var up: VoxelPart = a.f.arm.R.upper
		var gt := up.global_transform
		var bz := gt.basis.orthonormalized() * Vector3(1, 0, 0)
		a.f.apply_hit(up, {"impulse": 14.0, "type": "blunt", "hardness": 0.8, "heavy": 0.0, "point": gt * Vector3(up.half_ext.x, 0, 0), "dir": -bz})
	var rec := await _draw(c, "circle", 1.2, 0.3, 0.1, "release", hit)
	var r := _report(rec, "circle, wand upper arm struck mid-stroke")
	t.check(r.max_step < 0.06, "struck: no wild flail (%.4f)" % r.max_step)
	_done(c)

func test_v_cancel_mid_stroke() -> void:
	var c := _court()
	await _steps(150)
	var a: Wizard = c.wizards[0]
	var rest_h := a.f.hand_world("R") - a.f.torso.global_position
	var rest_t := a.tip() - a.f.torso.global_position
	var ci := c.caster
	var rec := await _draw(c, "circle", 1.2, 0.3, 0.0, "release", func() -> void: ci.cancel())
	t.check(rec.cancelled, "cancelled mid-stroke")
	await _frames(1)
	var tint: Color = (a.conduct.thread_core.material_override as ShaderMaterial).get_shader_parameter("tint")
	var grey := Color.hex((Tuning.i("trace.cancel_hex") << 8) | 0xff)
	t.check(Color(tint.r, tint.g, tint.b).is_equal_approx(grey), "cancel: thread grey")
	var st := await _settle(c, rest_h, rest_t)
	print("   V cancel mid-stroke: settle %.3f s; at 0.5 s hand %.3f tip %.3f; swing-hold frames %d; thread visible after %s" % [st[0], st[1], st[2], st[3], a.conduct.thread_core.visible])
	t.check(st[0] >= 0.0 and st[0] <= 0.5, "cancel: settled %.3f" % st[0])
	t.check(not a.conduct.thread_core.visible, "cancel: thread gone after the fade")
	# release immediately (button down and up the same frame)
	_button(MOUSE_BUTTON_RIGHT, true)
	_button(MOUSE_BUTTON_RIGHT, false)
	await _frames(1)
	print("   V same-frame press/release: drawing %s, last_stroke points %d, aim_point %s, off %.4f" % [ci.drawing, ci.last_stroke.size() if ci.last_stroke else -1, str(a.aim_point), a.conduct.off.length()])
	t.check(not ci.drawing and a.aim_point == null, "same-frame press/release: no stuck stroke")
	await _frames(80)
	t.check(not a.conduct.thread_core.visible and a.conduct.off.length() < 0.005, "same-frame: thread gone, offset zero")
	# press and release, then press again within the fade (trace of the old one still fading)
	_button(MOUSE_BUTTON_RIGHT, true)
	for i in 20:
		_motion(Vector2(5, -3))
		await _frames(1)
	_button(MOUSE_BUTTON_RIGHT, false)
	await _frames(5)
	_button(MOUSE_BUTTON_RIGHT, true)
	for i in 20:
		_motion(Vector2(-4, 2))
		await _frames(1)
	var tr2 := ci.trace
	var b := tr2.world_of(tr2.pts[tr2.pts.size() - 1])
	var xf := a.conduct.thread_core.global_transform
	t.check((xf * Vector3(0, 0.5, 0)).distance_to(b) < 0.02, "a new stroke inside the old one's fade: the thread goes to the new pen")
	_button(MOUSE_BUTTON_RIGHT, false)
	await _frames(100)
	_done(c)

## (Determinism is checked across processes - the same suite run twice prints the very same V lines; two draws inside one
## process differ by up to 0.7 mm because the runner's World3D is reused within one test, see tests/runner.gd.)
