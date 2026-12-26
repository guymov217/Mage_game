extends "res://tests/pair_wave_kit.gd"
## Draw Lightning then Water. Conductors are real bodies and floor water.
## Count queued hits, not just the light show.
const BATCH := ["pulse"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func test_live_beats_jump_reentry_and_one_control() -> void:
	var m := await lab_match(BOOK.pulse)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	Matter.current.wet_part(f.torso, 0.8)
	var hits := []
	var controls := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "lightning+water":
			hits.append(h))
	pairs_of(m).said.connect(func(_cast: Node, event: String) -> void:
		if event == "jolted":
			controls.append(event))
	var c := await cast_pair(m, BOOK.pulse, "bolt", f.torso.global_position)
	if t.check(c != null and c.lasting and not c.thrown.is_empty(), "a paid, travelling arc"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		t.check(told.has("bent"), "the arc seeks a real wet torso inside the aim cone")
		if t.check(await until(HZ, func(): return told.has("poured")), "one live splash"):
			var at: Vector3 = told.poured
			t.check(told.has("entry") and not told.has("beats"), "the entry blow precedes the first beat")
			f.teleport(at, true)
			await Kit.steps(self, roundi(0.32 * HZ))
			var art := []
			c.paint(art)
			t.check(art.size() > c.pool.cells.size() and c.pool.cells.size() > 25, "a spreading sheet with raised warning sparks")
			t.check(c.wet_at(at) and pairs_of(m).soaked(at) and c.hazard(at).is_finite(), "the same live cells are real wet floor and a bot hazard")
			t.check(await until(HZ, func(): return told.has("wet_step")), "his boots conduct on the first beat")
			var first := int(told.get("jolts", 0))
			await Kit.steps(self, roundi(0.49 * HZ))
			f.teleport(at + UP * 2.3, true)
			t.check(await until(HZ, func(): return int(told.get("beats", 0)) >= 2), "the clock continues while he is above it")
			t.check(int(told.get("jolts", 0)) == first, "the second beat misses both airborne feet")
			f.teleport(at, true)
			t.check(await until(HZ, func(): return int(told.get("jolts", 0)) > first), "re-entry catches the next beat")
			await Kit.steps(self, 6)
			t.check(controls.size() == 1, "returning never re-arms the control")
			var spent := 0.0
			var pulses := 0
			for h: HitEvent in hits:
				spent += h.momentum()
				if h.get_meta(&"pulse_tick", false):
					pulses += 1
				t.check(h.school == "lightning" and h.kind == "burn" and h.charge_e > 0.0 and not h.can_sever, "only charged entry burns")
			t.check(pulses >= 2 and spent <= budget + 0.01, "real repeated blows share one paid ceiling")
			await Kit.steps(self, 2 * HZ)
			t.check(not pairs_of(m).soaked(at) and f.alive, "the hazard dies by itself and the target survives it")
	await Kit.close(self, m)


func test_the_eye_of_the_rain_stays_dry() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var centre := foot_of(m.wizard(0).f)
	var c := await cast_pair(m, BOOK.pulse, "nova", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c), "a paid rain crown"):
		var born: Vector3 = c.feet_point()
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("beats")), "the ring is conducting")
		if t.check(is_instance_valid(c), "the live sheet remains on the ground"):
			t.check(not c.wet_at(born) and not c.wet_at(centre) and not told.has("backwash"), "the centre is an escape route")
			t.check(c.posts.size() >= 3 and c.wet_at(c.posts[0]), "the water is at the feet of the shower")
			var runnel: Vector3 = c.posts[0].move_toward(born, 0.76)
			t.check(c.wet_at(runnel) and c.pool.cells.size() <= c.pool.cap, "rain runs back towards the dry eye within its floor budget")
	await Kit.close(self, m)


func test_caster_and_real_floor_water_join_the_circuit() -> void:
	var m := await lab_match(BOOK.pulse)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	# The side aisles contain a dais and a screen. Put real water in
	# the open lane, past the lip of Pulse's own puddle.
	var extra: Dictionary = pairs_of(m).water_floor.lay(foot_of(f) - Vector3.RIGHT * 3.42, 0.54, 14.0)
	var c := await cast_pair(m, BOOK.pulse, "bolt", f.torso.global_position)
	if t.check(c != null and not extra.is_empty(), "one cast and an existing, separate patch of Water"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("poured")), "the main pool has landed"):
			t.check(told.has("links") and float(extra.charge) > 0.0, "the discharge travels to the other real pool")
			var at: Vector3 = told.poured
			f.teleport(at + Vector3.RIGHT * 3.0, true)
			me.teleport(at, true)
			t.check(await until(2 * HZ, func(): return told.has("backwash")), "even the caster can step into the current")
			t.check(not told.has("wet_step"), "the dry target does not receive a remote tick")
	await Kit.close(self, m)


func test_three_real_counters_and_a_miss() -> void:
	for element: String in ["earth", "fire", "ice"]:
		var m := await lab_match(BOOK.pulse)
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.pulse, "bolt", f.torso.global_position)
		if t.check(c != null and not c.thrown.is_empty(), "the front can still be stopped"):
			var told: Dictionary = c.told
			var p: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch(element, "burn", p.pos + UP * 3.0)
			t.check(p.in_flight() and not told.has("grounded"), "a counter far above the arc misses")
			if element == "earth":
				pairs_of(m).touch("earth", "blunt", p.pos)
				await Kit.steps(self, HZ)
				t.check(told.has("grounded") and not p.in_flight() and not told.has("poured") and not told.has("entry"), "earth grounds the arc before entry")
			elif t.check(await until(HZ, func(): return told.has("poured")), "the pool is live"):
				var at: Vector3 = told.poured
				await Kit.steps(self, roundi(HZ * 0.36))
				var before: int = c.pool.cells.size()
				pairs_of(m).touch(element, "burn", at)
				t.check(not c.wet_at(at) and not c.pool.cells.is_empty() and c.pool.cells.size() < before, "remove the touched patch only")
				if element == "ice":
					t.check(told.has("frozen") and c.ice != null and c.ice.has(at), "the patch is walkable ice now")
				else:
					t.check(told.has("dry") and c.ice == null, "the same patch evaporates in fire")
				await Kit.steps(self, roundi(HZ * 0.21))
				t.check(not c.wet_at(at), "the original spreading splash cannot refill a countered hole")
		await Kit.close(self, m)


func test_a_wet_body_behind_stone_does_not_steal_the_arc() -> void:
	var m := await lab_match(BOOK.pulse)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26, 2.95, 4.5)
	Breakable.make(m.court, "ac_low_wall", "stone", foot - Vector3.RIGHT * 2.45, 0.0, shape, UP * 1.475, [], {}, false)
	await Kit.steps(self, 4)
	Matter.current.wet_part(f.torso, 0.92)
	var c := await cast_pair(m, BOOK.pulse, "bolt", f.torso.global_position)
	if t.check(c != null, "an arc aimed at a wet wizard behind a real screen"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("surface") and not told.has("bent") and not told.has("entry"), "the stone receives the arc")
		t.check(not told.has("paid_off") and not pairs_of(m).soaked(foot), "neither the bolt nor a secondary link crosses the screen")
	await Kit.close(self, m)


func test_ward_prevents_the_splash() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.pulse)
	if t.check(c != null, "the rival draws Pulse"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("entry") and not told.has("poured"), "a facing Ward keeps both the wizard and the floor dry")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_live_arc_in_the_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.pulse)
	if t.check(c != null, "a paid Pulse at a moving beast"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("entry")), "a real entry against the skin")
		t.check(await until(HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "the monster loses matter")
	await shut(d)


func test_close_mantle_answers_after_the_current_hit_queue_drain() -> void:
	var m := await lab_match(BOOK.pulse)
	await lane(m, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.pulse, "imbue", f.torso.global_position, 0.16)
	if t.check(c != null and c.coat > 0.0, "a paid lightning mantle"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		var replies := []
		m.court.hits.landed.connect(func(hit: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
			if who == f and hit.get_meta(&"pair", "") == "lightning+water":
				replies.append(hit))
		f.teleport(foot_of(me) + Vector3.RIGHT * 1.24, true)
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "air"
		h.kind = "blunt"
		h.velocity = Vector3.LEFT * 9.0
		h.mass_kg = 1.0
		HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3.RIGHT * 0.1, 77, Vector3.LEFT)
		HitQueue.current.drain()
		t.check(c.coat == 0.0 and not told.has("entry") and not told.has("burst_coat") and replies.is_empty(),
			"the mantle spends on contact without attacking from inside landed")
		await Kit.steps(self, 12)
		if t.check(told.has("burst_coat") and not told.has("beats") and replies.size() == 1,
				"one real response reaches the attacker on the next updates, before any floor beat"):
			var reply: HitEvent = replies[0]
			t.check(reply.caster_id == me.slot and reply.charge_e > 0.0 and reply.momentum() <= budget + 0.01,
				"the deferred response keeps its owner, charge and paid ceiling")
	await Kit.close(self, m)
