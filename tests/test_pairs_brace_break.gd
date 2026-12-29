extends "res://tests/dark_floor_kit.gd"
const ID := "brace_break"
const ORDER := "sound+air"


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
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_real_pressure_precedes_one_bounded_gust_without_a_second_wound() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.18,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("first")),"the pressure struck"):
			t.check(not notes.has("second") and f.has_meta(&"ord_brace_gap"),"a readable gap")
			if t.check(await until(HZ,func():return notes.has("second")),"a separate wind impulse"):
				t.check(notes.second-notes.first+0.001>=Tuning.f("combo.brace_break.delay_s") and notes.gust_speed<=Tuning.f("combo.max_push"),"delay and speed limit")
				await Kit.steps(self,HZ/2)
				t.check(hits.size()==1 and notes.has("restored") and not f.has_meta(&"ord_brace_gap") and not notes.has("burned"),"one wound and no forgotten suspension")
	await Kit.close(self,m)


func test_air_stops_the_voice_before_it_can_interrupt_anyone() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.28,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.fronts.is_empty(),"a travelling arc"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.fronts[0].at)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and notes.has("dispersed") and not notes.has("first") and not f.has_meta(&"ord_brace_gap"),"no suspension and no invisible follow-up")
	await Kit.close(self,m)


func test_earth_at_the_second_beat_stops_only_the_wind() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.18,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("first")),"first beat"):
			pairs_of(m).touch("earth","bolt",f.torso.global_position)
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and notes.has("grounded") and not notes.has("second") and not f.has_meta(&"ord_brace_gap"),"the first wound remains and the second shove is gone")
	await Kit.close(self,m)


func test_a_crouching_rival_is_unbraced_temporarily_and_regains_their_stance() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.29,5.0)
	var f := m.wizard(1).f
	var pivot := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("first")),"the real front reached him"):
			var old := f.stoop
			f.stoop = 0.91
			t.check(not pivot.low(f),"the stance cannot cancel this gust")
			c.retire()
			t.check(pivot.low(f) and not f.has_meta(&"ord_brace_gap"),"retiring releases the stance without overwriting input")
			f.stoop = old
	await Kit.close(self,m)


func test_replacing_the_owner_cannot_leave_an_old_delayed_push() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.84,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("first")),"first beat"):
			f.set_meta(&"ord_brace_gap",m.court)
			await Kit.steps(self,HZ/3)
			t.check(f.get_meta(&"ord_brace_gap")==m.court and not notes.has("second"),"ownership changed and the previous cast cannot clear it")
			f.remove_meta(&"ord_brace_gap")
	await Kit.close(self,m)
