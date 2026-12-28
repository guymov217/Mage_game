extends "res://tests/measure_kit.gd"
const ID := "giant_palm"
const ORDER := "size+telekinesis"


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
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "wall", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "bolt", "punish the rush")
	await Kit.close(self, m)



func test_reversed_long_hand_and_ordinary_close_hand_each_take_one_fastening() -> void:
	for back in [false, true]:
		var m := await lab_match(BOOK[ID])
		await lane(m, 8.61 if back else 1.91, 5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["lorica","greaves"])
		await Kit.steps(self, 7)
		var chest := int(f.armor_cells(["torso"]).on)
		var shins := int(f.armor_cells(["shinL","shinR"]).on)
		t.check(chest > 0 and shins > 0, "two distinct fastenings")
		var at := f.torso.global_position
		var c := await small_cast(m, ID, at) if back else await cast_pair(m, BOOK[ID], "bolt", at)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("unbuckled")), "a wearable came off"):
				var plate: Node = notes.unbuckled
				t.check(plate is RigidBody3D and plate.wearer == f and plate.indices.size() == chest, "the same intact cuirass is on the floor")
				t.check(int(f.armor_cells(["torso"]).on) == 0 and int(f.armor_cells(["shinL","shinR"]).on) == shins, "only the nearest fastening")
				t.check(c.reverse == back and float(notes.scale_hit) <= 1.0 and not notes.has("hoisted") and c.used.is_empty(), "no victim lift or control lease")
				t.check(is_instance_valid(Knockback.current) and not Knockback.current.gripped(f), "the pinch never initiates a TK grip")
		await Kit.close(self, m)


func test_no_buckle_turns_only_one_segment_of_the_current_pen() -> void:
	var m := await duel()
	await lane(m, 2.08, 5.0)
	var w := m.wizard(0)
	if is_instance_valid(w.hat) and not w.hat.flown:
		w.hat.fly()
	w.f.set_armor_pieces([])
	await Kit.steps(self, 5)
	var ci := m.court.caster
	ci.press(ci.wand_hand())
	ci.look(Vector2(17.0, 8.0))
	var c := await rival_casts(m, BOOK[ID])
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("pinched")), "hit the bare hand mid-stroke"):
			var ink := ci.stroke
			var pen := ci.pen
			ci.pen_to(pen + Vector2(28,0))
			t.check(ci.pen == pen + Vector2(28,0) and not ink.has_meta(&"palm_kink") and ink.has_meta(&"pinched_once"), "one moving sample without cursor displacement")
			ci.pen_to(pen + Vector2(56,0))
			t.check(not ink.has_meta(&"palm_kink"), "no repeated turn")
			ci.cancel()
			ci.unpress(ci.wand_hand())
			ci.press(ci.wand_hand())
			t.check(ci.stroke != ink and not ci.stroke.has_meta(&"pinched_once"), "fresh stroke")
	ci.cancel()
	ci.unpress(ci.wand_hand())
	await Kit.close(self, m)


func test_largest_legal_piece_is_spent_once_and_drops_on_the_locked_spot() -> void:
	# Retain the centred and cancelled cases. In the two mirrors he
	# steps towards the caster, so continuing the Bolt's aim also fails.
	for flank: int in [0, 1, -1, 2]:
		var cancel := flank == 2
		var m := await lab_match(BOOK[ID])
		await lane(m, -8.61 if flank == -1 else 8.61, 5.0)
		var f := m.wizard(1).f
		var a := foot_of(f)
		var light := hour_stone(m, a + Vector3(0,0.15,0.92))
		var weight := hour_stone(m, a + Vector3(0,0.15,1.56))
		weight.mass = 8.21
		var far := hour_stone(m, a + Vector3(0,0.15,3.76))
		far.mass = 12.13
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("hoisted")), "the charged hand picked up one piece"):
				var q: Dictionary = c.bundles[0]
				t.check(is_equal_approx(notes.hoisted,8.21) and not stone_live(weight) and stone_live(light) and stone_live(far), "mass beats proximity within reach only")
				t.check(float(notes.scale_hit) > 1.5 and c.used.is_empty(), "a large palm is not a victim grab")
				t.check(is_instance_valid(Knockback.current) and not Knockback.current.gripped(f), "only ballast can be held")
				if cancel:
					pairs_of(m).touch("arcane","bolt",q.pos)
					t.check(c.bundles.is_empty() and notes.has("released") and notes.has("dropped"), "the counter drops the mass immediately")
					await Kit.steps(self,HZ)
					t.check(not notes.has("ballast"), "no late contact after release")
				else:
					var ledger: Dictionary = c._given
					var cap: float = c.budget
					await Kit.steps(self, HZ / 2)
					if flank == 0:
						var centred: Vector3 = c._drop_way(f.torso, f.torso.global_position)
						var cast_way: Vector3 = c.ev.aim_dir.slide(Vector3.UP).normalized()
						t.check(centred.slide(Vector3.UP).normalized().dot(cast_way) > 0.99,
								"exact centre uses the heading of the paid cast")
					var drops := gravity_hits(m, f, ORDER)
					var shoves := []
					var caster_slot := int(c.source.slot)
					Knockback.current.pushed.connect(func(body: Fighter, info: Dictionary) -> void:
						if body == f and notes.get("ballast",0) == f.get_instance_id() and info.get("school","") == "size":
							shoves.append(info.v))
					f.teleport(q.spot - Vector3.RIGHT * float(flank) * 0.38, true)
					t.check(await until(HZ,func(): return notes.has("ballast")), "the falling piece lands on the marked lane")
					if t.check(drops.size() == 1 and shoves.size() == 1, "one falling wound and one accepted size recoil"):
						var drop: HitEvent = drops[0].h
						var recoil: Vector3 = shoves[0]
						var ray := drop.velocity.normalized()
						t.check(drop.caster_id == caster_slot and drop.get_meta(&"mark_motion","") == "size"
								and ray.is_equal_approx(Vector3.DOWN) and drop.momentum() > 0.0 and drop.momentum() <= cap * 0.4 + 0.001,
								"the same hand spent its downward share")
						t.check(recoil.is_finite() and recoil.slide(Vector3.UP).length_squared() > 0.000001,
								"actual size recoil after the vertical wound")
						if flank != 0:
							t.check(recoil.slide(Vector3.UP).normalized().x * flank < -0.8, "outward on either side of the falling load")
					t.check(is_instance_valid(Knockback.current) and not Knockback.current.gripped(f), "the drop is an impact without a TK grip")
					t.check(ledger[f.get_instance_id()] <= cap + 0.01, "grip and fall share one budget")
		await Kit.close(self, m)


func stone_live(p: Variant) -> bool:
	return is_instance_valid(p) and not p.is_queued_for_deletion()


func test_a_caught_water_bolt_cannot_turn_its_next_bounce_into_a_fresh_pool() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.0, 5.0)
	var from := m.wizard(1)
	var to := m.wizard(0)
	var c := await cast_pair(m, BOOK[ID], "imbue", from.f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue"):
		var notes: Dictionary = c.told
		var floor_hits := []
		var water: Variant = pairs_of(m).water_floor
		t.check(water.pools.is_empty(), "dry launch")
		var p := SpellPhysics.bolt({"school":"water", "cast":58610, "size":0, "speed":17.0, "J":4.6,
			"caster":from.f, "from":from.tip(), "to":to.f.torso.global_position})
		if t.check(p != null, "one physical water projectile from the other hand"):
			m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary) -> void:
				if piece == p and hit.get("floor", false):
					floor_hits.append(hit.get("first", false)))
			if t.check(await until(HZ / 2, func(): return notes.get("caught_throw", -1) == p.id), "caught the same moving droplet"):
				t.check(p.contacts >= 1 and p.outcome == "dropped" and notes.has("shed"), "the hand was its first contact")
				t.check(await until(HZ, func(): return not floor_hits.is_empty()), "the spent droplet physically reached the floor")
				t.check(true not in floor_hits and water.pools.is_empty(), "the drop cannot issue a second fresh Bolt")
	await Kit.close(self, m)


func test_ghost_hand_catches_one_swept_throw() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue"):
		var notes: Dictionary = c.told
		var line := f.torso.global_position.direction_to(me.torso.global_position)
		var p := m.court.solid.spawn({"cast":745,"school":"earth","cls":"stone","pos":me.torso.global_position - line * 2.0,
			"vel":line * 15.0,"mass_kg":0.26,"caster":f,"form":"bolt","g":0.0,"can_sever":false,"draw":false})
		if t.check(is_instance_valid(p), "swept stone"):
			t.check(await until(HZ / 2,func(): return notes.get("caught_throw", -1) == p.id), "intercept registered on the actual object")
			t.check(notes.has("shed") and not notes.has("returned") and not p.in_flight() and p.outcome == "dropped" and not p.on_contact.is_valid(), "same object, one use and no simultaneous contact reply")
	await Kit.close(self,m)


func test_a_new_identical_cuirass_is_not_the_fastening_that_was_touched() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.61, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	await Kit.steps(self, 7)
	var c := await small_cast(m, ID, f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "real reversed hand"):
		var shot: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var change := {}
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary) -> void:
			if p != shot or not hit.get("first", false) or hit.get("fighter") != f:
				return
			for q: Dictionary in c._measure_hits.waiting.values():
				if q.f == f and q.fastening.has("ad"):
					change["old"] = q.fastening.ad
					f.set_armor_pieces([])
					f.set_armor_pieces(["lorica"])
					break)
		if t.check(await until(HZ, func(): return notes.has("pressure")), "the ordinary blow arrived"):
			t.check(change.has("old") and int(f.armor_cells(["torso"]).on) > 0, "a new cuirass is still being worn")
			t.check(not notes.has("unbuckled") and not notes.has("hat") and not notes.has("pinched"), "no substitution of a new object or finger")
	await Kit.close(self, m)
