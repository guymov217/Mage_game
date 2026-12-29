extends "res://tests/dark_floor_kit.gd"
const ID := "thin_boom"
const ORDER := "air+sound"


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


func _sheet(m: DuelMatch,at: Vector3,depth: float) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(depth,2.14,1.46)
	var b := Breakable.make(m.court,"ac_low_wall","glass",at,0.0,box,UP*1.09,[],{},false,0.53)
	b.has_chunk_model = false
	return b


func test_a_thin_pane_shatters_and_the_clear_lane_costs_one_body_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var pane := _sheet(m,foot_of(m.wizard(0).f).lerp(foot_of(f),0.57),0.11)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(notes.has("pane") and (not is_instance_valid(pane) or pane.broken),"real glass broke")
		await Kit.steps(self,6)
		t.check(hits.size()==1 and notes.has("pressure") and not notes.has("staggered") and not notes.has("short_voice"),"one body impulse with no daze or silence")
	await Kit.close(self,m)


func test_thick_glass_stays_solid_and_protects_a_body() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.19,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var pane := _sheet(m,foot_of(m.wizard(0).f).lerp(foot_of(f),0.55),0.56)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		await Kit.steps(self,6)
		t.check(not pane.broken and hits.is_empty() and not c.told.has("pressure"),"a broad screen kept the wind out")
	await Kit.close(self,m)


func test_nova_silence_is_reduced_twice_and_can_be_broken_early() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.28,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(notes.has("short_voice") and RuneTrap.has_status(f,"silenced"),"only Nova claims a voice"):
			var limit := Tuning.f("sound.nova_silence_s")*pow(Tuning.f("combo.payload_share"),2.0)
			t.check(notes.short_voice<=limit+0.001 and not RuneTrap.claim_control(f,0.1),"twice reduced and one shared immunity")
			pairs_of(m).touch("air","bolt",f.torso.global_position)
			t.check(not RuneTrap.has_status(f,"silenced") and notes.has("quieted"),"another gust clears it")
	await Kit.close(self,m)


func test_earth_ends_a_live_crossing() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.26,5.0)
	var f := m.wizard(1).f
	var at := foot_of(m.wizard(0).f).lerp(foot_of(f),0.49)
	var c := await cast_pair(m,BOOK[ID],"wall",at)
	if windy_paid(c,ID,"wall") and t.check(not c.sites.is_empty(),"an actual wind curtain"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",c.sites[0].at+UP*0.53)
		f.teleport(at,true)
		await Kit.steps(self,HZ/2)
		t.check(notes.has("stopped") and not notes.has("pressure"),"the crossing is gone")
	await Kit.close(self,m)


func test_a_real_thin_frost_layer_cracks_off_the_steppers_boot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)-Vector3.RIGHT*0.68
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune"):
		var frost := preload("res://scripts/duel/pairs/rime.gd")
		var ice := frost.new(c,f,RuneTrap.shins_of(f),1.67,at,0.73)
		c.rimes.append(ice)
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("pressure")),"a real stepper")
		t.check(ice.done and notes.get("frost")==f.get_instance_id(),"the thin boot frost came off")
	await Kit.close(self,m)
