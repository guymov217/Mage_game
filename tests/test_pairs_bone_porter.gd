extends "res://tests/measure_kit.gd"
const ID := "bone_porter"
const ORDER := "necromancy+size"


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
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)



func _cold_stock(m: DuelMatch, at: Vector3) -> SolidPieces.Piece:
	var p := m.court.solid.spawn({"mat":"bone_chunk","school":"necromancy","cls":"bone","form":"bolt",
		"size_m":0.19,"mass_kg":0.45,"pos":at + UP * 0.11,"vel":Vector3.ZERO,"clash":false})
	p.state = SolidPieces.REST
	p.ground = true
	return p


func test_without_spare_bones_the_hit_does_not_invent_a_summon() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.51,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func(): return notes.has("pressure")), "the bare shot still has paid recoil"):
			t.check(notes.has("bare") and not notes.has("rose"), "the spear is not a new corpse")
	await Kit.close(self,m)



func test_carried_rival_moves_and_a_real_projectile_frees_him() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.18,5.0)
	var f := m.wizard(1).f
	var supply := _cold_stock(m,foot_of(f) + Vector3.BACK * 1.09)
	var mass := Knockback.body_mass(f)
	var c := await small_cast(m,ID,f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func(): return notes.has("bound")), "one claimed carrying skeleton"):
			var w: Node3D = c.frames[0].w
			var start := f.torso.global_position
			var way := start.direction_to(m.wizard(0).f.torso.global_position).slide(UP).normalized()
			t.check(c.reverse and float(notes.measured) < 1.0 and c.controls == 1 and supply.state == SolidPieces.GONE, "a reversed paid bolt spends one bone and one control")
			if t.check(await until(HZ,func(): return notes.has("carried") and (f.torso.global_position - start).dot(way) > 0.16), "the passenger actually travels with the walker"):
				var face: Vector3 = w.face
				var shot := m.court.solid.spawn({"cast":669,"school":"earth","cls":"stone","form":"bolt","caster":f,
					"pos":w.global_position + UP * 1.47 + face * 0.91,"vel":-face * 19.0,"g":0.0,"mass_kg":0.72,"clash":false,"draw":false})
				t.check(is_instance_valid(shot) and await until(HZ / 3,func(): return notes.has("staggered")), "the stagger lands on the skull")
				t.check(notes.has("free") and not f.has_meta(&"measure_owner") and is_equal_approx(Knockback.body_mass(f),mass), "no leftover mass or frozen player")
	await Kit.close(self,m)


func test_rune_passenger_returns_the_whole_arm_lease() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.51,5.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var arm: VoxelPart = f.by_name.forearmR
	var before := arm.mass
	f.teleport(foot + Vector3.FORWARD * 4.4,true)
	var c := await cast_pair(m,BOOK[ID],"rune",foot)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		if t.check(is_instance_valid(c) and c.struck.is_empty() and not c.trap.is_empty(),"rune waits for a step"):
			f.teleport(foot,true)
			if t.check(await until(HZ,func(): return notes.has("measured")), "a real step triggers the porter"):
				t.check(arm.mass > before and arm.get_meta(&"measure_limb_owner",0) == c.get_instance_id(),"the passenger includes the unstruck forearm")
				pairs_of(m).touch("life","bolt",f.torso.global_position)
				t.check(notes.has("free") and is_equal_approx(arm.mass,before) and not arm.has_meta(&"measure_limb_owner") and not arm.has_meta(&"measure_bulk"),"counter restores exactly this arm")
	await Kit.close(self,m)


func test_ordinary_spear_braces_a_large_foe_instead_of_carrying() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.2,5.0)
	var f := m.wizard(1).f
	_cold_stock(m,foot_of(f) + Vector3.BACK * 1.12)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func(): return notes.has("bound")), "the porter braces the enlarged rival"):
			var w: Node3D = c.frames[0].w
			await Kit.steps(self,HZ / 3)
			if t.check(is_instance_valid(w), "hold remains until a counter"):
				t.check(float(notes.measured) > 1.0 and not notes.has("carried") and f.slow_timer > 0.0, "a stationary grapple with mass")
				pairs_of(m).touch("life","bolt",w.global_position + UP)
				t.check(notes.has("free") and not f.has_meta(&"measure_owner"), "Life dusts the porter")
	await Kit.close(self,m)


func _walking_porter(m: DuelMatch) -> Node:
	await lane(m,7.51,5.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var stock := _cold_stock(m,foot + Vector3.BACK * 0.79)
	var c := await cast_pair(m,BOOK[ID],"raise",foot)
	if not windy_paid(c,ID,"raise"):
		return null
	if not t.check(await until(HZ,func(): return is_instance_valid(c) and c.frames.size() == 1),"Raise made one real walker"):
		return null
	var e: Dictionary = c.frames[0]
	if not t.check(stock.state == SolidPieces.GONE and e.mode == "walk" and e.wind == 0.0 and c._given.is_empty(),"stock spent without an opening pulse"):
		return null
	var w: Node3D = e.w
	# Choose an unobstructed lane relative to the actual accepted spawn.
	f.teleport(w.global_position + Vector3.RIGHT * 1.29,true)
	if not t.check(await until(HZ,func(): return float(e.wind) > 0.0),"the raised porter commits to a swing"):
		return null
	if not t.check(e.target == f and w.palm.is_finite() and c._given.is_empty() and not c.told.has("bound"),"intent alone cannot deliver a hit or a grab"):
		return null
	return c


func _porter_hits(m: DuelMatch, f: Fighter) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, result: Dictionary) -> void:
		if body == f and h.caster_id == m.wizard(0).f.slot and h.get_meta(&"pair","") == ORDER:
			hits.append({"at":h.point,"J":h.momentum(),"velocity":h.velocity,
				"accepted":is_instance_valid(part) and part.fighter == f and not result.is_empty() and not result.get("blocked",false)}))
	return hits


func test_walking_porter_transfers_one_impulse_before_bracing() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	var f := m.wizard(1).f
	var mass := Knockback.body_mass(f)
	var hits := _porter_hits(m,f)
	var c := await _walking_porter(m)
	if is_instance_valid(c):
		var w: Node3D = c.frames[0].w
		var notes: Dictionary = c.told
		var paid: Dictionary = c._given
		var axis: Vector3 = w.face
		var first: Vector3 = w.palm
		var palms := PackedVector3Array()
		var peak := 0.0
		var baseline := f.torso.linear_velocity.dot(axis)
		var cap: float = c.budget
		for tick in HZ / 2:
			if is_instance_valid(w) and w.palm.is_finite():
				palms.append(w.palm)
			if not hits.is_empty():
				peak = maxf(peak,f.torso.linear_velocity.dot(axis) - baseline)
			await Kit.steps(self,1)
		var id := f.get_instance_id()
		if t.check(hits.size() == 1 and notes.get("pressure") == id and notes.get("bound") == id,"one accepted body hit and one hold"):
			var hit: Dictionary = hits[0]
			var nearest := INF
			for point: Vector3 in palms:
				nearest = minf(nearest,point.distance_to(hit.at))
			t.check(first.distance_to(hit.at) > 0.28 and nearest < 0.28,"the moving hand reached the struck part")
			t.check(hit.accepted and hit.J > 0.0 and hit.velocity.dot(axis) > 0.0 and peak > 0.18,"the actual limb and torso received forward momentum")
			t.check(absf(float(paid.get(id,0.0)) - float(hit.J)) < 0.01 and hit.J <= cap + 0.01,"the one hit accounts for the whole debit")
			t.check(float(notes.get("measured",0.0)) > 1.0 and Knockback.body_mass(f) > mass and f.has_meta(&"measure_owner"),"the same victim gained physical mass")
			pairs_of(m).touch("life","bolt",f.torso.global_position)
			await Kit.steps(self,4)
			t.check(hits.size() == 1 and notes.has("free") and not f.has_meta(&"measure_owner") and is_equal_approx(Knockback.body_mass(f),mass),"release restores mass without a second blow")
			print("PORTER PALM J ",hit.J," speed gain ",peak," gap ",nearest)
	await Kit.close(self,m)


func test_walking_porter_cannot_grab_across_a_sidestep_or_late_cover() -> void:
	for evade in [true,false]:
		var m := await lab_match(BOOK[ID],{"foe":"still"})
		var f := m.wizard(1).f
		var mass := Knockback.body_mass(f)
		var hits := _porter_hits(m,f)
		var c := await _walking_porter(m)
		if is_instance_valid(c):
			var e: Dictionary = c.frames[0]
			var w: Node3D = e.w
			var axis: Vector3 = w.face
			var notes: Dictionary = c.told
			# Both responses start after commitment and before the moving hitbox.
			await Kit.steps(self,roundi(float(c.cfg.telegraph_s) * HZ * 0.2))
			if evade:
				var side := axis.cross(UP)
				var dodge := (axis * 0.32 - side * 0.95).normalized()
				f.teleport(w.global_position + dodge * 1.23,true)
			else:
				var wall := StaticBody3D.new()
				wall.collision_layer = VoxelPart.LAYER_WORLD
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(2.4,2.6,0.07)
				shape.shape = box
				wall.add_child(shape)
				m.court.add_child(wall)
				wall.global_position = w.global_position + axis * 0.59 + UP * 1.3
				wall.look_at(wall.global_position + axis,UP)
			if t.check(await until(HZ / 2,func(): return notes.has("miss")),"the first committed strike missed"):
				await Kit.steps(self,5)
				t.check(c.flat_gap(f,w.global_position) < float(c.cfg.swing_m) + 0.19,"the old distance test alone would still permit a grab")
				t.check(w.clear_to(f.torso.global_position) == evade,"the sidestep has clear sight and the cover blocks it")
				t.check(e.mode == "walk" and hits.is_empty() and c._given.is_empty() and c._receipts.waiting.is_empty(),"no physical contact, queued injury or debit")
				t.check(not notes.has("pressure") and not notes.has("measured") and not notes.has("bound") and c.controls == 0,"no delayed grab or control")
				t.check(not f.has_meta(&"measure_owner") and is_equal_approx(Knockback.body_mass(f),mass),"a missed hand cannot resize the foe")
		await Kit.close(self,m)
