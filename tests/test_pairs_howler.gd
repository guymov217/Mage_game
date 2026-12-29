extends "res://tests/dark_floor_kit.gd"
const ID := "howler"
const ORDER := "beasts+sound"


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


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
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
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _start_mark(ci: CasterInput) -> void:
	ci.press(ci.wand_hand())
	for d: Vector2 in [Vector2(28,-9),Vector2(19,16),Vector2(19,31)]:
		ci.look(d)
		await frames(1)
	t.check(ci.drawing and ci.stroke!=null and ci.stroke.size()>1,"real unfinished stroke")


func test_a_visible_warning_interrupts_only_the_enemy_stroke_in_progress() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,1.55,5.0)
	var f := m.wizard(1).f
	var rival: CasterInput = m.inputs[1]
	var lost := []
	rival.stroke_cancelled.connect(func(stroke: Stroke,_at: Vector3):lost.append(stroke))
	var mana: float = m.casters[1].pool.mana
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var marks: Dictionary = c.told
		var pause := Tuning.f("combo.howler.windup_s")
		t.check(marks.has("warning") and not marks.has("howl"),"the ring is visible before it can cancel")
		await _start_mark(rival)
		var original := rival.stroke
		await Kit.steps(self,roundi(HZ*pause*0.31))
		t.check(lost.is_empty() and rival.drawing,"the player can still finish")
		if t.check(await until(HZ,func():return marks.has("howl")),"a paid concussion"):
			t.check(float(marks.howl)-float(marks.warning)>=pause-0.001,"full windup")
			t.check(lost==[original] and rival.cancel_reason=="held" and not rival.drawing and not rival.charged(),"the original stroke ended once")
			t.check(marks.get("spoiled",0)==f.get_instance_id() and marks.has("pressure"),"correct target")
			t.check(is_equal_approx(m.casters[1].pool.mana,mana),"no voluntary cancel charge")
	await Kit.close(self,m)


func test_air_at_the_warning_carries_away_the_impending_concussion() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,1.55,5.0)
	var rival: CasterInput = m.inputs[1]
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.warnings.size()==1,"one impending ring"):
		var marks: Dictionary = c.told
		await _start_mark(rival)
		pairs_of(m).touch("air","bolt",c.warnings[0].at)
		await Kit.steps(self,roundi(HZ*0.57))
		t.check(marks.has("silenced") and not marks.has("howl") and rival.drawing,"no pulse crossed the gust")
		rival.cancel("button")
	await Kit.close(self,m)


func test_existing_immunity_preserves_the_stroke_but_not_the_pressure() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,1.51,5.0)
	var rival: CasterInput = m.inputs[1]
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var marks: Dictionary = c.told
		await _start_mark(rival)
		t.check(RuneTrap.claim_control(f,0.62),"a prior accepted control")
		t.check(await until(HZ,func():return marks.has("howl")),"the warning expires")
		t.check(marks.has("pressure") and marks.has("immune") and not marks.has("spoiled") and rival.drawing,"the immunity belongs to real drawing control")
		rival.cancel("button")
	await Kit.close(self,m)


func test_the_guard_breathes_again_without_machine_gunning_one_target() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.57,5.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"raise",foot)
	if windy_paid(c,ID,"raise") and t.check(c.pets.size()==1,"one living guard"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("howl")),"first breath"):
			var first := float(marks.howl)
			var rest := Tuning.f("combo.howler.interval_s")
			await Kit.steps(self,roundi(rest*HZ*0.56))
			t.eq(marks.calls,1,"a gap after the first compression")
			f.teleport(foot,true)
			if t.check(await until(HZ*2,func():return int(marks.calls)>1),"the same guard rears again"):
				t.check(float(marks.howl)-first>=rest-0.011 and hits.size()==1,"one damage payment and separate warning windows")
				var body = c.pets[0]
				pairs_of(m).touch("psychic","bolt",body.global_position+UP*0.264)
				t.check(c.pets.is_empty() and marks.has("scared"),"Psychic ends future howls")
	await Kit.close(self,m)


func test_the_warning_reports_the_outer_band_of_the_paid_nova() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,3.76,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.warnings.size()==1,"one warning"):
		var marks: Dictionary = c.told
		var mouth: Vector3 = c.warnings[0].at
		var here := f.torso.global_position
		t.check(here.distance_to(mouth)>Tuning.f("combo.howler.radius_m") and here.distance_to(mouth)<float(c.cfg.ring_m),"outside the hound but inside the nova")
		t.check(c.hazard(here)==mouth,"the bot can read the actual danger before it lands")
		t.check(not c.hazard(mouth+Vector3.LEFT*(float(c.cfg.ring_m)+0.27)).is_finite(),"nothing advertised past the ring")
		t.check(await until(HZ,func():return marks.get("pressure",0)==f.get_instance_id()),"the advertised outer band reached the rival")
	await Kit.close(self,m)
