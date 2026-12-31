extends Node
## Rings of Time and Air in a friends' room: one for each caster, on his own mana, against his foes and never his partner.
## A shot that Time slows is slow on the other machines too.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
var t


func _put(m: DuelMatch) -> void:
	for w: Wizard in m.court.wizards:
		Room.put(m, w.slot, m.court.spawns[w.slot].position)
	Room.put(m, 0, Vector3(-3.0, 0, 1.0))
	Room.put(m, 3, Vector3(3.0, 0, 1.0))
	await Kit.steps(self, 60)


func _ring(m: DuelMatch, seat: int, school: String) -> Node:
	var ev := await Room.cast(self, m, seat, [school], "orbit", Vector3.ZERO)
	if not t.check(ev != null and ev.spec.form == "orbit" and ev.spec.subject == school, "seat %d draws a ring of %s" % [seat, school]):
		return null
	await Kit.steps(self, 90)
	return Room.home(m)._rings.get(seat)


func test_two_rings_at_once_and_a_shot_in_each() -> void:
	var m := await Room.room(self, {"seed":71})
	await _put(m)
	var a := await _ring(m, 0, "time")
	var b := await _ring(m, 3, "air")
	if a != null and b != null:
		t.check(a.left() == 3 and b.left() == 3 and a.source == m.wizard(0).f and b.source == m.wizard(3).f, "each round its own caster")
		t.check(m.casters[0].pool.orbit_regen < 1.0 and m.casters[3].pool.orbit_regen < 1.0 and m.casters[1].pool.orbit_regen == 1.0, "each on its own mana")
		var told := []
		Room.home(m).told.connect(func(r): told.append(r))
		Room.put(m, 1, Vector3(-3.0, 0, 5.4))
		await Kit.steps(self, 40)
		var ev := await Room.cast(self, m, 1, ["ice"], "bolt", m.wizard(0).f.torso.global_position)
		var slow := INF
		for i in 200:
			await Kit.steps(self, 1)
			for p: SolidPieces.Piece in m.court.solid.pieces:
				if p.caster == m.wizard(1).f and p.in_flight() and p.has_meta(&"orbit_intercept"):
					slow = minf(slow, p.vel.length())
		var bends := told.filter(func(r): return r[0] == "bend")
		print("ORBIT the shot's least speed %.1f m/s, told %s" % [slow, bends.map(func(r): return snappedf(r[3].length(), 0.1))])
		t.check(ev != null and a.left() == 2 and slow < 12.0, "Time holds it back and pays one of its bodies")
		t.check(not bends.is_empty() and bends[0][3].length() < 12.0, "and says how slow")
		t.check(b.left() == 3, "the other ring has nothing to do with it")
	await Kit.close(self, m)


func test_it_strikes_a_foe_and_spares_a_partner() -> void:
	var m := await Room.room(self, {"seed":72, "teams":true, "party":false})
	await _put(m)
	var a := await _ring(m, 3, "air")
	if a != null:
		Room.put(m, 2, m.wizard(3).f.torso.global_position.slide(Vector3.UP) + Vector3(1.3, 0, 0))
		await Kit.steps(self, 120)
		t.check(a.strikes == 0 and a.left() == 3, "his partner walks in and nothing happens")
		Room.put(m, 2, m.court.spawns[2].position)
		Room.put(m, 1, m.wizard(3).f.torso.global_position.slide(Vector3.UP) + Vector3(1.3, 0, 0))
		await Kit.steps(self, 120)
		t.check(a.strikes >= 1 and a.left() < 3, "a foe is struck (%d)" % a.strikes)
	await Kit.close(self, m)


func test_the_guest_sees_the_same_ring() -> void:
	var m := await Room.room(self, {"seed":73, "mode":"net", "foe":"dummy", "dedicated":true, "training":false, "bot_tier":0, "players":4})
	var world := World.new()
	world.bind(m, true)
	await _put(m)
	world.drain()
	var tape := []
	var take := func() -> void: tape.append(var_to_bytes(world.drain()))
	get_tree().physics_frame.connect(take)
	var a := await _ring(m, 3, "time")
	if a != null:
		Room.put(m, 1, Vector3(3.0, 0, 5.4))
		await Kit.steps(self, 40)
		await Room.cast(self, m, 1, ["ice"], "bolt", m.wizard(3).f.torso.global_position)
		await Kit.steps(self, 100)
	get_tree().physics_frame.disconnect(take)
	var left: int = a.left() if a != null else -1
	var at: Vector3 = m.wizard(3).f.torso.global_position
	await Kit.close(self, m)
	var g := Kit.start(self, {"mode":"net", "party":true, "replica":true, "full_magic":true, "players":4, "arena":"lake", "local_slot":1, "seed":73})
	Pose.new().freeze(g, 1)
	world = World.new()
	world.bind(g, false)
	g.wizard(3).f.teleport(at.slide(Vector3.UP), true)
	var good := true
	for bytes: PackedByteArray in tape:
		good = world.apply(bytes_to_var(bytes)) and good
		await Kit.steps(self, 1)
	t.check(good, "every row is taken")
	var ring: OrbitFx = g.court.get_node("FriendsWire")._turning(3)
	if t.check(ring != null, "the ring turns there"):
		var n := ring.bodies.filter(func(r): return r.state in ["wait", "fly", "circle"]).size()
		t.eq(n, left, "with as many bodies left")
	t.check(world.apply([["ring_end", 3, true]]), "and it ends when the host says")
	await Kit.close(self, g)
