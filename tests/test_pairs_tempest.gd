extends "res://tests/animated_pair_kit.gd"
## The moving creature sweep omits Bolt and Imbue. Both get their own
## paid cast here, including a hit without a numbered duelling seat.
const BATCH := ["tempest"]


func test_all_eight_deliveries_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_six_deliveries_on_a_moving_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_other_hand_can_cast_it() -> void:
	await from_the_other_seat(BATCH)


func test_a_moving_creature_loses_real_matter() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.tempest)
	if t.check(c != null and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a spell paid by the wand"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("pressure")), "the spell actually reached skin")
		t.check(await until(HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "the creature lost voxels")
	await shut(d)


func test_a_real_creature_strike_spends_the_mantle_outside_the_hit_queue() -> void:
	await story_coat("tempest")


func test_the_rival_cannot_bypass_a_facing_ward() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.tempest)
	if t.check(c != null, "real opposing cast"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("paid_off") and not told.has("poured"), "ward spent before the effect")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_the_wet_rival_behind_a_real_wall_is_safe() -> void:
	var m := await lab_match(BOOK.tempest)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26, 2.95, 4.5)
	Breakable.make(m.court, "ac_low_wall", "stone", foot - Vector3.RIGHT * 2.45, 0.0, shape, UP * 1.475, [], {}, false)
	await Kit.steps(self, 4)
	Matter.current.wet_part(f.torso, 0.92)
	var c := await cast_pair(m, BOOK.tempest, "bolt", f.torso.global_position)
	if t.check(c != null, "a shot at the wet wizard"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not told.has("paid_off") and not pairs_of(m).soaked(foot), "no conduction through stone")
	await Kit.close(self, m)


func test_a_dry_beast_and_a_dry_wizard_link_in_that_order() -> void:
	var m := await lab_match(BOOK.tempest)
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "air+lightning":
			hits.append(h))
	var c := await cast_pair(m, BOOK.tempest, "bolt", f.torso.global_position)
	if t.check(c != null and c.ev.mana_after < c.ev.mana_before and c.thrown.is_empty(), "the air carries the charge itself"):
		var log_: Dictionary = c.told
		var chain: Array = c.path
		var budget: float = c.budget
		# A toad now steps between the two duelists, after the aim has
		# been locked. No script changes either of the two real bodies.
		CreatureDirector.encounters()
		var d := CreatureDirector.new()
		d.name = "OpenCreatures"
		d.yard = m.court
		d.wizard = m.wizard(0)
		d.caster = m.court.casting
		m.court.add_child(d)
		var a := d.spawn("alchemy_toad", Vector3(0.09, 0.71, 2.61))
		t.check(not log_.has("links"), "the front has not yet arrived")
		if t.check(await until(HZ, func(): return chain.size() == 2), "two dry bodies, no metal or wet floor"):
			t.check(chain[0].f == a and chain[1].f == f, "closest body first regardless of seat order")
			t.check(not chain[0].boost and not chain[1].boost, "neither body needs a conductor")
			t.check(chain[0].b == chain[1].a and chain[0].power > chain[1].power, "the second link starts at the first and weakens")
			var art := []
			c.paint(art)
			t.check(art.size() > 90 and not c.glows().is_empty(), "traveling plume and a lit arc")
			await Kit.steps(self, 9)
			var total := 0.0
			for h: HitEvent in hits:
				total += h.momentum()
			t.check(hits.any(func(h): return h.school == "air" and h.kind == "blunt"), "real pressure on the robe")
			t.check(hits.any(func(h): return h.school == "lightning" and h.charge_e > 0.0), "a dry body carries current")
			t.check(total > 0.0 and total <= budget + 0.01 and f.alive, "a single ceiling for pressure and charge")
	await Kit.close(self, m)


func test_soaked_target_outside_the_actual_cone_is_safe() -> void:
	var m := await lab_match(BOOK.tempest)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.tempest, "bolt", f.torso.global_position)
	if t.check(c != null and c.wind.gusts.size() == 1, "one paid cone"):
		var g: Dictionary = c.wind.gusts[0]
		var told: Dictionary = c.told
		var off := (g.dir as Vector3).slide(UP).normalized().rotated(UP, float(g.half) + 0.16)
		f.teleport((g.from as Vector3).slide(UP) + off * 5.3, true)
		Matter.current.wet_part(f.torso, 0.94)
		await Kit.steps(self, 40)
		t.check((f.torso.global_position - g.from as Vector3).angle_to(g.dir) > float(g.half), "stood outside the edge")
		await Kit.steps(self, HZ)
		t.check(not told.has("links") and not told.has("pressure") and not told.has("paid_off"), "no wet homing outside the wind")
	await Kit.close(self, m)


func test_a_wet_link_inside_gets_a_bonus_without_a_second_lock() -> void:
	var m := await lab_match(BOOK.tempest)
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var locks := []
	pairs_of(m).said.connect(func(cast: Node, tag: String) -> void:
		if tag == "limp" and cast.told.limp == f:
			locks.append(tag))
	var c := await cast_pair(m, BOOK.tempest, "beam", f.torso.global_position)
	if t.check(c != null, "paid wind lane"):
		Matter.current.wet_part(f.torso, 0.95)
		var chain: Array = c.path
		if t.check(await until(HZ, func(): return not chain.is_empty()), "a wet link"):
			t.check(chain[0].boost, "the same cone rewards real conductivity")
			await Kit.steps(self, HZ / 2)
			t.check(chain.size() == 1 and locks.size() == 1, "holding the ray through its target cannot renew control")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_a_real_earth_contact_stops_the_live_front() -> void:
	var m := await lab_match(BOOK.tempest)
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.tempest, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(c != null and c.wind.gusts.size() == 1, "one travelling pressure front"):
		var g: Dictionary = c.wind.gusts[0]
		var told: Dictionary = c.told
		await Kit.steps(self, 15)
		var at: Vector3 = g.from + g.dir * 1.17
		t.check(c.inside(g, at), "the front has crossed the ground point")
		pairs_of(m).touch("earth", "blunt", at)
		t.check(told.has("grounded") and c.wind.gusts.is_empty(), "Earth cut the pressure front")
		await Kit.steps(self, HZ)
		t.check(not told.has("pressure") and not told.has("links"), "no delayed attack survives the counter")
	await Kit.close(self, m)


func test_an_earth_breach_removes_a_real_column_of_the_curtain() -> void:
	var m := await lab_match(BOOK.tempest)
	await lane(m, 6.0)
	var c := await cast_pair(m, BOOK.tempest, "wall", foot_of(m.wizard(1).f))
	if t.check(c != null and c.lasting and c.columns.size() > 3, "a standing crosswind"):
		var edge: Vector3 = c.columns[0]
		var opposite: Vector3 = c.columns.back()
		t.check(c.hazard(edge).is_finite(), "visible physical edge of the curtain")
		pairs_of(m).touch("earth", "blunt", edge)
		t.check(not c.columns.has(edge) and c.hazard(opposite).is_finite(), "a local counter leaves the far side dangerous")
		c.retire()
		await Kit.steps(self, 4)
		t.check(not is_instance_valid(c) or c.columns.is_empty(), "no remaining hazard after eviction")
	await Kit.close(self, m)


func test_close_runners_and_distant_runners_get_different_wind() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 7.0)
	await until(HZ, func(): return m.bot._pairs != null)
	m.bot.set_physics_process(false)
	var pos := m.wizard(1).f.torso.global_position
	var me := {"pos": pos, "mana": 100.0, "down": false}
	var out := func(gap: float, ward: bool) -> String:
		var seen := {"slot": 0, "pos": pos - Vector3.RIGHT * gap, "vel": Vector3.LEFT * 4.0,
			"drawing": false, "ward": ward, "down": false, "airborne": false}
		for row: Dictionary in m.bot._pairs.reasons(me, seen):
			if row.pair == "air+lightning":
				return row.form
		return ""
	t.eq(out.call(2.8, false), "burst", "turn a close rush")
	t.eq(out.call(7.2, false), "wall", "interrupt a distant path")
	t.eq(out.call(2.8, true), "", "hold fire into a Ward")
	await Kit.close(self, m)
