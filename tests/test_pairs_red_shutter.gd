extends "res://tests/edge_blood_kit.gd"
const ID := "red_shutter"
const ORDER := "blood+shadow"



func test_every_ending_in_a_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER)
	await forms_on_a_man([ID])


func test_all_forms_touch_a_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_other_hand_and_front_ward() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)


func test_bot_choices() -> void:
	await moss_bot(ORDER)


func moss_bot(pair: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction gap")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "actual delayed snapshot"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"airborne": false, "vel": Vector3.ZERO, "ward":false, "drawing":false, "down":false}, true)
			foe.facing = atan2(-axis.x,-axis.z)
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			foe.pos = me.pos + axis * 8.6
			foe.open_cut = false
			if pair=="shadow+blood":
				t.eq(offer.call(),"","save the mark for an open cut")
			foe.open_cut = true
			t.eq(offer.call(), "bolt", "do not offer short cones at distance")
			foe.ward = true
			t.eq(offer.call(), "", "do not spend a paid shot into the pane")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "beam", "a near still target")
			foe.vel = axis * 4.1
			t.eq(offer.call(), "rune" if pair == "shadow+blood" else "wall", "catch his next footfall")
			foe.airborne = true
			t.eq(offer.call(), "", "he is off the floor")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.16
			t.eq(offer.call(), "burst", "commit to the near answer")
			foe.ward = true
			t.eq(offer.call(), "", "even at short range stop at a ward")
			foe.ward = false
			var side := CastBody.side_of(m.bot.input.wand_hand())
			m.wizard(1).f.arm[side].fore.artery = 1.0
			t.eq(offer.call(),"" if pair=="blood+shadow" else "burst","only a blood body needs a clean casting forearm")
	await Kit.close(self,m)


func test_caster_arm_is_paid_once_and_life_can_still_close_it() -> void:
	var m := await duel()
	await lane(m,7.38,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if boil_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"an actual blood dart"):
		var dart: SolidPieces.Piece = c.thrown[0]
		var debt: float = c.ev.blood_debt
		var marks: Dictionary = c.told
		var hits: Dictionary = c.struck
		t.check(c.ev.open_cut>0.0 and is_equal_approx(dart.mass_kg,float(Grammar.element("blood").mass)),"an open price and real projectile")
		pairs_of(m).touch("life","bolt",c.casting_arm().global_position)
		t.check(marks.has("sealed") and is_zero_approx(c.ev.open_cut) and debt==c.ev.blood_debt,"Life closes the price without paying twice or refunding it")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not marks.has("shutter"),"no sight change from a retired dart")
	await Kit.close(self,m)


func test_paid_brow_hit_shuts_exactly_one_half_and_light_reopens_it() -> void:
	var m := await duel()
	await lane(m,5.3,5.0)
	var f := m.wizard(1).f
	var history := edge_report(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.head.global_position)
	if boil_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("brow")),"a confirmed open head cut"):
			if t.check(history.size()==1 and history[0].p==f.head,"no bonus attack"):
				var h: HitEvent = history[0].h
				t.check(h.kind=="cut" and h.wet>0.0 and not h.can_sever and h.get_meta(&"bone_safe",false) and Shares.tissue(history[0].res,f.head),"real tissue, wet, bone-safe")
			var x := Vector3.RIGHT*float(marks.side)
			var a := f.head.global_position
			t.check(c.blocks_eye(f,a,Vector3.RIGHT,a+Vector3.FORWARD+x),"entry on the shaded half")
			t.check(not c.blocks_eye(f,a,Vector3.RIGHT,a+Vector3.FORWARD-x) and not c.blocks_eye(f,a,Vector3.RIGHT,a+Vector3.FORWARD),"clear half and centre stay open")
			t.check(not c.blocks_eye(f,a,Vector3.LEFT,a+Vector3.FORWARD+x),"turning moves the blind side")
			pairs_of(m).touch("light","bolt",a)
			t.check(not f.has_meta(&"ord_red_eye") and not c.blocks_eye(f,a,Vector3.RIGHT,a+Vector3.FORWARD+x),"the dark clears, no world cloud")
	await Kit.close(self,m)


func test_red_shutter_sleeve_waits_for_an_actual_attacker() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 1.44, 5.0)
	var foe := m.wizard(1).f
	var hits := edge_report(m, foe, ORDER)
	var c := await cast_pair(m, BOOK[ID], "imbue", foe.torso.global_position, 0.16)
	if boil_paid(c, ID, "imbue"):
		var marks: Dictionary = c.told
		t.check(c.coat > 0.0 and c.struck.is_empty(), "the sleeve waits")
		boil_blow(m)
		m.court.hits.drain()
		t.check(c.coat <= 0.0 and marks.has("shed") and hits.is_empty(), "no recursion inside the original hit")
		t.check(await until(HZ, func(): return hits.size() > 0), "a reply reached the attacker")
		boil_blow(m)
		await Kit.steps(self, 8)
		t.check(hits.size() == 1 and marks.get("sender") == foe and marks.get("paid_off") == foe, "only one return to the original hand")
	await Kit.close(self, m)


func test_red_shutter_sleeve_knows_a_toad_from_falling_stone() -> void:
	for accident: bool in [false, true]:
		var d := await room("alchemy_toad")
		var beast: Creature = d.active[0]
		var target := beast.get_instance_id()
		var me := d.wizard.f
		var c := await coat_in_room(d, beast, BOOK[ID])
		if boil_paid(c, ID, "imbue"):
			var marks: Dictionary = c.told
			var applied := []
			c.body_affected.connect(func(f: Fighter): applied.append(f.get_instance_id()))
			me.teleport(Vector3(beast.pos().x, 0.0, beast.pos().z) + beast.brain.gaze_axis().slide(UP).normalized() * 1.44, true)
			await Kit.steps(self, 3)
			var before: int = beast.visual.cell_count()
			me.untouchable = false
			if accident:
				t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), "falling stone")
			else:
				d.strike(beast, "earth", 0.4)
			d.yard.hits.drain()
			t.check(marks.has("shed") and c.coat <= 0.0 and applied.is_empty(), "a deferred reply")
			if accident:
				await Kit.steps(self, 18)
				t.check(applied.is_empty() and not marks.has("sender") and not marks.has("skin"), "a bystander receives no retaliatory cut")
			else:
				t.check(await until(HZ, func(): return marks.has("skin")), "a real loss of creature cells admitted the blink")
				t.check(applied == [target] and marks.get("sender") == beast and marks.get("skin") == beast and beast.visual.cell_count() < before, "one marked contact on the attacker")
		await shut(d)


func test_shutter_follows_the_struck_side_of_the_actual_camera() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.64,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if t.check(_story_receipt(c,ID,"bolt"),"a paid blood dart for the side calculation"):
		for seat: int in [0,1]:
			var cam: MagisterCam = m.inputs[seat].cam
			var f := m.wizard(seat).f
			var right := Basis.looking_at(cam.look_dir(),UP).x
			for side: float in [-1.0,1.0]:
				var point := f.head.global_position + right * (0.06*side)
				t.eq(c._side_at(f,f.head,point),side,"the half of the screen hit at the brow, independent of seat")
	await Kit.close(self,m)
