extends "res://tests/barbed_kit.gd"
const ID := "bristle"
const ORDER := "alchemy+blades"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await barbed_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_real_face_ignores_tangents_then_cuts_a_slam_without_severing() -> void:
	var m := await duel()
	await lane(m, 7.23, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var board := flue_cover(m.court, Vector3(0.0, 1.22, 5.0), Vector3(0.26, 2.43, 2.7))
	await Kit.steps(self, 5)
	var c := await cast_pair(m, BOOK[ID], "bolt", board.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("edged")), "the physical bead struck the first wall"):
			var rail: Dictionary = c.rails[0]
			t.check(rail.host == board and rail.n.dot(Vector3.LEFT) > 0.9, "only the near face has teeth")
			var ledger: Dictionary = c._given
			var cap: float = c.budget
			m.wizard(0).f.teleport(Vector3(-4.1, 0, 2.8), true)
			f.teleport(Vector3(-1.31, 0.0, 5.0), true)
			await Kit.steps(self, 9)
			for p: VoxelPart in f.parts:
				p.linear_velocity = Vector3.FORWARD * 1.21
			await Kit.steps(self, 7)
			t.check(hits.is_empty(), "no arrival, no cut")
			Knockback.push_only(f, Knockback.body_mass(f) * 7.9, Vector3.RIGHT, f.torso.global_position, "earth")
			if t.check(await until(2 * HZ, func(): return not hits.is_empty()), "real shove reaches the teeth"):
				var h: HitEvent = hits[0].h
				t.check(h.kind == "cut" and h.has_meta(&"bristled") and h.has_meta(&"bone_safe") and not h.can_sever, "secondary edge has no stage or sever")
				t.check(notes.has("ridge_speed") and float(notes.ridge_speed) >= float(c.cfg.slam_mps), "impact normal sets the depth")
				await Kit.steps(self, 24)
				t.check(hits.size() == 1 and f.alive and float(ledger[f.get_instance_id()]) <= cap, "one edge hit within the cast budget")
	await Kit.close(self, m)


func test_earth_blunts_an_existing_rail_without_removing_the_wall() -> void:
	var m := await duel()
	await lane(m, 7.2, 5.0)
	var board := flue_cover(m.court, Vector3(0.0, 1.25, 5.0), Vector3(0.22, 2.5, 3.1))
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "beam", board.global_position)
	if windy_paid(c, ID, "beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("edged")), "the held beam caught real cover"):
			var q: Dictionary = c.rails[0]
			t.check(q.w > 1.67 and q.w <= 3.1 and q.h <= 0.84, "a cutting rail stays on the actual face")
			pairs_of(m).touch("earth", "bolt", q.a)
			t.check(notes.has("blunted") and c.rails.is_empty(), "earth clears teeth")
			t.check(is_instance_valid(board) and board.collision_layer == VoxelPart.LAYER_WORLD, "original cover remains solid")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_real_reverse_and_physical_body_plate() -> void:
	await unmake_edge(ID, "alchemy")
	var m := await duel()
	await lane(m, 4.77, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("spurred")), "the first worn surface bristles"):
			var q: Dictionary = c.spurs[0]
			var p: VoxelPart = q.p
			t.check(p.fighter == f and p.has_meta(&"ord_barbed_gear") and c.iron_wet(f), "real piece on the right body")
			pairs_of(m).alchemy_contact(p.to_global(q.lp))
			t.check(c.spurs.is_empty() and not p.has_meta(&"ord_barbed_gear") and not c.iron_wet(f), "no stale grab response")
			if not q.cell.is_empty():
				t.check(not q.cell.ad.has("forge_owner"), "metal lease returned")
	await Kit.close(self, m)


func test_the_original_plate_cannot_lend_a_barb_to_a_replacement() -> void:
	var m := await duel()
	await lane(m, 4.77, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica", "greaves"])
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var removed := []
		var serial := c.get_instance_id()
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, limb: VoxelPart, _res: Dictionary) -> void:
			if who != f or h.get_meta(&"transmute_owner", 0) != serial:
				return
			for q: Dictionary in c.stamps:
				if q.ticket == h and q.p == limb and not q.cell.is_empty():
					removed.append(q.cell.ad)
					f.set_armor_pieces([])
					f.set_armor_pieces(["lorica", "manica", "greaves"])
					break)
		if t.check(await until(HZ, func(): return notes.has("pressure")), "the first blow still hit a live plate"):
			await Kit.steps(self, 15)
			t.check(removed.size() == 1 and not removed[0].has("forge_owner"), "old fitting was detached during the warning")
			t.check(not notes.has("spurred"), "new gear does not inherit the original burr")
			for p: VoxelPart in f.parts:
				t.check(not p.has_meta(&"ord_barbed_gear"), "no grab trap on an untouched fitting")
	await Kit.close(self, m)
