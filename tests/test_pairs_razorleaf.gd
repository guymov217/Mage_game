extends "res://tests/pair_contact_kit.gd"
const BATCH := ["razorleaf"]


func _paid(c: Node, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
		and c.spec.form == form and c.spec.subject == "life" and c.spec.payload == "blades", "paid razorleaf " + form)


func test_razorleaf_all_forms_on_a_rival() -> void:
	t.eq(Pairs.forms_of(BOOK.razorleaf), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "life+blades in order")
	await forms_on_a_man(BATCH)


func test_razorleaf_all_forms_in_the_toad_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("razorleaf")


func _check_seed_on_the_far_side() -> void:
	# The seed can push the robe without opening it. Record only the
	# paid tooth events for this spell, not impacts with the floor.
	var m := await duel()
	await lane(m, 7.0)
	var victim := m.wizard(0).f
	var whole := _voxels(victim)
	var teeth := []
	m.court.hits.landed.connect(func(hit: HitEvent, who: Fighter, part: VoxelPart, res: Dictionary):
		if who != victim or hit.caster_id != 1 or not hit.has_meta(&"leaf_tooth"):
			return
		var cloth: Dictionary = res.get("cloth", {})
		teeth.append([part.part_name, cloth.get("opened", 0), cloth.get("ops", []),
			res.get("cloth_only", false), res.get("stopped", false), res.get("chip", {}).get("took", 0)])
		t.check(not hit.can_sever and hit.has_meta(&"bone_safe"), "a tooth cannot sever or break bone"))
	var c := await rival_casts(m, BOOK.razorleaf)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		var lost := whole - _voxels(victim)
		print("   razorleaf on the far side ", teeth, " cells ", lost)
		t.check(marks.has("sawn") and not teeth.is_empty(), "at least one tooth reached the struck part")
		t.check(lost > 0 and victim.alive, "the far-side hit leaves a real, survivable wound")
	await Kit.close(self, m)


func test_razorleaf_from_the_rival_and_against_a_ward() -> void:
	await _check_seed_on_the_far_side()
	await from_the_other_seat(BATCH)
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.razorleaf)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("coil") and not marks.has("paid_off"), "the Ward catches the flying body before it can bind")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
	await _rival_tooth()


func _rival_tooth() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var victim := m.wizard(0).f
	var whole := _voxels(victim)
	var shots := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
		if f == victim and h.get_meta(&"pair", "") == "life+blades":
			shots.append({"h":h, "p":p, "at":p.to_local(result.contact_point), "lost":whole - _voxels(f)}))
	var book: Array = m.casters[1].symbols
	var c := await rival_casts(m, BOOK.razorleaf)
	m.casters[1].symbols = book
	if _paid(c, "bolt") and t.check(await until(2 * HZ, func(): return shots.size() >= 2), "seed and first tooth reach the rival"):
		var p: VoxelPart = shots[0].p
		var h: HitEvent = shots[1].h
		var at: Vector3 = shots[1].at
		var away := Vector3.RIGHT * (p.half_ext.x + float(c.cfg.edge_m))
		var nominal := lerpf(float(c.cfg.min_depth), float(c.cfg.max_depth), 0.5)
		t.check(shots[0].h.has_meta(&"leaf_pod") and h.has_meta(&"leaf_tooth") and p == shots[1].p
			and at.distance_to(shots[0].at) < 0.001, "first tooth follows the pod at the original limb contact")
		t.check(shots[1].lost > shots[0].lost and not h.can_sever and h.has_meta(&"bone_safe"),
			"the first tooth opens the sleeve and takes surface matter")
		t.check(is_equal_approx(c._tooth_depth(p, away, Vector3.LEFT, 0.5, true), nominal),
			"a distant tooth cannot gain bite from another point on the limb")
		t.check(is_equal_approx(c._tooth_depth(p, at, Vector3.LEFT, 0.5, false), nominal),
			"later passes keep the normal pressure curve")
		var budget: float = c.budget
		var spent: Dictionary = c._given
		var teeth := int(c.cfg.teeth)
		await Kit.steps(self, 2 * HZ)
		t.check(shots.size() <= 1 + teeth and spent[victim.get_instance_id()] <= budget + 0.001
			and victim.alive and not p.severed, "one paid saw still leaves the limb attached")
	await Kit.close(self, m)


func test_razorleaf_bot_uses_a_visible_grounded_target() -> void:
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
			t.eq(_reason(m, me, seen), "wall", "intercept a nearby pen")
			seen.pos = me.pos + axis * 2.3
			seen.vel = axis * 4.0
			t.eq(_reason(m, me, seen), "burst", "respond to the closest threat first")
			seen.ward = true
			t.eq(_reason(m, me, seen), "", "keep the charge against a Ward")
			seen.ward = false
			seen.airborne = true
			t.eq(_reason(m, me, seen), "", "wait for landing")
	await Kit.close(self, m)


func _reason(m: DuelMatch, me: Dictionary, seen: Dictionary) -> String:
	for row: Dictionary in m.bot._pairs.reasons(me, seen):
		if row.pair == "life+blades":
			t.check(not row.get("instant", false), "flight time matters")
			return row.form
	return ""


func _move(f: Fighter, velocity: Vector3) -> void:
	var dv := velocity - f.torso.linear_velocity.slide(UP)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.missing and not p.severed:
			p.apply_central_impulse(dv * p.mass)


func test_razorleaf_pulls_tight_on_a_retreat_and_slackens_inward() -> void:
	var depth := []
	for direction: float in [0.0, 1.0, -1.0]:
		var m := await duel()
		await lane(m, 5.7, 5.0)
		var f := m.wizard(1).f
		var impacts := []
		m.court.hits.landed.connect(func(h: HitEvent, to: Fighter, part: VoxelPart, _res: Dictionary) -> void:
			if to == f and h.get_meta(&"pair", "") == "life+blades":
				impacts.append({"h": h, "part": part}))
		var c := await cast_pair(m, BOOK.razorleaf, "bolt", f.torso.global_position)
		if _paid(c, "bolt"):
			var marks: Dictionary = c.told
			var spent: Dictionary = c._given
			var limit: float = c.budget
			if t.check(await until(HZ, func(): return marks.has("coil")), "a real pod tightened"):
				var q: Dictionary = c.coils[f.get_instance_id()]
				var max_teeth := int(c.cfg.teeth)
				var axis: Vector3 = q.axis
				t.check(not RuneTrap.claim_control(f, 0.1), "the hold claimed once")
				for i in HZ / 3:
					if not is_instance_valid(c) or not c.coils.has(f.get_instance_id()):
						break
					_move(f, axis * 3.1 * direction)
					await Kit.steps(self, 1)
				if direction < 0.0:
					t.check(marks.has("slack") and not marks.has("sawn") and impacts.size() == 1, "step in before the first tooth for a clean release")
				else:
					if t.check(impacts.size() > 1 and impacts[0].h.has_meta(&"leaf_pod"), "the paid seed hit before the first pass"):
						var h: HitEvent = impacts[1].h
						depth.append(float(h.get_meta(&"depth_k", -1.0)))
						t.check(h.has_meta(&"leaf_tooth") and h.has_meta(&"bone_safe") and not h.can_sever, "never a sever or fresh bone mark")
						t.check(impacts[1].part == q.p and impacts[0].part == q.p, "teeth follow the limb actually hit")
				await Kit.steps(self, 2 * HZ)
				t.check(impacts.size() <= 1 + max_teeth and spent[f.get_instance_id()] <= limit + 0.001, "finite saw inside one budget")
				t.check(f.alive and not q.p.severed, "the healthy rival survives with the limb")
		await Kit.close(self, m)
	if t.check(depth.size() == 2, "saw both controlled cases"):
		t.check(depth[0] > 0.0 and depth[1] > depth[0] and depth[1] <= 0.40, "retreat deepens the tooth up to medium")


func test_razorleaf_fire_ice_and_stone_stop_the_saw() -> void:
	for school: String in ["fire", "ice", "earth"]:
		var m := await duel()
		await lane(m, 5.4, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.razorleaf, "bolt", f.torso.global_position)
		if _paid(c, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("coil")), "an attached coil"):
				var q: Dictionary = c.coils[f.get_instance_id()]
				pairs_of(m).touch(school, "", q.p.global_position + UP * 4.0)
				t.check(c.coils.size() == 1, "a miss cannot snip it")
				pairs_of(m).touch(school, "", q.p.global_position)
				t.check(c.coils.is_empty() and marks.has("burned" if school == "fire" else "blunted"), school + " stopped the edge")
				await Kit.steps(self, HZ)
				t.check(not marks.has("sawn") and not RuneTrap.claim_control(f, 0.1), "no late tooth or reset immunity")
		await Kit.close(self, m)


func test_razorleaf_beam_release_and_dodge_each_cancel_the_teeth() -> void:
	for dodge: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.9, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.razorleaf, "beam", f.torso.global_position)
		if _paid(c, "beam"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ / 3, func(): return marks.has("coil")), "the live beam made a coil"):
				if dodge:
					t.check(DuelDodge.of_fighter(f).dodge(Vector3.FORWARD), "the coil leaves dash available")
				else:
					m.court.caster.unpress(m.court.caster.wand_hand())
				await Kit.steps(self, HZ / 2)
				t.check(not marks.has("sawn") and marks.has("loose" if dodge else "unwound"), "interrupting the held saw stops it permanently")
		m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.close(self, m)


func test_razorleaf_frees_a_real_ally_grip_without_a_friendly_hit() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	f.set_meta(&"duel_side", 0)
	f.set_meta(&"duel_players", 4)
	var whole := _voxels(f)
	var count := []
	m.court.hits.landed.connect(func(h: HitEvent, to: Fighter, _p: VoxelPart, _result: Dictionary) -> void:
		if to == f and h.get_meta(&"pair", "") == "life+blades":
			count.append(h))
	var c := await cast_pair(m, BOOK.razorleaf, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		# A real Grip node and shared control claim. Only the held target
		# may be released. The companion grip remains in place.
		var grip: Node = c.hold(f, foot_of(f), 1.8, {"slow": 0.54})
		var other: Node = c.hold(c.source, foot_of(c.source), 1.8, {"slow": 0.62})
		f.by_name.shinR.bleed = 1.15
		f.by_name.forearmL.bleed = 0.38
		if t.check(grip != null and other != null and await until(HZ, func(): return marks.has("snip")), "ally receives the seed"):
			t.check(grip.done and grip.why == "rescued" and not other.done, "only their own bond is cut")
			t.check(marks.get("closed") == f.by_name.shinR and f.by_name.shinR.bleed == 0.0 and f.by_name.forearmL.bleed > 0.0, "one ordinary wound closed")
			t.check(not marks.has("paid_off") and not marks.has("coil") and count.is_empty() and _voxels(f) == whole, "no friendly blow, push or cut")
	await Kit.close(self, m)


func test_razorleaf_sap_spends_on_the_next_owned_weight_only() -> void:
	var m := await lab_match(BOOK.razorleaf, {"foe": "still", "pairs_both_seats": true})
	await lane(m, 5.2, 5.0)
	var me := m.wizard(0).f
	var leaf := await cast_pair(m, BOOK.razorleaf, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if _paid(leaf, "imbue"):
		var sap: Dictionary = leaf.told
		var struck: Dictionary = leaf.struck
		t.check(leaf.coat > 0.0 and not sap.has("spent"), "unspent until bound")
		var chain := await rival_casts(m, BOOK.ball_chain)
		if t.check(is_instance_valid(chain) and chain.spec.form == "bolt" and chain.spec.subject == "earth"
				and chain.spec.payload == "life" and chain.ev.mana_after < chain.ev.mana_before, "rival drew and paid for Earth then Life"):
			var stone: Dictionary = chain.told
			if t.check(await until(HZ, func(): return sap.has("spent")), "the real ball and chain spent the sap"):
				t.check(stone.get("bound") == me and stone.has("rescued") and sap.get("rescued") == me, "both ends confirm the same owner")
				t.check(not me.has_meta(&"ball_chain_owner") and struck.is_empty(), "no leftover dash block or counterattack")
				t.check(not RuneTrap.claim_control(me, 0.1), "control immunity survived rescue")
	await Kit.close(self, m)


func test_sap_releases_the_actual_holding_joint() -> void:
	var m := await lab_match(BOOK.razorleaf, {"foe": "still"})
	await lane(m, 5.7, 5.0)
	var me := m.wizard(0).f
	var holder := m.wizard(1).f
	var c := await cast_pair(m, BOOK.razorleaf, "imbue", holder.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		var marks: Dictionary = c.told
		holder.teleport(foot_of(me) + Vector3.RIGHT * 0.97, true)
		var joint := Social.new(m.court).hand_joint(holder, "R", me.torso)
		holder.holding = {"target": {"f": me}, "side": "R", "part": me.torso, "limb": null, "joint": joint, "extra": null}
		me.grabbed_by = holder
		t.check(is_instance_valid(joint), "a social joint really exists")
		await Kit.steps(self, 6)
		t.check(not is_instance_valid(joint) and me.grabbed_by == null and holder.holding == null and marks.get("spent") == me, "one paid snip retires both ends")
	await Kit.close(self, m)


func test_sap_cuts_each_hostile_winter_vine_without_refreshing_control() -> void:
	for id: String in ["rime_hoop", "frost_cocoon"]:
		var m := await lab_match(BOOK.razorleaf, {"foe": "still", "pairs_both_seats": true})
		await lane(m, 5.2, 5.0)
		var me := m.wizard(0).f
		var leaf := await cast_pair(m, BOOK.razorleaf, "imbue", m.wizard(1).f.torso.global_position, 0.16)
		if _paid(leaf, "imbue"):
			var sap: Dictionary = leaf.told
			var struck: Dictionary = leaf.struck
			var rival := await rival_casts(m, BOOK[id])
			if t.check(is_instance_valid(rival) and rival.ev.stroke != null and rival.ev.mana_after < rival.ev.mana_before
					and rival.spec.subject == GlyphBank.school_of(BOOK[id][0]) and rival.spec.payload == GlyphBank.school_of(BOOK[id][1])
					and rival.spec.form == "bolt", id + " paid rival strike"):
				var knot: Dictionary = rival.told
				var knots: Dictionary = rival.knots
				if t.check(await until(HZ, func(): return sap.has("spent")), id + " triggered a rescue"):
					t.check(knot.has("hooped" if id == "rime_hoop" else "bound") and knot.has("rescued") and knots.is_empty(), id + " actual knot released")
					t.check(sap.get("rescued") == me and not me.has_meta(&"rime_hoop") and struck.is_empty(), "only the wearer was released")
					t.check(not RuneTrap.claim_control(me, 0.1), "no second hold")
		await Kit.close(self, m)
