extends "res://tests/dark_floor_kit.gd"
const ID := "stare"
const ORDER := "necromancy+light"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_receipt() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("bone_receipt",-1)==id and notes.get("pressure",-1)==id),"the real living surface paid for the flash")
	await shut(d)


func test_paid_guard_aims_and_scorches_without_closing() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var foe := m.wizard(1).f
	var at := foot_of(foe)+Vector3.LEFT*3.43
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var p := cold_arm(m,at+Vector3.BACK*0.92)
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("watching")),"sees a body across the lane"):
			var g: Node3D = c.guards[0]
			var start := g.global_position
			t.check(p.has_meta(&"ossuary_spent") and g.has_meta(&"raised_by") and not notes.has("twin"),"real bone, occupied slot and advance warning")
			if t.check(await until(HZ,func():return notes.has("scorched")),"a twin pulse burns a real part"):
				t.check(c.beams.size()>=2 and notes.get("scorched")==foe.get_instance_id(),"both sockets fire toward the actual foe")
				t.check(start.distance_to(g.global_position)<0.025 and int(c.reads[foe.get_instance_id()])<=int(c.cfg.scorch_n),"the guard stays put and obeys the burn cap")
	await Kit.close(self,m)


func test_shadow_hood_then_life() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.43
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		cold_arm(m,at+Vector3.BACK*0.92)
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("watching")),"socket charge"):
			var g: Node3D = c.guards[0]
			var center := g.global_position+UP
			pairs_of(m).touch("shadow","bolt",center)
			await Kit.steps(self,HZ/2)
			t.check(notes.has("hood") and not notes.has("twin") and g.has_meta(&"raised_by"),"shadow delays the pulse while leaving bone intact")
			pairs_of(m).touch("life","bolt",center)
			t.check(c.guards.is_empty() and not g.has_meta(&"raised_by") and notes.has("dust"),"life ends both the watch and the summon")
	await Kit.close(self,m)


func test_averting_only_beats_the_glare() -> void:
	var m := await duel()
	await lane(m,7.1,5.0)
	var w := m.wizard(1)
	var f := w.f
	var away := (f.torso.global_position-m.wizard(0).f.torso.global_position).slide(UP).normalized()
	# The live camera supplies the defender's facing while the opponent draws.
	aim_at(m,f.torso.global_position+away*7.0,1)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("flash")),"the paid point flashes"):
			t.check(notes.get("averted",-1)==f.get_instance_id() and notes.get("pressure",-1)==f.get_instance_id() and not pairs_of(m).blinded(f),"a real impact with no blind behind the back")
	await Kit.close(self,m)
