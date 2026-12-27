extends "res://tests/pair_robe_kit.gd"
const BATCH := ["surgical"]


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "light" and c.spec.payload == "blades" and c.spec.form == form, "paid " + form)


func test_surgical_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.surgical), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "light+blades")
	await forms_on_a_man(BATCH)


func test_surgical_moving_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("surgical")


func test_surgical_rival() -> void:
	await from_the_other_seat(BATCH)


func test_surgical_real_ward() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.surgical)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the raised pane catches the incoming spell")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_surgical_bot_reasons() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "the bot reads its book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "drawing":true,
			"airborne":false, "ward":false, "down":false, "vel":Vector3.RIGHT * 4.2}
		var offered := func(form: String): return m.bot._pairs.reasons(me, foe, [form]).any(func(r): return r.pair == "light+blades")
		t.check(offered.call("bolt") and offered.call("wall"), "pressure in a long, open lane")
		foe.ward = true
		t.check(not offered.call("wall") and not offered.call("bolt"), "respect a raised pane")
		foe.ward = false
		foe.pos = me.pos + Vector3.RIGHT * 2.1
		foe.drawing = false
		foe.vel = Vector3.ZERO
		t.check(offered.call("nova") and not offered.call("bolt"), "short-range defence against a nearby foe")
	await Kit.close(self, m)


func _pane(m: DuelMatch, kind: String) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4,2.5,0.29)
	var foot := foot_of(m.wizard(1).f) - Vector3.RIGHT*1.97
	var pane := Breakable.make(m.court,"ac_low_wall",kind,foot,PI*0.5,shape,UP*1.25,[],{},false)
	await Kit.steps(self,3)
	return pane


func test_surgical_optical_path() -> void:
	for material: String in ["glass","stone","ice"]:
		var m := await duel()
		await lane(m,6.0,5.0)
		var f := m.wizard(1).f
		var b := await _pane(m,material)
		var c := await cast_pair(m,BOOK.surgical,"bolt",f.torso.global_position)
		if _paid(c):
			if material == "glass":
				t.check(c.told.has("window") and c.told.has("score") and not b.broken and c.thrown.is_empty(),"intact window and instant score")
				if c.told.has("score"):
					var h: HitEvent = c.told.score
					t.check(not h.can_sever and h.has_meta(&"bone_safe") and h.get_meta(&"depth_k") == c.cfg.shallow_k,"tap never reaches bone")
			elif material == "stone":
				t.check(not c.told.has("score") and c.told.has("line"),"solid cover stops the edge")
			else:
				t.check(c.told.has("split") and c.streaks.size() >= 4,"three diverging prismatic paths")
		await Kit.close(self,m)


func test_surgical_ring_requires_exposed_skin_to_lift_soot() -> void:
	for guarded: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var wearer := m.wizard(1)
		var ci: CasterInput = m.inputs[1]
		var stain := await cast_pair(m, BOOK.soot_wand, "bolt", wearer.f.torso.global_position)
		if t.check(is_instance_valid(stain) and stain.ev.stroke != null and stain.ev.mana_after < stain.ev.mana_before
				and stain.spec.subject == "earth" and stain.spec.payload == "shadow", "real grit on the rival"):
			var dust: Dictionary = stain.told
			var masked := func(): return wearer.has_meta(&"soot_ink") and m.casters[1].pool.has_meta(&"soot_ink")
			if t.check(await until(HZ, masked), "the crystal and the mana readout start covered"):
				# Move the attacker into ring range. The stained wizard keeps
				# looking toward the attacker, without a wiping gesture.
				m.wizard(0).f.teleport(foot_of(wearer.f) - Vector3.RIGHT * 1.52, true)
				if guarded:
					ci.press(1 - ci.wand_hand())
				await Kit.steps(self, 20)
				t.check(await until(HZ, func(): return m.inputs[0].state() == "idle"), "the attacker can draw again")
				t.check(ci.ward_held() == guarded and masked.call(), "only the Ward differs at the second stroke")
				var ring := await cast_pair(m, BOOK.surgical, "nova", wearer.f.torso.global_position)
				if _paid(ring, "nova"):
					var marks: Dictionary = ring.told
					if guarded:
						t.check(await until(HZ, func(): return marks.has("ward")), "the actual ring reaches the raised Ward")
						t.check(masked.call() and not dust.has("lit") and not marks.has("score"), "no body contact through the pane")
					else:
						t.check(await until(HZ, func(): return marks.has("score")), "a bare shin takes the ring")
						t.check(dust.has("lit") and not wearer.has_meta(&"soot_ink") and not m.casters[1].pool.has_meta(&"soot_ink"), "skin contact cleans both readings")
				if guarded:
					ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_surgical_does_not_deepen_across_a_moving_wizard() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var victim := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var c := await cast_pair(m, BOOK.surgical, "beam", victim.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		if t.check(await until(18, func(): return marks.has("score")), "held light touches a real body"):
			var first: HitEvent = marks.score
			var start := victim.torso.global_position
			var limit := float(c.cfg.step_m)
			var shallow := float(c.cfg.shallow_k)
			var moved := func(): return (victim.torso.global_position - start).slide(UP).length() > limit
			ci.move_axis = Vector2(1.0, 0.0)
			t.check(await until(HZ / 2, func(): return moved.call() and marks.has("broke")), "a moving opponent breaks contact without Earth")
			ci.move_axis = Vector2.ZERO
			var last: HitEvent = marks.score
			t.check(not marks.has("dull") and is_equal_approx(float(first.get_meta(&"depth_k")), shallow)
				and is_equal_approx(float(last.get_meta(&"depth_k")), shallow), "crossing the line never inherits a deeper wound")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_surgical_dwell_break_and_earth() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var plate := await _pane(m,"stone")
	var c := await cast_pair(m,BOOK.surgical,"beam",m.wizard(1).f.torso.global_position)
	if _paid(c,"beam"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func(): return marks.has("deeper")), "a paid held beam deepens on an unmoving face"):
			t.check(not plate.broken and c._strong and not c.tracked.is_empty(),"medium depth remains local")
			c.home.touch("earth","blunt",marks.deeper)
			t.check(marks.has("dull") and not c._strong and c.tracked.is_empty(),"earth resets the hot spot")
			aim_at(m,m.wizard(1).f.torso.global_position + UP * 0.75)
			await Kit.steps(self,HZ/6)
			t.check(not c._strong,"sweeping across the face cannot inherit dwell")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
