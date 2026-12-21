extends "res://tests/duel_a_kit.gd"
## Real two-glyph stroke and swept Bolt on a clear 12 m lane. A near miss
## should hit from the floor, once, with the direction set by the landing.
const Yard := preload("res://tests/test_spell_look_wired.gd")


func test_blastfire_lands_short_and_pushes_only_in_sight_and_range() -> void:
	for scenario in ["near", "far", "covered"]:
		await _landing(scenario)


func _landing(scenario: String) -> void:
	var kit := Yard.new()
	add_child(kit)
	var c := kit._duel_yard()
	var spells := DuelSpells.attach(c)
	c.casting.draw_then_aim = true
	c.casting.show_placeholder = false
	if scenario == "covered":
		Breakable.make(c, "sp_wall_stone", "stone", Yard.DUEL_B + Vector3.FORWARD * 0.55, 0.0,
				Courtyard._box(Vector3(2.0, 2.4, 0.25)), Vector3.UP * 1.2, [], {}, false, 6.0)
	await frames(60)
	await _fire_and_check(c, spells, scenario)
	done(c)
	await frames(4)
	kit.queue_free()


func _fire_and_check(c: Courtyard, spells: DuelSpells, scenario: String) -> void:
	var foe: Fighter = c.wizards[1].f
	var shots := []
	spells.released.connect(func(_e: CastEvent, effects: Array): shots.append_array(effects))
	var drawn := stroke("M", "bolt", 0.23, 0.62, 5,
			{"symbols": ["M", "spiral"], "speed": 1.2, "comma_s": 0.55})
	await draw(c, drawn)
	var cs := c.casting
	if not t.check(cs.charge != null and cs.charge.ev.spec.form == "bolt"
			and cs.charge.ev.spec.subject == "fire" and cs.charge.ev.spec.payload == "air",
			scenario + ": fire then air charges a Bolt"):
		return
	# The swept body touches ground before the aim ray. Measure from
	# that actual contact, offset sideways to distinguish splash from flight.
	var point := Yard.DUEL_B + Vector3.RIGHT * 0.8 + Vector3.FORWARD * (3.5 if scenario == "far" else 0.25)
	t.check(cs.fire({"point": point, "normal": Vector3.UP}), scenario + ": aimed at the floor after release")
	await frames(4)
	if not t.check(shots.size() == 1 and shots[0].has_meta("mixed_cast"), scenario + ": one mixed bolt"):
		return
	var mix: Variant = shots[0].get_meta("mixed_cast")
	var pos := foe.torso.global_position
	await frames(144)
	if not t.check(is_instance_valid(mix) and mix.record.size() == 1, scenario + ": one physical contact"):
		return
	t.eq(mix.kind, "blastfire", scenario + ": blast reaction")
	var hit: Dictionary = mix.record[0]
	var offset: Vector3 = pos - hit.at
	t.check(not hit.body and absf(hit.at.y) < 0.2 and offset.z > 0.6, scenario + ": hit the ground short")
	t.eq(offset.length() < mix.radius, scenario != "far", scenario + ": measured from the impact")
	var pushes := c.knock.record.filter(func(e): return e.f == foe)
	print("  %s, distance %.2f m, pushes %d" % [scenario, offset.length(), pushes.size()])
	t.eq(pushes.size(), 1 if scenario == "near" else 0, scenario + ": only exposed and in range")
	if pushes.size() == 1:
		var dir := Vector2(pushes[0].dir.x, pushes[0].dir.z).normalized()
		t.check(pushes[0].P > 0 and dir.dot(Vector2(offset.x, offset.z).normalized()) > 0.95,
				"outward from the landing")
