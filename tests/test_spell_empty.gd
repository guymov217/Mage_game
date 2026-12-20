extends Node
## EVERY SPELL IS PHYSICAL, a Bolt at nobody (docs/tech/spell_physics.md 10.1 "test_spell_empty"): it plays no impact, flash or
## blow before a real collider. It flies on to the first thing in its way (the courtyard's wall, the floor) and meets THAT by
## the law, or, energy with nothing in reach, fades by spell_physics.miss_life_s.

var t

const CAST0 := 500000


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func test_a_bolt_at_nobody_meets_only_a_real_collider() -> void:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	await _steps(4)
	var sp := SolidPieces.current
	var phys := SpellPhysics.current
	var n := 0
	for school: String in ["fire", "earth", "air", "telekinesis", "lightning", "light", "arcane", "water"]:
		var cast := CAST0 + n
		n += 1
		sp.clear()
		var b0 := sp.blows.size()
		var from := Vector3(6.0, 1.3, 2.0)
		var p := SpellPhysics.bolt({"school": school, "from": from, "to": Vector3(6.0, 1.3, -9.0), "size": 1, "cast": cast})
		var first := -1.0
		var first_at := Vector3.ZERO
		var steps := int(ceil((SpellContact.t("miss_life_s") + 0.5) * Engine.physics_ticks_per_second))
		for s in steps:
			await _steps(1)
			if first < 0.0 and p.contacts > 0:
				first = p.age
				var con := phys.contacts.filter(func(r: Dictionary) -> bool: return int(r.cast) == cast)
				first_at = con[0].at if not con.is_empty() else p.pos
		t.check(sp.blows.slice(b0).filter(func(b: Dictionary) -> bool: return int(b.cast) == cast).is_empty(), "%s: no blow, there is nobody" % school)
		var con := phys.contacts.filter(func(r: Dictionary) -> bool: return int(r.cast) == cast)
		if not con.is_empty():
			# (its first contact is the wall at z -8.6, or the floor: never mid-air)
			var at: Vector3 = con[0].at
			t.check(at.z < -7.6 or at.y < 0.2, "%s: its first contact is a real collider (%s on %s)" % [school, at, con[0].surface])
			t.check(not bool(con[0].body), "%s: not a body" % school)
		else:
			t.check(p.state == SolidPieces.GONE and p.outcome == "faded", "%s: with nothing in reach it faded (%s, %s)" % [school, p.state, p.outcome])
		t.check(p.state != SolidPieces.FLY or p.age <= SpellContact.t("miss_life_s") + 0.05, "%s: it never flies on past miss_life_s" % school)
	c.queue_free()
