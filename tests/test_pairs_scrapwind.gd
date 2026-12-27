extends "res://tests/pair_robe_kit.gd"
const BATCH := ["scrapwind"]


func test_every_form_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("scrapwind")


func test_ordinary_enemy_drawings_reach_the_player() -> void:
	await from_the_other_seat(BATCH)


func test_ward_stops_the_pressure_front() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.scrapwind)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "an actual paid drawing"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("magnet"), "Ward catches the shot before it catches any metal")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _iron(m: DuelMatch, point: Vector3) -> Breakable.Piece:
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD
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


func test_no_plate_no_material_cost() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var f := m.wizard(1).f
	var scrap := _iron(m, foot_of(f) - Vector3.RIGHT * 2.1 + Vector3(0, 0.19, 0.57))
	var c := await cast_pair(m, BOOK.scrapwind, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "paid wind"):
		var events: Dictionary = c.told
		t.check(await until(HZ, func(): return events.has("bare")), "pressure alone reaches the robe")
		t.check(events.has("paid_off") and not events.has("clank") and scrap.is_in_group(&"ammo"), "no fabricated slow or scrap")
	await Kit.close(self, m)


func test_real_iron_weighs_down_plate_then_lightning_releases_it() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var f := m.wizard(1).f
	var wand := m.wizard(1).held_wand()
	f.set_armor_pieces(["lorica", "manica"])
	await Kit.steps(self, 6)
	t.check(f.armor_cells(["torso"]).on > 0, "fitted armour")
	var scrap := _iron(m, foot_of(f) - Vector3.RIGHT * 2.15 + Vector3(0, 0.28, 0.57))
	var c := await cast_pair(m, BOOK.scrapwind, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid cone"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return events.has("clank")), "the original piece reaches the surviving plate"):
			t.check(events.clank == scrap and scrap.freeze and not scrap.is_in_group(&"ammo"), "one node in one place")
			t.check(f.slow_timer > 0.0 and f.slow_factor < 1.0 and f.slow_factor >= Tuning.f("combo.min_move_mult"), "bounded weight")
			t.check(not RuneTrap.claim_control(f, 0.1), "one control claim")
			pairs_of(m).touch("lightning", "charge", f.torso.global_position)
			await Kit.steps(self, 8)
			t.check(events.has("scrambled") and not scrap.freeze and scrap.is_in_group(&"ammo"), "real debris falls free")
			t.check(f.slow_timer <= 0.0 and m.wizard(1).held_wand() == wand, "the wind releases its load and never touches his wand")
	await Kit.close(self, m)


func test_unbuckling_the_plate_gives_back_the_same_iron() -> void:
	var m := await duel()
	await lane(m, 6.3)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica"])
	await Kit.steps(self, 6)
	var scrap := _iron(m, foot_of(f) - Vector3.RIGHT * 2.1 + Vector3(0, 0.22, 0.48))
	var c := await cast_pair(m, BOOK.scrapwind, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c), "paid gust"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return events.has("clank")), "the same body catches"):
			f.set_armor_pieces([])
			await Kit.steps(self, 9)
			t.check(events.has("unlatched") and scrap.is_in_group(&"ammo") and not scrap.has_meta(&"scrapwind_owner"), "removing armour removes the weight")
	await Kit.close(self, m)
