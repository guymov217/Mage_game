extends "res://tests/tone_draw_kit.gd"
const ID := "last_crash"
const ORDER := "chaos+sound"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await tone_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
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
		t.eq(offer.call(),"rune","catch the runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	tone_seed(m,ORDER,"sound")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ*2,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	tone_audit(ORDER)


func test_the_trace_is_uncoloured_and_silent_until_the_late_truthful_landing() -> void:
	var m := await duel()
	await lane(m,9.56,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	tone_seed(m,ORDER,"sound")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.approaching,"a distant launch is still grey"):
		var notes: Dictionary = c.told
		var out := []
		c.paint(out)
		t.check(not out.is_empty() and c.hint=="" and c.sounded==0 and c.plays.is_empty() and not notes.has("voice"),"no early sound, child or school tell")
		if t.check(await until(HZ,func():return notes.has("late")),"late contact"):
			tone_paid(c,ORDER)
			t.check(c.walked>1.1 and c.front.distance_to(c.stop)<=Tuning.f("combo.chaos.loud_late_m")+0.01,"travelled through the quiet part")
			t.check(notes.voice=="sound" and notes.true_cue==Tuning.value("combo.chaos.school_tone").sound[0] and c.roll_ids==["sound+sound"],"true native loud cue")
			if t.check(await until(HZ,func():return not hits.is_empty() and notes.has("silenced")),"an accepted front struck the living rival"):
				t.check(hits.size()==1 and RuneTrap.has_status(f,"silenced") and not notes.has("staggered"),"one control, no double damage")
				t.check(await until(HZ*2,func():return not RuneTrap.has_status(f,"silenced")),"ordinary casting returns")
	await Kit.close(self,m)


func test_time_erases_the_real_approach_before_any_loud_child_starts() -> void:
	var m := await duel()
	await lane(m,9.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	tone_seed(m,ORDER,"earth")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.approaching,"real launch"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",c.front)
		await Kit.steps(self,HZ)
		t.check(notes.has("rewound") and not notes.has("late") and not notes.has("rolled") and hits.is_empty(),"no latent crash")
	await Kit.close(self,m)


func test_every_loud_draw_matches_a_real_flight_trim_and_every_soft_one_is_absent() -> void:
	var data := VfxData.dict("vfx.sound.cues")
	var tones: Dictionary = Tuning.value("combo.chaos.school_tone")
	var options := ToneCards.pool(Pairs.table(),"bolt",true,true)
	for id: String in tones:
		var db := float(data[tones[id][0]].db)
		t.eq(id in options,db>Tuning.f("combo.chaos.loud_db"),"flight loudness of "+id)
	t.check("sound" in options and not Pairs.table().has("sound+sound"),"the pure actor is an internal draw")
	var fake: Dictionary = Pairs.table().duplicate(true)
	fake.erase("metal+sound")
	t.check("metal" not in ToneCards.pool(fake,"bolt",true,true),"cannot draw an absent script row")


func test_the_late_reveal_cannot_multiply_chaos_power_in_ranked_play() -> void:
	var m := await duel()
	await lane(m,8.56,5.0)
	tone_seed(m,ORDER,"sound")
	m.opts["ranked"] = true
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		if t.check(await until(HZ,func():return is_instance_valid(c) and c.heard),"private resonance reached its threshold"):
			t.check(is_equal_approx(c.boost,Tuning.f("chaos.power_ranked")) and is_equal_approx(c.actor.spec.power,minf(c.spec.power*c.boost,2.25)),"rolled double has no separate gain")
	m.opts["ranked"] = false
	await Kit.close(self,m)


func test_a_friendly_receiver_during_the_grey_approach_is_not_silenced() -> void:
	var m := await duel()
	await lane(m,9.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	tone_seed(m,ORDER,"sound")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.approaching,"a real unrevealed flight"):
		var notes: Dictionary = c.told
		for body: Fighter in [f,m.wizard(0).f]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		await Kit.steps(self,HZ)
		t.check(notes.has("late") and notes.get("voice","")=="sound","the genuine sound draw revealed")
		t.check(hits.is_empty() and not notes.has("silenced") and not notes.has("pressure") and not RuneTrap.has_status(f,"silenced"),"same-seat protection applies when the real wave arrives")
	await Kit.close(self,m)
