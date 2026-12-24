extends Node
## The seventh school is tested independently of the six-school reference matrix.
## Exercise the actual renderers, including rise, contact and collapse. It runs in the game's own suites (tests/runner.gd):
## the effects now reach the voxel body, which needs the autoloads the pure-logic runner lacks.
var t

const DT := 1.0 / 60.0


func check(cond: bool, msg := "check failed") -> bool:
	return t.check(cond, msg)


func eq(a: Variant, b: Variant, msg := "") -> bool:
	return t.eq(a, b, msg)


func near(a: float, b: float, tol: float, msg := "") -> bool:
	return t.check(absf(a - b) <= tol, "%s expected %.4f +- %.4f, got %.4f" % [msg, b, tol, a])


func at_least(a: float, b: float, msg := "") -> bool:
	return t.check(a >= b, "%s expected >= %.4f, got %.4f" % [msg, b, a])


func at_most(a: float, b: float, msg := "") -> bool:
	return t.check(a <= b, "%s expected <= %.4f, got %.4f" % [msg, b, a])


func report(line: String) -> void:
	print("  | ", line)


func _director() -> VfxDirector:
	var d := VfxDirector.new()
	d.manual = true
	d.feel.drive_time_scale = false
	return d


func _opts(form: String, size := 1) -> Dictionary:
	return {"school": "blades", "form": form, "size": size, "charge": 1.0, "from": Vector3(0, 1.4, 4.5),
		"to": Vector3.ZERO, "normal": Vector3.BACK, "surface": "floor", "hold_frames": 6, "hold_s": 0.6, "id": 777}


func _run(d: VfxDirector, frames: int) -> void:
	for k in frames:
		d.step(DT)


func _finish(d: VfxDirector) -> void:
	d.clear()
	d.free()


func test_fan_and_contact() -> void:
	for size in 3:
		var p := BurstFx.params(size, false)
		var pl := BurstFx.make_plan("blades", p, 77)
		eq(int(pl.count), 3, "three fan cuts")
		at_most(float(p.L), 2.0, "short, defensive reach")
		var c := BurstFx.cone_cubes("blades", float(p.front_f), p, pl, 77)
		at_least(c.size(), 24, "a distinct steel edge in each lane")
		at_most(c.size(), float(BurstFx.dict("burst.budget").voxels), "fan budget")
		check(c == BurstFx.cone_cubes("blades", float(p.front_f), p, pl, 77), "deterministic")
	var d := _director()
	var o := _opts("burst", 2)
	o.to = Vector3(0, 1.4, 3.0)
	o.surface = "body"
	var fx := d.play(o)
	_run(d, 18)
	eq(fx.burst.hits, 1, "one body hit")
	check(fx.burst.light <= 0, "unlit fan")
	for key: String in ["release_blades", "impact_blades_body"]:
		check(d.cues.fired.any(func(c: Dictionary) -> bool: return c.cue == key and c.file != ""), "shipped cue: " + key)
	_run(d, 100)
	_finish(d)


func test_saw_holds_at_twelve_metres() -> void:
	var d := _director()
	var o := _opts("beam")
	o.to = o.from + Vector3.FORWARD * 12.0
	o.surface = "stone"
	var fx := BeamFx.play(d, o)
	_run(d, 32)
	eq(String(fx._sd.body.kind), "teeth", "dedicated saw profile")
	check(fx.reached, "beam makes contact")
	# At fractional render times the impact frame can latch just before its ideal timestamp.
	# A blade has only a narrow slash and therefore no disc radius (core_m).
	var now := fx.t
	fx.t = float(fx.reach_f) * DT - 0.00001
	var before := fx._contact_draw(Vector3.UP, 0.0)
	fx.t = float(fx.reach_f) * DT
	var first := fx._contact_draw(Vector3.UP, 0.0)
	check(before == first, "a just-latched hit starts at age zero")
	fx.t = now
	at_least(fx._elem_n, 20, "teeth along the rod")
	var b: Dictionary = BeamFx.dat("vfx.beam.budget")
	var c := fx.cost()
	at_most(float(c.voxels), float(b.voxels), "beam voxels")
	at_most(float(c.draws), float(b.draw_calls), "beam calls")
	_run(d, 110)
	_finish(d)


func test_wave_and_aura() -> void:
	for aura in [false, true]:
		var d := _director()
		var o := _opts("nova", 2)
		o.aura = aura
		var fx := NovaFx.play(d, o)
		near(fx.r_max, 1.0 if aura else 4.0, 0.001, "Blade range")
		_run(d, fx.fire_f + 10)
		var c := fx._aura_cubes(25.0) if aura else NovaRing.draw(fx.plan, NovaRing.end_frame(fx.r_max))
		var b := VfxData.dict("vfx.form.nova.budget")
		at_least(c.size(), 60, "visible circling cuts")
		at_most(c.size(), float(b.aura_voxels if aura else b.voxels), "ring budget")
		for v: Array in c:
			near((v[0] as Vector3).y, 0.94, 0.2, "waist height")
		if not aura:
			var prev := c.size()
			var fade := int(VfxData.dict("vfx.form.nova.frames").front_fade)
			for k in range(1, fade + 1):
				var count := NovaRing.draw(fx.plan, NovaRing.end_frame(fx.r_max) + float(k)).size()
				at_most(float(prev - count) / float(c.size()), 0.35, "no pop during the fade")
				prev = count
			eq(prev, 0, "no residual blades after the fade")
		_run(d, 170)
		_finish(d)


func test_trap_closes_at_shin_height() -> void:
	var p := RuneFx.params(2)
	var a: Array = RuneFx.draw("blades", p, {"a": 5.0}).solid
	var b: Array = RuneFx.draw("blades", p, {"a": 15.0}).solid
	at_least(b.size(), 40, "closed blades visible")
	check((a[0][0] as Vector3).length() > (b[0][0] as Vector3).length(), "ring contracts")
	p["blade_gripped"] = true
	check((RuneFx.draw("blades", p, {"a": 15.0}).solid as Array).is_empty(), "one ring when RuneBodyFx owns the foot")
	var d := _director()
	var fx := d.play(_opts("rune"))
	_run(d, 128)
	check(fx.beats.has("burst"), "rune triggers")
	_run(d, 85)
	_finish(d)


func test_curtain_crossing_and_budget() -> void:
	var d := _director()
	var fx := d.play(_opts("wall", 2))
	_run(d, 2)
	var wall := fx.wall
	var at := Vector3.UP
	var p := at + Vector3.BACK
	var q := at + Vector3.FORWARD
	check(wall.blade_crossing(p, q, "body").is_empty(), "dormant during flight")
	_run(d, wall.rise0 + 3)
	check(wall.blade_crossing(p, q, "body").is_empty(), "no cut above rising row")
	_run(d, 20)
	var body := wall.blade_crossing(p, q, "body")
	check(body.cut and not body.stop, "cut without blocking the runner")
	check(wall.blade_contact(at, "body").cut, "overlap uses the same response")
	for kind: String in ["wood", "corpse", "summon", "ice"]:
		check(wall.blade_crossing(q, p, kind).stop, "cuts and stops " + kind)
	check(wall.blade_crossing(q, p, "earth").is_empty(), "rock passes untouched")
	near(float(wall.blade_crossing(q, p, "water").impulse_k), 0.5, 0.001, "spray has half momentum")
	check(wall.blade_crossing(p, p, "body").is_empty(), "no repeated standing cut")
	at_most(int(wall.peak.voxels), 800, "large wall budget")
	at_most(int(wall.peak.draws), 6, "draw budget")
	wall.start_break(false, Vector3.ZERO)
	check(wall.blade_crossing(p, q, "body").is_empty(), "spent curtain cannot cut")
	_run(d, 100)
	_finish(d)


func test_watched_bolts_at_the_curtain() -> void:
	for school: String in ["earth", "water", "ice"]:
		var d := _director()
		var wfx := d.play(_opts("wall"))
		_run(d, 70)
		var got := {}
		var bolt := d.play({"school": school, "form": "bolt", "size": 0, "charge": 1.0,
			"from": Vector3(0.3, 1.2, -7.0), "to": Vector3(-0.3, 0.5, 6.0),
			"surface": "floor", "hold_frames": 4, "id": 300,
			"on_impact": func(_f: SpellFx, _at: Vector3, _n: Vector3, j: float) -> void: got["J"] = j})
		var full := bolt.J
		wfx.wall.watch(bolt)
		_run(d, 90)
		if school == "ice":
			check(got.is_empty(), "ice never reaches the far side")
		else:
			near(float(got.get("J", -1.0)), full * (0.5 if school == "water" else 1.0), 0.001, "outgoing " + school)
		eq(wfx.wall.hits.size(), 0 if school == "earth" else 1, "one reaction per soft projectile")
		_finish(d)
