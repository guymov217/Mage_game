extends "res://tests/measure_kit.gd"
const ID := "behemoth"
const ORDER := "size+necromancy"


func _cold_stock(m: DuelMatch, at: Vector3) -> SolidPieces.Piece:
	var p := m.court.solid.spawn({"mat":"bone_chunk","school":"necromancy","cls":"bone","form":"bolt",
		"size_m":0.19,"mass_kg":0.45,"pos":at + UP * 0.11,"vel":Vector3.ZERO,"clash":false})
	p.state = SolidPieces.REST
	p.ground = true
	return p


func _raised_brawler(m: DuelMatch) -> Node:
	await lane(m,7.51,5.0)
	var at := foot_of(m.wizard(1).f)
	var stock := _cold_stock(m,at + Vector3.BACK * 0.79)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if not windy_paid(c,ID,"raise"):
		return null
	if not t.check(await until(HZ,func(): return is_instance_valid(c) and c.frames.size() == 1),"one paid raised walker"):
		return null
	if not t.check(stock.state == SolidPieces.GONE and c.frames[0].wind == 0.0 and c.frames[0].swings == 0,"actual stock spent before first wind"):
		return null
	return c


func _brawler_contacts(m: DuelMatch, f: Fighter) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, result: Dictionary) -> void:
		if body == f and h.get_meta(&"pair","") == ORDER and h.caster_id == m.wizard(0).f.slot:
			hits.append({"at":h.point, "part":part, "applied":result.get("contact_point",Vector3.INF), "J":h.momentum(), "v":h.velocity,
				"accepted":is_instance_valid(part) and part.fighter == f and not result.is_empty() and not result.get("blocked",false)}))
	return hits


func _brawler_pass(mode: String) -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _raised_brawler(m)
	if not is_instance_valid(c):
		await Kit.close(self,m)
		return
	var f := m.wizard(1).f
	var e: Dictionary = c.frames[0]
	var w: Node3D = e.w
	var hits := _brawler_contacts(m,f)
	var notes: Dictionary = c.told
	var start := w.global_position + Vector3.RIGHT * 2.78
	f.teleport(start,true)
	if not t.check(await until(HZ * 2,func(): return notes.has("reaching") or notes.has("stamping")),mode + " windup begins"):
		await Kit.close(self,m)
		return
	if not t.check(notes.has("reaching") and not e.heavy and hits.is_empty(),mode + " committed arm before contact"):
		await Kit.close(self,m)
		return
	var axis: Vector3 = w.face
	var side := axis.cross(UP).normalized()
	var distance: float = c.flat_gap(f,w.global_position)
	t.check(distance > c._stomp(e) and distance < c._reach(e) and axis.dot(Vector3.RIGHT) > 0.95,mode + " arm range")
	var delay := roundi(float(c.cfg.telegraph_s) * HZ * 0.48)
	await Kit.steps(self,delay)
	t.check(hits.is_empty() and not notes.has("swat"),mode + " no injury during the tell")
	var wall: StaticBody3D
	if mode == "evade":
		# Same radius and inside the original cone. Only the committed hand misses.
		var dodge := (axis * 0.71 + side * 0.70).normalized()
		f.teleport(w.global_position + dodge * distance,true)
	elif mode == "cover":
		wall = StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.7,4.2,0.13)
		shape.shape = box
		wall.add_child(shape)
		m.court.add_child(wall)
		wall.global_position = w.global_position + axis * 1.68 + UP * 2.1
		wall.look_at(wall.global_position + axis,UP)
	var palms: Array[Vector3] = []
	var speed := 0.0
	var swing_over := false
	var recovery := 0
	for i in HZ:
		await Kit.steps(self,1)
		if not is_instance_valid(w) or not is_instance_valid(c):
			break
		var hand: Vector3 = w.palm
		if hand.is_finite():
			palms.append(hand)
		if not hits.is_empty():
			speed = maxf(speed,f.torso.linear_velocity.dot(axis))
		if int(e.swings) > 0:
			swing_over = true
			recovery += 1
			if recovery >= HZ / 4:
				break
	if not t.check(swing_over and is_instance_valid(c) and is_instance_valid(w) and e.swings == 1,mode + " one completed swing"):
		await Kit.close(self,m)
		return
	if mode == "strike":
		if t.check(hits.size() == 1 and notes.get("swat") == f.get_instance_id(),"one accepted contact in one swing"):
			var hit: Dictionary = hits[0]
			var cast: ShapeCast3D = w._sweep
			var surface: VoxelPart = cast.get_collider(0)
			var owner := surface.host_part(cast.get_collider_shape(0))
			t.check(hit.part == owner and hit.at.is_equal_approx(cast.get_collision_point(0)), "damage is on the exact touched limb and surface")
			t.check(hit.applied.is_equal_approx(hit.at),"the queue preserves the contact point")
			print("SWAT SURFACE ",owner.name," contact ",cast.get_collision_point(0)," damage ",hit.applied)
			t.check(hit.accepted and hit.J > 0.0 and hit.v.dot(axis) > 0.0,"the actual limb received forward momentum")
			t.check(speed > 0.25 and f.alive,"the opponent physically moves with the hand")
			var paid := float(c._given.get(f.get_instance_id(),0.0))
			t.check(paid > 0.0 and paid <= float(c.budget) + 0.001,"one body budget")
			var nearest := INF
			var travel := 0.0
			for hand: Vector3 in palms:
				nearest = minf(nearest,hand.distance_to(hit.at))
				travel = maxf(travel,hand.distance_to(palms[0]))
			t.check(palms.size() >= 2 and travel > 0.12 and nearest < 0.62,"the rendered palm advances to the contact")
			print("BEHEMOTH SWAT J ",hit.J," velocity ",speed," hand distance ",nearest," travel ",travel)
	else:
		var delta := (f.torso.global_position - w.global_position).slide(UP)
		t.check(delta.length() <= c._reach(e) and delta.normalized().dot(axis) > 0.31,mode + " still within the original broad cone")
		if mode == "evade":
			t.check(delta.dot(side) > 1.4 and w.clear_to(f.torso.global_position),"no cover or range escape")
		else:
			t.check(is_instance_valid(wall) and not w.clear_to(f.torso.global_position),"new obstacle between the same combatants")
		t.check(hits.is_empty() and not notes.has("swat") and not notes.has("stomp"),mode + " no damage after recovery")
		t.check(float(c._given.get(f.get_instance_id(),0.0)) == 0.0,mode + " no phantom budget spend")
	await Kit.close(self,m)


func test_a_swept_palm_transfers_one_real_impulse() -> void:
	await _brawler_pass("strike")


func test_a_sidestep_inside_arm_reach_escapes_the_committed_line() -> void:
	await _brawler_pass("evade")


func test_cover_placed_after_the_telegraph_stops_the_hand() -> void:
	await _brawler_pass("cover")


func test_a_real_jump_clears_the_stamping_foot() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _raised_brawler(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var hits := _brawler_contacts(m,f)
		var e: Dictionary = c.frames[0]
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func(): return notes.has("stamping")),"real stamp telegraph"):
			t.check(e.heavy and hits.is_empty(),"no early contact")
			var deadline := float(e.wind)
			if t.check(await until(HZ,func(): return c.age >= deadline - 0.19),"stamp is about to land"):
				t.check(m.wizard(1).jump(),"real jump from a planted foot")
				if t.check(await until(HZ,func(): return int(e.swings) == 1),"foot hit the ground"):
					t.check(f.in_air() and c.flat_gap(f,e.w.global_position) < c._stomp(e),"still above the blast inside its radius")
					await Kit.steps(self,HZ / 4)
					t.check(hits.is_empty() and not notes.has("stomp") and not notes.has("toppled"),"no airborne injury or delayed hit")
					t.check(not c.flattened.has(f.get_instance_id()) and float(c._given.get(f.get_instance_id(),0.0)) == 0.0,"no control or damage spent")
	await Kit.close(self,m)
