extends "res://tests/dark_floor_kit.gd"
const ID := "four_eyes"
const ORDER := "illusion+psychic"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_one_look_changes_only_strafe() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.38,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.pictures.size()==3,"four lenses and one real member"):
		var notes: Dictionary = c.told
		var mind := preload("res://scripts/duel/pairs/mind_motion.gd")
		if t.check(await until(HZ,func():return mind.owns(c,f)),"the watched lens landed"):
			var turn := mind.current(f)
			var facing := m.wizard(1).face_yaw
			var right := Vector3(sin(facing),0.0,cos(facing)).cross(UP)
			t.check(turn.drive(right+UP*0.37).is_equal_approx(-right+UP*0.37),"only the sidestep reverses while vertical intent survives")
			t.check(hits.size()==1 and notes.get("confused")==f.get_instance_id() and not RuneTrap.claim_control(f,0.17),"one real wound and one immunity window")
			t.check(await until(HZ,func():return mind.current(f)==null),"control returns promptly")
	await Kit.close(self,m)


func test_looking_away_takes_the_impact_without_confusion() -> void:
	var m := await duel()
	await lane(m,8.54,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
		t.check(await until(HZ,func():return notes.has("averted") and hits.size()==1),"the blunt hit still landed on an averted foe")
		t.check(not f.has_meta(&"psychic_step") and not notes.has("confused"),"looking away keeps the step")
	await Kit.close(self,m)


func test_light_restores_a_real_viewers_step() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.66,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("confused")),"live confusion"):
			pairs_of(m).touch("light","flash",f.head.global_position)
			t.check(c.opened and c.turns.is_empty() and not f.has_meta(&"psychic_step"),"Light restores control and removes the false lenses")
	await Kit.close(self,m)


func test_a_recent_control_stops_the_lenses_reversing_steps_again() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.05,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,0.33),"an existing control owns the target")
		t.check(await until(HZ,func():return notes.has("resisted")) and notes.has("pressure") and not f.has_meta(&"psychic_step"),"the bodily hit survives an immune mind")
	await Kit.close(self,m)


func test_a_watched_lens_leaves_retreat_and_advance_available_after_turning() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.38,5.0)
	var viewer := m.wizard(1)
	var f := viewer.f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var mind := preload("res://scripts/duel/pairs/mind_motion.gd")
		if t.check(await until(HZ,func():return mind.owns(c,f)),"real impact earned a short misstep"):
			var turn := mind.current(f)
			var first := viewer.face_yaw
			for yaw: float in [first,first+0.73]:
				viewer.face_yaw = yaw
				var front := Vector3(sin(yaw),0.0,cos(yaw))
				var side := front.cross(UP)
				t.check(turn.drive(-front).is_equal_approx(-front),"the defender can back away")
				t.check(turn.drive(front).is_equal_approx(front),"the defender can advance")
				var retreat := -front*0.8+UP*0.21
				t.check(turn.drive(retreat+side*0.6).is_equal_approx(retreat-side*0.6),"diagonal escape keeps the retreat and height")
				t.check(is_equal_approx(viewer.face_yaw,yaw) and not turn.panic_jump(),"no forced camera turn or jump")
			viewer.face_yaw = first
	await Kit.close(self,m)
