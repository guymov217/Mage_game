extends "res://tests/dark_floor_kit.gd"
const ID := "night_vine"
const ORDER := "shadow+life"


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
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_shaded_ally_closes_one_cut_without_damage() -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	dim_hall(m.court)
	var f := m.wizard(1).f
	for body: Fighter in [m.wizard(0).f,f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		f.torso.bleed = 1.7
		f.by_name.shinL.bleed = 2.3
		t.check(await until(HZ,func():return marks.has("stitch")),"shaded ally stitched")
		t.check(f.torso.bleed==0.0 and f.by_name.shinL.bleed>0.0,"one nearby cut")
		t.check(hits.is_empty() and not marks.has("pressure"),"ally takes no blow")
	await Kit.close(self,m)


func test_roots_grip_then_a_moving_lamp_cuts_the_hold() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.0,5.0)
	dim_hall(m.court)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("ankle")),"root reaches an actual foot"):
			t.check(c.bound.size()==1 and marks.has("sprout"),"one physical hold")
			var holds: Array = c.bound
			var lamp := hand_lamp(m.court,f.torso.global_position+UP)
			await Kit.steps(self,4)
			t.check(marks.has("release") and holds.is_empty(),"moving pool of light releases the hold")
			lamp.queue_free()
	await Kit.close(self,m)
