extends Node
## Tethers in a friends' room (Earth, its Strut, Ice): every seat has its own cord and its own second click; two foes are
## never tied to each other; a held wizard is one hold with a limit; a guest sees both ends on the same things.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
var t


func _put(m: DuelMatch) -> void:
	Room.put(m, 1, Vector3(0.0, 0, 0.0))
	Room.put(m, 0, Vector3(0.0, 0, 4.0))
	Room.put(m, 2, Vector3(4.0, 0, 0.0))
	if m.casters.size() > 3:
		Room.put(m, 3, Vector3(-4.0, 0, 0.0))
	await Kit.steps(self, 60)


func _aim(m: DuelMatch, seat: int, at: Vector3) -> void:
	var cam: Object = m.cams[seat]
	for i in 7:
		var v: Vector3 = at - cam.global_position
		cam.yaw = atan2(v.x, v.z)
		cam.pitch = atan2(v.y, Vector2(v.x, v.z).length())
		cam.place(0.0)


func _tap(m: DuelMatch, seat: int, at: Vector3) -> void:
	_aim(m, seat, at)
	var ci: CasterInput = m.inputs[seat]
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 2)


## Seat `seat` draws and lets go at `at`: its cord, once it holds something.
func _line(m: DuelMatch, seat: int, at: Vector3, school := "earth", o := {}) -> Node:
	var ev := await Room.cast(self, m, seat, [school], "tether", at, o)
	if not t.check(ev != null and ev.spec.form == "tether" and ev.spec.subject == school, "seat %d draws %s" % [seat, school]):
		return null
	for i in 150:
		await Kit.steps(self, 1)
		var line: Variant = Room.home(m)._cords.get(seat)
		if is_instance_valid(line) and line.state != "fly":
			return line
	return null


func test_two_seats_two_cords_and_a_limit() -> void:
	var m := await Room.room(self, {"seed":91})
	await _put(m)
	var foe := m.wizard(1).f
	var a := await _line(m, 2, foe.torso.global_position)
	if not t.check(a != null and a.state == "waiting" and a.a.fighter == foe, "seat 2 holds seat 1 (%s)" % [a.last_reason if a != null else "nothing"]):
		await Kit.close(self, m)
		return
	# Its own second click, and nobody else's: another foe at the far end is refused.
	await _tap(m, 0, Vector3(1.5, 0, 2.0))
	t.eq(a.state, "waiting", "another seat's click is not his")
	await _tap(m, 2, m.wizard(3).f.torso.global_position)
	t.check(a.state == "off" and not m.casters[2].has_meta(&"tether_tap"), "two foes on one cord: refused (%s)" % a.last_reason)
	var from := foe.torso.global_position
	a = await _line(m, 2, from)
	if t.check(a != null and a.state == "waiting", "again"):
		await _tap(m, 2, Vector3(3.0, 0, 2.6))
		if t.check(a.state == "tied" and a.b.fighter == null, "to the floor (%s)" % a.last_reason):
			var ci: CasterInput = m.inputs[1]
			t.check(ci.can_begin(ci.wand_hand()), "held, he can still draw")
			t.check(not RuneTrap.claim_control(foe, 0.1), "one hold")
			# Another seat's cord at the same time, on a thing of its own.
			var held := 0
			for i in 330:
				await Kit.steps(self, 1)
				held += int(a.state == "tied")
				if a.state != "tied":
					break
			print("TETHER held %.2f s, he moved %.2f m, peak %.0f N, %s" % [held / 120.0, foe.torso.global_position.distance_to(from), a.peak, a.last_reason])
			t.check(held <= 120 * 2 + 4, "no longer than the table says")
			t.check(foe.torso.global_position.distance_to(from) > 0.3, "and it pulled")
			t.check(not RuneTrap.claim_control(foe, 0.1), "and he has his peace after it")
	await Kit.close(self, m)


func test_two_at_once_and_never_a_partner() -> void:
	var m := await Room.room(self, {"seed":92, "teams":true, "party":false, "arena":"lake"})
	await _put(m)
	var a := await _line(m, 0, m.wizard(1).f.torso.global_position)
	t.check(a == null or a.state == "off", "a partner is not an anchor")
	a = await _line(m, 0, Vector3(1.6, 0, 2.6), "ice")
	var b := await _line(m, 3, Vector3(-2.6, 0, 1.8), "earth", {"polarity":"reversed"})
	if t.check(a != null and b != null and a != b, "two cords"):
		print("TETHER two at once: %s %s / %s %s" % [a.state, a.last_reason, b.state, b.last_reason])
		t.check(b.state == "waiting" and b.brace, "the strut waits for its second end")
		t.check(a.state in ["waiting", "tied"] or a.last_reason in ["loose", "expired"], "and the ice of the other lives its own life")
	await Kit.close(self, m)


func test_a_guest_sees_both_ends() -> void:
	var o := {"mode":"net", "foe":"dummy", "dedicated":true, "training":false, "bot_tier":0, "players":3, "seed":93}
	var h := await Room.room(self, o)
	var world := World.new()
	world.bind(h, true)
	await _put(h)
	world.drain()
	var line := await _line(h, 2, h.wizard(1).f.torso.global_position)
	if not t.check(line != null and line.state == "waiting", "a cord on the host"):
		await Kit.close(self, h)
		return
	var part: String = line.a.host.part_name
	var rows := world.drain()
	await _tap(h, 2, Vector3(3.0, 0, 2.6))
	t.eq(line.state, "tied", "tied")
	await Kit.steps(self, 20)
	rows.append_array(world.drain())
	h.court.get_node("FriendsWire")._book_at = 0.0
	var book: Array = world.drain().filter(func(r): return r[0] == "book")
	line._end("cut", 0.4)
	var over := world.drain()
	t.eq(h.court.get_node("FriendsWire").dropped, 0, "every row is a good one")
	var told := rows.filter(func(r): return String(r[0]).begins_with("cord"))
	await Kit.close(self, h)
	o.merge({"full_magic":true, "party":true, "arena":"lake", "replica":true, "dedicated":false, "local_slot":2}, true)
	for late in [false, true]:
		var g := Kit.start(self, o)
		await Kit.steps(self, 4)
		var picture := World.new()
		picture.bind(g, false)
		var wire := g.court.get_node("FriendsWire")
		if late:
			t.check(picture.apply([book[-1]]), "one who comes late")
		else:
			t.check(picture.apply(told.slice(0, 2)) and g.casters[2].has_meta(&"tether_tap"), "his own cord waits for his second click")
			await Kit.steps(self, 6)
			t.check(picture.apply(told.slice(2)) and not g.casters[2].has_meta(&"tether_tap"), "and has it")
		await Kit.steps(self, 40)
		var seen: TetherFx = wire._corded(2)
		if t.check(seen != null, "the cord is there"):
			t.check(seen.a_node == g.wizard(1).f.by_name[part] and seen.state == "tied", "on the same limb, tied (%s, %s)" % [part, seen.state])
			t.check(seen.b_world.distance_to(Vector3(3.0, 0, 2.6)) < 0.5, "to the same place (%s)" % seen.b_world)
		t.check(picture.apply(over.filter(func(r): return r[0] == "cord_end")) and wire.cords.is_empty(), "and it breaks")
		t.check(not picture.apply([["cord", 2, "air", false, 0, Vector3.ZERO, Vector3.RIGHT * 9.0]]) and not picture.apply([["cord_a", 2, 0, "torso", 4, Vector3.ZERO]]), "nonsense is refused")
		await Kit.close(self, g)
