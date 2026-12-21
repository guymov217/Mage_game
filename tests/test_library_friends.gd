extends Node
## Friends in the reading hall. Walk and dodge with real input. The seats,
## camera spring, collision bodies and shelves all come from DuelMatch.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://scripts/ordan/maps/library_duel.gd")
const GROUP := {"mode": "net", "arena": "library", "party": true, "dedicated": true,
	"seed": 12, "probe": true, "round_s": 45.0, "final_test_at_s": 30.0}
var t


func _start(count: int) -> DuelMatch:
	var opts := GROUP.duplicate()
	opts.players = count
	opts.teams = count == 6
	var m := Kit.start(self, opts)
	if not t.check(m.court is Room and m.opts.players == count, "friends admitted to the library"):
		await Kit.close(self, m)
		return null
	await Kit.steps(self, 50)
	return m


func _position(m: DuelMatch, seat: int) -> Vector2:
	var p := m.wizard(seat).f.torso.global_position
	return Vector2(p.x, p.z)


func _ray(m: DuelMatch, a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a, b, VoxelPart.LAYER_WORLD)
	return m.court.get_world_3d().direct_space_state.intersect_ray(query)


func _steer(ci: CasterInput, d: Vector2) -> void:
	var dir := Vector3(d.x, 0, d.y).normalized()
	ci.move_axis = Vector2(dir.dot(ci.cam.flat_right()), dir.dot(ci.cam.flat_forward()))


func _walk(m: DuelMatch, seat: int, goal: Vector2, run := false) -> void:
	var ci: CasterInput = m.inputs[seat]
	var start := m.clock
	var sprinted := false
	for step in 360:
		var d := goal - _position(m, seat)
		if d.length() < 0.22:
			break
		_steer(ci, d)
		await get_tree().physics_frame
		sprinted = sprinted or ci.wizard.sprint
	if run:
		t.check(sprinted, "the forward approach engages the running gait")
	ci.move_axis = Vector2.ZERO
	await Kit.steps(self, 20)
	var reached := _position(m, seat)
	print("   library walk %d to %s reached %s in %.2f s" % [seat, goal, reached, m.clock - start])
	t.check(reached.distance_to(goal) < 0.55 and m.wizard(seat).f.state == "stand", "walk reaches lane on foot")


func _dash(m: DuelMatch, seat: int, d: Vector2) -> void:
	var ci: CasterInput = m.inputs[seat]
	var from := _position(m, seat)
	_steer(ci, d)
	ci.dodge()
	ci.move_axis = Vector2.ZERO
	await Kit.steps(self, 54)
	var finish := _position(m, seat)
	print("   library dodge %d from %s to %s" % [seat, from, finish])
	t.eq(DuelDodge.of(m.wizard(seat)).dashes.size(), 1, "dodge accepted")
	t.check((finish - from).dot(d) > Tuning.f("defense.dodge_m") * 0.8, "full body clears the shelf")
	t.check(m.wizard(seat).f.state == "stand" and not m.is_out(seat), "upright, still playing")


func _pull(m: DuelMatch) -> void:
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 30), "everyone bowed")
	m.clock = Tuning.f("party.first_s") - 0.1
	await Kit.steps(self, 130)
	for seat in m.opts.players:
		var start: Vector3 = m.court.spawns[seat].position
		var travel := _position(m, seat).distance_to(Vector2(start.x, start.z))
		t.check(travel > 1.15 and travel < 2.3, "initial pull leaves room to turn (%d moved %.2f m)" % [seat, travel])
		t.check(m.court.rules.voxels_lost(m.wizard(seat)) == 0, "shelter does not injure the player")
	for shelf: Breakable in m.court.columns:
		t.check(shelf.hp == shelf.hp_max, "first pull does not smash the shelves")


func _check_equipment(m: DuelMatch, hall: GreatLibrary) -> void:
	var seen := {}
	var dropped := 0
	for item: Breakable in hall.nave_props:
		seen[item.model] = int(seen.get(item.model, 0)) + 1
		var shape := item.whole_shape.shape as BoxShape3D
		var at := item.whole_shape.global_position
		var front := item.global_basis.z
		var from := at + front * (shape.size.z * 0.5 + 0.4)
		t.check(_ray(m, from, at).get("collider") == item, "physical cover " + item.model)
		t.check(absf(at.z) < Tuning.f("lib.nave_half_z_m") and item.is_in_group("flammable"), "reachable wood")
		t.check(item.solid_rubble and not Breakable.template(item.model).is_empty(), "physical pieces " + item.model)
		var books := []
		for mark: Marker3D in hall.books:
			if int(mark.get_meta("holder", -1)) == item.pid:
				books.append(mark)
		if item.model == "lib_cart":
			t.eq(books.size(), 2, "two loose books per cart")
			for book: Marker3D in books:
				t.check(book.get_meta("on") == "cart" and book.global_position.y > 0.9, "resting on the cart")
		item.struck(at, Tuning.f("cover.strong_hit_J"), -front)
		t.check(item.broken, "one solid hit breaks " + item.model)
		for book: Marker3D in books:
			t.check(book.get_meta("on") == "floor" and is_zero_approx(book.global_position.y), "no book left floating")
			dropped += 1
	t.eq(dropped, 4, "all new books released")
	t.eq(seen, {"lib_cart": 2, "lib_globe": 2, "lib_scroll_rack": 2, "lib_lectern": 2}, "two of each type")


func test_group_starts_have_solid_shelter_and_an_unobstructed_camera() -> void:
	for n in [3, 4]:
		var m := await _start(n)
		if m == null:
			return
		var room := m.court as Room
		t.check(room.columns.size() == 6 and room.hall.cover.size() == 8, "six tall shields plus two low desks")
		t.check(room.hall._keys.size() == n and room.hall.wizards.size() == n, "key and fighter for each seat")
		t.eq(room.hall.books.size(), 32, "28 books on the original furniture and four on the two new carts")
		t.eq(room.hall.nave_props.size(), 8, "four pairs of accessible library props")
		var layout := DuelMatch.Arenas.layout(room)
		print("   library friends seats %d layout %d" % [n, layout])
		for i in n:
			var a: Vector3 = room.spawns[i].position
			t.check(m.cams[i].arm_k > 0.8, "clear camera %d %.2f" % [i, m.cams[i].arm_k])
			for j in n:
				if i == j:
					continue
				var b: Vector3 = room.spawns[j].position
				for height in [0.8, 1.65]:
					var up: Vector3 = Vector3.UP * height
					var hit := _ray(m, a + up, b + up)
					t.check(hit.get("collider") in room.columns, "direct opening shot %d to %d blocked at %.2f" % [i, j, height])
		var wall: Breakable = room.columns.back()
		wall.struck(wall.global_position + Vector3.UP, Tuning.f("cover.strong_hit_J"), Vector3.FORWARD)
		t.check(wall.is_in_group("hazard") and not wall.broken, "new cover leans")
		wall.struck(wall.global_position + Vector3.UP, Tuning.f("cover.strong_hit_J"), Vector3.FORWARD)
		t.check(wall.broken, "a second blow opens the lane")
		_check_equipment(m, room.hall)
		await Kit.close(self, m)
		var opts := GROUP.duplicate()
		opts.merge({"players": n, "replica": true, "dedicated": false, "local_slot": n - 1}, true)
		var guest := Kit.start(self, opts)
		t.eq(DuelMatch.Arenas.layout(guest.court), layout, "client builds the identical cover order")
		await Kit.close(self, guest)


func test_open_library_has_eight_seats_and_clear_alternate_returns() -> void:
	for count in range(4, 8):
		var hall := GreatLibrary.new()
		hall.open_arena = true
		hall.seats = count
		hall.place_spawns()
		t.eq(hall.spawns.size(), count, "one library seat per player")
		hall.free()
	var opts := GROUP.duplicate()
	opts.players = 8
	opts.open_arena = true
	var m := Kit.start(self, opts)
	await Kit.steps(self, 50)
	var room := m.court as Room
	if not t.check(room != null and m.opts.players == 8, "eight friends in the library"):
		await Kit.close(self, m)
		return
	for i in 8:
		var at: Vector3 = room.spawns[i].position
		t.check(room.safe_return(at), "standing room at %d" % i)
		t.check(m.cams[i].arm_k > 0.6, "usable camera %d %.2f" % [i, m.cams[i].arm_k])
		t.eq(room.rules.voxels_lost(m.wizard(i)), 0, "unhurt at the bow")
		for j in i:
			t.check(at.distance_to(room.spawns[j].position) > 3.0, "separate seats")
	t.check(not room.safe_return(Vector3.ZERO), "keep out of the cistern")
	t.check(not room.safe_return(room.columns[0].position), "keep out of the shelves")
	var layout := DuelMatch.Arenas.layout(room)
	var available: Array[Vector3] = []
	for point in room.return_points():
		if room.safe_return(point):
			available.append(point)
	t.check(available.size() >= 16, "a full set of alternate exits beyond the initial seats")
	await Kit.close(self, m)
	opts.merge({"replica": true, "dedicated": false, "local_slot": 7}, true)
	var guest := Kit.start(self, opts)
	await Kit.steps(self, 3)
	t.eq(DuelMatch.Arenas.layout(guest.court), layout, "same eight seats, dividers and desks on guest")
	var client_points: Array[Vector3] = []
	for point in guest.court.return_points():
		if guest.court.safe_return(point):
			client_points.append(point)
	t.eq(client_points, available, "guest geometry agrees with every host return before combat")
	var ward := guest.court.ward
	t.check(ward.wizards.size() == 8 and ward.wizards[7] == guest.wizard(7) and AcademyWard.MAX_WIZARDS >= 8,
		"the last local seat is covered by the arena warning")
	await Kit.close(self, guest)


func test_trios_have_a_central_lane_and_two_protected_flanks() -> void:
	var m := await _start(6)
	if m == null:
		return
	var room := m.court as Room
	t.eq(room.hall._keys.size(), 6, "one light per wizard")
	t.eq(room.columns.size(), 8, "four forward shelves and four rear dividers")
	var up := Vector3.UP * 1.65
	for i in 6:
		var at: Vector3 = room.spawns[i].position
		var foe := (i + 3) % 6
		t.check(at.is_equal_approx(-room.spawns[foe].position) and not m.same_team(i, foe), "opposite teams")
		t.check(m.cams[i].arm_k > 0.8 and room.rules.voxels_lost(m.wizard(i)) == 0, "no spawn collision")
		var hit := _ray(m, at + up, -at + up)
		if is_zero_approx(at.z):
			t.check(hit.is_empty(), "central lane over the cistern")
			continue
		t.check(hit.get("collider") in room.columns, "flank starts behind a shelf")
		var inside := Vector3(at.x, 0, signf(at.z) * 0.8) - Vector3.RIGHT * signf(at.x)
		t.check(_ray(m, at + up, inside + up).is_empty(), "clear inner route")
		t.check(_ray(m, inside + up, -inside + up).is_empty(), "inner route exposes an opponent")
		var outside := Vector3(at.x, 0, signf(at.z) * 5.0)
		t.check(_ray(m, at + up, outside + up).is_empty(), "clear outer route")
		t.check(_ray(m, outside + up, outside + up - Vector3.RIGHT * signf(at.x) * 5.0).is_empty(), "gallery clears the shelf")
	await Kit.close(self, m)


func test_four_seat_inner_and_outer_flanks_after_the_pull() -> void:
	var m := await _start(4)
	if m == null:
		return
	await _pull(m)
	await _walk(m, 0, Vector2(-5.9, -5.1))
	await _dash(m, 0, Vector2.RIGHT)
	t.check(_position(m, 0).x > -3.6, "outer flank clears the tall case")
	await _walk(m, 1, Vector2(5.5, 0.2), true)
	await _dash(m, 1, Vector2.LEFT)
	t.check(_position(m, 1).x < 3.6, "inner route reaches the cistern")
	# The desk still shields a low wand on the outer route. Step into
	# the gap between desk and case to get a clean shot at the opponent.
	var target := m.wizard(1).f.torso.global_position
	var hidden := _ray(m, m.wizard(0).tip(), target)
	print("   flank shield ", hidden)
	t.check(hidden.get("collider") in m.court.low_walls, "reading table still stops the low shot")
	await _walk(m, 0, Vector2(-2.9, -2.5))
	target = m.wizard(1).f.torso.global_position
	var firing := _ray(m, m.wizard(0).tip(), target)
	print("   shot ", m.wizard(0).tip(), " to ", target, " blocked ", firing)
	t.check(firing.is_empty(), "flanking exposes an actual firing lane")
	await Kit.close(self, m)


func test_three_seat_solo_end_has_two_open_exits_after_the_pull() -> void:
	var m := await _start(3)
	if m == null:
		return
	await _pull(m)
	var x := _position(m, 0).x
	await _walk(m, 0, Vector2(x, -2.05))
	await _walk(m, 0, Vector2(x, 2.05))
	await _dash(m, 0, Vector2.RIGHT)
	t.check(_position(m, 0).x > -3.6, "third seat can swing around the barrier")
	await Kit.close(self, m)
