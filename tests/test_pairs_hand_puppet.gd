extends "res://tests/dark_floor_kit.gd"
const ID := "hand_puppet"
const ORDER := "necromancy+psychic"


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
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)

const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")


func test_confusion_reverses_voluntary_walk_and_look_but_leaves_the_pen() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	var f := m.wizard(0).f
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("confused")),"a facing wizard catches the lens in the spear"):
			var ci: CasterInput = m.inputs[0]
			var control := Mind.current(f)
			t.eq(control.drive(Vector3(1,2,-3)),Vector3(-1,2,3),"only the horizontal step is mirrored")
			var yaw := ci.cam.yaw
			ci.look(Vector2(7,0))
			t.check(angle_difference(yaw,ci.cam.yaw)>0.0,"a rightward movement turns the camera left")
			ci.press(ci.wand_hand())
			var pen := ci.pen
			ci.look(Vector2(16,0))
			t.check(ci.drawing and ci.pen.x>pen.x,"the drawn sign still follows the pen")
			ci.cancel()
			ci.unpress(ci.wand_hand())
			pairs_of(m).touch("light","bolt",f.torso.global_position)
			t.check(Mind.current(f)==null,"light clears only this confusion")
	await Kit.close(self,m)


func test_averted_eyes_still_take_the_bone_impact() -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*6.0,1)
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.has("pressure") and not notes.has("confused"),"looking away prevents only the living confusion")
	await Kit.close(self,m)


func test_hand_string_survives_looking_away_and_breaks_at_light() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.38,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		# Keep the paid impact, hand and detached limb in sight of one another.
		var p := cold_arm(m,foot_of(f)+Vector3.BACK*1.97)
		p.freeze = false
		p.linear_velocity = Vector3.ZERO
		var driven := await until(HZ,func():return notes.has("driven"))
		if t.check(driven and notes.driven==p.get_instance_id(),"a live hand string on the detached arm %s" % [notes.keys()]):
			var actor: Node = c.dolls[0]
			var at := p.global_position
			aim_at(m,m.wizard(0).f.torso.global_position+Vector3.LEFT*6.0)
			await Kit.steps(self,10)
			t.check(actor.active and actor.part==p and p.global_position.distance_to(at)>0.01,"the hand drives its own physical limb behind the caster's back")
			pairs_of(m).touch("light","bolt",p.global_position.lerp(actor.origin,0.5))
			t.check(c.dolls.is_empty() and actor.done and notes.has("cut") and p.has_meta(&"ossuary_spent"),"cut the finite string without restoring consumed flesh")
	await Kit.close(self,m)


func test_life_intercepts_the_bone_before_it_can_attach() -> void:
	var m := await duel()
	await lane(m,7.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"a physical lance"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("life","bolt",c.thrown[0].pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("dust") and not notes.has("pressure") and not notes.has("puppet"),"the dusted spear can do neither job")
	await Kit.close(self,m)
