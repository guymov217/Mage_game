extends "res://tests/animated_pair_kit.gd"
## Real objects and the normal paid pen. Tests that need a particular
## mass or material put one sturdy object beside the wand before release.
const BATCH := ["firewood"]
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")


func test_all_firewood_forms_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_firewood_forms_on_a_moving_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_a_rival_can_hurl_the_other_bench() -> void:
	await from_the_other_seat(BATCH)


func _seat(m: DuelMatch, kind := "wood", slot := 0) -> Breakable:
	var at := foot_of(m.wizard(slot).f) + Vector3.BACK * 1.9
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.93, 0.78, 0.44)
	var b := Breakable.make(m.court, "env_bench", kind, at, 0.0, shape, UP * 0.39, [], {}, false)
	await Kit.steps(self, 3)
	return b


func _throw(m: DuelMatch, kind := "wood") -> Node:
	await lane(m, 6.0)
	var seat := await _seat(m, kind)
	var uid := seat.get_instance_id()
	var c := await cast_pair(m, BOOK.firewood, "bolt", m.wizard(1).f.torso.global_position)
	if not t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after and c.ev.stroke != null, "animation then fire paid"):
		return null
	t.check((not is_instance_valid(seat) or seat.broken) and c.prop.get("id") == uid and c.prop.get("kind") == kind, "the closest real object left its old footprint")
	return c


func test_splinters_follow_a_part_and_water_ends_all_future_ticks() -> void:
	var m := await duel()
	var c := await _throw(m)
	if is_instance_valid(c):
		var told: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return told.has("kindling")), "real kindling lodged"):
			var b: Dictionary = c.burns[0]
			t.eq(b.chips.size(), int(c.cfg.pieces), "one cluster on the impact side")
			t.check(told.has("paid_off") and c.struck.size() == 1, "one body struck")
			var art := []
			c.paint(art)
			t.check(art.size() > 60, "separate pins, flames and smoking tips")
			var hand: CasterInput = m.inputs[1]
			hand.press(1 - hand.wand_hand())
			hand.unpress(1 - hand.wand_hand())
			t.eq(b.chips.size(), int(c.cfg.pieces) - 1, "the empty hand removes one pin")
			t.check(await until(HZ, func(): return told.has("cooked")), "the actual lodged point burns")
			var left: float = c.left_for(m.wizard(1).f)
			t.check(left >= 0.0 and left < c.budget, "ember and impact share one budget")
			var point: Vector3 = b.chips[0].at()
			pairs_of(m).touch("water", "push", point)
			t.check(c.burns.is_empty() and told.has("washed"), "a splash erases attached embers")
			var n: int = told.cooked
			await Kit.steps(self, HZ)
			t.eq(told.cooked, n, "no hidden fire after water")
	await Kit.close(self, m)


func test_iron_brands_once_and_never_exceeds_the_paid_budget() -> void:
	var m := await duel()
	var c := await _throw(m, "iron")
	if is_instance_valid(c):
		var told: Dictionary = c.told
		var spent: Dictionary = c._given
		var cap: float = c.budget
		if t.check(await until(2 * HZ, func(): return told.has("brand")), "the metal leaves a brand"):
			t.check(told.brand == 1 and not told.has("kindling"), "one brand without wood fragments")
			await Kit.steps(self, 3 * HZ)
			t.check(told.has("cooked") and spent.size() == 1 and float(spent.values()[0]) <= cap + 0.01, "bounded burns")
			t.check(not is_instance_valid(c) or c.burns.is_empty(), "brand expires even when dry")
	await Kit.close(self, m)


func test_a_sidestep_and_a_necromancy_contact_escape_a_real_charge() -> void:
	for seize in [false, true]:
		var m := await duel()
		var c := await _throw(m)
		if is_instance_valid(c):
			var told: Dictionary = c.told
			var f := m.wizard(1).f
			if t.check(await until(HZ, func(): return told.has("charges")), "a physical launch"):
				var p: SolidPieces.Piece = c.thrown[0]
				if seize:
					pairs_of(m).touch("necromancy", "blunt", p.pos)
					t.check(told.has("seized") and not p.in_flight(), "necromancy takes the carrier")
				else:
					f.teleport(foot_of(f) + Vector3.FORWARD * 2.57, true)
				await Kit.steps(self, HZ)
				t.check(not told.has("paid_off") and not told.has("kindling"), "no homing, no remote burn")
		await Kit.close(self, m)


func test_a_ward_stops_the_real_approaching_furniture() -> void:
	var m := await duel()
	await lane(m, 6.0)
	await _seat(m, "wood", 1)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.firewood)
	if t.check(is_instance_valid(c), "an enemy cast"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("kindling"), "the pane catches the entire charge")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_no_wood_or_metal_means_a_paid_fizzle_and_no_bot_reason() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 6.0)
	await until(HZ, func(): return m.bot._pairs != null)
	m.bot.set_physics_process(false)
	await _seat(m, "wood", 1)
	var me := {"pos": m.wizard(1).f.torso.global_position, "mana": 100.0, "down": false}
	var foe := {"slot": 0, "pos": m.wizard(0).f.torso.global_position, "vel": Vector3.ZERO, "airborne": false, "down": false, "drawing": true, "ward": false}
	var offers := func() -> bool:
		return m.bot._pairs.reasons(me, foe).any(func(r): return r.pair == "animation+fire")
	t.check(offers.call(), "choose the available prop while he draws")
	foe.ward = true
	t.check(not offers.call(), "wait out a ward")
	foe.ward = false
	for b: Breakable in Breakable.all.duplicate():
		if is_instance_valid(b) and m.court.is_ancestor_of(b) and Stock._accept(b, false):
			b.away()
	t.check(not offers.call(), "no plan when all usable furniture is gone")
	var c := await cast_pair(m, BOOK.firewood, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "paid release"):
		t.check(c.told.has("no_prop") and c.struck.is_empty() and c.thrown.is_empty(), "nothing conjured from an empty room")
	await Kit.close(self, m)


func test_bolt_marks_a_creature_through_the_story_director() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.firewood)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "a paid burning charge"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("paid_off") and a.visual.cell_count() < cells), "the actual beast loses matter")
	await shut(d)


func test_firewood_imbue_answers_a_creature_without_a_seat() -> void:
	await story_coat("firewood")
