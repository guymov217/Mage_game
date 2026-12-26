extends "res://tests/pair_robe_kit.gd"
const BATCH := ["cold_short"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("cold_short")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.cold_short)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _iron(m: DuelMatch, point: Vector3) -> Breakable.Piece:
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.mass = 0.77
	p.freeze = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.12
	shape.shape = box
	p.add_child(shape)
	p.set_meta(&"kind", "iron")
	m.court.add_child(p)
	p.global_position = point
	p.add_to_group(&"ammo")
	Debris.count(p)
	return p


func _hammer(f: Fighter, p: VoxelPart, at: Vector3, j: float) -> void:
	var h := HitEvent.new()
	h.caster_id = 0
	h.kind = "blunt"
	h.school = "earth"
	h.velocity = Vector3.RIGHT * j
	h.mass_kg = 1.0
	h.can_sever = false
	h.point = at
	h.normal = Vector3.LEFT
	HitQueue.current.push(h, f, p, j, at, 550, Vector3.RIGHT)


func test_real_bronze_waits_for_a_hammer_and_only_live_magnetism_rakes() -> void:
	for arc: bool in [false,true]:
		var m := await duel()
		await lane(m, 1.5)
		var f := m.wizard(1).f
		f.set_armor_pieces(["greaves"])
		t.check(f.armor_cells(["shinL","shinR"]).on > 0,"the greaves have real bronze")
		var c := await cast_pair(m, BOOK.cold_short, "burst", f.torso.global_position)
		if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid iron-frost spray"):
			var events: Dictionary = c.told
			if t.check(await until(HZ, func(): return events.has("brittle")), "frost found surviving greave cells"):
				t.check(c.frosts.size() > 1 and not events.has("snapped"), "multiple cells still worn after impact")
				var mark: Dictionary = c.frosts[0]
				var p: VoxelPart = mark.part
				var iron := _iron(m, p.global_position + Vector3.RIGHT * 1.15)
				t.check(iron.is_in_group("ammo"), "a real iron object nearby")
				await Kit.steps(self, 3)
				t.check(mark.ad.on[mark.ci] == 1, "an intact cell awaits another blow")
				if arc:
					pairs_of(m).touch("lightning", "charge", c._point(mark))
					t.check(events.has("scrambled"), "lightning spoils the magnet, leaving the brittle plate")
				_hammer(f, p, c._point(mark), float(Tuning.value("lab.frostbite").medium_J))
				if t.check(await until(HZ / 2, func(): return events.has("splintered")), "second blow bursts actual plates"):
					await Kit.steps(self, 14)
					t.check(mark.ad.on[mark.ci] == 0 and int(events.splintered) > 0, "metal detached into physical slivers")
					t.check(events.has("straight") if arc else events.has("iron"), "only unscrambled fragments seek iron")
					t.eq(events.has("raked"), not arc, "only a sliver steered over live skin cuts it")
					t.check(c.left_for(f) >= -0.001 and f.alive, "the rake shares the original attack's damage limit")
		await Kit.close(self, m)


func test_nova_makes_dropped_iron_a_foot_trap() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var spot := foot_of(m.wizard(0).f) + Vector3(1.89, 0.078, 0.54)
	var iron := _iron(m, spot)
	var c := await cast_pair(m, BOOK.cold_short, "nova", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "paid iron frost nova"):
		var events: Dictionary = c.told
		t.check(events.has("chilled_iron") and is_instance_valid(iron) and not events.has("snapped_floor"), "cold metal on the floor waits")
		f.teleport(spot.slide(UP), true)
		t.check(await until(HZ, func(): return events.has("snapped_floor") and events.has("splintered")), "a real foot breaks it")
		await Kit.steps(self, 2)
		t.check(not is_instance_valid(iron) and events.has("paid_off"), "the dropped iron is consumed at the shin")
	await Kit.close(self, m)


func test_fire_melts_the_flying_stab() -> void:
	var m := await duel()
	await lane(m,7.0)
	var c := await cast_pair(m, BOOK.cold_short, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(), "a real cold needle"):
		var p: SolidPieces.Piece = c.thrown[0]
		var events: Dictionary = c.told
		pairs_of(m).touch("fire","burn",p.pos)
		t.check(events.has("melted") and not p.in_flight(), "fire stops the actual moving shard")
		await Kit.steps(self,HZ)
		t.check(not events.has("paid_off"), "nothing strikes the target after melting")
	await Kit.close(self,m)
