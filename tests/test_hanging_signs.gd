extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Board := preload("res://scripts/ordan/maps/hanging_sign.gd")
const View := preload("res://scripts/ordan/maps/hanging_sign_art.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Sight := preload("res://tests/sign_sight_kit.gd")


func _room(theme: String, guest := false, count := 2) -> DuelMatch:
	var m := Kit.start(self, {"arena": theme, "mode": "net", "party": count > 2, "players": count,
		"replica": guest, "dedicated": not guest, "round_s": 85.0, "final_test_at_s": 80.0,
		"open_arena": count == 8, "local_slot": 1})
	m._fight()
	return m


func _bolt(m: DuelMatch, school: String, at: Vector3, dir: Vector3) -> void:
	var ev := CastEvent.new()
	ev.tip = at - dir * 3.5
	ev.aim_dir = dir
	ev.lock_point = at
	ev.caster = m.wizard(0)
	ev.slot = 0
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	ctx.aim_dir = dir
	var rec := Recognizer.new()
	var symbol: String = Grammar.school(school).symbol
	for salt in 60:
		var path := stroke(symbol, "bolt", 0.25, 0.12, hash(school + "bolt") % 100000 + salt, {"screen": Vector2(1600, 900)})
		var spec := Grammar.compose(rec.recognize(path, {"symbols": Caster.mvp_symbols()}), ctx)
		if spec != null and spec.subject == school and spec.form == "bolt" and not spec.backfire and spec.quality == RecognitionResult.Quality.CLEAN:
			ev.spec = spec
			break
	if t.check(ev.spec != null, "recognized " + school):
		t.check(m.court.get_node("DuelSpells").execute(ev) != null, "real cast")
		await Kit.steps(self, 58)


func _blocked(m: DuelMatch, board: Board) -> bool:
	var a := board.to_global(Vector3(0, 1, 2))
	var b := board.to_global(Vector3(0, 1, -2))
	var q := PhysicsRayQueryParameters3D.create(a, b, VoxelPart.LAYER_WORLD)
	return m.court.get_world_3d().direct_space_state.intersect_ray(q).get("collider") == board.body


func test_drawn_bolts_ignite_douse_swing_and_cut_the_actual_rope() -> void:
	var m := _room("alchemy_lab")
	await Kit.steps(self, 8)
	var p: Board = m.court.relics.signs[0]
	var axis := -p.global_basis.z
	await _bolt(m, "fire", p.body.global_position, axis)
	t.check(p.lit >= 0 and p.state == Board.HUNG, "timed fuse")
	await _bolt(m, "water", p.body.global_position, axis)
	t.eq(p.lit, -1.0, "water quenches before the rope burns")
	await _bolt(m, "air", p.body.global_position, axis)
	t.check(p.state == Board.SWAY and absf(p.body.position.z) > 0.12, "air moves the physical face")
	m.clock += Board.SWAY_S
	await Kit.steps(self, 3)
	t.check(p.state == Board.HUNG and not _blocked(m, p), "clear lane under the sign")
	await _bolt(m, "blades", p.body.to_global(Vector3(0.86, 1.32, 0)), axis)
	t.eq(p.state, Board.FALL, "blades sever rope above the board")
	await Kit.steps(self, 81)
	t.check(p.state == Board.COVER and _blocked(m, p), "standing board blocks a chest-high ray")
	await _bolt(m, "earth", p.body.global_position, axis)
	t.check(p.state == Board.SPENT and not _blocked(m, p), "grounded wood splinters and clears the lane")
	await Kit.close(self, m)


func test_fire_drops_the_board_once_but_never_materializes_inside_a_wizard() -> void:
	var m := _room("greenhouse")
	await Kit.steps(self, 12)
	var r: Variant = m.court.relics
	var p: Board = r.signs[0]
	var f := m.wizard(1).f
	f.teleport(p.home, true)
	await Kit.steps(self, 4)
	t.check(r.contact(p.body, "fire", 0) and not r.contact(p.body, "fire", 0), "a held flame cannot extend a fuse")
	t.check(not r.safe(p.home), "no spawn beneath a lit fixture")
	m.clock += Board.CUT_S
	await Kit.steps(self, 4)
	t.eq(p.state, Board.FALL, "rope scorches through")
	await Kit.steps(self, 98)
	var events := m.round_log.filter(func(e): return e.what == "hazard" and e.kind == "sign")
	t.check(events.size() == 1 and events[0].victims == [1], "single guarded hop")
	t.check(p.state == Board.SPENT and not _blocked(m, p), "occupied volume stays empty")
	t.check(f.alive and not m.is_out(1) and f.torso.linear_velocity.length() < 5, "bounded impact")
	await Kit.close(self, m)


func test_telekinetic_arc_stops_at_cover_and_survives_packet_loss() -> void:
	var m := _room("graveyard")
	await Kit.steps(self, 8)
	var r: Variant = m.court.relics
	var pose := Pose.new()
	var p: Board = r.signs[0]
	var board_id := DuelMatch.Arenas.layout(m.court)
	var point := p.home + (p.home - m.wizard(0).f.torso.global_position).slide(Vector3.UP).normalized() * 2.05
	var plug := FloorLayer.build(m.court, Rect2(point.x - 0.18, point.z - 0.18, 0.36, 0.36), 1.48, false)
	await Kit.steps(self, 3)
	t.check(r.contact(p.body, "telekinesis", 0), "lift and throw")
	t.check(not r.contact(p.body, "telekinesis", 0), "one release per fixture")
	await Kit.steps(self, 42)
	var flight := pose.capture(m)
	var face := p.body.global_transform
	t.check(p.state == Board.FALL and p.body.position.y < Board.HEIGHT, "descent visible")
	await Kit.steps(self, 66)
	var landed := pose.capture(m)
	var moved := p.body.position.slide(Vector3.UP).length()
	t.check(p.state == Board.COVER and moved > 0.14 and moved < 2.0, "sweep clips the throw in front of wall")
	t.eq(DuelMatch.Arenas.layout(m.court), board_id, "state independent hash")
	plug.queue_free()
	await Kit.close(self, m)
	m = _room("graveyard", true)
	pose.freeze(m, 1)
	await Kit.steps(self, 4)
	r = m.court.relics
	p = r.signs[0]
	t.check(not r.contact(p.body, "blades", 1), "client cannot initiate a cut")
	var bad := flight.duplicate(true)
	bad.relics[-1] = NAN
	t.check(not pose.apply(m, bad) and p.state == Board.HUNG, "non-finite batch rejected")
	bad.relics[-1] = 2500
	t.check(not pose.apply(m, bad) and p.state == Board.HUNG, "off-map batch rejected")
	t.check(pose.apply(m, flight) and pose.apply(m, flight), "idempotent mid-flight recovery")
	t.check(p.state == Board.FALL and p.body.global_transform.is_equal_approx(face), "same arc on guest")
	t.check(pose.apply(m, landed) and p.state == Board.COVER and p.body.collision_layer != 0, "late frame rebuilds cover")
	await Kit.close(self, m)


func test_crest_art_is_batched_and_shuts_off_after_breakage() -> void:
	for theme in ["alchemy_lab", "greenhouse", "graveyard"]:
		var art := View.new()
		add_child(art)
		art.setup(theme, Board.HEIGHT + Board.ARM)
		var pose := Transform3D(Basis.IDENTITY, Vector3.UP * Board.HEIGHT)
		art.show_pose(pose, true, false, false, Vector3.ZERO, 0.0, 1.1)
		t.check(art._face.visible and art._rope.visible and art._glow.visible, "face, rope and firelight")
		art.show_pose(pose, false, true, false, Vector3.ZERO, 0.13, 2.4)
		t.check(not art._rope.visible and art._n == 64, "falling notches fit the fixed batch")
		art.show_pose(pose, false, false, true, Vector3.ZERO, 0.58, -1.0)
		t.check(not art._fx.visible and not art._face.visible and not art._glow.visible, "no lingering visual")
		art.queue_free()


## A special thing (map_things.gd) is seen whole by everybody: from every seat no sign is between his own camera and it, as it
## stands or on its first metres up, and from anywhere else as far off one looks at it under the signs. They still drop and give cover.
func test_signs_leave_the_sight_of_a_special_thing() -> void:
	var eye := MagisterCam.new()
	for seats: int in [2, 3, 4, 5, 6, 8]:              # (from five on: the open arena)
		var m := Kit.start(self, {"arena": "alchemy_lab", "mode": "net", "party": true, "players": seats, "open_arena": seats > 4, "dedicated": true, "round_s": 85.0, "final_test_at_s": 80.0, "local_slot": 1})
		m._fight()
		await Kit.steps(self, 4)
		if not t.check(m.court.things != null and not m.court.things.things.is_empty(), "%d seats: the thing stands" % seats):
			await Kit.close(self, m)
			continue
		var b: Node3D = m.court.things.things[0]
		t.eq(m.court.spawns.size(), seats, "as many seats as asked for")
		var near := {}
		for s: Marker3D in m.court.spawns:
			var hid := Sight.hidden(m, b, s.position, eye)
			t.check(hid.stands == 0.0 and hid.climbs == 0.0, "%d seats, from %s: %s" % [seats, s.position, hid])
			near[snappedf(m.court.relics.signs.map(func(g: Board) -> float: return g.home.distance_to(s.position)).min(), 0.01)] = true
		t.eq(near.size(), 1, "%d seats, the same sign for each: %s" % [seats, near.keys()])
		if seats > 2:
			var worst := 0.0
			for deg in range(0, 360, 5):
				worst = maxf(worst, Sight.hidden(m, b, (m.court.spawns[0].position - b.position).rotated(Vector3.UP, deg_to_rad(deg)) + b.position, eye).stands)
			t.check(worst == 0.0, "%d seats, from all round: %.2f of it hidden at worst" % [seats, worst])
			t.eq(m.court.relics.signs.size(), seats, "none was taken away")
			for p: Board in m.court.relics.signs:
				t.check(p.body.position.y > Board.HEIGHT + 1.0 and m.court.relics.contact(p.body, "blades", 0), "cut down from up there")
			await Kit.steps(self, ceili(m.court.relics.signs[0].flight_s() * 120.0) + 6)
			for p: Board in m.court.relics.signs:
				t.check(p.state == Board.COVER and _blocked(m, p), "%d seats: and it stands as cover like any other" % seats)
		await Kit.close(self, m)
	eye.free()
