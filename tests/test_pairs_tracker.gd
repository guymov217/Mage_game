extends "res://tests/dark_floor_kit.gd"
const ID := "tracker"
const ORDER := "necromancy+time"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("tagged",-1)==who and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"live bot book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far spear")
		foe.ward = true
		t.eq(offer.call(),"","no spear into a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","stationary mark")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","runner")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no reply into a live ward")
	await Kit.close(self,m)


func test_lag_keeps_the_corner_and_never_interpolates_a_warp() -> void:
	var tape := preload("res://scripts/duel/pairs/grave_tape.gd").new()
	var lag := Tuning.f("combo.tracker.lag_s")
	t.eq(lag,2.0,"exact chase delay")
	t.eq(Tuning.i("duel.replay_hz"),30,"actual replay cadence")
	tape.footprints[14] = [
		{"at":Vector3.ZERO,"t":0.0},{"at":Vector3.RIGHT,"t":0.5},
		{"at":Vector3.RIGHT+Vector3.BACK,"t":1.0},{"at":Vector3.BACK*9.0,"t":1.1}]
	tape.clock = lag-0.01
	t.check(not tape.behind(14,lag).is_finite(),"no cast into the future")
	tape.clock = lag+0.5
	t.eq(tape.behind(14,lag),Vector3.RIGHT,"the corner")
	tape.clock = lag+0.75
	t.eq(tape.behind(14,lag),Vector3.RIGHT+Vector3.BACK*0.5,"walk the second leg")
	tape.clock = lag+1.05
	t.check(not tape.behind(14,lag).is_finite(),"no path across a teleport")


func test_stationary_target_takes_one_late_real_claw() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var limb := cold_arm(m,foot_of(f)+Vector3.BACK*1.04)
		if t.check(await until(HZ,func():return notes.has("tracking")),"a paid mark awakened a skeleton"):
			t.check(notes.tracking==f.get_instance_id() and limb.has_meta(&"ossuary_spent"),"tracked the striker's actual target and spent the arm")
			var guard: Node = c.guards[0]
			var stock: float = c.budget
			var debits: Dictionary = c._given
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and not notes.has("crossed") and guard.has_meta(&"raised_by"),"spear only before the delayed step")
			t.check(await until(HZ*3,func():return notes.has("crossed") and hits.size()==2),"the old point meets the stopped target")
			await Kit.steps(self,HZ)
			t.check(hits.size()==2 and notes.get("crossed")==f.get_instance_id() and float(debits.get(f.get_instance_id(),INF))<=stock,"one timed claw inside its original budget")
	await Kit.close(self,m)


func test_a_running_target_is_not_homed_and_counters_empty_the_slot() -> void:
	for school: String in ["chaos","life"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.78,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			cold_arm(m,foot_of(f)+Vector3.BACK*1.04)
			if t.check(await until(HZ,func():return notes.has("tracking")),"a charged body tracks"):
				var guard: Node3D = c.guards[0]
				var start := guard.global_position
				f.teleport(foot_of(f)+Vector3.FORWARD*3.47,true)
				await Kit.steps(self,HZ)
				t.check(guard.global_position.distance_to(start)<0.19 and not notes.has("crossed"),"never steering toward a new position before the lag")
				pairs_of(m).touch(school,"bolt",guard.global_position+UP)
				t.check(notes.has("scrambled" if school=="chaos" else "dust") and c.guards.is_empty() and not guard.has_meta(&"raised_by"),"the counter cancels this recording")
				await Kit.steps(self,2*HZ)
				t.check(not notes.has("raked"),"no ghost hit")
		await Kit.close(self,m)


func test_an_empty_lane_records_but_never_invents_bones() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bare")),"paid empty-floor mark"):
			t.check(c.echoes.footprints.has(f.get_instance_id()) and c.guards.is_empty(),"trace but no summon slot")
			await Kit.steps(self,HZ*3)
			t.check(notes.has("pressure") and not notes.has("risen") and not notes.has("crossed"),"no free walker")
	await Kit.close(self,m)


func test_delayed_claw_uses_a_live_grip_until_its_short_release() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		cold_arm(m,foot_of(f)+Vector3.BACK*1.04)
		var complete := true
		for key: String in ["tear_m","grip_slack_m","grip_mps2","grip_burn_s"]:
			if not t.check(float(c.cfg.get(key,0.0))>0.0,"Tracker needs Grip."+key):
				complete = false
		if complete and t.check(await until(HZ*4,func():return notes.has("held")),"a delayed claw really holds"):
			var grip: Node = c.guards[0].chain
			t.check(grip.f==f and grip.limbs.size()==1 and grip.limbs[0].fighter==f,"the actual tracked limb")
			await Kit.steps(self,2)
			t.check(not grip.done and not RuneTrap.claim_control(f,0.07),"the hold consumes the one control")
			grip.burn()
			t.check(grip.left<=float(c.cfg.grip_burn_s),"fire shortens the live hand")
			t.check(await until(HZ/3,func():return not is_instance_valid(grip) or grip.done),"the hand releases")
	await Kit.close(self,m)
