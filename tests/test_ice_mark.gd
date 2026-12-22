extends "res://tests/duel_a_kit.gd"
const Marks := preload("res://scripts/duel/school_marks.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func _stamp(c: Courtyard, aim_high := false) -> float:
	var marks := c.get_node("SchoolMarks") as Marks
	var f: Fighter = c.wizards[1].f
	var cs := c.casting
	await draw(c, Slate.example(Slate.ICE_MARK))
	if not t.check(cs.charge != null, "the illustrated triangle with a tick charges"):
		return 0.0
	var ev := cs.charge.ev
	t.eq([ev.spec.subject,ev.spec.form,ev.spec.mass_kg], ["ice","mark",0.0], "an inert Ice dart")
	var price := float(Grammar.extras(ev.spec).mark.control_cost)
	t.check(ev.mana_before > ev.mana_after and price > 0.0 and is_equal_approx(price,
		(Tuning.f("combo.tier_cost_control") - 1.0) * ev.spec.mana_cost), "control tier recorded at the actual price")
	var target := f.head if aim_high else f.torso
	t.check(cs.fire({"point":target.global_position}), "aimed launch")
	var copies := []
	t.check(marks.launch(ev, copies) == null and copies.is_empty(), "the paid event cannot be reused")
	await Kit.steps(self, 110)
	var stamp := marks.active_stamp()
	if not t.check(stamp != null and stamp.target == f, "dart seated on live wizard"):
		return 0.0
	t.check((stamp.fx.nf as MarkFx).state == "idle" and marks.detonated == 0, "rime sigil with no early freeze")
	return price


func _trigger(c: Courtyard, symbol: String) -> bool:
	var marks := c.get_node("SchoolMarks") as Marks
	await draw(c, stroke(symbol, "bolt", 0.23, 0.0, 12))
	var cs := c.casting
	if not t.check(cs.charge != null and cs.charge.ev.spec.form == "bolt" and cs.charge.ev.spec.subject == GlyphBank.school_of(symbol),
			"paid single Bolt " + symbol):
		return false
	var stamp := marks.active_stamp()
	if not t.check(stamp != null, "mark still seated"):
		return false
	return t.check(cs.fire({"point":stamp.point()}), "release at actual moving sigil")


func _arrive(c: Courtyard, hits: Array) -> void:
	for i in 145:
		if not hits.is_empty():
			break
		await Kit.steps(self, 1)
	await Kit.steps(self, 2)


func _hits(c: Courtyard) -> Array:
	var hits := []
	c.hits.landed.connect(func(ev, f, _part, _res):
		if f == c.wizards[1].f:
			hits.append(ev))
	return hits


func test_water_bolt_spends_one_paid_joint_lock_until_thaw() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 55)
	var c := room.court
	var f: Fighter = c.wizards[1].f
	var marks := c.get_node("SchoolMarks") as Marks
	var hits := _hits(c)
	var price := await _stamp(c)
	if price > 0.0:
		t.check(hits.is_empty(), "no direct hit on placement")
		var fx := marks.active_stamp().fx
		if await _trigger(c, "wave"):
			var paid := c.casting.pool.mana
			await _arrive(c, hits)
			var r := marks.last
			print("   ice water ", r, " price ", price, " spent ", paid - c.casting.pool.mana)
			if t.check(hits.size() == 1 and marks.detonated == 1 and r.get("ice") == "rime", "one contact, one shell"):
				var limb: VoxelPart = f.by_name[r.limb]
				var now := VoxelPart.clock()
				var locked := limb.function()
				t.check(locked <= 0.201 and limb.frozen_until - now > 0.94 and limb.frozen_until - now <= 1.01, "real limb stiff for a second")
				t.check(f.parts.filter(func(q): return q.frozen_until > now).size() == 1 and f.slow_timer <= 0.0, "no global freeze")
				t.check(is_equal_approx(float(r.control_paid), price) and absf(paid - c.casting.pool.mana - price) < 0.001, "one exact surcharge")
				t.check(r.extra > 0.0 and r.extra <= r.base and not marks.armed(), "bounded physical impact")
				t.check(fx.has_node("IceShell") and not RuneTrap.claim_control(f, 0.1), "visible shell and shared immunity")
				await Kit.steps(self, Engine.physics_ticks_per_second + 4)
				t.check(limb.frozen_until <= VoxelPart.clock() and limb.function() > locked * 3.0, "normal function returns")
				t.check(not RuneTrap.claim_control(f, 0.1), "immunity outlasts frost")
	room.queue_free()
	await Kit.steps(self, 4)


func test_insufficient_mana_and_immunity_leave_the_hit_without_control() -> void:
	for mode in ["no_mana","immune"]:
		var room := Lab.open(self, true) as Lab
		await Kit.steps(self, 55)
		var c := room.court
		var f: Fighter = c.wizards[1].f
		var marks := c.get_node("SchoolMarks") as Marks
		var hits := _hits(c)
		var price := await _stamp(c)
		if price > 0.0 and await _trigger(c, "wave"):
			var pool := c.casting.pool
			var fx := marks.active_stamp().fx
			if mode == "no_mana":
				pool.mana = price * 0.5
			else:
				t.check(RuneTrap.claim_control(f, 0.20), "another control already owns the slot")
			var before := [pool.mana,pool.blood_debt_total]
			await _arrive(c, hits)
			t.check(hits.size() == 1 and marks.detonated == 1 and marks.last.extra > 0.0, "the capped Bolt still lands")
			t.eq(marks.last.get("ice"), mode, "declined lock")
			t.eq([pool.mana,pool.blood_debt_total], before, "no hidden fee or blood debt")
			t.check(not fx.has_node("IceShell") and not f.parts.any(func(q): return q.frozen_until > VoxelPart.clock()), "no false shell")
			if mode == "no_mana":
				t.check(RuneTrap.claim_control(f, 0.1), "a failed lock does not consume immunity")
		room.queue_free()
		await Kit.steps(self, 4)


func test_fire_clears_earth_shatters_and_a_warm_robe_thaws() -> void:
	for symbol in ["M","square","heat"]:
		var room := Lab.open(self, true) as Lab
		await Kit.steps(self, 55)
		var c := room.court
		var marks := c.get_node("SchoolMarks") as Marks
		var hits := _hits(c)
		var price := await _stamp(c)
		if price > 0.0:
			var s := marks.active_stamp()
			if symbol == "heat":
				c.matter.add_part(s.host as VoxelPart, "heat", 0.6)
				await Kit.steps(self, 3)
				t.check(hits.is_empty() and marks.cleared == 1 and marks.detonated == 0, "heat melts without striking")
			elif await _trigger(c, symbol):
				var mana := c.casting.pool.mana
				await _arrive(c, hits)
				t.check(not hits.is_empty() and not marks.armed() and not s.fx.has_node("IceShell"), "no lasting shell")
				t.check(is_equal_approx(mana, c.casting.pool.mana), "no control fee")
				if symbol == "M":
					t.check(marks.detonated == 0 and marks.cleared == 1, "Fire dispels")
				else:
					t.check(marks.detonated == 1 and marks.last.get("ice") == "shatter", "Earth breaks the shell once")
					t.check(hits.any(func(ev): return ev.has_meta(&"tint") and not ev.can_sever), "icy chips on the same hit")
		room.queue_free()
		await Kit.steps(self, 4)


func test_ward_stops_the_trigger_and_cleans_the_paid_stamp() -> void:
	var m := Kit.start(self, {"mode":"bot","party":true,"school_lab":true,"probe":true,
		"clear_lane":true,"round_s":120.0,"final_test_at_s":110.0,"school_symbols":["triangle","wave"]})
	t.check(await Kit.fight(self,m), "local school lab")
	m.wizard(0).f.teleport(Vector3(6,0,3),true)
	m.wizard(1).f.teleport(Vector3(6,0,-1.5),true)
	# Place both cameras along the actual lane before either gesture.
	for i in 2:
		var yaw := PI if i == 0 else 0.0
		m.wizard(i).face_yaw = yaw
		if is_instance_valid(m.cams[i]):
			m.cams[i].yaw = yaw
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await Kit.steps(self,48)
	var c := m.court
	var marks := c.get_node("SchoolMarks") as Marks
	var hits := _hits(c)
	# Aim above the swinging arms. A mark on an arm can roll out of
	# Ward coverage even while the incoming Bolt stays right in front.
	var price := await _stamp(c, true)
	if price > 0.0 and await _trigger(c, "wave"):
		var ci: CasterInput = m.inputs[1]
		var mana := c.casting.pool.mana
		var pane := DuelWard.of(m.wizard(1))
		var stamp := marks.active_stamp()
		var outward := stamp.outward()
		t.check(pane.covers_dir(-outward), "the mark itself faces the Ward")
		ci.press(1 - ci.wand_hand())
		await Kit.steps(self, 48)
		t.check(hits.is_empty() and marks.armed() and marks.detonated == 0 and not pane.strikes.is_empty(),
			"Ward actually intercepts follow-up (outward %s face %s, hold %.2f)" % [outward, pane.facing(), stamp.hold])
		await Kit.steps(self, ceili(Tuning.f("mark.ward_clear_s") * Engine.physics_ticks_per_second) + 4)
		print("   ice ward ", pane.strikes, " face ", pane.facing(), " stamp ", stamp.host.name, " ", outward, " hold ", stamp.hold, " mana ", mana, " to ", c.casting.pool.mana)
		t.check(not marks.armed() and marks.cleared == 1 and pane.strikes.size() >= 2 and pane.strikes[-1].cost == Tuning.f("mark.ward_clear_cost"),
			"covering the inscription spends Ward durability")
		t.check(marks.detonated == 0 and c.casting.pool.mana >= mana, "no control charge")
		ci.unpress(1 - ci.wand_hand())
	var read := c.casting.recognizer.recognize(Slate.example(Slate.ICE_MARK), {"symbols":["triangle"]})
	t.check(c.casting.form_allowed("mark", read), "local only")
	m.opts.ranked = true
	t.check(not c.casting.form_allowed("mark", read), "ranked blocked")
	m.opts.ranked = false
	m.networked = true
	t.check(not c.casting.form_allowed("mark", read), "network blocked")
	m.networked = false
	await Kit.close(self,m)
