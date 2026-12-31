extends Node
## How things break (scripts/destruction/smash.gd, docs/tech/destruction.md 22): the break starts where the blow met it, three
## strengths go three ways, its bodies are all of it and no more than a few, what is drawn touches nothing, reduced motion
## and the network are respected, a host and a guest break it the same way, and nothing of it outlives its court.
const Smash := preload("res://scripts/destruction/smash.gd")
const SmashMatter := preload("res://scripts/destruction/smash_matter.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
## Every prop of the seven social courts that is not masonry: model, kind, solid.
const PROPS := [["lib_table", "wood", Vector3(1.0, 1.0, 2.8)], ["lib_bookcase", "wood", Vector3(2.4, 2.7, 0.6)], ["ac_low_wall", "stone", Vector3(3.1, 0.92, 0.6)],
	["ac_wood_screen", "wood", Vector3(2.4, 1.82, 0.16)], ["env_urn", "clay", Vector3(0.6, 0.62, 0.6)], ["env_bench", "wood", Vector3(1.5, 0.5, 0.45)],
	["hub_crate", "wood", Vector3(0.62, 0.62, 0.62)], ["hub_barrel", "wood", Vector3(0.68, 0.9, 0.68)], ["hub_brazier", "stone", Vector3(0.7, 0.9, 0.7)],
	["lib_globe", "wood", Vector3(0.8, 0.95, 0.8)], ["lib_scroll_rack", "wood", Vector3(1.0, 1.6, 0.45)], ["lib_cabinet", "wood", Vector3(0.8, 1.35, 0.5)],
	["lib_cart", "wood", Vector3(1.0, 1.0, 0.5)], ["lib_lectern", "wood", Vector3(0.6, 1.15, 0.5)]]

var t


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _yard() -> Node3D:
	Breakable.quiet = true
	Smash._went.clear()
	Smash._recent.clear()
	var h := Node3D.new()
	add_child(h)
	Debris.attach(h)
	for spec: Array in [[Vector3(60, 1, 60), Vector3(0, -0.5, 0)], [Vector3(20, 4, 0.4), Vector3(0, 2, 12)]]:
		var body := StaticBody3D.new()
		body.collision_layer = VoxelPart.LAYER_WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[0]
		cs.shape = bs
		body.add_child(cs)
		h.add_child(body)
		body.position = spec[1]
	return h


func _prop(h: Node3D, spec: Array, at: Vector3, yaw := 0.0, looks := false) -> Breakable:
	var bs := BoxShape3D.new()
	bs.size = spec[2]
	var b := Breakable.make(h, spec[0], spec[1], at, yaw, bs, Vector3.UP * (spec[2] as Vector3).y * 0.5, [], {}, false)
	b.solid_rubble = true
	if looks:
		b.set_meta(&"smash_look", true)
	return b


func _need(b: Breakable) -> float:
	return sqrt(b.hp_max / Breakable.DAMAGE_K)


func _bodies(h: Node3D) -> Array:
	return h.get_children().filter(func(n): return n is Breakable.Piece and not n.is_queued_for_deletion())


func _close(h: Node3D) -> void:
	Breakable.quiet = false
	h.queue_free()
	await _steps(3)


func test_it_is_all_there_in_a_few_bodies() -> void:
	var h := _yard()
	await _steps(2)
	for spec: Array in PROPS:
		for k: float in [1.02, 2.4]:
			var b := _prop(h, spec, Vector3.ZERO)
			Smash._went.clear()   # (each as if alone)
			var tpl := Breakable.template(spec[0])
			if tpl.is_empty():
				t.check(false, "%s has its pieces" % spec[0])
				continue
			var litres: float = (tpl.litres as Array).reduce(func(a, x): return a + x, 0.0)
			var size: Vector3 = spec[2]
			b.struck(Vector3(0, size.y * 0.6, -size.z * 0.5), _need(b) * k, Vector3.BACK)
			var got := _bodies(h)
			# (Clay and glass that a blow goes through: what it met rains down as sherds, drawn in the same litres.)
			var kg: float = Smash.last.rained * float(Breakable.KINDS[spec[1]].density)
			var shapes: int = Smash.last.rain
			var meshes := shapes
			var may: bool = Smash.last.klass == Smash.STRONG and (spec[1] in ["clay", "stone"] or maxf(size.x, maxf(size.y, size.z)) < 1.2) or spec[0] == "lib_bookcase"
			var must: bool = Smash.last.klass == Smash.STRONG and spec[0] in ["env_urn", "hub_crate", "hub_barrel", "ac_low_wall"]
			t.check((shapes > 0 or not must) and (shapes == 0 or may) and float(Smash.last.rained) <= litres * 0.65,
				"%s x%.1f: clay, small boards and a breach rain, nothing long and never all of it (%.0f of %.0f litres)" % [spec[0], k, Smash.last.rained, litres])
			# (The small whole things that came off it are out of what rained, or stood on it: counted by themselves.)
			var things := got.filter(func(p): return p.get_meta(&"smash_role") == "loose" or p.get_meta(&"smash_role") == "last" and p.find_children("c*_l*", "MeshInstance3D", false, false).is_empty())
			t.check(things.size() <= Tuning.i("smash.loose_max"), "%s x%.1f: %d small whole things" % [spec[0], k, things.size()])
			for p: Node in things:
				got.erase(p)
				p.free()
			for p: Breakable.Piece in got:
				kg += p.mass
				shapes += p.find_children("*", "CollisionShape3D", false, false).size()
				meshes += p.find_children("*", "MeshInstance3D", false, false).size()
			var want: float = litres * float(Breakable.KINDS[spec[1]].density)
			var n: int = (tpl.names as Array).size()
			t.check(b.broken and shapes == n and meshes == n and absf(kg - want) <= maxf(0.3 * got.size(), want * 0.01),
				"%s x%.1f: every piece of it is in a body (or rained) (%d shapes, %d meshes of %d) and it weighs what it did (%.1f of %.1f kg)" % [spec[0], k, shapes, meshes, n, kg, want])
			t.check(got.size() >= 2 and got.size() <= Tuning.i("smash.bodies_max"), "%s x%.1f: %d bodies, %d at most" % [spec[0], k, got.size(), Tuning.i("smash.bodies_max")])
			for p: Node in got:
				p.free()
			await _steps(1)
	await _close(h)


func test_the_blow_is_read_where_it_met_it() -> void:
	var h := _yard()
	await _steps(2)
	var b := _prop(h, PROPS[0], Vector3(1, 0, 2), 0.7)
	var box := AABB(Vector3(-0.5, 0, -1.4), Vector3(1.0, 1.0, 2.8))
	var dir := Vector3(0.3, -0.1, 1).normalized()
	var face := b.to_global(Vector3(0.2, 0.8, -1.4))
	t.check(Smash.contact(b, face, dir, box).is_equal_approx(face), "a blow on its face is taken there")
	var moved := b.to_local(Smash.contact(b, b.global_position, dir, box))
	var inner := (b.global_basis.inverse() * dir).normalized()
	t.check(box.grow(0.01).has_point(moved) and not box.grow(-0.05).has_point(moved) and moved.dot(inner) < 0.0 and moved.y > 0.2,
		"one given at its foot (a blast's) is taken on the side it came from, off the floor (%s)" % moved)
	b.struck(face, _need(b) * 2.4, dir)
	var near := INF
	for p: Breakable.Piece in _bodies(h):
		if p.get_meta(&"smash_role") == "through":
			near = minf(near, p.global_position.distance_to(face))
			t.check(p.linear_velocity.normalized().dot(dir) > 0.6, "what was in its way goes its way")
	t.check(near < 0.9, "and it is what stood at the contact (%.2f m from it)" % near)
	t.check((Smash.last.at as Vector3).is_equal_approx(face) and int(Smash.last.seams) > 0, "the cracks run between the bodies, from there")
	await _close(h)


func test_three_strengths_go_three_ways() -> void:
	var h := _yard()
	await _steps(2)
	var seen := {}
	for k: float in [0.42, 1.02, 2.4]:
		var b := _prop(h, PROPS[0], Vector3.ZERO)
		Smash._went.clear()   # (each as if alone)
		var J := _need(b) * k
		b.struck(Vector3(0, 0.9, -1.4), J, Vector3.BACK)
		var fast := 0.0
		var up := 0.0
		var mass := 0.0
		for p: Breakable.Piece in _bodies(h):
			fast += p.linear_velocity.length() * p.mass
			up = maxf(up, p.linear_velocity.y if p.get_meta(&"smash_role", "") != "last" else 0.0)
			mass += p.mass
		seen[k] = {"broken": b.broken, "speed": fast / maxf(mass, 0.01), "up": up, "roles": _bodies(h).map(func(p): return p.get_meta(&"smash_role", ""))}
		if is_instance_valid(b) and not b.broken:
			b.away()
		for p: Node in _bodies(h):
			p.free()
		await _steps(1)
	t.check(not seen[0.42].broken, "weak: it stands")
	t.check(seen[1.02].broken and seen[2.4].broken, "the other two break it")
	t.check(not "through" in seen[1.02].roles and "through" in seen[2.4].roles, "only the strong one goes through it")
	t.check(float(seen[2.4].speed) > 1.6 * float(seen[1.02].speed), "strong flies (%.2f m/s), middle folds (%.2f m/s)" % [seen[2.4].speed, seen[1.02].speed])
	t.check(float(seen[2.4].up) > 1.0 and float(seen[1.02].up) < 1.0, "its boards lift (%.2f), the other's do not (%.2f)" % [seen[2.4].up, seen[1.02].up])
	await _close(h)


func test_its_hit_points_and_its_blocking_are_what_they_were() -> void:
	var h := _yard()
	await _steps(2)
	var b := _prop(h, PROPS[0], Vector3.ZERO)
	await _steps(2)
	var hp := b.hp
	b.struck(Vector3(0, 0.9, -1.4), 20.0, Vector3.BACK)
	t.check(is_equal_approx(hp - b.hp, 40.0), "a blow of 20 takes 40 (%.1f)" % (hp - b.hp))
	t.check(b.collision_layer == VoxelPart.LAYER_WORLD and not b.broken, "it still blocks")
	b.struck(Vector3(0, 0.9, -1.4), _need(b), Vector3.BACK)
	t.check(b.collision_layer == 0, "and stops blocking with the blow that breaks it, no later")
	for p: Breakable.Piece in _bodies(h):
		t.check(p.collision_layer == Breakable.LAYER_RUBBLE and p.linear_velocity.length() <= 7.51, "its bodies are rubble as before, none faster than rubble was (%.1f)" % p.linear_velocity.length())
	await _close(h)


func test_a_guest_breaks_it_as_the_host_did() -> void:
	var h := _yard()
	await _steps(2)
	var both := []
	for guest in 2:
		var b := _prop(h, PROPS[1], Vector3.ZERO)
		Smash._went.clear()   # (each as if alone)
		b.pid = 40
		b.obs = []
		var at := Vector3(0.4, 1.5, -0.3)
		if guest == 0:
			b.struck(at, 21.0, Vector3.BACK)
			b.struck(at, _need(b) * 1.3, Vector3.BACK)
		else:
			b.told(at, 21.0, Vector3.BACK, false)
			b.told(at, _need(b) * 1.3, Vector3.BACK, true)
		both.append(_bodies(h).map(func(p): return [p.global_position.snappedf(0.0001), p.linear_velocity.snappedf(0.0001), p.angular_velocity.snappedf(0.0001), snappedf(p.mass, 0.001)]))
		for p: Node in _bodies(h):
			p.free()
		await _steps(2)
	t.check(not both[0].is_empty() and both[0] == both[1], "the same bodies, places and ways on both sides (%d and %d)" % [both[0].size(), both[1].size()])
	await _close(h)


func test_eight_at_once_keep_to_the_caps() -> void:
	var h := _yard()
	await _steps(2)
	for i in 8:
		var spec: Array = PROPS[i % 4]
		var b := _prop(h, spec, Vector3((i % 4) * 4.0 - 6.0, 0, (i / 4) * 4.0 - 4.0), 0.0, true)
		b.struck(b.global_position + Vector3(0, 0.6, -0.5), _need(b) * 2.4, Vector3.BACK)
		await _steps(10)
	await _steps(30)
	t.check(Debris.current.live_peak <= Tuning.i("debris.live_max"), "never more moving bodies than the budget (%d)" % Debris.current.live_peak)
	t.check(Breakable.pieces.size() <= 8 * (Tuning.i("smash.bodies_max") + Tuning.i("smash.loose_max") / 2), "%d bodies in all" % Breakable.pieces.size())
	await _close(h)


func _drawn(h: Node3D, spec: Array, at := Vector3.ZERO) -> Breakable:
	var b := _prop(h, spec, at, 0.0, true)
	Breakable.quiet = false
	return b


func test_the_small_matter_touches_nothing_and_comes_to_rest() -> void:
	var h := _yard()
	await _steps(2)
	var b := _drawn(h, PROPS[0], Vector3(0, 0, 9.8))
	var from := Vector3(0, 0.8, 8.4)
	b.struck(from, _need(b) * 2.4, Vector3.BACK)
	var m: Node3D = h.get_node_or_null(^"SmashMatter")
	t.check(m != null and m.count() > 20, "splinters fly (%d)" % (m.count() if m != null else -1))
	if m == null:
		await _close(h)
		return
	t.check(m.find_children("*", "CollisionObject3D", true, false).is_empty() and m.find_children("*", "RigidBody3D", true, false).is_empty(), "and not one of them is a body")
	var low := INF
	var high := -INF
	var past := 0
	var off := 0
	for shape: String in m.pools:
		for row: Array in m.pools[shape].sent:
			var end: Vector3 = SmashMatter.where(row, 30.0)
			low = minf(low, end.y)
			high = maxf(high, end.y)
			past += int(end.z > 11.8)
			off += int((row[0] as Vector3).distance_to(from) > 3.4)
	t.check(low > -0.01 and high < 0.08, "they lie on the floor (%.3f to %.3f)" % [low, high])
	t.check(past == 0, "none goes through the wall behind it (%d)" % past)
	t.check(off == 0, "each came off the thing itself (%d)" % off)
	var litres := 0.0
	for shape: String in m.pools:
		for row: Array in m.pools[shape].sent:
			litres += absf((row[4] as Basis).determinant()) * 1000.0
	var whole: float = (Breakable.template("lib_table").litres as Array).reduce(func(a, x): return a + x, 0.0)
	t.check(litres < whole * 0.08, "a dusting of it, not another table (%.1f of %.0f litres)" % [litres, whole])
	await _close(h)


func test_a_full_pool_sinks_the_oldest_and_a_blast_kicks_what_lies() -> void:
	var h := _yard()
	await _steps(2)
	var b := _drawn(h, PROPS[6])
	var m := SmashMatter.of(b)
	var room: int = m.room()
	for i in room + 40:
		m.send("chip", Vector3(0, 0.5, 0), Vector3(1, 1, 0), 0.0, Vector3.ONE * 0.05, 0.0, Color.WHITE)
	t.check(m.count() == room, "never more than its room (%d of %d)" % [m.count(), room])
	m.clock += 5.0
	t.check(m.kick(Vector3(1.0, 0, 0), 3.0, 2.0) > 10, "a blast near them kicks them again")
	var row: Array = m.pools.chip.sent[100]
	t.check(float(row[2]) == m.clock and (row[1] as Vector3).y > 0.0, "from where they lay, up and away")
	await _close(h)


func test_reduced_motion_and_the_network_get_no_shake_and_no_beat() -> void:
	for net in [false, true]:
		var m := Kit.start(self, {"mode": "net" if net else "bot", "party": true, "dedicated": net, "round_s": 60.0, "final_test_at_s": 58.0})
		await Kit.fight(self, m)
		var feel := VfxDirector.current.feel
		for calm in [true, false]:
			feel.reduce_motion = calm
			feel.trauma = 0.0
			Smash._beat_at = -99999
			var beats := Smash.beats
			var stops := feel.stops.size()
			Smash._felt(VfxDirector.current.eye_pos() + Vector3(0, 0, 2), Smash.STRONG, 300.0, Smash._calm())
			if calm:
				t.check(feel.trauma == 0.0 and feel.stops.size() == stops, "reduced motion: no kick, no beat (net %s)" % net)
			else:
				t.check(feel.trauma > 0.0, "a great one close by is felt (net %s)" % net)
				t.check((Smash.beats > beats) == (not m.networked), "one short beat alone at one's own screen, none over a network (net %s, %d)" % [m.networked, Smash.beats - beats])
				Smash._felt(VfxDirector.current.eye_pos() + Vector3(0, 0, 2), Smash.STRONG, 300.0, false)
				t.check(Smash.beats - beats <= 1, "never two in a row")
		await Kit.close(self, m)


func test_nothing_of_it_outlives_its_court() -> void:
	var h := _yard()
	await _steps(2)
	var b := _drawn(h, PROPS[2])
	b.struck(Vector3(0, 0.7, -0.3), _need(b) * 1.1, Vector3.BACK)
	var m := h.get_node_or_null(^"SmashMatter")
	t.check(m != null and not Breakable.pieces.is_empty(), "a wall lies in its court")
	await _close(h)
	t.check(not is_instance_valid(m) and Breakable.pieces.is_empty(), "and goes with it")
	h = _yard()
	await _steps(1)
	t.check(h.get_node_or_null(^"SmashMatter") == null and Breakable.pieces.is_empty(), "the next round's floor is clean")
	await _close(h)


func test_what_lost_its_stand_and_what_is_drawn_in_blocks_do_not_vanish() -> void:
	var h := _yard()
	await _steps(2)
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.154
	cyl.height = 0.41
	var bell := Breakable.make(h, "", "bronze", Vector3.ZERO, 0.0, cyl, Vector3.UP * 0.205, [], {}, false, 0.23)
	bell.has_chunk_model = false
	bell.visual = preload("res://scripts/ordan/maps/relic_models.gd").dress(bell, "bell")
	bell.visual.scale = Vector3.ONE * 0.22
	bell.set_meta(&"smash_look", true)
	Breakable.quiet = false
	Smash.crumble(bell)
	var m := h.get_node_or_null(^"SmashMatter")
	t.check(bell.broken and m != null and m.count() > 30, "a bell whose flagstone went falls as its own blocks (%d)" % (m.count() if m != null else -1))
	await _close(h)


func test_two_at_once_both_come_down() -> void:
	# (The cap on moving rubble once held the second bookcase of a pair where it stood, whole to the eye.)
	var h := _yard()
	await _steps(2)
	var pair: Array[Breakable] = []
	for x: float in [-3.0, 3.0]:
		pair.append(_prop(h, PROPS[1], Vector3(x, 0, 0)))
	for b in pair:
		b.struck(b.global_position + Vector3(0, 1.4, -0.3), _need(b) * 1.9, Vector3.BACK)
	var from := {}
	for p: RigidBody3D in _bodies(h):
		from[p] = p.global_position
	t.check(from.size() >= 6, "two bookcases are only %d bodies" % from.size())
	await _steps(40)
	var held := 0
	for p: RigidBody3D in from:
		if is_instance_valid(p) and p.freeze and p.global_position.distance_to(from[p]) < 0.05:
			held += 1
	t.eq(held, 0, "bodies held where they stood")
	await _close(h)


func test_what_comes_off_has_its_own_colours() -> void:
	# A grey-brown urn does not rain orange, and its crown is no clay.
	var way: Dictionary = Smash.WAYS.clay
	var h := _yard()
	await _steps(2)
	var b := _prop(h, PROPS[4], Vector3.ZERO)
	var foot := Smash._nearest(b, Vector3(0, 0.1, -0.1))
	var own := Smash._own("env_urn", foot)
	t.check(not own.is_empty(), "the urn's foot has no colours")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var far := 0.0
	for i in 60:
		var c := Smash._tint(own, way, rng, 0.0)
		var least := INF
		for o: Color in own:
			least = minf(least, absf(c.r - o.r * 1.15) + absf(c.g - o.g * 1.15) + absf(c.b - o.b * 1.15))
		far = maxf(far, least)
	t.check(far < 0.01, "an outside sherd is %.3f from every colour of the urn" % far)
	b.struck(Vector3(0, 0.4, -0.3), _need(b) * 1.9, Vector3.BACK)
	t.eq(Smash.last.klass, Smash.STRONG, "the blow's class")
	var crown := 0.0
	for p: RigidBody3D in _bodies(h):
		crown = maxf(crown, p.global_position.y)
	t.check(crown > 0.9, "the crown is not among what falls (highest body %.2f m)" % crown)
	await _close(h)


func test_boards_rubble_and_dust_fly_and_settle() -> void:
	var h := _yard()
	await _steps(2)
	for row: Array in [[PROPS[6], "plank"], [PROPS[2], "rubble"]]:
		var b := _drawn(h, row[0])
		Smash._went.clear()
		b.struck(b.global_position + Vector3(0, 0.4, -0.3), _need(b) * 1.9, Vector3.BACK)
		Breakable.quiet = true
		var m := h.get_node_or_null(^"SmashMatter")
		t.check(m != null and m.pools.has(row[1]) and (m.pools[row[1]].sent as Array).size() >= 7, "%s goes as %s" % [row[0][0], row[1]])
		if m == null:
			continue
		var wall := 0
		for sent: Array in m.pools.get(row[1], {"sent": []}).sent:
			wall += int(SmashMatter.where(sent, 60.0).z > 11.9)
		t.eq(wall, 0, "%s bits beyond the yard's wall" % row[1])
		for p in _bodies(h):
			p.free()
	var m2 := h.get_node_or_null(^"SmashMatter")
	t.check(m2 != null and not (m2.dust as Dictionary).is_empty() and float(m2.dust.until) - m2.clock < 4.0, "its dust is gone in seconds")
	await _close(h)


func test_a_fallen_column_throws_rubble_that_lies_on_the_floor() -> void:
	# (Its chips once took the shaft's own height for the floor and lay in the air.)
	var h := _yard()
	await _steps(2)
	Breakable.quiet = false
	h.set_meta(&"smash_look", true)
	Smash.landed(h, [Vector3(0, 0.3, 0), Vector3(0, 0.3, 1.0), Vector3(0, 0.3, 2.0)], "marble", 800.0)
	var m: Node3D = h.get_node_or_null(^"SmashMatter")
	t.check(m != null and m.count() > 40, "rubble and chips along the whole of it (%d)" % (m.count() if m != null else -1))
	if m != null:
		t.check(not (m.dust as Dictionary).is_empty(), "and dust")
		var high := 0
		var wide := 0.0
		for shape: String in m.pools:
			for row: Array in m.pools[shape].sent:
				var at: Vector3 = SmashMatter.where(row, m.clock + 6.0)
				high += int(at.y > 0.15)
				wide = maxf(wide, absf(at.x))
		t.eq(high, 0, "none lies in the air")
		t.check(wide > 0.8, "thrown out to its sides (%.1f m)" % wide)
	Breakable.quiet = true
	await _close(h)


## A shelf of floor `top` high from x -30 to `edge`, the yard's own floor below it.
func _gallery(h: Node3D, edge: float, top: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(30, 0.3, 40)
	cs.shape = bs
	body.add_child(cs)
	h.add_child(body)
	body.position = Vector3(edge - 15.0, top - 0.15, 0)


## How many bits will lie with nothing under them, of how many (and the lowest and the highest of them).
func _in_air(h: Node3D, m: Node3D) -> Array:
	var out := [0, 0, INF, -INF]
	for shape: String in m.pools:
		for row: Array in m.pools[shape].sent:
			var p: Vector3 = SmashMatter.where(row, m.clock + 60.0)
			var hit := h.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.05, p + Vector3.DOWN * 9.0, VoxelPart.LAYER_WORLD))
			out[0] += int(hit.is_empty() or p.y - hit.position.y > 0.15)
			out[1] += 1
			out[2] = minf(out[2], p.y)
			out[3] = maxf(out[3], p.y)
	return out


func test_bits_past_an_edge_fall_to_the_floor_below() -> void:
	# (Splinters of a gallery's railing once lay on an unseen plane four metres over the hall.)
	var h := _yard()
	_gallery(h, 0.3, 3.0)
	await _steps(2)
	for spec: Array in [PROPS[1], PROPS[3], PROPS[2]]:
		var b := _drawn(h, spec, Vector3(-0.2, 3.0, 0))
		b.rotation.y = PI * 0.5
		Smash._went.clear()
		await _steps(2)
		b.struck(b.global_position + Vector3(-0.3, (spec[2] as Vector3).y * 0.6, 0), _need(b) * 2.2, Vector3.RIGHT)
		Breakable.quiet = true
		await _steps(2)
		var m: Node3D = h.get_node(^"SmashMatter")
		var got := _in_air(h, m)
		t.eq(got[0], 0, "%s: bits lying on nothing (of %d)" % [spec[0], got[1]])
		t.check(got[1] > 40 and got[2] < 0.2 and got[3] > 2.9, "%s: some went over the edge to the floor below, some stayed up (%.2f to %.2f m)" % [spec[0], got[2], got[3]])
		for shape: String in m.pools:
			(m.pools[shape].sent as Array).clear()
			m.pools[shape].head = 0
		for p in _bodies(h):
			p.free()
	await _close(h)


func test_bits_of_a_wall_block_do_not_lie_on_the_air_and_fall_when_what_held_them_goes() -> void:
	var h := _yard()
	await _steps(2)
	# A wall of three blocks, one on another: the middle one is struck out of it.
	var wall: Array[Breakable] = []
	for k in 3:
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.2, 0.8, 0.6)
		var b := Breakable.make(h, "ac_low_wall", "stone", Vector3(0, k * 0.8, 0), 0.0, bs, Vector3.UP * 0.4, [], {}, false)
		b.solid_rubble = true
		b.local_box = AABB(Vector3(-0.6, 0, -0.3), bs.size)
		b.set_meta(&"smash_look", true)
		wall.append(b)
	await _steps(2)
	Breakable.quiet = false
	Smash.scatter(wall[1], Vector3(0, 1.2, -0.3), Vector3(0.1, 0.0, 1.0).normalized(), 90.0)
	var m: Node3D = h.get_node(^"SmashMatter")
	var got := _in_air(h, m)
	t.eq(got[0], 0, "bits of the middle block lying on nothing (of %d)" % got[1])
	t.check(got[1] > 40 and got[2] < 0.1, "most of them at the wall's foot")
	# Some on the lowest block's top, which then goes too.
	for i in 12:
		m.send("chip", Vector3(-0.4 + i * 0.07, 1.0, 0), Vector3.ZERO, 0.8, Vector3.ONE * 0.05, 0.0, Color.WHITE)
	m.clock += 3.0
	wall[0].away()
	wall[1].away()
	await _steps(3)
	m._process(0.2)
	got = _in_air(h, m)
	t.eq(got[0], 0, "and none when the block they lay on is gone")
	Breakable.quiet = true
	await _close(h)


func test_what_reads_as_an_object_is_a_body_and_the_rest_stops_at_a_wizard() -> void:
	var h := _yard()
	await _steps(2)
	var long := 0.0
	for spec: Array in [PROPS[0], PROPS[1], PROPS[2], PROPS[4], PROPS[6]]:
		var b := _drawn(h, spec)
		Smash._went.clear()
		b.struck(b.global_position + Vector3(0, 0.5, -0.3), _need(b) * 2.2, Vector3.BACK)
		Breakable.quiet = true
		for p in _bodies(h):
			p.free()
	var m: Node3D = h.get_node(^"SmashMatter")
	for shape: String in m.pools:
		for row: Array in m.pools[shape].sent:
			var s := (row[4] as Basis).get_scale()
			long = maxf(long, maxf(s.x, s.z) / (1.0 if shape in ["splinter", "plank"] else 2.0 / 3.0))
	t.check(long <= 0.301, "no drawn bit over 0.3 m of thin wood or 0.2 m of anything else (%.2f)" % long)
	# A wizard two metres behind: bits thrown at him come down before him.
	var g: RefCounted = Smash.Ground.of(h.get_world_3d(), 1.0, 0.0)
	g.look(Vector3(0, 0.5, 0), Vector3.BACK, false)
	g._men.append([Vector3(0, 0, 2.0), 1.9])
	var past := 0
	var reach := 0.0
	for i in 60:
		var from := Vector3(-0.3 + i * 0.01, 0.6, 0)
		var v: Vector3 = g.lay(from, Vector3(0, 2.0, 5.5))
		var end := from.z + v.z * SmashMatter.carry(v.y, from.y - g.floor_y)
		past += int(Vector2(from.x, 2.0 - end).length() < 0.32)
		reach = maxf(reach, end)
	t.eq(past, 0, "bits that go through him")
	t.check(reach > 1.4, "they get as far as his feet (%.2f m)" % reach)
	# A wall of ice a spell raised stays solid, every litre.
	var ice := _prop(h, ["sp_wall_ice", "ice", Vector3(3.0, 1.8, 0.5)], Vector3(6, 0, 0))
	Smash._went.clear()
	ice.struck(ice.global_position + Vector3(0, 0.8, -0.25), _need(ice) * 2.2, Vector3.BACK)
	t.check(ice.broken and Smash.last.rain == 0 and not _bodies(h).is_empty(), "a spell's own wall leaves bodies only (%d rained, %d bodies)" % [Smash.last.rain, _bodies(h).size()])
	await _close(h)


func test_a_bookcase_empties_book_by_book_and_one_falls_last() -> void:
	var h := _yard()
	await _steps(2)
	var b := _drawn(h, PROPS[1])
	Smash._went.clear()
	b.struck(Vector3(0, 1.4, -0.3), _need(b) * 1.9, Vector3.BACK)
	Breakable.quiet = true
	var books := _bodies(h).filter(func(p): return p.get_meta(&"smash_role") in ["loose", "last"])
	t.check(books.size() >= 10 and books.size() <= Tuning.i("smash.loose_max"), "single books (%d)" % books.size())
	var rows := 0
	for p: Node in _bodies(h):
		rows += p.find_children("*_bk", "MeshInstance3D", true, false).size()
	t.eq(rows, 0, "rows of books still in one bar")
	var m: Node3D = h.get_node(^"SmashMatter")
	t.check(m.pools.has("page") and (m.pools.page.sent as Array).size() > 40, "loose pages")
	var last: Array = books.filter(func(p): return p.get_meta(&"smash_role") == "last")
	t.eq(last.size(), 1, "the one last book")
	var tints := {}
	for p: Node in books:
		tints[(p.find_children("*", "MeshInstance3D", false, false)[0] as MeshInstance3D).mesh] = true
	t.check(tints.size() >= 3, "in their own colours (%d)" % tints.size())
	await _steps(130)
	var moving: int = books.filter(func(p): return is_instance_valid(p) and p != last[0] and (p as RigidBody3D).linear_velocity.y < -2.0).size()
	t.check(moving == 0 and is_instance_valid(last[0]), "after a second every other book is down (%d still falling)" % moving)
	t.check((last[0] as Node3D).global_position.y > 0.6, "and that one is not (%.2f m up)" % (last[0] as Node3D).global_position.y)
	await _steps(300)
	t.check(books.all(func(p): return is_instance_valid(p) and (p as Node3D).global_position.y > -0.02), "none went through the floor")
	await _close(h)


func test_what_stood_on_a_table_flies_off_it() -> void:
	var h := _yard()
	await _steps(2)
	var cut: Dictionary = Smash.Loose.laid("lib_table")
	t.check((cut.things as Array).size() >= 4, "books, papers, an inkwell (%d)" % (cut.things as Array).size())
	for k: float in [1.02, 2.0]:
		var b := _prop(h, PROPS[0], Vector3.ZERO)
		Smash._went.clear()
		b.struck(Vector3(0, 0.9, -1.4), _need(b) * k, Vector3.BACK)
		var off := _bodies(h).filter(func(p): return p.get_meta(&"smash_role") in ["loose", "last"])
		t.check(off.size() >= 4 and off.filter(func(p): return p.get_meta(&"smash_role") == "last").size() == 1, "x%.1f: %d things, one of them last" % [k, off.size()])
		for p in _bodies(h):
			p.free()
	await _close(h)


func test_every_peer_counts_the_crowd_as_the_host_did() -> void:
	# (Two breaks 119 steps apart on the host and 121 on a guest were once two different breaks.)
	var h := _yard()
	await _steps(2)
	var both := []
	var word := []
	for guest in 2:
		Smash._went.clear()
		var first := _prop(h, PROPS[4], Vector3(-4, 0, 0))
		first.pid = 50
		first.struck(first.global_position + Vector3(0, 0.4, -0.3), _need(first) * 2.0, Vector3.BACK)
		await _steps(119 if guest == 0 else 121)
		for p in _bodies(h):
			p.free()
		var b := _prop(h, PROPS[4], Vector3.ZERO)
		b.pid = 51
		var at := Vector3(0, 0.4, -0.3)
		if guest == 0:
			b.hit.connect(func(prop: Breakable, a: Vector3, J: float, d: Vector3) -> void: word.append([a, J, d, prop.hp <= 0.0, prop.crowd]))
			b.struck(at, 8.0, Vector3.BACK)
			b.struck(at, _need(b) * 2.0, Vector3.BACK)
		else:
			for row: Array in word:
				b.callv(&"told", row)
		both.append(_bodies(h).map(func(p): return [p.global_position.snappedf(0.001), p.linear_velocity.snappedf(0.001), snappedf(p.mass, 0.01)]))
		for p in _bodies(h):
			p.free()
	t.check(not both[0].is_empty() and both[0] == both[1], "the same bodies on both sides (%d and %d)" % [both[0].size(), both[1].size()])
	await _close(h)


func test_in_a_crowd_what_is_not_drawn_stays_solid() -> void:
	var h := _yard()
	await _steps(2)
	var share := []
	for before: int in [0, 7]:
		var b := _drawn(h, PROPS[6])
		Smash._went.clear()
		for k in before:
			Smash._went.append(Engine.get_physics_frames())
		var m := SmashMatter.of(b)
		for shape: String in m.pools:
			(m.pools[shape].sent as Array).clear()
			m.pools[shape].head = 0
		b.struck(b.global_position + Vector3(0, 0.4, -0.3), _need(b) * 1.9, Vector3.BACK)
		Breakable.quiet = true
		share.append(float(Smash.last.rained))
		for p in _bodies(h):
			p.free()
	t.check(share[0] > 60.0 and share[1] <= share[0] * 0.35, "alone %.0f litres of a crate rain, as the eighth in a second %.0f" % share)
	await _close(h)


func test_everything_it_draws_with_is_ready_before_the_first_break() -> void:
	var h := _yard()
	await _steps(2)
	h.set_meta(&"smash_look", true)
	Breakable.quiet = false
	SmashMatter.prepare(h)
	Breakable.quiet = true
	var m: Node3D = h.get_node_or_null(^"SmashMatter")
	t.check(m != null and SmashMatter.SHAPES.all(func(s): return m.pools.has(s)), "every shape has its pool")
	t.check(m.pools.values().all(func(q): return (q.mm as MultiMesh).visible_instance_count == 1 and (q.mm as MultiMesh).get_instance_custom_data(0).a > 1.0e8), "one of each drawn, too small to see")
	await _steps(4)
	for k in 6:
		m._process(0.016)
	t.check(m.pools.values().all(func(q): return (q.mm as MultiMesh).visible_instance_count == 0) and m.count() == 0, "then none")
	await _close(h)


func test_a_long_desk_turns_over_and_does_not_stand_again() -> void:
	var h := _yard()
	await _steps(2)
	var stand := 0
	var all := 0
	for k in 3:
		var b := _prop(h, PROPS[0], Vector3.ZERO)
		b.pid = 700 + k
		Smash._went.clear()
		b.struck(Vector3(0.15 * k, 0.8, -0.4), _need(b) * 2.0, Vector3.BACK)
		var got := _bodies(h).filter(func(p): return p.get_meta(&"smash_role") == "board")
		var was := got.map(func(p): return (p as Node3D).global_basis)
		await _steps(360)
		for i in got.size():
			all += 1
			stand += int(is_instance_valid(got[i]) and ((got[i] as Node3D).global_basis * (was[i] as Basis).inverse()).y.y > 0.85 and (got[i] as Node3D).global_position.y > 0.4)
		for p in _bodies(h):
			p.free()
	t.check(all >= 6 and stand <= 1, "%d of its %d large pieces stand on their legs again" % [stand, all])
	await _close(h)
