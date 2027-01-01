extends "res://tests/air_kit.gd"
## The body in the air (scripts/fighter/air_body.gd; Guy, 31 Dec: a man thrown or lifted stood stiff as a post). Whoever is thrown or
## lifted leaves the pose he stands in, his own jump does not count, he flies and lands where he did, he can cast up there, and he is
## on his feet again after it.

func _stand() -> void:
	AirBody.on = true
	await open({"headless": true})


func _shut() -> void:
	AirBody.on = true
	await Kit.close(self, m)


## The same throws with the piece and without it: how he held himself, and where he went.
func test_he_leaves_the_standing_pose_and_flies_the_same_way() -> void:
	for th: Array in [["toss", Vector3(3.0, 6.0, 0), 270], ["toss", Vector3(-2.6, 6.2, 0), 270], ["spring", Vector3.ZERO, 230], ["lift", Vector3.ZERO, 480]]:
		var got := []
		for on in [false, true]:
			await open({"headless": true})
			AirBody.on = on
			await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
			var hits: int = 0
			var seen := f.parts.reduce(func(a: int, p: VoxelPart) -> int: return a + p.alive_count, 0)
			await throw(th[0], th[1], th[2])
			hits = seen - f.parts.reduce(func(a: int, p: VoxelPart) -> int: return a + p.alive_count, 0)
			var top := 0.0
			var lean := 0.0
			var swing := AABB()
			var fast := 0.0
			var n := 0
			for e: Dictionary in trace:
				top = maxf(top, e.com.y)
				fast = minf(fast, e.v.y)
				if e.ground:
					continue
				lean = maxf(lean, acos(clampf(e.up, -1.0, 1.0)))
				swing = AABB(e.arm, Vector3.ZERO) if n == 0 else swing.expand(e.arm)
				n += 1
			got.append({"down": down_at(), "top": top, "lean": lean, "swing": swing.size.length(), "fast": fast, "state": f.state, "lost": hits,
				"upright": (PD.quat_of(f.torso) * UP).y, "own": f.air.flights})
			await _shut()
		var a: Dictionary = got[0]
		var b: Dictionary = got[1]
		var what := "%s %s" % [th[0], str(th[1])]
		print("AIR ", what, "\n  was ", a, "\n  is  ", b)
		t.check(b.lean > a.lean + (0.12 if th[0] == "lift" else 0.35), "%s: his trunk goes over (%.2f rad, it was %.2f)" % [what, b.lean, a.lean])
		t.check(b.swing > a.swing + (0.05 if th[0] == "lift" else 0.3), "%s: his wand arm swings (%.2f m, it was %.2f)" % [what, b.swing, a.swing])
		t.check(absf(b.top - a.top) < 0.12, "%s: as high as before (%.2f, %.2f)" % [what, b.top, a.top])
		t.check(not a.down.is_empty() and not b.down.is_empty() and ((a.down.com - b.down.com) as Vector3).slide(UP).length() < 0.35, "%s: down in the same place (%s, %s)" % [what, str(b.down), str(a.down)])
		t.check(absi(int(a.down.get("i", 0)) - int(b.down.get("i", 999))) <= 14, "%s: down at the same time (%s, %s steps)" % [what, str(b.down.get("i")), str(a.down.get("i"))])
		t.check(absi(b.lost - a.lost) <= 3, "%s: the wound of it is what it was (%d, %d)" % [what, b.lost, a.lost])
		t.check(b.state == a.state, "%s: on his feet, or knocked down, as he was (%s, %s)" % [what, b.state, a.state])
		if a.state == "stand":
			t.check(b.upright > 0.9, "%s: upright after it (%.2f)" % [what, b.upright])
		t.check(b.own == 1, "%s: one flight counted (%d)" % [what, b.own])


## A gentle lift is a calm one, a throw is not.
func test_a_gentle_lift_is_calm_and_a_throw_is_wild() -> void:
	await _stand()
	await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
	var calm := [0.0, 1.0]
	await throw("lift", Vector3.ZERO, 400, func(_i: int) -> void:
		if f.air.t > 0.5:     # (calm takes a third of a second to come)
			calm[0] = maxf(calm[0], f.air.calm)
			calm[1] = minf(calm[1], f.air.calm))
	t.check(calm[1] > 0.7, "borne gently he is calm (%.2f to %.2f)" % calm)
	await steps(60)
	var wild := [0.0]
	await throw("toss", Vector3(3.0, 6.0, 0), 150, func(_i: int) -> void: wild[0] = maxf(wild[0], f.air.calm if f.air.t > 0.0 else 0.0))
	t.check(wild[0] < 0.4, "thrown he is not (%.2f)" % wild[0])
	await _shut()


## Two throws in a row do not look alike.
func test_two_throws_in_a_row_differ() -> void:
	await _stand()
	var arms := []
	for i in 2:
		await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
		await throw("toss", Vector3(3.0, 6.0, 0), 80)
		arms.append(trace.map(func(e: Dictionary) -> Vector3: return e.arm))
		await steps(150)
	var most := 0.0
	for i in 80:
		most = maxf(most, (arms[0][i] as Vector3).distance_to(arms[1][i]))
	t.check(most > 0.25, "the wand arm goes another way (%.2f m apart at most)" % most)
	await _shut()


## His own jump and his own dash are not this.
func test_his_own_jump_and_dash_are_not_it() -> void:
	await _stand()
	await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
	var before: int = f.air.flights
	who.jump()
	var up := false
	var k := 0.0
	for i in 160:
		await get_tree().physics_frame
		up = up or not f.on_ground
		k = maxf(k, f.air.k)
	t.check(up, "he jumped")
	t.check(f.air.flights == before and k == 0.0, "his jump is his own (%d flights, %.2f)" % [f.air.flights - before, k])
	who.dash_v = Vector3(6.0, 0, 0)
	for i in 24:
		await get_tree().physics_frame
		k = maxf(k, f.air.k)
	who.dash_v = Vector3.ZERO
	await steps(40)
	t.check(f.air.flights == before and k == 0.0, "his dash is his own (%.2f)" % k)
	# Thrown out of his own jump, he is thrown.
	who.jump()
	await steps(20)
	kick(Vector3(4.0, 5.0, 0))
	await steps(30)
	t.check(f.air.flights == before + 1 and f.air.k > 0.9, "thrown out of his jump he knows it (%d, %.2f)" % [f.air.flights - before, f.air.k])
	await _shut()


## The wand hand comes back for a spell, and a stroke drawn up there is cast up there.
func test_he_can_cast_in_the_air() -> void:
	await _stand()
	await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
	var ci: CasterInput = m.inputs[1]
	var side := who.wand_side()
	var share := [1.0, 1.0]
	var held := [false]
	await throw("spring", Vector3.ZERO, 150, func(i: int) -> void:
		if i == 40:
			share[0] = f.air._arm[side]
			ci.press(ci.wand_hand())
			held[0] = who.aim_point != null
		elif i == 70:
			share[1] = f.air._arm[side]
			held[0] = held[0] or who.aim_point != null
			ci.unpress(ci.wand_hand()))
	t.check(held[0], "the stroke is begun in the air")
	t.check(share[0] > 0.9 and share[1] < 0.1, "his wand arm is his own within a quarter of a second (%.2f, then %.2f)" % share)
	await _shut()


## What cannot wave does not: a severed arm, a stoned man, a dead one; and none of it breaks.
func test_the_severed_the_stoned_and_the_dead_go_through_it() -> void:
	await _stand()
	await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
	Kit.cut(f, "L", 400.0)
	await steps(10)
	await throw("toss", Vector3(2.0, 6.0, 0), 130)
	t.check(f.air.flights >= 1, "one with a cut arm flies as the others do")
	await steps(120)
	f.air.t = 0.0
	preload("res://scripts/fighter/stone.gd").petrify(f, "armR")
	kick(Vector3(0, 5.0, 0))
	await steps(60)
	f.die("test")
	kick(Vector3(0, 5.0, 0))
	await steps(60)
	t.check(f.alive or f.air.k == 0.0, "the dead do not wave (%.2f)" % f.air.k)
	await _shut()


## Off his feet by the model's own push (down, loose) he is the piece's as well, and gets up when he did.
func test_a_knockdown_push_gets_up_as_before() -> void:
	var up := []
	var far := []
	for on in [false, true]:
		await open({"headless": true})
		AirBody.on = on
		await put(Vector3(-2.0, 0, 2.6), PI * -0.5)
		var x := com().x
		await throw("push", Vector3(1, 0.1, 0), 420)
		var last := 0
		for i in trace.size():
			if trace[i].state != "stand":
				last = i
		up.append(last)
		far.append(com().x - x)
		await _shut()
	print("AIR push up ", up, " far ", far)
	t.check(absi(up[0] - up[1]) <= 40, "he is up when he was (%s steps)" % str(up))
	t.check(absf(far[0] - far[1]) < 0.6, "as far as he went (%s m)" % str(far))


## Pushed over from behind he lies on his arms: he gets up all the same, whichever way he lies.
func test_pushed_over_from_behind_he_gets_up() -> void:
	for e: Array in [[240.0, 0.3, 7], [240.0, 0.3, 42], [340.0, 0.4, 7], [340.0, 0.4, 300]]:
		await open({"headless": true, "seed": e[2]})
		AirBody.on = true
		await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
		Knockback.push_only(f, e[0], Vector3(1, e[1], 0), f.torso.global_position, "air")
		var last := 0
		for i in 480:
			await get_tree().physics_frame
			if f.state != "stand":
				last = i
		t.check(last > 60 and last < 420, "%d N s, seed %d: on his feet again after %d steps" % [int(e[0]), e[2], last])
		t.check(f.air._pairs.is_empty(), "and his arms meet his body again")
		await _shut()


## Lying with his head in under a ledge, or against a wall, he does not hang there half risen and sink down again: he comes out from there and stands.
func test_he_gets_up_from_under_a_ledge_and_off_a_wall() -> void:
	var was := AirBody.stuck_s
	var up := {"ledge": [], "wall": []}
	for what: String in up:
		for free: bool in [false, true]:
			await open({"headless": true, "seed": 42})
			AirBody.on = true
			AirBody.stuck_s = was if free else INF
			await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
			Knockback.push_only(f, 340.0, Vector3(1, 0.3, 0), f.torso.global_position, "air")
			await steps(120)
			var head := f.head.global_position
			var way := (head - f.torso.global_position).slide(UP).normalized()
			var b := StaticBody3D.new()
			b.collision_layer = VoxelPart.LAYER_WORLD
			var s := CollisionShape3D.new()
			s.shape = BoxShape3D.new()
			s.shape.size = Vector3(2.4, 0.3 if what == "ledge" else 3.0, 1.2)
			b.add_child(s)
			m.court.add_child(b)
			var at := head.slide(UP) + way * (0.45 if what == "ledge" else 0.8) + UP * (f.ground_level + (0.95 if what == "ledge" else 1.5))
			b.global_transform = Transform3D(Basis.looking_at(-way), at)
			var last := 120
			var sank := 0
			var state := f.state
			for i in range(120, 1600):
				await get_tree().physics_frame
				if f.state != "stand":
					last = i
				sank += int(state == "rising" and f.state == "down")
				state = f.state
				if i > last + 120:
					break
			up[what].append([last, sank])
			b.free()
			await _shut()
	AirBody.stuck_s = was
	print("AIR up from under a ledge, off a wall [steps, sank], without and with it ", up)
	for what: String in up:
		t.check(up[what][1][0] < 600 and up[what][1][1] == 0, "%s: up in one go (%s)" % [what, str(up[what][1])])
	t.check(up.ledge[1][0] <= up.ledge[0][0], "no later than without it (%s)" % str(up.ledge))


## Telekinesis leaves him loose, in a duel as in a social room; air does not (they never look alike).
func test_thrown_by_telekinesis_he_hangs_loose() -> void:
	for school: String in ["telekinesis", "air"]:
		await _stand()
		await put(Vector3(-2.0, 0, 2.6), PI * -0.5)
		Knockback.push_only(f, 340.0, Vector3(1, 0.1, 0), f.torso.global_position, school)
		var k := 0.0
		var off := 0
		for i in 160:
			await get_tree().physics_frame
			k = maxf(k, f.air.k)
			off += int(f.torso.global_position.y - f.ground_level > 0.6 and f.state == "down")
		t.check(off > 10, "%s took him off the floor" % school)
		t.check(k == 0.0 if school == "telekinesis" else k > 0.9, "%s: %s (%.2f)" % [school, "his limbs hang" if school == "telekinesis" else "he kicks", k])
		await _shut()


## With a spell in his hand the wand stays on its mark up there as it did.
func test_the_wand_stays_on_its_mark_in_the_air() -> void:
	var off := [0.0, 0.0]
	for on: bool in [false, true]:
		await open({"headless": true})
		AirBody.on = on
		await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
		var ci: CasterInput = m.inputs[1]
		var n := [0]
		await throw("spring", Vector3.ZERO, 165, func(i: int) -> void:
			if i == 30:
				ci.press(ci.wand_hand())
			if i >= 55 and who.aim_point != null:
				var wand: Node3D = f.weapons[who.wand_side()]
				off[int(on)] += wand.global_basis.y.normalized().angle_to((who.aim_point as Vector3) - wand.global_position)
				n[0] += 1)
		off[int(on)] /= maxf(1.0, n[0])
		t.check(n[0] > 80, "the stroke is held (%d steps)" % n[0])
		await _shut()
	t.check(off[1] < off[0] + 0.05, "%.2f rad off its mark on the way, it was %.2f" % [off[1], off[0]])


## Four men in the air cost what four men standing do, near enough.
func test_the_cost_is_small() -> void:
	await _stand()
	await put(Vector3(-2.0, 0, 2.6), PI * 0.5)
	kick(Vector3(1.0, 7.0, 0))
	f.jump_t = 0.5
	await steps(40)
	t.check(f.air.k > 0.9, "he is in the air")
	var torso := PD.quat_of(f.torso)
	var a := Time.get_ticks_usec()
	for i in 2000:
		f.air._fly(0.0, f.torso.linear_velocity, 5.0, 2.0, true)
		f.air.trunk(Quaternion.IDENTITY)
		f.air.head(Quaternion.IDENTITY, torso)
		f.air.leg("L", f.torso.global_position, torso, 0.38, 0.38)
		f.air.leg("R", f.torso.global_position, torso, 0.38, 0.38)
	var us := float(Time.get_ticks_usec() - a) / 2000.0
	print("AIR cost ", us, " us a step a man")
	t.check(us < 400.0, "%.1f us a step for a man in the air" % us)
	await _shut()
