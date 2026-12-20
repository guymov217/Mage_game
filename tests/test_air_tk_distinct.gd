extends Node
## AIR AND TELEKINESIS NEVER LOOK ALIKE (CLAUDE.md), in their physics too (docs/tech/spell_physics.md 3.3 and 10.1
## "test_air_tk_distinct"): air's gust breaks round him in a wide open scatter (half-angle >= air_cone_min_deg 30) with its
## streams and no grip; telekinesis's field grips him (Knockback's grip, a held time > 0) and its spread stays tight (<= 5 deg,
## nothing scatters). The push profiles differ: air shoves along its way and splays, telekinesis grips then throws.

var t

const AT := Vector3(6.0, 0.0, 4.5)
const CAST0 := 800000


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_the_laws_say_they_differ() -> void:
	var tests: Dictionary = SpellContact.data().tests
	var air := SpellContact.resolve(SpellContact.class_of("air"), "robe", 0.97, Vector3(0, 0, -18.7), Vector3.ZERO, Vector3(0, 0, 1))
	var tk := SpellContact.resolve(SpellContact.class_of("telekinesis"), "robe", 0.97, Vector3(0, 0, -18.7), Vector3.ZERO, Vector3(0, 0, 1))
	t.check(air.cone_deg >= float(tests.air_cone_min_deg) or air.kind == "stop" or air.kind == "crown", "air's scatter is wide or a crown round him (%s, %.0f deg)" % [air.kind, air.cone_deg])
	t.check(air.q > 0.0, "air always sends its streams (q %.2f)" % air.q)
	t.check(tk.n_spray == 0 or tk.cone_deg <= float(tests.tk_spread_max_deg), "telekinesis scatters nothing wider than %s deg (%d, %.0f)" % [tests.tk_spread_max_deg, tk.n_spray, tk.cone_deg])
	t.check(tk.q == 0.0, "telekinesis sends nothing away: it holds")
	t.check(not tk.live, "the field does not bounce on")
	# The plan: air's directions fan wide, telekinesis has none.
	var plan := SpellContact.spray_plan(air, VfxSeed.of(1, "contact", 0))
	var widest := 0.0
	for e: Dictionary in plan:
		widest = maxf(widest, rad_to_deg((e.dir as Vector3).angle_to(air.axis)))
	t.check(plan.size() >= 6 and widest >= float(tests.air_cone_min_deg), "air's plan fans wide (%d, %.0f deg)" % [plan.size(), widest])
	t.check(SpellContact.spray_plan(tk, VfxSeed.of(1, "contact", 0)).size() <= 2, "telekinesis's plan is (nearly) empty")


func test_in_the_courtyard_air_shoves_and_streams_telekinesis_grips() -> void:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	await _steps(4)
	var sp := SolidPieces.current
	var phys := SpellPhysics.current
	var res := {}
	var n := 0
	for school: String in ["air", "telekinesis"]:
		var w := Wizard.spawn(c, AT, AT + Vector3(0, 0, -10), Color(0.3, 0.3, 0.3), 1, "ice", "Struck", "adept")
		await _steps(120)
		var f: Fighter = w.f
		sp.clear()
		var cast := CAST0 + n
		n += 1
		var r0 := c.knock.record.size()
		var a0 := phys.actions.size()
		var aim := f.head.global_position
		SpellPhysics.bolt({"school": school, "from": Vector3(aim.x, aim.y, -7.5), "to": aim, "size": 1, "cast": cast})
		await _steps(150)
		var pushes := c.knock.record.slice(r0).filter(func(r: Dictionary) -> bool: return r.f == f)
		var acts := phys.actions.slice(a0).filter(func(r: Dictionary) -> bool: return int(r.cast) == cast)
		res[school] = {"grip": pushes.any(func(r: Dictionary) -> bool: return bool(r.get("grip", false)) or bool(r.get("tk", false))),
			"pushed": not pushes.is_empty(), "streams": acts.any(func(r: Dictionary) -> bool: return String(r.name) == "streams")}
		if Combat.current != null:
			Combat.current.fighters.erase(f)
		w.queue_free()
		await _steps(4)
	t.check(bool(res.air.pushed) and not bool(res.air.grip), "air shoves him, it never grips (%s)" % [res.air])
	t.check(bool(res.air.streams), "air's gust breaks round him into open streams")
	t.check(bool(res.telekinesis.grip), "telekinesis grips him (%s)" % [res.telekinesis])
	t.check(not bool(res.telekinesis.streams), "telekinesis sends no streams")
	c.queue_free()
