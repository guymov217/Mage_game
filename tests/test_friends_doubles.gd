extends Node
## The academy's double bolts in a friends' room. A field belongs to who laid it, takes the first foe who is in it and
## keeps to him; it never takes a partner; two casters' fields live side by side.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const DOUBLES := ["beasts", "necromancy", "gravity", "levitation", "lightning", "time", "chaos", "nature"]
var t


func _double(m: DuelMatch, seat: int, id: String, at: Vector3) -> CastEvent:
	var ev := await Room.cast(self, m, seat, [id, id], "bolt", at)
	t.check(ev != null and ev.spec.subject == id and ev.spec.payload == id and ev.spec.quality == Room.CLEAN, "seat %d draws %s twice" % [seat, id])
	return ev


func _fields(m: DuelMatch) -> Array:
	var forces = Room.home(m).lab.forces
	return forces.fields if is_instance_valid(forces) else []


func test_each_double_from_the_last_seat() -> void:
	var m := await Room.room(self)
	for id: String in DOUBLES:
		Room.put(m, 3, Vector3(-3.5, 0, 0))
		Room.put(m, 1, Vector3(1.6, 0, 0))
		Room.put(m, 0, Vector3(-4.5, 0, -4.5))
		Room.put(m, 2, Vector3(4.5, 0, 4.5))
		await Kit.steps(self, 60)
		var f := m.wizard(1).f
		var v := Knockback.com_velocity(f)
		await _double(m, 3, id, Vector3(1.0, 0.05, 0.0))
		var most := 0.0
		var top := f.torso.global_position.y
		for i in 200:
			if id == "nature" and i == 20:
				m.inputs[1].move_axis = Vector2(0, 1)
			await Kit.steps(self, 1)
			most = maxf(most, (Knockback.com_velocity(f) - v).length())
			top = maxf(top, f.torso.global_position.y)
		m.inputs[1].move_axis = Vector2.ZERO
		print("DOUBLE %s: %.2f m/s, rose %.2f m, fields left %d" % [id, most, top - f.torso.global_position.y, _fields(m).size()])
		if id in ["gravity", "levitation", "necromancy"]:
			t.check(most > 0.6, "%s moves him (%.2f)" % [id, most])
		await Kit.steps(self, 200)
	await Kit.close(self, m)


func test_a_waiting_field_takes_the_first_who_enters_and_no_partner() -> void:
	var m := await Room.room(self, {"teams":true, "party":false})
	# Seats 0 and 1 are partners. Seat 0 lays a field without weight where nobody is.
	Room.put(m, 0, Vector3(-3.5, 0, 0))
	Room.put(m, 1, Vector3(-4.5, 0, 2.0))
	Room.put(m, 2, Vector3(5.0, 0, 2.6))
	Room.put(m, 3, Vector3(5.0, 0, -2.6))
	await Kit.steps(self, 60)
	await _double(m, 0, "nature", Vector3(1.5, 0.05, 0.0))
	for i in 120:
		await Kit.steps(self, 1)
		if not _fields(m).is_empty():
			break
	var fields := _fields(m)
	if t.check(fields.size() == 1 and fields[0].target == null, "it lies there and has nobody"):
		Room.put(m, 1, Vector3(1.5, 0, 0.6))
		await Kit.steps(self, 20)
		t.check(fields[0].target == null, "his partner in it: nothing")
		Room.put(m, 1, Vector3(-4.5, 0, 2.0))
		Room.put(m, 3, Vector3(1.6, 0, -0.8))
		await Kit.steps(self, 8)
		t.check(fields.size() == 1 and fields[0].target == m.wizard(3).f, "a foe in it: it is his")
		Room.put(m, 2, Vector3(1.5, 0, 0.3))
		await Kit.steps(self, 8)
		t.check(fields.is_empty() or fields[0].target == m.wizard(3).f, "and no second one's")
	await Kit.close(self, m)


func test_two_casters_fields_of_one_school() -> void:
	var m := await Room.room(self)
	Room.put(m, 0, Vector3(-3.5, 0, 2.0))
	Room.put(m, 1, Vector3(-3.5, 0, -2.0))
	Room.put(m, 2, Vector3(1.6, 0, 0))
	Room.put(m, 3, Vector3(5.0, 0, 4.0))
	await Kit.steps(self, 60)
	var forces: Node = preload("res://scripts/duel/double_force.gd").new()
	Room.home(m).lab.add_child(forces)
	Room.home(m).lab.forces = forces
	var f := m.wizard(2).f
	for seat in 2:
		forces.resolve("levitation", m.wizard(seat).f, null, null, Vector3(1.4, 0.05, 0.2 - 0.4 * seat), Vector3.RIGHT, 0.7, false, 700 + seat)
	t.eq(forces.fields.size(), 2, "both live")
	var pushes := 0
	var was := Knockback.com_velocity(f)
	var off := 0
	var longest := 0
	for i in 400:
		await Kit.steps(self, 1)
		var now := Knockback.com_velocity(f)
		if (now - was).length() > 0.5:
			pushes += 1
		was = now
		off = off + 1 if f.in_air() else 0
		longest = maxi(longest, off)
	print("TWO FIELDS pushes=%d longest off his feet %.2f s" % [pushes, longest / 120.0])
	t.check(pushes <= 2 and longest / 120.0 < 1.2, "one push a field, and he comes down between them")
	for i in 5:
		forces.resolve(["levitation", "gravity", "nature", "time", "beasts"][i], m.wizard(0).f, null, null, Vector3(-1.0, 0.05, 3), Vector3.RIGHT, 0.7, false, 800 + i)
	t.check(forces.fields.filter(func(r): return r.owner == m.wizard(0).f).size() <= 3, "one caster keeps three at most")
	await Kit.close(self, m)


func test_moths_take_a_long_line_after_their_warning() -> void:
	for answer in ["long", "short", "light"]:
		var m := await Room.room(self, {"seed":17})
		Room.put(m, 0, Vector3(-3.5, 0, 0))
		Room.put(m, 3, Vector3(1.6, 0, 0))
		Room.put(m, 1, Vector3(-4.5, 0, -4.5))
		Room.put(m, 2, Vector3(4.5, 0, 4.5))
		await Kit.steps(self, 60)
		await _double(m, 0, "beasts", m.wizard(3).f.torso.global_position)
		for i in 90:
			await Kit.steps(self, 1)
			if not _fields(m).is_empty():
				break
		t.check(_fields(m).size() == 1 and _fields(m)[0].target == m.wizard(3).f, "%s: moths over him" % answer)
		var ci: CasterInput = m.inputs[3]
		ci.press(ci.wand_hand())
		var lost := -1.0
		for i in 200:
			ci.look(Vector2(1.5 * cos(i * 0.1), 1.5 * sin(i * 0.1)))
			await Kit.steps(self, 1)
			if answer == "short" and i == 50:
				ci.unpress(ci.wand_hand())
				break
			if answer == "light" and i == 70:
				Room.home(m).lab.forces.dispel(_fields(m)[0].at, "air")
			if not ci.drawing:
				lost = i / 120.0
				break
		print("MOTHS %s: line lost at %.2f s" % [answer, lost])
		if answer == "long":
			t.check(lost >= 0.95 and lost < 1.3, "they let go for him after a second, warned half a second before")
		else:
			t.check(lost < 0.0, "%s: his line is his own" % answer)
		if ci.drawing:
			ci.unpress(ci.wand_hand())
		await Kit.close(self, m)
