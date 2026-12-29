extends "res://tests/dark_floor_kit.gd"
const ID := "shadow_hands"
const ORDER := "necromancy+shadow"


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


func test_lateral_lamp_casts_hands_then_overhead_lamp_releases() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	dim_hall(m.court)
	var f := m.wizard(1).f
	var light := hand_lamp(m.court,f.torso.global_position.slide(UP)+Vector3(0.0,2.1,1.87))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var s: Dictionary = c.projection(f)
		t.check(not s.is_empty() and (s.b as Vector3).z < float(s.a.z) - 0.52,"shadow points away from the lamp")
		if t.check(await until(2*HZ,func():return marks.has("ankle")),"hands close below the same foe"):
			t.check(c.bound.size()==1 and c.leases.size()==1,"one pair of hands")
			var leases: Array = c.leases
			light.global_position = c.sole(f)+UP*1.9
			await Kit.steps(self,3)
			t.check(marks.has("release") and leases.is_empty(),"short overhead shadow gives back the ankle and summon slot")
	await Kit.close(self,m)


func test_darkness_costs_the_hands_but_not_the_spear() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	dim_hall(m.court)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ,func():return marks.has("pressure")),"one paid spear")
		t.check(marks.has("short") and not marks.has("reaching") and not marks.has("ankle"),"no source and no projected grasp")
	await Kit.close(self,m)
