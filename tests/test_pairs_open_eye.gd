extends "res://tests/dark_floor_kit.gd"
const ID := "open_eye"
const ORDER := "psychic+light"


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
		foe.facing = PI*0.5
		foe.open_cut = true
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		foe.facing = -PI*0.5
		t.eq(offer.call(),"","avoid spending on an averted face")
		foe.facing = PI*0.5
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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


const MotionCheck := preload("res://scripts/duel/pairs/mind_motion.gd")


func test_exposed_eyes_pay_the_brow_snap_and_receive_one_capped_flash() -> void:
	var m := await duel()
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("blinded") and not hits.is_empty()),"watcher caught the white core"):
			var span := minf(float(c.cfg.flash_s)*Tuning.f("combo.open_eye.mult"),float(Tuning.value("light.glare").limit_s))
			var left := float(f.get_meta(&"pair_blind"))-float(c.home.room.clock())
			t.check(absf(left-span)<0.085 and hits.size()==1 and hits[0].part==f.head and hits[0].h.school=="psychic","capped extended flash on one actual brow hit")
			t.check(pairs_of(m).blinded(f) and not f.has_meta(&"ord_fixation") and not RuneTrap.claim_control(f,0.1),"blind without camera pin or stacked control")
			t.check(await until(HZ,func():return not pairs_of(m).blinded(f)),"full sight returns")
	await Kit.close(self,m)


func test_cleansing_an_existing_inversion_respects_current_allegiance_and_immunity() -> void:
	for ally: bool in [false,true]:
		var m := await duel()
		await lane(m,7.27,5.0)
		var f := m.wizard(1).f
		_watch(m,m.wizard(0).f.torso.global_position,true)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(MotionCheck.invert(c,f,1.26),"real confusion before lens arrival"):
				var until_t: float = RuneTrap._cc_until[f.get_instance_id()]
				if ally:
					for body: Fighter in [f,m.wizard(0).f]:
						body.set_meta(&"duel_side",0)
						body.set_meta(&"duel_players",4)
				t.check(await until(HZ,func():return notes.has("cleansed")),"the facing body was cleansed")
				await Kit.steps(self,3)
				t.check(MotionCheck.current(f)==null and not f.has_meta(&"ord_clear_mind") and not pairs_of(m).blinded(f),"old confusion removed without a free crown or blind through immunity")
				t.check(hits.size()==(0 if ally else 1) and RuneTrap._cc_until[f.get_instance_id()]==until_t,"current team determines whether the brow is hit")
		await Kit.close(self,m)


func test_averting_your_eyes_avoids_the_lens_and_shadow_only_blocks_the_flash() -> void:
	for shade: bool in [false,true]:
		var m := await duel()
		await lane(m,6.38,5.0)
		var f := m.wizard(1).f
		_watch(m,m.wizard(0).f.torso.global_position,shade)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if shade:
				pairs_of(m).touch("shadow","bolt",f.head.global_position)
			await Kit.steps(self,HZ)
			t.check(not notes.has("blinded") and RuneTrap.claim_control(f,0.1),"no hidden blind or lost immunity")
			t.check(hits.size()==(1 if shade else 0) and notes.has("snuffed")==shade,"only shadow lets the physical snap through")
		await Kit.close(self,m)


func test_held_glare_does_not_reset_the_blind_or_hit_the_brow_twice() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("blinded")),"actual beam held on the eyes"):
			var limit := float(f.get_meta(&"pair_blind"))
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and is_equal_approx(float(f.get_meta(&"pair_blind")),limit) and not pairs_of(m).blinded(f),"one deadline and one hit")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
