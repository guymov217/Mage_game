extends Node
## The ice mark in a friends' room: every seat writes its own stamps and cashes only those; a partner cannot be written on;
## the joint that stiffens is one hold like any other; a guest sees the stamp on the same limb.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
var t


func _put(m: DuelMatch) -> void:
	Room.put(m, 1, Vector3(0.0, 0, 0.0))
	Room.put(m, 0, Vector3(0.0, 0, 3.4))
	Room.put(m, 2, Vector3(3.4, 0, 0.0))
	if m.casters.size() > 3:
		Room.put(m, 3, Vector3(-5.5, 0, -5.5))
	await Kit.steps(self, 60)


## Whether seat `seat` has a stamp on `at` after this drawing.
func _write(m: DuelMatch, seat: int, at: int) -> bool:
	var ev := await Room.cast(self, m, seat, ["ice"], "mark", m.wizard(at).f.torso.global_position)
	if not t.check(ev != null and ev.spec.form == "mark" and ev.spec.subject == "ice", "seat %d draws it" % seat):
		return false
	for i in 90:
		await Kit.steps(self, 1)
		if _on(m, seat, at):
			return true
	return false


func _on(m: DuelMatch, seat: int, at: int) -> bool:
	var marks: Variant = Room.home(m)._marks.get(seat)
	return is_instance_valid(marks) and marks.stamps.any(func(s): return s.stuck and s.target == m.wizard(at).f)


func test_two_casters_one_body_each_cashes_his_own() -> void:
	var m := await Room.room(self, {"seed":81})
	await _put(m)
	var a := await _write(m, 0, 1)
	var b := await _write(m, 2, 1)
	if not t.check(a and b and _on(m, 0, 1), "both stamps stand on him"):
		await Kit.close(self, m)
		return
	var home := Room.home(m)
	var f := m.wizard(1).f
	var ev := await Room.cast(self, m, 2, ["water"], "bolt", home._marks[2].stamps[0].point())
	t.check(ev != null, "seat 2's water")
	for i in 90:
		await Kit.steps(self, 1)
		if home._marks[2].detonated > 0:
			break
	var last: Dictionary = home._marks[2].last
	t.eq(home._marks[2].detonated, 1, "his own went off")
	t.check(_on(m, 0, 1) and home._marks[0].detonated == 0, "the other's stays")
	t.check(float(last.get("extra", 0.0)) > 0.0 and float(last.extra) <= float(last.base) + 0.001, "never more than twice (%s)" % [last])
	await Kit.steps(self, 2)
	var now := VoxelPart.clock()
	t.eq(f.parts.filter(func(q): return is_instance_valid(q) and q.frozen_until > now).size(), 1, "one joint stiffens")
	t.check(not RuneTrap.claim_control(f, 0.1), "one hold like any other")
	# The first one's own shot right after it, from where he sees his stamp: the blow lands, and no second hold.
	for shot in 2:
		var mine: Variant = home._marks[0].stamps[0]
		var out: Vector3 = mine.outward().slide(Vector3.UP).normalized()
		Room.put(m, 0, f.torso.global_position.slide(Vector3.UP) + out * 3.2)
		await Kit.steps(self, 20)
		ev = await Room.cast(self, m, 0, ["water"], "bolt", mine.point())
		for i in 90:
			await Kit.steps(self, 1)
			if home._marks[0].detonated > 0:
				break
		if home._marks[0].detonated > 0:
			break
	if t.check(home._marks[0].detonated == 1, "and the first one's by his own shot"):
		t.eq(home._marks[0].last.get("ice"), "immune", "without a second hold on top")
	t.check(not m.court.solid.mark_boost.is_valid(), "the court's ear is given back")
	await Kit.close(self, m)


func test_never_a_partner_and_the_ward_clears_it() -> void:
	var m := await Room.room(self, {"seed":82, "teams":true, "party":false, "arena":"lake"})
	await _put(m)
	t.check(not await _write(m, 0, 1), "a partner is not written on")
	if t.check(await _write(m, 0, 2) or await _write(m, 0, 2), "a foe is"):
		var marks: Node = Room.home(m)._marks[0]
		var out: Vector3 = marks.stamps[0].outward()
		m.cams[2].yaw = atan2(out.x, out.z)
		await Kit.steps(self, 60)
		DuelWard.of(m.wizard(2)).press(true)
		await Kit.steps(self, 110)
		t.check(not _on(m, 0, 2), "a Ward held over it burns it off")
		DuelWard.of(m.wizard(2)).press(false)
	await Kit.close(self, m)


func test_a_guest_sees_it_on_the_same_limb() -> void:
	var o := {"mode":"net", "foe":"dummy", "dedicated":true, "training":false, "bot_tier":0, "players":3, "seed":83}
	var h := await Room.room(self, o)
	var world := World.new()
	world.bind(h, true)
	await _put(h)
	world.drain()
	if not t.check(await _write(h, 2, 1), "written on the host"):
		await Kit.close(self, h)
		return
	var stamps: Array = Room.home(h).stamps()
	var rows := world.drain()
	var wire := h.court.get_node("FriendsWire")
	wire._book_at = 0.0
	var book: Array = world.drain().filter(func(r): return r[0] == "book")
	t.eq(wire.dropped, 0, "every row is a good one")
	var told := rows.filter(func(r): return r[0] in ["mark", "stamp", "unmark"])
	t.check(told.filter(func(r): return r[0] == "mark").size() >= 1 and told.filter(func(r): return r[0] == "stamp").size() == stamps.size(), "darts and stamps (%s)" % [told.map(func(r): return r[0])])
	await Kit.close(self, h)
	o.merge({"full_magic":true, "party":true, "arena":"lake", "replica":true, "dedicated":false, "local_slot":1}, true)
	for late in [false, true]:
		var g := Kit.start(self, o)
		await Kit.steps(self, 4)
		var picture := World.new()
		picture.bind(g, false)
		t.check(picture.apply([book[-1]] if late else told), "a guest takes it")
		await Kit.steps(self, 4)
		var marks: Dictionary = g.court.get_node("FriendsWire").marks
		var id: int = stamps[0][1]
		t.check(marks.has(id) and marks[id].stuck and marks[id].on == g.wizard(1).f.by_name[stamps[0][5]], "on the same limb (%s, late %s)" % [stamps[0][5], late])
		t.check(picture.apply([["rime", 2, id, 1, "shinL"], ["unmark", 2, id, "", "water", Vector3.LEFT]]) and marks[id].gone, "and it goes off")
		t.check(not picture.apply([["rime", 2, id, 1, "head"]]) and not picture.apply([["mark", 2, 5, "fire", Vector3.ZERO, Vector3.RIGHT * 20.0, 0]]), "nonsense is refused")
		await Kit.close(self, g)
