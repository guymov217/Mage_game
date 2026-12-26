extends "res://tests/animated_pair_kit.gd"
## Real support graph, live body, reusable physical ammunition.
const BATCH := ["keystone"]
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")


func test_keystone_all_eight_deliveries() -> void:
	await forms_on_a_man(BATCH)


func test_keystone_all_floor_and_projectile_forms_on_the_toad() -> void:
	await forms_on_a_beast(BATCH)


func test_the_other_seat_can_tear_a_support_free() -> void:
	await from_the_other_seat(BATCH)


func _block(m: DuelMatch, at: Vector3, height: float) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.71, height, 0.71)
	var b := Breakable.make(m.court, "ac_low_wall", "stone", at, 0.0, shape, UP * height * 0.5, [], {}, false)
	b.masonry = true
	b.family = "ashlar"
	b.local_box = AABB(Vector3(-0.355, 0, -0.355), shape.size)
	b.litres_total = shape.size.x * height * shape.size.z * 1000.0
	return b


func test_a_real_bearing_block_goes_and_its_load_falls_even_if_the_attack_is_stolen() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var s := m.court.structure
	var at := foot_of(m.wizard(0).f) + Vector3.BACK * 1.36
	var support := _block(m, at, 1.96)
	var lintel := _block(m, at + UP * 1.96, 0.62)
	var id := s.register(support, PackedInt32Array(), 0, -1, true)
	var roof := s.register(lintel, PackedInt32Array([id]), 1)
	s.finalize()
	await Kit.steps(self, 5)
	var uid := support.get_instance_id()
	var c := await cast_pair(m, BOOK.keystone, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after, "animation then earth paid"):
		var told: Dictionary = c.told
		t.check(c.prop.get("id") == uid and s.state[id] == Structure.GONE, "the nearer support was actually extracted")
		t.check(s.state[roof] >= Structure.CREAK, "the unsupported masonry begins to move")
		if t.check(await until(HZ, func(): return told.has("charges")), "one physical stone"):
			var p: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch("necromancy", "blunt", p.pos)
			t.check(told.has("seized") and not p.in_flight(), "seized before reaching a fighter")
		t.check(await until(2 * HZ, func(): return s.state[roof] >= Structure.FALLING), "the old wall still gives way")
		t.check(s.blocks[id] == null and not told.has("paid_off"), "a persistent breach with no phantom damage")
	await Kit.close(self, m)


func test_air_breaks_the_charge_into_spent_moving_debris() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.keystone, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c), "an actual release"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("charges")), "a committed flight"):
			var p: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch("air", "push", p.pos)
			t.check(not p.in_flight() and told.has("scattered") and told.has("blown_off"), "wind broke the moving block")
			t.check(c.fallen.size() > 0 and c.fallen.size() <= int(c.cfg.gravel_n), "one limited rubble fan")
			for fragment: Dictionary in c.fallen:
				t.check(fragment.piece.hits > 0 and fragment.piece.state == SolidPieces.LOOSE, "spent rubble cannot add a second body blow")
			await Kit.steps(self, HZ)
			t.check(not told.has("paid_off"), "no invisible strike after the gust")
	await Kit.close(self, m)


func test_floor_stones_are_real_single_use_quarry_ammo() -> void:
	var m := await duel()
	await lane(m, 6.3)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.keystone, "nova", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.told.has("gravel"), "a real block broke apart"):
		var told: Dictionary = c.told
		var fallen: Array = c.fallen.duplicate()
		if t.check(await until(3 * HZ, func(): return told.has("ammo")), "a fallen stone came to rest"):
			var shot := await cast_pair(m, BOOK.quarry, "bolt", f.torso.global_position)
			t.check(is_instance_valid(shot) and shot.ev.mana_before > shot.ev.mana_after and shot.told.has("reused") and told.has("claimed"), "Quarry lifts one of the surviving pieces")
			if told.has("claimed") and is_instance_valid(c):
				for item: Dictionary in fallen:
					if (item.at as Vector3).distance_to(told.claimed) < 0.001:
						t.check(not c.take_cleaver_back(item) and item.piece.state == SolidPieces.GONE, "the same stone cannot be spent twice")
	await Kit.close(self, m)


func test_rising_arch_repeats_only_within_its_original_budget() -> void:
	var m := await lab_match(BOOK.keystone)
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.keystone, "raise", foot_of(f) - Vector3(1.6, 0, 0.73))
	if t.check(is_instance_valid(c) and c.told.has("post"), "a paid mobile block"):
		var told: Dictionary = c.told
		var cap: float = c.budget
		var given: Dictionary = c._given
		var art := []
		c.paint(art)
		t.check(art.size() > 140 and c.hazard(told.post).is_finite(), "wedge on a plinth with cracked stone at its feet")
		t.check(await until(2 * HZ, func(): return told.has("paid_off")), "it crosses real space to hit its target")
		f.teleport(told.post + Vector3.RIGHT * 1.71, true)
		t.check(await until(2 * HZ, func(): return int(told.get("charges", 0)) >= 2), "one more committed charge")
		await Kit.steps(self, 2 * HZ)
		t.check(int(told.charges) <= 3 and int(told.get("gravel", 0)) <= 4 and f.alive, "no new supply of stone or endless chase")
		t.check(given.size() == 1 and float(given.values()[0]) <= cap + 0.01, "all charges and turning impulses use the original budget")
	await Kit.close(self, m)


func test_a_real_ward_ends_the_flight() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.keystone)
	if t.check(is_instance_valid(c), "an incoming support"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("paid_off"), "a facing ward protects the target")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_bot_waits_when_the_direction_is_bad_or_no_stone_is_available() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 7.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the rival has its live book"):
		m.bot.set_physics_process(false)
		var me := {"pos": m.wizard(1).f.torso.global_position, "mana": 100.0, "down": false}
		var foe := {"slot": 0, "pos": m.wizard(0).f.torso.global_position, "vel": Vector3.ZERO, "airborne": false, "down": false, "drawing": false, "ward": false}
		var offers := func() -> bool:
			return m.bot._pairs.reasons(me, foe).any(func(r): return r.pair == "animation+earth")
		t.check(offers.call(), "a planted foe invites a straight shot")
		foe.ward = true
		t.check(not offers.call(), "no attack through a pane")
		foe.ward = false
		for b: Breakable in Breakable.all:
			if is_instance_valid(b) and m.court.is_ancestor_of(b) and Stock._accept(b, true):
				b.set_meta(&"awake_wall", true)
		t.check(not offers.call(), "no unclaimed support, no reason")
	await Kit.close(self, m)


func test_paid_block_damages_the_moving_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.keystone)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "paid stone in the story room"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("paid_off") and a.visual.cell_count() < cells), "the toad loses real voxels")
	await shut(d)


func test_keystone_imbue_answers_a_creature_without_a_seat() -> void:
	await story_coat("keystone")
