extends "res://tests/pair_robe_kit.gd"
const BATCH := ["bellows"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "necromancy" and c.spec.payload == "air" and c.spec.form == form, "paid " + form)


func _stock(m: DuelMatch, at: Vector3) -> SolidPieces.Piece:
	var b := m.court.solid.spawn({"cls":"bone", "school":"necromancy", "mat":"bone_chunk",
		"heat":0.0, "size_m":0.18, "mass_kg":0.6, "pos":at + UP * 0.12, "vel":Vector3.ZERO})
	b.state = SolidPieces.REST
	b.rest_t = -10.0
	return b


func test_bellows_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.bellows), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "necromancy+air")
	await forms_on_a_man(BATCH)


func test_bellows_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("bellows")


func test_bellows_rival() -> void:
	await from_the_other_seat(BATCH)


func test_bellows_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.bellows)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("gathered") and not marks.has("pressure"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_bellows_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "necromancy+air")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("burst") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


func _born(m: DuelMatch) -> Node:
	await lane(m, 8.0, 5.0)
	var at := foot_of(m.wizard(1).f) - Vector3.RIGHT * 2.45
	var material := _stock(m, at + Vector3.BACK * 0.67)
	var c := await cast_pair(m, BOOK.bellows, "raise", at)
	if not _paid(c, "raise") or not t.check(is_instance_valid(c.walker), "the skeleton has a real body"):
		return null
	t.check(material.state == SolidPieces.GONE and c.told.has("gathered"), "consumed the actual bone once")
	t.check(c.walker.get_parent() == m.court and c.walker.get_meta(&"raised_by") == m.wizard(0).f.get_instance_id(), "registered summon")
	return c


func test_bellows_inhales_punches_and_recoils() -> void:
	var m := await lab_match(BOOK.bellows, {"foe":"still"})
	var c := await _born(m)
	if is_instance_valid(c):
		var w = c.walker
		var f := m.wizard(1).f
		var marks: Dictionary = c.told
		var origin: Vector3 = w.global_position
		if t.check(await until(3 * HZ, func(): return marks.has("inhale")), "the skeleton walked into reach"):
			t.check(not marks.has("punch") and w.global_position.distance_to(origin) > 0.05, "visible windup before any strike")
			var start := f.torso.global_position
			if t.check(await until(HZ, func(): return marks.has("kickback")), "the punch launched its owner"):
				var recoil: Dictionary = marks.kickback
				var d: Vector3 = recoil.axis
				t.check(w.air and d.dot(recoil.v) < 0.0 and float(recoil.J) > 0.0, "opposite recoil on the active body")
				await Kit.steps(self, HZ / 5)
				t.check((w.global_position - recoil.at).dot(d) < -0.16, "physical recoil displacement")
				t.check((f.torso.global_position - start).dot(d) > 0.05, "the rival moved the other way")
				t.check(c.waking == 0.0 and c.punches[f.get_instance_id()] == 1, "no second strike while flying")
				t.check(await until(HZ, func(): return marks.has("landed")), "the feet find the courtyard again")
				t.check(c.left_for(f) >= 0.0 and not c.home.blinded(f) and f.alive, "one budget and no sight penalty")
	await Kit.close(self, m)


func test_bellows_braced_hits_still_count_toward_the_limit() -> void:
	var m := await lab_match(BOOK.bellows, {"foe":"still"})
	var c := await _born(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.14, 2.6, 3.1)
		shape.shape = box
		wall.add_child(shape)
		m.court.add_child(wall)
		wall.global_position = foot_of(f) + Vector3(0.58, 1.3, 0.0)
		var marks: Dictionary = c.told
		var contacts := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
			if who == f and h.get_meta(&"pair", "") == "necromancy+air":
				contacts.append(h))
		if t.check(await until(5 * HZ, func(): return contacts.size() >= 2), "both braced hits landed"):
			t.check(marks.has("braced") and not marks.has("kickback"), "the wall catches the gust")
			await Kit.steps(self, 2 * HZ)
			t.eq(contacts.size(), 2, "taking cover cannot invite a third hit")
			t.check(is_instance_valid(c) and is_instance_valid(c.walker) and c.left_for(f) > 0.1,
				"the limit stopped a live walker with energy to spare")
	await Kit.close(self, m)


func test_bellows_life_stops_a_telegraphed_punch() -> void:
	var m := await lab_match(BOOK.bellows, {"foe":"still"})
	var c := await _born(m)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		if t.check(await until(3 * HZ, func(): return marks.has("inhale")), "committed inhale"):
			c.home.touch("life", "", c.walker.global_position + UP)
			await Kit.steps(self, HZ)
			t.check(marks.has("dust") and not marks.has("punch"), "a dusted walker cannot finish the punch")
	await Kit.close(self, m)


func test_bellows_bare_ground_is_one_puff() -> void:
	var m := await lab_match(BOOK.bellows)
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.bellows, "raise", foot_of(f) - Vector3.RIGHT * 1.52)
	if _paid(c, "raise"):
		var marks: Dictionary = c.told
		t.check(not is_instance_valid(c.walker) and marks.has("bare"), "bare ground cannot buy a skeleton")
		t.check(await until(HZ, func(): return marks.has("puff_only") and marks.has("paid_off")), "the carried point opens into a single weaker blast")
		t.check(not marks.has("gathered") and not marks.has("punch"), "there is no second source of damage")
	await Kit.close(self, m)


func test_bellows_life_catches_a_flying_lance() -> void:
	var m := await duel()
	await lane(m, 10.0, 5.0)
	var c := await cast_pair(m, BOOK.bellows, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "real flight"):
		var p: SolidPieces.Piece = c.thrown.front()
		var marks: Dictionary = c.told
		c.home.touch("life", "", p.pos)
		await Kit.steps(self, HZ)
		t.check(marks.has("dust") and not marks.has("pressure") and not marks.has("spear"), "life dusts the bone without a blast")
	await Kit.close(self, m)


func test_bellows_scatters_live_steam() -> void:
	var m := await duel()
	await lane(m, 9.0, 5.0)
	var mark := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var cloud := await cast_pair(m, BOOK.steam_cloud, "wall", mark)
	if t.check(is_instance_valid(cloud) and cloud.spec.subject == "fire" and cloud.spec.payload == "water"
			and cloud.spec.form == "wall" and cloud.ev.mana_before > cloud.ev.mana_after, "paid steam vents across a lane"):
		var earlier: Dictionary = cloud.told
		t.check(await until(HZ, func(): return m.inputs[0].state() == "idle"), "the wand can start the next drawing")
		var c := await cast_pair(m, BOOK.bellows, "bolt", mark)
		if _paid(c):
			var marks: Dictionary = c.told
			t.check(await until(2 * HZ, func(): return marks.has("spear")), "a real bone spear reached the paving")
			t.check(earlier.has("scattered"), "the blast removed actual steam parcels")
	await Kit.close(self, m)


func _bellows_contacts(m: DuelMatch, f: Fighter) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, result: Dictionary) -> void:
		if body == f and h.get_meta(&"pair","") == "necromancy+air":
			hits.append({"point":h.point,"J":h.momentum(),"way":h.velocity,
				"accepted":is_instance_valid(p) and p.fighter == f and not result.is_empty() and not result.get("blocked",false)}))
	return hits


func test_bellows_knuckles_deliver_one_contact_then_retract() -> void:
	var m := await lab_match(BOOK.bellows,{"foe":"still"})
	var c := await _born(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var hits := _bellows_contacts(m,f)
		var w: Node3D = c.walker
		if t.check(await until(3*HZ,func(): return c.told.has("inhale")),"one real inhalation"):
			var first: Vector3 = w.palm
			var axis: Vector3 = w.face
			var seen := PackedVector3Array()
			var speed := 0.0
			var start := f.torso.global_position
			for tick in HZ * 2 / 3:
				if not is_instance_valid(w):
					break
				var pos: Vector3 = w.palm
				if pos.is_finite():
					seen.append(pos)
				if not hits.is_empty():
					speed = maxf(speed,axis.dot(f.torso.linear_velocity))
				await Kit.steps(self,1)
			if t.check(hits.size() == 1 and c.told.has("kickback"),"one accepted fist contact during recoil"):
				var hit: Dictionary = hits[0]
				var near := INF
				for pos: Vector3 in seen:
					near = minf(near,pos.distance_to(hit.point))
				t.check(first.is_finite() and first.distance_to(hit.point) > 0.3 and near < 0.24,"palm reaches the actual struck limb")
				t.check(hit.accepted and hit.J > 0.0 and hit.way.dot(axis) > 0.0,"forward impact sent to the body")
				t.check(speed > 0.25 and (f.torso.global_position-start).dot(axis) > 0.04,"the body travels forward")
				t.check(c.told.kickback.v.dot(axis) < 0.0 and c.punches.get(f.get_instance_id(),0) == 1,"opposite recoil without a duplicate punch")
				t.check(absf(float(c._given[f.get_instance_id()]) - float(hit.J)) < 0.01,"one impulse in the body ledger")
	await Kit.close(self,m)


func test_bellows_sidestep_or_last_second_cover_beats_the_same_line() -> void:
	for dodge in [true,false]:
		var m := await lab_match(BOOK.bellows,{"foe":"still"})
		var c := await _born(m)
		if is_instance_valid(c):
			var f := m.wizard(1).f
			var w: Node3D = c.walker
			var hits := _bellows_contacts(m,f)
			if t.check(await until(3*HZ,func(): return c.told.has("inhale")),"committed to the original target"):
				var axis: Vector3 = w.face
				var side := axis.cross(UP)
				await Kit.steps(self,HZ / 9)
				if dodge:
					# Move away from the leading shoulder but stay within the old cone.
					var dir := (axis * 0.76 - side * 0.65).normalized()
					f.teleport(w.global_position + dir * 1.61,true)
				else:
					var wall := StaticBody3D.new()
					wall.collision_layer = VoxelPart.LAYER_WORLD
					var shape := CollisionShape3D.new()
					var box := BoxShape3D.new()
					box.size = Vector3(2.6,2.8,0.09)
					shape.shape = box
					wall.add_child(shape)
					m.court.add_child(wall)
					wall.global_position = w.global_position + axis * 0.93 + UP * 1.4
					wall.look_at(wall.global_position + axis,UP)
				await Kit.steps(self,HZ / 2)
				var offset := (f.torso.global_position - w.global_position).slide(UP)
				t.check(offset.normalized().dot(axis) > 0.62 and offset.length() < float(c.cfg.reach_m) + float(c.cfg.reach_skin_m),"still inside the original broad attack")
				t.check(w.clear_to(f.torso.global_position) == dodge,"only the covered trial blocks visibility")
				t.check(c.told.has("miss") and not c.told.has("kickback") and hits.is_empty(),"a miss causes no recoil or injury")
				t.check(c.punches.is_empty() and c._given.is_empty(),"no budget spent on empty air")
		await Kit.close(self,m)


func test_bellows_earth_interrupts_an_already_moving_hand() -> void:
	var m := await lab_match(BOOK.bellows,{"foe":"still"})
	var c := await _born(m)
	if is_instance_valid(c):
		var w: Node3D = c.walker
		var f := m.wizard(1).f
		var hits := _bellows_contacts(m,f)
		if t.check(await until(3*HZ,func(): return c.told.has("inhale")),"inhale before intervention"):
			var first: Vector3 = w.palm
			if t.check(await until(HZ,func(): return w.palm.is_finite() and w.palm.distance_to(first) > 0.13),"real extension before impact"):
				c.home.touch("earth","bolt",w.global_position + UP)
				await Kit.steps(self,HZ / 2)
				t.check(c.told.has("stopped") and not w.palm.is_finite(),"the earth counter retracts the hand")
				t.check(hits.is_empty() and c._given.is_empty() and not c.told.has("punch"),"no delayed contact after interruption")
	await Kit.close(self,m)
