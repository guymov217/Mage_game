extends "res://tests/aperture_kit.gd"
const ID := "blackout"
const ORDER := "shadow+light"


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
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")


func test_turn_during_the_warning_keeps_the_hit_but_prevents_both_phases() -> void:
	for turn: bool in [false,true]:
		var m := await duel()
		await lane(m,6.33,5.0)
		var f := m.wizard(0).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await rival_casts(m,BOOK[ID])
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			var home := pairs_of(m)
			if t.check(await until(HZ,func():return marks.has("warn")),"one real skin contact starts the visible warning"):
				t.check(not home.blinded(f) and not marks.has("blink"),"enough time to turn after being hit")
				var pt: Vector3 = marks.warn
				var away := (f.torso.global_position-pt).slide(UP).normalized()
				aim_at(m,f.torso.global_position+away*(6.0 if turn else -6.0))
				await Kit.steps(self,ceili(HZ*0.31))
				t.check(hits.size()==1 and marks.get("pressure")==f.get_instance_id(),"the turn cannot erase the original blow")
				t.check(not Reveal.marked(f) and not Reveal.marked(m.wizard(1).f),"the pin light reveals neither side")
				if turn:
					t.check(marks.has("turned_away") and not home.blinded(f) and not marks.has("blink"),"the turned viewer escapes the first exposure")
					aim_at(m,m.wizard(1).f.torso.global_position)
					await Kit.steps(self,HZ)
					t.check(not marks.has("dark") and not home.blinded(f),"no second chance to catch someone who turned back")
				else:
					t.check(marks.has("blink") and not marks.has("dark") and home.blinded(f),"one facing exposure before the dark settles")
					var stamp: float = f.get_meta(&"pair_blind",-1.0)
					await Kit.steps(self,ceili(HZ*0.38))
					t.check(marks.has("dark") and home.blinded(f) and f.get_meta(&"pair_blind",-2.0)==stamp,"the same control, never a second application")
					t.check(marks.get("blind_span",0.0)>float(Tuning.value("light.glare").limit_s) and marks.get("blind_span",99.0)<=Tuning.f("rune.control_max_s"),"extended and capped")
					var ci: CasterInput = m.inputs[0]
					ci.press(ci.wand_hand())
					ci.look(Vector2(52.0,-23.0))
					t.check(ci.drawing and ci.stroke.size()>=2 and not RuneTrap.takes(f).has("step"),"drawing and movement remain available")
					ci.cancel()
					ci.unpress(ci.wand_hand())
					await Kit.steps(self,2*HZ)
					t.check(not home.blinded(f) and hits.size()==1,"eyes recover and only one hit landed")
		await Kit.close(self,m)


func test_control_immunity_protects_the_eyes_but_not_the_skin() -> void:
	var m := await duel()
	await lane(m,5.85,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,0.19),"earlier control grants normal immunity")
		await Kit.steps(self,HZ)
		t.check(marks.has("immune") and not marks.has("blink") and hits.size()==1,"the wisp cannot steal a second control")
	await Kit.close(self,m)


func test_a_newer_blind_survives_retirement_of_the_shutters() -> void:
	var m := await duel()
	await lane(m,5.91,5.0)
	var f := m.wizard(0).f
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("blink")),"the real wisp claims its exposure"):
			var home := pairs_of(m)
			home.blind(f,0.61)
			var stamp: float = f.get_meta(&"pair_blind")
			c.retire()
			t.check(c.shutters.is_empty() and home.blinded(f) and f.get_meta(&"pair_blind")==stamp,"only this owner's veil is removed")
	await Kit.close(self,m)


func test_incoming_light_turns_the_wisp_without_revealing_the_viewer() -> void:
	var m := await duel()
	await lane(m,8.4,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"real flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		t.check(c.told.has("turned") and p.vel.angle_to(before)>0.01 and not Reveal.marked(f),"light turns the projectile")
		var turned := p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		t.eq(p.vel,turned,"no repeated steering")
	await Kit.close(self,m)
