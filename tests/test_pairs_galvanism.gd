extends "res://tests/dark_floor_kit.gd"
const ID := "galvanism"
const ORDER := "necromancy+lightning"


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


func test_living_point_on_bare_stone_discharges_once() -> void:
	var m := await duel()
	await lane(m,5.37,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var log_: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(log_.has("spark_tip") and log_.has("limp") and hits.size()==1 and not log_.has("galvanised"),"a single contact on bare ground")
	await Kit.close(self,m)


func test_life_removes_the_actual_spear_and_earth_removes_only_the_charge() -> void:
	for element: String in ["life","earth"]:
		var m := await duel()
		await lane(m,7.16,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"swept spear"):
			var marks: Dictionary = c.told
			pairs_of(m).touch(element,"bolt",c.thrown[0].pos)
			await Kit.steps(self,HZ)
			t.eq(hits.size(),0 if element=="life" else 1,"the spear survives grounding only")
			t.check(not marks.has("limp") and marks.has("dust" if element=="life" else "grounded"),"no discharge")
		await Kit.close(self,m)


func test_severed_limb_jerks_towards_wet_flesh_and_spends_one_charge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.81,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var p := cold_arm(m,foot_of(f)+Vector3.FORWARD*1.18)
		p.freeze = false
		p.linear_velocity = Vector3.ZERO
		Matter.current.wet_part(f.torso,1.0)
		if t.check(await until(HZ,func():return marks.has("leap")),"motion under an actual current"):
			t.check(p.has_meta(&"ossuary_spent") and not marks.has("spark_tip"),"a single stored charge")
			Matter.current.wet_part(f.torso,1.0)
			t.check(await until(HZ*2,func():return marks.has("discharge")),"a moving limb reached the conductive rival")
			t.check(marks.get("discharge")==f.get_instance_id() and marks.has("limp") and not p.has_meta(&"ord_charged_remnant"),"the spent body goes limp")
	await Kit.close(self,m)


func test_light_cannot_steer_the_lance() -> void:
	var m := await duel()
	await lane(m,6.58,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"physical lance"):
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		t.eq(p.vel,v,"a lance has no wisp steering")
	await Kit.close(self,m)
