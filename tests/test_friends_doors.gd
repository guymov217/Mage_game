extends Node
## Space doors in a friends' room: a pair for each caster, and everybody who walks, runs or is thrown through one comes out
## of the other. Drawn strokes, whichever seat draws.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const Doors := preload("res://scripts/duel/school_portals.gd")
var t


## A room on the library's flat floor, the four of them out of the way along the far wall.
func _room(o := {}) -> DuelMatch:
	var m := await Room.room(self, o)
	return m


## A clear lane of the lake for tests: two spots the doors accept, found by asking the floor itself.
func _spots(m: DuelMatch, d: Node, n: Vector3, gap: float, skip: Array = []) -> Array:
	for x in range(-9, 10):
		for z in range(-9, 10):
			var a := Vector3(x * 0.8, 0, z * 0.8)
			var b := a + n * gap
			if skip.any(func(p): return p.distance_to(a) < 3.2 or p.distance_to(b) < 3.2):
				continue
			if not Room.clear(m, a + Vector3.UP * 0.9, b + Vector3.UP * 0.9, range(4)) or not Room.clear(m, a + Vector3.UP * 0.4, b + Vector3.UP * 0.4, range(4)):
				continue
			if _round(d, a) and _round(d, b) and d._stand(d._floor(a - n * 1.6), n) and d._stand(d._floor(b + n * 1.6), n):
				return [a, b]
	return []


## Whichever way the door faces (a drawn one faces along its shot).
func _round(d: Node, at: Vector3) -> bool:
	return range(8).all(func(i): return d._stand(d._floor(at), Vector3.RIGHT.rotated(Vector3.UP, i * PI / 8.0)))


func _aside(m: DuelMatch, keep: Array = []) -> void:
	for w: Wizard in m.court.wizards:
		if w.slot not in keep:
			Room.put(m, w.slot, m.court.spawns[w.slot].position)


func _pair(m: DuelMatch, seat: int, spots: Array) -> Node:
	var home := Room.home(m)
	var tip := m.wizard(seat).tip()
	for at: Vector3 in spots:
		var ev := await Room.cast(self, m, seat, ["space"], "bolt", at)
		t.check(ev != null and ev.spec.subject == "space", "seat %d draws a door" % seat)
		await Kit.steps(self, 90)
	return home.doors(seat)


func test_each_caster_has_his_own_pair_and_anyone_runs_through() -> void:
	var m := await _room()
	var home := Room.home(m)
	var probe: Node = home.doors(0)
	var first := _spots(m, probe, Vector3.RIGHT, 6.0)
	var second := _spots(m, probe, Vector3.BACK, 5.0, first)
	if not t.check(first.size() == 2 and second.size() == 2, "room for two pairs"):
		await Kit.close(self, m)
		return
	var a := await _pair(m, 0, first)
	var b := await _pair(m, 3, second)
	t.check(a.gates.size() == 2 and b.gates.size() == 2 and a != b, "both pairs stand (%d, %d)" % [a.gates.size(), b.gates.size()])
	t.check(m.court.solid.blade_walls.has(a) and m.court.solid.blade_walls.has(b), "both turn what flies")
	# Seat 2 cast neither. He runs through seat 0's first door.
	var w := m.wizard(2)
	var gate: Dictionary = a.gates[0]
	var out: Dictionary = a.gates[1]
	var start: Vector3 = gate.at + gate.n * 1.3
	Room.put(m, 2, start)
	await Kit.steps(self, 20)
	var way: Vector3 = -(gate.n as Vector3)
	m.cams[2].yaw = atan2(way.x, way.z)
	m.inputs[2].move_axis = Vector2(0, 1)
	var speed := 0.0
	var after := 0.0
	var crossed := []
	a.crossed.connect(func(slot, pair, from, to): crossed.append([slot, pair, from, to]))
	for i in 240:
		if crossed.is_empty():
			speed = Knockback.com_velocity(w.f).slide(Vector3.UP).length()
		await Kit.steps(self, 1)
		if not crossed.is_empty():
			after = Knockback.com_velocity(w.f).slide(Vector3.UP).length()
			break
	m.inputs[2].move_axis = Vector2.ZERO
	t.check(crossed.size() == 1 and crossed[0][0] == 2 and crossed[0][1] == 0, "a man who cast neither crosses")
	t.check(speed > 1.0 and absf(after - speed) < 0.5, "he keeps his speed (%.2f, %.2f m/s)" % [speed, after])
	t.check(w.f.torso.global_position.distance_to(out.at) < 2.2 and w.f.alive and w.f.state == "stand", "and stands at the other door")
	await Kit.steps(self, 60)
	t.check(crossed.size() == 1, "no way back at once")
	await Kit.close(self, m)


func _throw(m: DuelMatch, slot: int, v: Vector3) -> void:
	var f := m.wizard(slot).f
	Knockback._throw(m.court.knock, f, v, {"tier":3, "dv":v.length(), "v":v, "dir":v.normalized(), "at":f.torso.global_position, "blast":false, "tk":false})


func test_a_thrown_man_flies_out_of_the_other_door() -> void:
	var rises := []
	for through in [false, true]:
		var m := await _room({"seed":9})
		var home := Room.home(m)
		var d: Node = home.doors(1)
		var spots := _spots(m, d, Vector3.RIGHT, 6.0)
		if not t.check(spots.size() == 2, "room for a pair"):
			await Kit.close(self, m)
			return
		if through:
			t.check(d.mark(spots[0], Vector3.RIGHT, false, m.wizard(1).f) and d.mark(spots[1], Vector3.BACK, false, m.wizard(1).f), "doors at a right angle")
		var crossed := []
		d.crossed.connect(func(slot, _pair, from, to): crossed.append([slot, from, to]))
		Room.put(m, 2, spots[0] - Vector3.RIGHT * 1.2)
		await Kit.steps(self, 30)
		var f := m.wizard(2).f
		_throw(m, 2, Vector3(6.5, 2.4, 0.0))
		var before := Vector3.ZERO
		var after := Vector3.ZERO
		var up := -1
		var slams := []
		m.court.knock.wall_slam.connect(func(at, _n, s): slams.append([at, s]))
		for i in 900:
			if crossed.is_empty():
				before = Knockback.com_velocity(f)
			await Kit.steps(self, 1)
			if not crossed.is_empty() and after == Vector3.ZERO:
				after = Knockback.com_velocity(f)
			if f.state == "rising":
				up = i
				break
		rises.append(up)
		if through:
			t.check(crossed.size() == 1 and crossed[0][0] == 2, "he crosses once, in the air")
			t.check(absf(before.length() - after.length()) < 0.6 and after.z > 3.0 and absf(after.x) < 2.0, "the flight turns and is no faster (%s, %s)" % [before, after])
			t.check(slams.is_empty() and f.alive, "a door is not a wall")
		await Kit.close(self, m)
	t.check(rises[0] > 0 and rises[1] > 0 and absi(rises[1] - rises[0]) < 200, "he gets up by his own clock (%s steps)" % [rises])


func test_blocked_landing_ward_and_the_double() -> void:
	var m := await _room()
	var home := Room.home(m)
	var d: Node = home.doors(2)
	var spots := _spots(m, d, Vector3.RIGHT, 6.0)
	# The double: from the caster's own feet, and it takes him, not seat 0.
	Room.put(m, 2, spots[0])
	Room.put(m, 0, spots[0] + Vector3(0, 0, 2.4))
	await Kit.steps(self, 30)
	var crossed := []
	d.crossed.connect(func(slot, _pair, _from, _to): crossed.append(slot))
	var ev := await Room.cast(self, m, 2, ["space", "space"], "bolt", spots[1])
	t.check(ev != null and ev.spec.payload == "space", "the double is drawn")
	await Kit.steps(self, 150)
	print("DOORS the double: cast at %s, gates %s, denied %d" % [spots, d.gates.map(func(g): return g.at), d.denied])
	t.eq(crossed, [2], "the double takes the one who cast it")
	d._clear()
	# His Ward up in the warning: he stays.
	Room.put(m, 2, spots[0])
	await Kit.steps(self, 200)
	crossed.clear()
	t.check(d.mark(spots[1], Vector3.RIGHT, true, m.wizard(2).f), "again")
	DuelWard.of(m.wizard(2)).press(true)
	await Kit.steps(self, 120)
	t.check(crossed.is_empty(), "a raised Ward keeps him where he is")
	DuelWard.of(m.wizard(2)).press(false)
	d._clear()
	# No room beyond: he stays on this side.
	t.check(d.mark(spots[0], Vector3.LEFT, false, m.wizard(2).f) and d.mark(spots[1], Vector3.RIGHT, false, m.wizard(2).f), "a plain pair")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 2.4, 2.4)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	for side in [0.6, -0.6]:
		var w2 := wall if side > 0 else wall.duplicate()
		if side < 0:
			m.court.add_child(w2)
		w2.global_position = spots[1] + Vector3(side, 1.25, 0)
	Room.put(m, 3, spots[0] - Vector3.RIGHT * 1.2)
	await Kit.steps(self, 30)
	crossed.clear()
	_throw(m, 3, Vector3(5.0, 1.6, 0.0))
	await Kit.steps(self, 120)
	t.check(crossed.is_empty() and d.denied > 0, "no room at the far side, nobody crosses")
	await Kit.close(self, m)


func test_a_shot_and_a_loose_stone_cross_once() -> void:
	var m := await _room()
	var home := Room.home(m)
	var d: Node = home.doors(3)
	var spots := _spots(m, d, Vector3.RIGHT, 6.0)
	t.check(d.mark(spots[0], Vector3.RIGHT, false, m.wizard(3).f) and d.mark(spots[1], Vector3.BACK, false, m.wizard(3).f), "a pair")
	await Kit.steps(self, 4)
	var sp := m.court.solid
	var shot := sp.spawn({"pos":spots[0] + Vector3(-0.6, 1.3, 0), "vel":Vector3.RIGHT * 24.0, "form":"bolt", "school":"fire", "cast":790, "mass_kg":0.2, "g":0.0, "draw_fly":false})
	await Kit.steps(self, 5)
	t.check(d.passed == 1 and shot.vel.z > 23.0, "seat 1's fire turns in seat 3's door")
	var stone := sp.spawn({"pos":spots[0] + Vector3(-0.5, 1.0, 0.2), "vel":Vector3.RIGHT * 6.0, "form":"bolt", "school":"earth", "cast":791, "mass_kg":0.3, "g":0.0, "draw_fly":false})
	stone.state = SolidPieces.LOOSE
	await Kit.steps(self, 20)
	t.eq(d.passed, 2, "a loose stone crosses, once")
	await Kit.close(self, m)


func test_partners_and_the_cost_of_four_pairs() -> void:
	var m := await _room({"teams":true, "party":false})
	var home := Room.home(m)
	t.check(home.slide == null and home.foes(0).size() == 2 and not home.foes(0).has(m.wizard(1).f), "pairs: two foes, never the partner")
	var used: Array = []
	for seat in 4:
		var d: Node = home.doors(seat)
		var spots := _spots(m, d, Vector3.RIGHT, 3.2, used)
		if not t.check(spots.size() == 2 and d.mark(spots[0], Vector3.LEFT, false, m.wizard(seat).f) and d.mark(spots[1], Vector3.RIGHT, false, m.wizard(seat).f), "seat %d's pair" % seat):
			break
		used.append_array(spots)
	for i in 60:
		m.court.solid.spawn({"pos":Vector3(randf_range(-4, 4), 0.6, randf_range(-4, 4)), "vel":Vector3.UP, "form":"bolt", "school":"earth", "cast":900 + i, "mass_kg":0.1, "draw_fly":false}).state = SolidPieces.LOOSE
	await Kit.steps(self, 5)
	var us := 0
	for i in 60:
		var from := Time.get_ticks_usec()
		home._physics_process(0.0)
		us += Time.get_ticks_usec() - from
		await Kit.steps(self, 1)
	print("DOORS four pairs, 60 loose stones: %.1f us a step" % (us / 60.0))
	t.check(us / 60.0 < 2000.0, "cheap enough")
	await Kit.close(self, m)


func test_a_thawed_floe_closes_only_its_own_pair() -> void:
	var m := await _room()
	var home := Room.home(m)
	var ice = m.court.get_node("LakeIce")
	var a: Node = home.doors(0)
	var b: Node = home.doors(1)
	var one := _spots(m, a, Vector3.RIGHT, 4.0)
	var two := _spots(m, b, Vector3.RIGHT, 4.0, one)
	t.check(a.mark(one[0], Vector3.LEFT, false, m.wizard(0).f) and a.mark(one[1], Vector3.RIGHT, false, m.wizard(0).f), "one pair")
	t.check(b.mark(two[0], Vector3.LEFT, false, m.wizard(1).f) and b.mark(two[1], Vector3.RIGHT, false, m.wizard(1).f), "two pairs")
	var cells: Array = [two[0], two[0] + Vector3.BACK * Doors.WIDTH, two[0] - Vector3.BACK * Doors.WIDTH, two[1]].map(ice.cell_at)
	t.check(ice.melt(ice.cell_at(one[0])), "the ice under one of them thaws")
	await Kit.steps(self, 2)
	t.check(a.gates.is_empty(), "its pair closes")
	t.check(ice.cell_at(one[0]) in cells or b.gates.size() == 2, "the other stands")
	await Kit.close(self, m)
