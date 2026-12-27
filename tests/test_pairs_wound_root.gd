extends "res://tests/pair_contact_kit.gd"
const BATCH := ["wound_root"]


func _paid(c: Node, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
		and c.spec.form == form and c.spec.subject == "blades" and c.spec.payload == "life", "paid wound_root " + form)


func test_wound_root_all_forms_on_a_rival() -> void:
	t.eq(Pairs.forms_of(BOOK.wound_root), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades+life in order")
	await forms_on_a_man(BATCH)


func test_wound_root_all_forms_in_the_toad_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("wound_root")


func test_wound_root_from_the_rival_and_against_a_ward() -> void:
	await from_the_other_seat(BATCH)
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.wound_root)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("rooted") and not marks.has("paid_off"), "the Ward catches the flying body before it can bind")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_wound_root_bot_uses_a_visible_grounded_target() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "wide book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var eyes := BotEyes.new(0.0)
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "first look has a delay")
		var seen: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(seen.has("drawing") and seen.has("ward"), "real opponent visible"):
			var axis := ((seen.pos as Vector3) - (me.pos as Vector3)).normalized()
			seen.merge({"vel": axis * 4.0, "pos": me.pos + axis * 9.0, "airborne": false,
				"ward": false, "down": false, "drawing": false}, true)
			t.eq(_reason(m, me, seen), "bolt", "lead a moving rival at range")
			seen.vel = Vector3.ZERO
			seen.drawing = true
			t.eq(_reason(m, me, seen), "", "a distant drawing is outside the short tactic")
			seen.pos = me.pos + axis * 5.0
			t.eq(_reason(m, me, seen), "beam", "intercept a nearby pen")
			seen.pos = me.pos + axis * 2.3
			seen.vel = axis * 4.0
			t.eq(_reason(m, me, seen), "nova", "respond to the closest threat first")
			seen.ward = true
			t.eq(_reason(m, me, seen), "", "keep the charge against a Ward")
			seen.ward = false
			seen.airborne = true
			t.eq(_reason(m, me, seen), "", "wait for landing")
	await Kit.close(self, m)


func _reason(m: DuelMatch, me: Dictionary, seen: Dictionary) -> String:
	for row: Dictionary in m.bot._pairs.reasons(me, seen):
		if row.pair == "blades+life":
			t.check(not row.get("instant", false), "flight time matters")
			return row.form
	return ""


func test_root_tear_revisits_one_real_cut_at_the_next_depth() -> void:
	var m := await duel()
	await lane(m, 5.7, 5.0)
	var f := m.wizard(1).f
	var impacts := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary) -> void:
		if body == f and h.get_meta(&"pair", "") == "blades+life":
			impacts.append({"h": h, "p": p, "dmg": res.has("dmg"), "at": p.to_local(h.point).clamp(-p.half_ext, p.half_ext)}))
	var c := await cast_pair(m, BOOK.wound_root, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		var size: int = c.spec.size_class
		var booked: Dictionary = c._given
		var max_j: float = c.budget
		var ledger: Dictionary = c.knots
		if t.check(await until(HZ, func(): return marks.has("rooted")), "seed enters a cut"):
			var q: Dictionary = ledger[f.get_instance_id()]
			var s: Dictionary = q.threads[0]
			t.check(impacts.size() == 1 and impacts[0].dmg and s.p == impacts[0].p and s.a.distance_to(impacts[0].at) < 0.012, "root leaves the struck part at the cut")
			t.check(s.base.y < s.p.global_position.y and not RuneTrap.claim_control(f, 0.1), "a grounded anchor with one immunity")
			await Kit.steps(self, HZ / 5)
			t.check(not marks.has("reopened"), "the cast cannot tear its own wound by recoil")
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
					p.apply_central_impulse(Vector3.FORWARD * p.mass * 6.9)
			if t.check(await until(HZ, func(): return impacts.size() >= 2), "a strong pull tears the root loose"):
				var h: HitEvent = impacts[1].h
				var next_depth := float(Tuning.value("lab.wound_root").depth[mini(size + 1, 2)])
				t.check(ledger.is_empty() and marks.has("torn") and h.has_meta(&"root_tear"), "tear consumes the tether")
				t.check(h.has_meta(&"bone_safe") and not h.can_sever and is_equal_approx(h.get_meta(&"depth_k"), next_depth), "next depth, no finisher")
				t.check(impacts[1].p == s.p and s.a.distance_to(impacts[1].at) < 0.018, "same place after the limb moved")
				await Kit.steps(self, HZ / 3)
				t.check(impacts.size() == 2 and float(booked[f.get_instance_id()]) <= max_j + 0.001, "one wound, one tear, one budget")
	await Kit.close(self, m)


func test_healing_hits_the_cut_while_fire_can_hit_the_strand() -> void:
	for heal: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.wound_root, "bolt", f.torso.global_position)
		if _paid(c, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("rooted")), "a live root"):
				var s: Dictionary = c.knots[f.get_instance_id()].threads[0]
				var cut: Vector3 = s.p.to_global(s.a)
				var at: Vector3 = cut if heal else cut.lerp(s.base, 0.7)
				pairs_of(m).touch("life" if heal else "fire", "", at + UP * 3.0)
				t.check(c.knots.size() == 1 and not c.free_life_bond(m.wizard(0).f), "a miss and a different body free nothing")
				pairs_of(m).touch("life" if heal else "fire", "", at)
				t.check(c.knots.is_empty() and marks.has("healed" if heal else "burned"), "the right end came free")
				await Kit.steps(self, HZ)
				t.check(not marks.has("reopened"), "no cost for freeing the root cleanly")
		await Kit.close(self, m)


func test_wound_root_one_claim_even_on_a_held_saw() -> void:
	var m := await duel()
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.wound_root, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ / 2, func(): return marks.has("rooted")), "the saw sows a thread"):
			t.check(c.free_life_bond(f) and not c.free_life_bond(f), "the same tether releases once")
			await Kit.steps(self, HZ / 4)
			t.check(c.knots.is_empty() and not marks.has("reopened") and not RuneTrap.claim_control(f, 0.1), "no fresh lock or cancelled immunity")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_wound_root_blunt_and_slip_the_incoming_blade() -> void:
	for earth: bool in [true, false]:
		var m := await duel()
		await lane(m, 8.1, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.wound_root, "bolt", f.torso.global_position)
		if _paid(c, "bolt") and t.check(not c.thrown.is_empty(), "real swept crescent"):
			var p: SolidPieces.Piece = c.thrown[0]
			var marks: Dictionary = c.told
			if earth:
				var velocity := p.vel
				pairs_of(m).touch("earth", "", p.pos)
				t.check(marks.has("blunted") and velocity.angle_to(p.vel) > 0.3 and velocity.length() > p.vel.length(), "earth deflects and dulls the edge")
			else:
				await until(HZ, func(): return p.pos.distance_to(f.torso.global_position) < 2.2)
				t.check(DuelDodge.of_fighter(f).dodge(Vector3.FORWARD), "a real dash before contact")
			await Kit.steps(self, HZ)
			t.check(not marks.has("rooted") and not marks.has("reopened"), "nothing caught in the wake")
		await Kit.close(self, m)


func test_wound_root_returns_to_the_holder_and_follows_the_sleeve() -> void:
	var m := await lab_match(BOOK.wound_root, {"foe": "still"})
	await lane(m, 5.6, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.wound_root, "imbue", f.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		var marks: Dictionary = c.told
		var sleeve: VoxelPart = me.by_name.forearmL
		f.teleport(foot_of(me) + Vector3.RIGHT * 0.96, true)
		var social := Social.new(m.court)
		var joint := social.hand_joint(f, "R", sleeve)
		f.holding = {"target": {"f": me}, "side": "R", "part": sleeve, "limb": null, "joint": joint, "extra": null}
		me.grabbed_by = f
		if t.check(await until(HZ / 3, func(): return marks.has("rooted")), "the actual grab planted a root"):
			var s: Dictionary = c.knots[f.get_instance_id()].threads[0]
			t.check(c.coat <= 0.0 and s.p == f.arm.R.fore and s.sleeve == sleeve and c.end_of(s) == sleeve.global_position, "binding runs from the holding arm to its moving sleeve")
		social.let_go(f)
	await Kit.close(self, m)


func test_wound_root_director_contact_and_no_bystander() -> void:
	await story_contact("wound_root", false, "burst_coat")
	await story_contact("wound_root", true, "burst_coat")
	await story_contact("wound_root", false, "burst_coat", true)


func contact_effect(_id: String, marks: Dictionary, _cast: Node) -> void:
	t.check(marks.has("caught") and marks.has("cut"), "only the attacking toad met the returning edge")


## Facing the caster after a hit, retreat adds to the recoil while a
## sidestep takes up less slack. Use the regular move axis and slow.
func test_wound_root_retreat_versus_sidestepping() -> void:
	for retreat: bool in [true, false]:
		var m := await duel()
		await lane(m, 5.7, 5.0)
		var f := m.wizard(1).f
		var ci: CasterInput = m.inputs[1]
		var hits := []
		m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, res: Dictionary) -> void:
			if body == f and h.get_meta(&"pair", "") == "blades+life" and res.has("dmg"):
				hits.append({"p":part, "second":h.has_meta(&"root_tear")}))
		var c := await cast_pair(m, BOOK.wound_root, "bolt", f.torso.global_position)
		if _paid(c, "bolt"):
			var marks: Dictionary = c.told
			var ledger: Dictionary = c.knots
			if t.check(await until(HZ, func(): return marks.has("rooted")), "caught a grounded rival"):
				await Kit.steps(self, HZ / 4)
				var start := f.torso.global_position
				var axis := -ci.cam.flat_forward() if retreat else ci.cam.flat_right()
				ci.move_axis = Vector2.UP if retreat else Vector2.RIGHT
				var free := await until(2 * HZ, func(): return ledger.is_empty())
				ci.move_axis = Vector2.ZERO
				var step := (f.torso.global_position - start).dot(axis)
				await Kit.steps(self, HZ / 5)
				t.check(free and step > 0.25, "the rival moved %.2f m by the release, %s" % [step, marks.keys()])
				if retreat:
					if t.check(hits.size() == 2 and marks.has("torn"), "pulling away tears the root"):
						t.check(hits[1].second and hits[1].p == hits[0].p, "same limb, same root")
				else:
					t.check(hits.size() == 1 and marks.has("slipped"), "a sideways step let this line expire")
		await Kit.close(self, m)
