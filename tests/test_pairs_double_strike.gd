extends "res://tests/dark_floor_kit.gd"
const ID := "double_strike"
const ORDER := "lightning+time"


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
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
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


func test_replay_at_a_fixed_spot_burns_only_the_new_occupant_even_if_it_is_the_caster() -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var first := gravity_hits(m,f,ORDER)
	var second_ := gravity_hits(m,owner,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("warning") and first.size()==1),"actual instantaneous arc"):
			var a: Vector3 = notes.warning
			f.teleport(a+Vector3.RIGHT*3.7,true)
			owner.teleport(a,true)
			t.check(await until(HZ*2,func():return second_.size()==1),"the caster stepped into the warning")
			if second_.size()==1:
				t.check(first.size()==1 and notes.second_hit==owner.get_instance_id() and second_[0].h.get_meta(&"second_strike",false),"the replay chose the new body")
				t.check(first[0].h.kind=="burn" and second_[0].h.kind=="burn" and notes.replay==a,"two actual burns at one fixed spot")
	await Kit.close(self,m)


func test_replay_on_the_same_body_is_weaker_and_cannot_schedule_a_third_hit() -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ*2,func():return notes.has("warning") and hits.size()==1),"a real sprung rune"):
			f.teleport(notes.warning,true)
			await Kit.steps(self,HZ*3)
			if t.check(hits.size()==2,"the second strike never creates a third"):
				t.check(hits[0].h.momentum()>hits[1].h.momentum() and hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001,"lighter second charge within the same budget")
				t.check(not notes.has("time_slow") and not notes.has("shock"),"neither a slow nor a repeating cage")
	await Kit.close(self,m)


func test_empty_floor_will_flash_but_never_follow_the_old_body() -> void:
	var m := await duel()
	await lane(m,5.98,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("warning")),"a warning was left on the floor"):
			f.teleport(notes.warning+Vector3.RIGHT*3.41,true)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("replay") and not notes.has("second_hit") and hits.size()==1,"evacuating the site avoided the second burn")
	await Kit.close(self,m)


func test_earth_or_chaos_can_cancel_a_real_warning() -> void:
	for school: String in ["earth","chaos"]:
		var m := await duel()
		await lane(m,6.38,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ/2,func():return notes.has("warning")),"fixed impact mark"):
				pairs_of(m).touch(school,"blunt",notes.warning+UP*0.18)
				await Kit.steps(self,HZ*2)
				t.check(hits.size()==1 and notes.has("grounded" if school=="earth" else "scrambled") and not notes.has("replay"),school+" erased the scheduled return")
		await Kit.close(self,m)


func _team_warning(disabled: bool) -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("warning") and hits.size()==1),"a hostile primary impact"):
			f.teleport(notes.warning,true)
			for body: Fighter in [f,m.wizard(0).f]:
				body.set_meta(&"duel_side",0)
				body.set_meta(&"duel_players",4)
			t.check(SpellHits.teammate(c.source.slot,f) and not c.eligible(f),"a teammate cannot be a new link")
			var row := Tuning.entry("teams.friendly_damage")
			var original := Tuning.f("teams.friendly_damage")
			if disabled:
				row["value"] = 0.0
			var expected := Tuning.f("teams.friendly_damage")
			var share: float = c._return_share(f)
			await Kit.steps(self,HZ*2)
			row["value"] = original
			t.check(is_equal_approx(share,expected) and notes.has("replay"),"the fixed mark observed current team rules")
			if disabled:
				t.check(hits.size()==1 and not notes.has("second_hit") and not notes.has("return_link"),"no friendly wound, secondary conductor or return push")
			elif t.check(hits.size()==2 and notes.has("second_hit"),"one team-scaled replay"):
				var h: HitEvent = hits[1].h
				var wound := SpellHits.hit_dict(h,hits[1].part)
				t.check(expected>0.0 and expected<1.0 and is_equal_approx(float(wound.impulse),h.momentum()*expected),"one reduced team wound")
	await Kit.close(self,m)


func test_double_strike_uses_the_team_damage_scale_once() -> void:
	await _team_warning(false)


func test_double_strike_skips_friendly_occupants_when_friendly_damage_is_off() -> void:
	await _team_warning(true)


func test_a_now_friendly_summon_cannot_take_the_return_or_relay_it() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("warning")),"a real enemy was struck"):
			a.memory["summoner"] = c.source.slot
			t.check(not c.eligible(a) and is_zero_approx(c._return_share(a)),"an owned summon is not an arc recipient")
			await Kit.steps(self,HZ*2)
			t.check(notes.has("replay") and notes.get("second_hit",-1)!=a.get_instance_id() and notes.get("return_link",-1)!=a.get_instance_id(),"no direct or chained return through a familiar")
	await shut(d)
