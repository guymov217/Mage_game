extends "res://tests/animated_pair_kit.gd"
## The moving creature sweep omits Bolt and Imbue. Both get their own
## paid cast here, including a hit without a numbered duelling seat.
const BATCH := ["charged"]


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
	var c := await cast_at(d, a, BOOK.charged)
	if t.check(c != null and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a spell paid by the wand"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("washed")), "the spell actually reached skin")
		t.check(await until(HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "the creature lost voxels")
	await shut(d)


func test_a_real_creature_strike_spends_the_mantle_outside_the_hit_queue() -> void:
	await story_coat("charged")


func test_the_rival_cannot_bypass_a_facing_ward() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.charged)
	if t.check(c != null, "real opposing cast"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("paid_off") and not told.has("poured"), "ward spent before the effect")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_the_wet_rival_behind_a_real_wall_is_safe() -> void:
	var m := await lab_match(BOOK.charged)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26, 2.95, 4.5)
	Breakable.make(m.court, "ac_low_wall", "stone", foot - Vector3.RIGHT * 2.45, 0.0, shape, UP * 1.475, [], {}, false)
	await Kit.steps(self, 4)
	Matter.current.wet_part(f.torso, 0.92)
	var c := await cast_pair(m, BOOK.charged, "bolt", f.torso.global_position)
	if t.check(c != null, "a shot at the wet wizard"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not told.has("paid_off") and not pairs_of(m).soaked(foot), "no conduction through stone")
	await Kit.close(self, m)


func test_one_simultaneous_snap_including_the_distant_wet_caster() -> void:
	var m := await lab_match(BOOK.charged)
	await lane(m, 6.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := {}
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
		if h.get_meta(&"pair", "") == "water+lightning":
			hits[who] = h)
	var c := await cast_pair(m, BOOK.charged, "bolt", f.torso.global_position)
	if t.check(c != null and c.ev.mana_before > c.ev.mana_after and c.thrown.size() == 1, "one physical paid jet"):
		var told: Dictionary = c.told
		Matter.current.wet_part(me.torso, 0.93)
		if t.check(await until(HZ, func(): return told.has("washed")), "water arrives before current"):
			t.check(told.washed == f and not told.has("snap") and hits.is_empty(), "no automatic projectile damage")
			t.check(await until(HZ, func(): return told.has("snap")), "single snap")
			t.check(told.snap == 2 and told.get("backwash") == me and told.get("spark") == f, "every wet body at once")
			if t.check(c.marks.size() == 2, "two distinct sets of glowing joints"):
				t.eq(c.marks[0].start, c.marks[1].start, "same physics step")
			var art := []
			c.paint(art)
			t.check(art.size() > c.pool.cells.size() + 8, "real water with shallow veins and living joints")
			await Kit.steps(self, 6)
			if t.check(hits.has(me) and hits.has(f), "both real queue entries arrived"):
				t.check(hits[me].charge_e > 0 and hits[f].charge_e > 0 and hits[f].caster_id == me.slot, "same charged source")
			t.check(not c.pool.has(foot_of(me)), "the caster is outside the puddle")
			await Kit.steps(self, HZ)
			t.check(not told.has("beats") and not told.has("links") and not told.has("bent"), "no timer, chain or seeker")
			t.check(me.alive and f.alive, "both have counterplay")
	await Kit.close(self, m)


func test_contact_again_spends_residual_charge_without_a_second_lock() -> void:
	var m := await lab_match(BOOK.charged)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var locks := []
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
		if h.get_meta(&"charged_water", false) and who == f:
			blows.append(h.momentum()))
	pairs_of(m).said.connect(func(cast: Node, tag: String) -> void:
		if tag == "limp" and cast.told.limp == f:
			locks.append(cast.age))
	var c := await cast_pair(m, BOOK.charged, "bolt", f.torso.global_position)
	if t.check(c != null, "paid jet"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("snap")), "entry"):
			var at: Vector3 = told.poured
			t.check(not told.has("backwash") and told.snap == 1, "a dry caster is safe")
			f.teleport(at + Vector3.BACK * 4.2, true)
			await Kit.steps(self, HZ / 2)
			t.check(c.wet_at(at) and c.hazard(at).is_finite(), "real water is dangerous")
			f.teleport(at, true)
			t.check(await until(HZ, func(): return told.has("footfall")), "re-entry stings")
			await Kit.steps(self, 9)
			var impulse := 0.0
			for amount: float in blows:
				impulse += amount
			t.check(blows.size() >= 2 and impulse <= c.budget + 0.01, "the same paid budget")
			t.eq(locks.size(), 1, "no second control")
			pairs_of(m).touch("earth", "blunt", at)
			t.check(told.has("grounded") and not c.hazard(at).is_finite() and pairs_of(m).soaked(at), "Earth leaves dead water")
			var n := blows.size()
			await Kit.steps(self, 3 * HZ)
			t.check(blows.size() == n and not pairs_of(m).soaked(at), "no charges or residue after draining")
	await Kit.close(self, m)


func test_earth_in_the_warning_window_prevents_the_discharge() -> void:
	var m := await lab_match(BOOK.charged)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.charged, "bolt", f.torso.global_position)
	if t.check(c != null, "release"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("poured")), "water landed"):
			pairs_of(m).touch("earth", "blunt", told.poured)
			await Kit.steps(self, HZ)
			t.check(told.has("grounded") and not told.has("spark") and c.struck.is_empty(), "earthing beat the snap")
	await Kit.close(self, m)


func test_ice_turns_the_real_jet() -> void:
	var m := await lab_match(BOOK.charged)
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.charged, "bolt", f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1, "one travelling body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var dir := p.vel.normalized()
		var told: Dictionary = c.told
		pairs_of(m).touch("ice", "blunt", p.pos)
		t.check(told.has("deflected") and dir.dot(p.vel.normalized()) < 0.5, "physical turn")
		await Kit.steps(self, HZ)
		t.check(not told.has("washed") and not told.has("spark"), "dry wizard out of reach")
	await Kit.close(self, m)


func test_the_bot_never_wires_itself() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 7.0)
	await until(HZ, func(): return m.bot._pairs != null)
	m.bot.set_physics_process(false)
	var self_body := m.wizard(1).f
	var me := {"pos": self_body.torso.global_position, "mana": 100.0, "down": false}
	var foe := {"slot": 0, "pos": m.wizard(0).f.torso.global_position, "vel": Vector3.ZERO,
		"drawing": true, "ward": false, "down": false, "airborne": false}
	var offers := func() -> bool:
		return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "water+lightning")
	t.check(offers.call(), "a still target across a clear lane")
	Matter.current.wet_part(self_body.torso, 0.96)
	t.check(not offers.call(), "wet caster knows the danger without reading the rival's state")
	await Kit.close(self, m)
