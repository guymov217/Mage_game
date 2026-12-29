extends "res://tests/aperture_kit.gd"
const Hanging := preload("res://scripts/ordan/maps/hanging_sign.gd")


func test_a_drawn_bolt_removes_one_real_mount_and_sweeps_its_iron_across_the_lane() -> void:
	var m := await duel()
	await lane(m, 10.0, 5.0)
	var f := m.wizard(1).f
	var centre := f.torso.global_position
	# Aim wide of the rival into stone. The iron starts on the opposite
	# side, so only the extracted fitting can strike the torso.
	var back := BoxShape3D.new()
	back.size = Vector3(0.23, 1.6, 1.0)
	var face := centre + Vector3.BACK * 1.46 + Vector3.RIGHT * 0.23
	Breakable.make(m.court, "", "stone", face, 0.0, back, Vector3.ZERO, [], {}, false)
	var fitting := BoxShape3D.new()
	fitting.size = Vector3(0.20, 0.30, 0.12)
	var pins := []
	for i in 3:
		var start: Vector3 = centre + Vector3.FORWARD * 1.25 + UP * (0.12 + i * 0.43)
		var b := Breakable.make(m.court, "", "iron", start, 0.0, fitting, Vector3.ZERO, [], {}, false, 1.0 if i == 1 else 0.02)
		b.family = "bracket"
		b.masonry = i == 2
		pins.append(b)
	var receipts := []
	m.court.hits.landed.connect(func(h: HitEvent, receiver: Fighter, _p: VoxelPart, _res: Dictionary):
		if receiver == f and h.get_meta(&"pair", "") == "size+metal":
			receipts.append(h))
	var c := await cast_pair(m, BOOK.wrench, "bolt", face)
	if windy_paid(c, "wrench", "bolt"):
		var notes: Dictionary = c.told
		var pieces := []
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary):
			if p.has_meta(&"wrench_until") and info.get("fighter") == f:
				pieces.append(p))
		await Kit.steps(self, HZ)
		t.eq(notes.get("wrenched", 0), 1, "one fitting only")
		t.check(not is_instance_valid(pins[0]) and is_instance_valid(pins[1]) and is_instance_valid(pins[2]), "weak mount gone, strong and structural iron intact")
		if t.check(pieces.size() == 1 and receipts.size() == 1, "one actual sweep and one credited hit"):
			var h: HitEvent = receipts[0]
			t.eq(h.get_meta(&"wrench_piece", -1), pieces[0].id, "receipt belongs to the loose piece")
			t.check(h.kind == "blunt" and not h.can_sever and h.caster_id == 0, "bounded blunt contact by the caster")
			t.check(h.mass_kg * h.velocity.length() <= float(Tuning.value("lab.wrench").fixture_J) + 0.001, "momentum cap")
			t.eq(pieces[0].state, SolidPieces.GONE, "spent without a second flight")
	await Kit.close(self, m)


func test_the_college_sign_drops_on_its_own_clock_after_a_distant_cast() -> void:
	var m := await duel({"arena":"alchemy_lab"})
	var board: Hanging = m.court.relics.signs[0]
	# Stand off-axis so the opposite hanging board cannot screen the shot.
	var start := board.home + board.global_basis.z * 9.5 + board.global_basis.x * 3.2
	m.wizard(0).f.teleport(start, true)
	await Kit.steps(self, 40)
	var high := board.body.global_position
	t.eq(board.state, Hanging.HUNG, "intact original hanging sign")
	var contacts := []
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary):
		contacts.append([p.school, info.at, info.get("collider") == board.body]))
	var c := await cast_pair(m, BOOK.wrench, "bolt", high)
	if windy_paid(c, "wrench", "bolt"):
		var notes: Dictionary = c.told
		var tip: Vector3 = c.ev.tip
		var direction: Vector3 = c.ev.aim_dir
		var fell := await until(HZ, func(): return board.state == Hanging.FALL)
		t.check(contacts.any(func(row): return row[0] == "size" and row[2]), "the growing ball hit the intended board")
		print("WRENCH SIGN ", high, " from ", tip, " dir ", direction, " contacts ", contacts, " state ", board.state, " ", notes)
		if t.check(fell, "native board release"):
			t.eq(notes.get("dropped", 0), 1, "a single hanging load")
			await Kit.steps(self, 30)
			t.check(board.body.global_position.y < high.y and board.state == Hanging.FALL, "visible ballistic fall before landing")
			await Kit.steps(self, HZ)
			t.check(board.state == Hanging.COVER and board.body.collision_layer != 0, "same sign became solid low cover")
			t.eq(notes.get("wrenched", 0), 1, "no duplicate material")
	await Kit.close(self, m)


func test_wrench_support_graph_drops_only_the_hanging_load() -> void:
	var m := await duel()
	await lane(m, 10.0, 5.0)
	var centre := m.wizard(1).f.torso.global_position + Vector3.BACK * 1.46
	var back := BoxShape3D.new()
	back.size = Vector3(0.23, 1.6, 1.0)
	Breakable.make(m.court, "", "stone", centre, 0.0, back, Vector3.ZERO, [], {}, false)
	var s := Structure.attach(m.court, false)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.19, 0.18, 0.16)
	for i in 2:
		var at := centre + Vector3.LEFT * 0.65 + UP * 1.1 + Vector3.BACK * (1.0 if i else -1.0)
		var pin := Breakable.make(m.court, "", "iron", at, 0.0, shape, Vector3.ZERO, [], {}, false, 0.02)
		pin.family = "bracket"
		var mount := s.register(pin, [], 1, -1, true)
		var load_body := Breakable.make(m.court, "hub_lamp", "wood", at - UP * 0.4, 0.0, shape, Vector3.ZERO, [], {}, false)
		load_body.family = "lantern" if i == 0 else "lintel"
		s.register(load_body, [], 1, -1, false, [mount])
	t.check(s.finalize().is_empty(), "both dependencies are supported before release")
	var c := await cast_pair(m, BOOK.wrench, "bolt", centre)
	if windy_paid(c, "wrench", "bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ * 2)
		print("WRENCH SUPPORT ", s.events)
		t.eq(notes.get("wrenched", 0), 1, "only a nonstructural bracket is removable")
		t.check(s.state[0] == Structure.GONE and s.falls_total == 1, "native collapse exactly once")
		t.check(s.events.any(func(e): return e[1] == "fall" and e[2] == 1), "the lantern entered real free fall")
		t.check(s.state[2] == Structure.SLEEP and s.state[3] == Structure.SLEEP, "load-bearing iron and lintel remain untouched")
	await Kit.close(self, m)
