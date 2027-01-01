extends "res://tests/duel_a_kit.gd"
## The dedicated lake, including a full room of two trios. Follow their
## actual torsos from the bow, taking the same steps and dash as a player.
## No teleports or scripted positions. Party pulses stay enabled in free-for-all.

const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")   # (gag: the lake by itself here; its hanging block, which stands in the middle on purpose, has test_thing_ice_block)


func _start_party(count: int) -> DuelMatch:
	Bells.gag("ice_block", false)
	var m := Kit.start(self, {"mode": "net", "arena": "lake", "party": true, "players": count, "teams": count == 6,
		"dedicated": true, "seed": 707, "round_s": 45.0, "final_test_at_s": 30.0})
	Bells.gag("ice_block", true)
	t.eq(m.court.wizards.size(), count, "full lake party")
	await Kit.steps(self, 65)
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 30), "all seats bowed")
	return m


func _radial(m: DuelMatch, s: int) -> Vector3:
	var at: Vector3 = m.court.spawns[s].position
	return at.normalized()


func _side(n: Vector3) -> Vector3:
	return Vector3(-n.z, 0, n.x)


func _move(ci: CasterInput, dir: Vector3) -> void:
	ci.move_axis = Vector2(dir.dot(ci.cam.flat_right()), dir.dot(ci.cam.flat_forward()))


func _point(m: DuelMatch, s: int) -> Vector3:
	var p := m.wizard(s).f.torso.global_position
	return Vector3(p.x, 0, p.z)


func _ray(m: DuelMatch, start: Vector3, target: Vector3, height: float) -> Dictionary:
	var up := Vector3.UP * height
	var q := PhysicsRayQueryParameters3D.create(start + up, target + up, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	return m.court.get_world_3d().direct_space_state.intersect_ray(q)


## Stop each controller independently when it reaches the requested offset.
## Include every step in the measured track, even during the dodge.
func _travel(m: DuelMatch, side_m: float, dash_m: float, seconds: float) -> Array:
	var starts := []
	var last := []
	var continuous := true
	for s in m.inputs.size():
		starts.append(_point(m, s))
		last.append(_point(m, s))
		var n := _radial(m, s)
		_move(m.inputs[s], (_side(n) * side_m + n * dash_m).normalized())
		if dash_m != 0.0:
			m.inputs[s].dodge()
			t.check(DuelDodge.of(m.wizard(s)).dashing(), "seat %d starts the dodge" % s)
			m.inputs[s].move_axis = Vector2.ZERO
	for k in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		var arrived := true
		for s in m.inputs.size():
			var at := _point(m, s)
			var f := m.wizard(s).f
			continuous = continuous and at.distance_to(last[s]) < 0.4 and f.alive and f.state == "stand"
			last[s] = at
			if dash_m == 0.0:
				var along := (at - Vector3(starts[s])).dot(_side(_radial(m, s))) * signf(side_m)
				if along >= absf(side_m):
					m.inputs[s].move_axis = Vector2.ZERO
				else:
					arrived = false
			else:
				arrived = false
		if arrived:
			break
	var offsets := []
	for s in m.inputs.size():
		m.inputs[s].move_axis = Vector2.ZERO
		var delta: Vector3 = last[s] - starts[s]
		var n := _radial(m, s)
		offsets.append(Vector2(delta.dot(n), delta.dot(_side(n))))
	print("   lake ", m.inputs.size(), " players at ", snappedf(m.clock, 0.01), "s, metres (out, side) ", offsets)
	t.check(continuous, "standing live bodies throughout, no discontinuity")
	return offsets


func _fire_from_centre(m: DuelMatch, s: int) -> void:
	var ev := CastEvent.new()
	ev.lock_point = m.wizard(s).f.torso.global_position
	var dir := _point(m, s).normalized()
	ev.tip = ev.lock_point - dir * 4.0
	ev.aim_dir = dir
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	ctx.aim_dir = dir
	var input := stroke("M", "bolt", 0.25, 0.12, -1, {"screen": Vector2(1600, 900)})
	ev.spec = Grammar.compose(Recognizer.new().recognize(input, {"symbols": Caster.mvp_symbols()}), ctx)
	if not t.check(ev.spec != null and ev.spec.subject == "fire" and ev.spec.form == "bolt" and not ev.spec.backfire, "actual drawn fire Bolt"):
		return
	var fx := (m.court.get_node("DuelSpells") as DuelSpells).execute(ev)
	t.check(fx != null, "launch at the sheltered body")


func test_open_lake_has_eight_clear_lanes_and_dry_return_points() -> void:
	for count in range(4, 8):
		var lake := preload("res://scripts/ordan/maps/frozen_lake.gd").new()
		lake.group_size = count
		lake.open_arena = true
		lake.party_spawns(count)
		t.eq(lake.spawns.size(), count, "each open room has its own launch circle")
		for i in count:
			var start: Vector3 = lake.spawns[i].position
			var next: Vector3 = lake.spawns[(i + 1) % count].position
			t.check(start.distance_to(next) >= Tuning.f("open.return_m"), "adjacent launch points are spaced")
		lake.free()
	Bells.gag("ice_block", false)
	var m := Kit.start(self, {"mode": "net", "arena": "lake", "party": true, "players": 8,
		"open_arena": true, "dedicated": true, "seed": 707})
	Bells.gag("ice_block", true)
	await Kit.steps(self, 40)
	var room: Variant = m.court
	if not t.check(m.opts.players == 8, "eight players admitted"):
		await Kit.close(self, m)
		return
	t.eq(room.plates.size(), 1024, "same ice cell budget as the team lake")
	for i in 8:
		var at: Vector3 = room.spawns[i].position
		t.check(room.safe_return(at), "dry launch point %d" % i)
		t.check(_ray(m, at, Vector3.ZERO, 1.3).is_empty(), "open spoke %d" % i)
		t.check(m.cams[i].arm_k > 0.8, "clear camera at %d" % i)
		for j in i:
			t.check(at.distance_to(room.spawns[j].position) >= Tuning.f("open.return_m"), "start spacing")
	t.check(not room.safe_return(room.screens[0].position), "a screen blocks a return")
	var cell: Vector2i = room.ice.cell_at(Vector3.ZERO)
	t.check(room.safe_return(Vector3.ZERO) and room.ice.melt(cell), "centre was available before thaw")
	t.check(not room.safe_return(Vector3.ZERO), "one open cell crossing a seam invalidates the entire footprint")
	t.check(room.ice.freeze(cell) and room.safe_return(Vector3.ZERO), "ice restores the return point")
	var footings := 0
	for point: Vector3 in room.return_points():
		if maxf(absf(point.x), absf(point.z)) > 22.0 and not room.ice.valid_cell(room.ice.cell_at(point)):
			t.check(room.safe_return(point), "bank stays available if the main floor thaws")
			footings += 1
	t.eq(footings, 8, "one dry reserve per player")
	await Kit.close(self, m)


func test_trios_have_six_clear_shots_and_six_distinct_shelters() -> void:
	var m := await _start_party(6)
	if m.court.wizards.size() != 6:
		await Kit.close(self, m)
		return
	var shields := {}
	var dash := Tuning.f("defense.dodge_m")
	for i in 6:
		var at: Vector3 = m.court.spawns[i].position
		var foe := (i + 3) % 6
		t.check(at.is_equal_approx(-m.court.spawns[foe].position) and not m.same_team(i, foe), "opposite teams")
		t.check(m.cams[i].arm_k > 0.8 and m.court.rules.voxels_lost(m.wizard(i)) == 0, "no spawn collision")
		t.check(_ray(m, at, -at, 1.3).is_empty(), "firing lane through centre")
		var side := at + _side(at.normalized()) * dash
		t.check(_ray(m, at, side, 0.5).is_empty(), "clear sidestep")
		var shield: Variant = _ray(m, side, Vector3.ZERO, 1.65).get("collider")
		if t.check(shield in m.court.screens, "wood screens hide a head after sidestepping"):
			shields[shield] = true
		var back := at + at.normalized() * dash
		t.check(m.court.bounds.has_point(Vector2(back.x, back.z)) and _ray(m, at, back, 0.5).is_empty(), "retreat onto ice")
	t.eq(shields.size(), 6, "every player has their own screen")
	await Kit.close(self, m)


func test_every_seat_can_reach_hard_cover_and_stop_a_real_bolt() -> void:
	for count in [3, 4]:
		var m := await _start_party(count)
		for s in count:
			t.check(_ray(m, _point(m, s), Vector3.ZERO, 1.3).is_empty(), "spawn %d starts with a clear central lane" % s)
		var walked := await _travel(m, 2.8, 0.0, 2.3)
		var screens := []
		for s in count:
			var at := _point(m, s)
			t.check(walked[s].y >= 2.7 and walked[s].y <= 3.3, "seat %d sidesteps into nearby shelter" % s)
			var hit := _ray(m, at, Vector3.ZERO, 1.3)
			if t.check(m.court.screens.has(hit.get("collider")), "seat %d has a real screen between torso and centre" % s):
				screens.append(hit.collider)
				t.check(at.distance_to(Vector3(hit.position.x, 0, hit.position.z)) < 3.0, "cover within a dash")
				t.check(_ray(m, at, Vector3.ZERO, 1.65).get("collider") == hit.collider, "screen hides the head too")
		var contacts := []
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
			if hit.first and p.form == "bolt":
				contacts.append(hit.get("collider")))
		for s in count:
			_fire_from_centre(m, s)
		await Kit.steps(self, 70)
		t.eq(contacts.size(), count, "a first contact for each shot")
		for shield in screens:
			t.check(contacts.has(shield), "actual projectile struck the hiding screen first")
		t.check(m.clock < Tuning.f("party.first_s"), "each seat can hide before the first pulse")
		await Kit.close(self, m)


func test_dodge_back_and_run_the_outer_flank() -> void:
	for count in [3, 4]:
		var m := await _start_party(count)
		var length := Tuning.f("defense.dodge_m")
		var dash := await _travel(m, 0.0, length, 0.55)
		var entry := []
		for s in count:
			var at := _point(m, s)
			entry.append(at)
			t.check(absf(dash[s].x - length) < length * 0.2 and absf(dash[s].y) < 0.5, "seat %d has room to dodge out" % s)
			t.check(at.length() >= 9.5, "outside the shelter line")
			# Turn to face the lane and run forward, as opposed to strafing.
			m.inputs[s].look(turn_px(-90.0))
		var start := m.clock
		var run := await _travel(m, 4.5, 0.0, 3.2)
		t.check(m.clock - start < 2.2, "all seats run 4.5 m faster than the ordinary walk")
		for s in count:
			var at := _point(m, s)
			t.check(run[s].y >= 4.4 and absf(run[s].x) < 0.7, "seat %d can follow the outer flank" % s)
			t.check(_ray(m, entry[s], at, 1.3).is_empty(), "open lateral shot along that lane")
			t.check(not m.is_out(s) and m.wizard(s).f.on_ground, "still playing on the ice")
		t.check(m.clock < Tuning.f("party.first_s"), "time to reach the open flank before the pulse")
		await Kit.close(self, m)


func test_party_run_stops_to_cast_or_guard_and_never_changes_pairs() -> void:
	var walk := 0.0
	for count in [2, 3, 4]:
		var m := await _start_party(count)
		var ci: CasterInput = m.inputs[0]
		var w := m.wizard(0)
		var start := _point(m, 0)
		ci.move_axis = Vector2(0, 1)
		await Kit.steps(self, Engine.physics_ticks_per_second)
		var distance := start.distance_to(_point(m, 0))
		print("   lake ", count, " seats, forward in the first second ", snappedf(distance, 0.01), " m")
		if count == 2:
			walk = distance
			t.check(not w.sprint and walk > 1.0 and walk < 2.1, "two-player duel uses its original stride")
			await Kit.close(self, m)
			continue
		t.check(w.sprint and distance > walk * 1.4, "group runs using the existing forward command")
		ci.press(L)
		await Kit.steps(self, 4)
		t.check(ci.ward_held() and not w.sprint, "raising the ward returns to its usual walk")
		ci.unpress(L)
		await Kit.steps(self, 4)
		t.check(w.sprint, "lowering the ward restores the run")
		ci.press(R)
		await Kit.steps(self, 3)
		t.check(ci.drawing and not w.sprint, "drawing suppresses sprint even with forward held")
		ci.cancel("button")
		ci.unpress(R)
		await Kit.steps(self, 4)
		t.check(w.sprint, "cancel resumes running")
		await charge_bolt(m.court)
		t.check(ci.charged() and not w.sprint, "a real charged stroke keeps its walk penalty")
		ci.press(R)
		await Kit.steps(self, 4)
		t.check(ci.fire_held and not w.sprint, "no sprint on release")
		ci.unpress(R)
		ci.move_axis = Vector2.ZERO
		await Kit.steps(self, 3)
		t.check(not w.sprint and w.move_world.is_zero_approx(), "stopping never leaves sprint latched")
		await Kit.close(self, m)
