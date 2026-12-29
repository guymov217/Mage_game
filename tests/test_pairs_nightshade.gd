extends "res://tests/aperture_kit.gd"
const ID := "nightshade"
const ORDER := "shadow+nature"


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
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


const Ring := preload("res://scripts/duel/pairs/nightshade_view.gd")


func test_circle_closes_on_both_sides_of_the_view_then_life_cures_it() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("prick")),"the foot remains above the real shoot"):
			var view: Dictionary = f.get_meta(Ring.KEY)
			var screen := Vector2(1600,900)
			var edge := Vector2(1110,450)
			t.check(Ring.contains(view,screen,edge),"a moment to read the warning")
			await Kit.steps(self,ceili(HZ*0.94))
			t.check(not Ring.contains(view,screen,edge) and not Ring.contains(view,screen,screen-edge),"both edges close")
			t.check(Ring.contains(view,screen,screen*0.5) and not pairs_of(m).blinded(f),"central vision and aiming remain")
			pairs_of(m).touch("light","bolt",f.torso.global_position)
			t.check(f.has_meta(Ring.KEY) and not marks.has("antidote"),"Light cannot remove poison")
			pairs_of(m).touch("life","bolt",f.torso.global_position)
			t.check(not f.has_meta(Ring.KEY) and marks.has("antidote") and hits.size()==1,"one real wound and a clean cure")
	await Kit.close(self,m)


func test_burning_or_clearing_the_heel_during_the_warning() -> void:
	for fire: bool in [true,false]:
		var m := await duel()
		await lane(m,5.97,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ,func():return marks.has("shoot")),"the thorns are visible before the poison"):
				var pt: Vector3 = marks.shoot
				if fire:
					pairs_of(m).touch("fire","bolt",pt+UP*0.13)
				else:
					f.teleport(pt+UP*1.16,true)
				await Kit.steps(self,HZ/2)
				t.check(marks.has("scorched" if fire else "escaped") and not f.has_meta(Ring.KEY),"fire or moving off the mark prevents the prick")
				t.check(hits.size()==1 and not marks.has("prick"),"one contact with no second wound")
		await Kit.close(self,m)


func test_immunity_protects_the_periphery() -> void:
	var m := await duel()
	await lane(m,7.0,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("shoot")),"real planted shoot"):
			t.check(RuneTrap.claim_control(f,0.38),"an earlier claim")
			await Kit.steps(self,HZ/2)
			t.check(marks.has("resisted") and not f.has_meta(Ring.KEY),"no second claim on the eyes")
	await Kit.close(self,m)


func test_light_can_turn_the_incoming_carrier() -> void:
	var m := await duel()
	await lane(m,8.6,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"real wisp in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel
		pairs_of(m).touch("light","bolt",p.pos)
		t.check(c.told.has("turned") and p.vel.angle_to(old)>0.01 and not f.has_meta(Ring.KEY),"the carrier can be stopped before it plants")
	await Kit.close(self,m)
