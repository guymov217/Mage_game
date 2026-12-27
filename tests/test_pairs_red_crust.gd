extends "res://tests/pair_contact_kit.gd"
const BATCH := ["red_crust"]


func _paid(c: Node, form: String) -> bool:
	if not t.check(is_instance_valid(c) and c.ev.stroke != null and c.home.room.spent(c.ev)
			and c.spec.form == form and c.spec.subject == "blood" and c.spec.payload == "ice", "paid red_crust " + form):
		return false
	var ex := Grammar.extras(c.spec)
	var price := Tuning.f("blood.debt_rate")
	for factor: Variant in ex.cost_parts.values():
		price *= float(factor)
	return t.check(ex.paid_in_blood and c.ev.blood_debt > 0.0 and is_equal_approx(c.ev.blood_debt, price)
		and is_equal_approx(c.ev.blood_debt, c.spec.blood_debt) and is_equal_approx(c.ev.mana_before, c.ev.mana_after)
		and is_equal_approx(c.ev.wound_bleed, price * Tuning.f("blood.debt_bleed_per_mana")), "one normal Blood price through the caster")


func test_red_crust_every_form_in_a_duel() -> void:
	t.eq(Pairs.forms_of(BOOK.red_crust), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blood+ice in order")
	await forms_on_a_man(BATCH)


func test_red_crust_every_form_on_a_moving_toad() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("red_crust")


func test_red_crust_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.red_crust)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("crust") and not marks.has("paid_off"), "Ward intercepts the whole cast")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_red_crust_bot_reads_the_visible_lane() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "wide book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "first look has a delay")
		var seen: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(seen.has("drawing") and seen.has("ward"), "real opponent visible"):
			var axis := ((seen.pos as Vector3) - (me.pos as Vector3)).normalized()
			seen.merge({"vel": axis * 4.0, "pos": me.pos + axis * 9.0, "airborne": false,
				"ward": false, "open_cut": true, "down": false, "drawing": false}, true)
			t.eq(_choice(m, me, seen), "bolt", "allow for the flight to a running target")
			seen.vel = Vector3.ZERO
			seen.drawing = true
			seen.pos = me.pos + axis * 5.0
			t.eq(_choice(m, me, seen), "wall", "intercept a nearby pen")
			seen.pos = me.pos + axis * 2.3
			seen.vel = axis * 4.0
			t.eq(_choice(m, me, seen), "burst", "use the short fan in reach")
			seen.ward = true
			t.eq(_choice(m, me, seen), "", "respect a raised Ward")
			seen.ward = false
			seen.airborne = true
			t.eq(_choice(m, me, seen), "", "wait for the landing")
			seen.airborne = false
			var arm: VoxelPart = m.wizard(1).f.arm[CastBody.side_of(m.inputs[1].wand_hand())].fore
			arm.artery = 0.2
			for form: String in ["bolt", "burst", "wall"]:
				t.eq(_choice(m, me, seen, [form]), "", form + " protects a bleeding wand arm")
			arm.artery = 0.0
			m.wizard(1).f.blood = 2.0
			t.eq(_choice(m, me, seen), "", "reserve life when wounded")
	await Kit.close(self, m)


func _choice(m: DuelMatch, me: Dictionary, seen: Dictionary, forms := []) -> String:
	for row: Dictionary in m.bot._pairs.reasons(me, seen, forms):
		if row.pair == "blood+ice":
			t.check(not row.get("instant", false), "travelled dart")
			return row.form
	return ""


func test_red_crust_only_a_landing_opens_a_second_cut() -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var f := m.wizard(1).f
	var original := float(f.mods.get("accel", 1.0))
	var contacts := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, _r: Dictionary) -> void:
		if body == f and h.get_meta(&"pair", "") == "blood+ice":
			contacts.append({"h":h, "part":p, "down": f.state == "down"}))
	var c := await cast_pair(m, BOOK.red_crust, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("slips")), "the target stepped on real ice"):
			var layer: RefCounted = c.ice
			var k := f.get_instance_id()
			t.check(layer.riders.has(k) and float(f.mods.accel) < original and not RuneTrap.claim_control(f, 0.1), "shared immunity and reduced traction")
			await Kit.steps(self, HZ / 4)
			if t.check(contacts.size() == 1 and f.state == "stand", "standing causes no follow-up"):
				t.check(contacts[0].h.wet > 0.0 and not contacts[0].h.can_sever and contacts[0].part.frozen_until <= VoxelPart.clock(), "wet impact without a joint freeze")
				f.slip(1.35)
				for p: VoxelPart in f.parts:
					if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
						p.apply_central_impulse((Vector3.DOWN * 1.7 + Vector3.BACK * 0.31) * p.mass)
				if t.check(await until(2 * HZ, func(): return contacts.size() >= 2), "a real downed part touched the floor"):
					var h: HitEvent = contacts[1].h
					t.check(contacts[1].down and contacts[1].part == marks.get("landed_cut") and h.has_meta(&"crust_fall"), "same part at touchdown")
					var cap := float(c.budget) * Tuning.f("combo.blood_ice.fall_cut") * Tuning.f("combo.payload_share") / Tuning.f("blood.power")
					t.check(not h.can_sever and h.has_meta(&"bone_safe") and h.momentum() <= cap + 0.001, "only a shallow landing cut, no Blood premium on the ice")
					t.check(c.ice.has(h.point) and c.left_for(f) >= 0.0, "the actual cell and one per-body budget")
				await Kit.steps(self, HZ)
				t.check(contacts.size() == 2 and int(c.ice.entered.get(k, 0)) == 1, "no repeated damage or fresh control")
				t.check(is_equal_approx(float(f.mods.accel), original) and not f.has_meta(&"pair_ice"), "normal traction returns")
	await Kit.close(self, m)


func test_red_crust_fire_clears_active_ice_including_the_spreading_edge() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var grip := float(f.mods.get("accel", 1.0))
	var c := await cast_pair(m, BOOK.red_crust, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("slips")), "the landed needle laid a real slick"):
			var floor_: RefCounted = c.ice
			var at: Vector3 = marks.crust
			pairs_of(m).touch("fire", "burn", at)
			await Kit.steps(self, HZ / 3)
			t.check(marks.has("thawed") and not floor_.has(at), "the spread cannot grow back through the melted centre")
			if is_instance_valid(c):
				c.retire()
			await Kit.steps(self, 2)
			t.check(not f.has_meta(&"pair_ice") and is_equal_approx(float(f.mods.accel), grip), "retiring the zone leaves no traction modifier")
	await Kit.close(self, m)


func test_red_crust_immunity_does_not_erase_the_casting_price() -> void:
	var m := await duel()
	await lane(m, 6.2, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.red_crust, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var p: VoxelPart = c.casting_arm()
		var before := me.blood
		var marks: Dictionary = c.told
		t.check(RuneTrap.claim_control(f, 2.2), "a prior control owns immunity")
		if t.check(await until(HZ, func(): return marks.has("crust")), "the paid ice remains real"):
			await Kit.steps(self, HZ / 3)
			t.check(marks.has("pierced") and not marks.has("slips") and not f.has_meta(&"pair_ice"), "the first impact respects immunity from another hold")
			pairs_of(m).touch("life", "", p.global_position)
			t.check(marks.has("price_sealed") and me.blood <= before and c.ev.open_cut == 0.0, "Life closes the caster's wound without paying blood back")
	await Kit.close(self, m)


func test_red_crust_a_ribbon_ends_at_the_first_body() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.red_crust, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var pool: ManaPool = m.casters[0].pool
		var first := pool.blood_debt_total
		await Kit.steps(self, HZ / 3)
		if t.check(c.told.has("pierced") and c.ice != null and pool.blood_debt_total > first, "a held jet keeps paying"):
			var a: Vector3 = c.ev.tip.slide(UP)
			var b := foot_of(f)
			var clear := true
			for key: Vector2i in c.ice.cells:
				var cell: Vector3 = c.ice.place(key)
				if (cell - b).dot(a.direction_to(b)) > 2.1:
					clear = false
			t.check(clear and c.ice.has(a.lerp(b, 0.5)), "continuous trail with no spray behind the body")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_red_crust_broken_bay_leaves_real_space() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var aim := foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.3
	var c := await cast_pair(m, BOOK.red_crust, "wall", aim)
	if _paid(c, "wall"):
		await Kit.steps(self, HZ)
		if t.check(c.posts.size() >= 3, "the row has room to stand"):
			var post: Dictionary = c.posts[c.posts.size() >> 1]
			var centre: Vector3 = post.at + UP * 0.78
			var axis: Vector3 = c.flat_aim()
			t.check(is_instance_valid(post.body) and not c.sees(centre - axis, centre + axis), "a real solid bay blocks the lane")
			pairs_of(m).touch("fire", "burn", centre)
			await Kit.steps(self, 3)
			t.check(not is_instance_valid(post.body) and c.sees(centre - axis, centre + axis), "the melted gap is physically open")
	await Kit.close(self, m)


func test_red_crust_only_the_grabbing_hand_meets_the_plate() -> void:
	var m := await lab_match(BOOK.red_crust, {"foe": "still"})
	await lane(m, 5.2, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.red_crust, "imbue", f.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		var marks: Dictionary = c.told
		f.teleport(foot_of(me) + Vector3.RIGHT * 0.94, true)
		var social := Social.new(m.court)
		var joint := social.hand_joint(f, "R", me.torso)
		f.holding = {"target": {"f": me}, "side": "R", "part": me.torso, "limb": null, "joint": joint, "extra": null}
		me.grabbed_by = f
		if t.check(await until(HZ / 4, func(): return marks.has("grab_cut")), "the grip actually made contact"):
			t.check(c.coat <= 0.0 and marks.grab_cut == f.arm.R.fore and not marks.has("crust"), "one edge on the holding hand only")
		social.let_go(f)
	await Kit.close(self, m)


func test_red_crust_no_fall_or_unrelated_creature_can_take_the_return() -> void:
	await story_contact("red_crust")
	await story_contact("red_crust", true)
	await story_contact("red_crust", false, "shed", true)


func contact_effect(_id: String, marks: Dictionary, _cast: Node) -> void:
	t.check(marks.has("grab_cut") and not marks.has("crust"), "one close creature met the plate")
