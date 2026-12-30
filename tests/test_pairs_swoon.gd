extends "res://tests/dark_floor_kit.gd"
const ID := "swoon"
const ORDER := "psychic+blood"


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
		foe.open_cut = false
		t.eq(offer.call(),"","save it without a visible wound")
		foe.open_cut = true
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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func _cuts(f: Fighter,n: int) -> Array:
	var limbs := [f.arm["L"].fore,f.arm["R"].fore,f.arm["L"].upper,f.arm["R"].upper]
	limbs.resize(n)
	for p: VoxelPart in limbs:
		p.bleed = 1.11
	return limbs


func test_wound_count_drives_one_real_faint_and_a_recoverable_kneel() -> void:
	for count: int in [1,2,4]:
		var m := await duel()
		await lane(m,5.78,5.0)
		var w := m.wizard(1)
		var f := w.f
		_watch(m,m.wizard(0).f.torso.global_position,true)
		_cuts(f,count)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("faint") and not hits.is_empty()),"paid contact on a bleeding watcher"):
				var want := minf(count*Tuning.f("combo.swoon.base_s"),Tuning.f("combo.swoon.max_s"))
				t.check(notes.seen==count and is_equal_approx(notes.span,want) and hits.size()==1 and hits[0].part==f.head,"only pre-existing wounds counted")
				t.check(m.inputs[1].held_from("draw") and RuneTrap.takes(f).has("dodge") and RuneTrap.takes(f).has("step") and RuneTrap.takes(f).has("turn"),"actual hand, turn, step and dodge gated")
				if count==1:
					t.check(not w.drive_input().get("kneel",false) and f.reel_tilt_t>0.0,"one cut sways")
				else:
					t.check(w.drive_input().get("kneel",false) and await until(HZ/3,func():return f.kneeling),"more cuts bend the real knees")
				t.check(await until(HZ*2,func():return notes.has("awake")),"finite deadline")
				t.check(not f.has_meta(&"ord_swoon_kneel") and not m.inputs[1].held_from("draw") and not RuneTrap.takes(f).has("step") and not RuneTrap.claim_control(f,0.1),"input restored with immunity")
				t.check(await until(HZ*2,func():return f.state=="stand" and not f.kneeling),"the fighter actually stands again")
		await Kit.close(self,m)


func test_sealing_all_cuts_before_contact_denies_the_faint_but_not_the_snap() -> void:
	var m := await duel()
	await lane(m,5.99,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	for p: VoxelPart in _cuts(f,3):
		t.check(preload("res://scripts/duel/pairs/life_suture.gd").close(p),"real prior cut closed")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return not hits.is_empty()),"head snap")
		t.check(notes.get("seen",-1)==0 and not notes.has("faint") and hits[0].part==f.head and RuneTrap.claim_control(f,0.1),"no fresh wound or hidden claim on a dry target")
	await Kit.close(self,m)


func test_looking_away_or_holding_a_clear_mind_keeps_even_a_bleeder_safe() -> void:
	var m := await duel()
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,false)
	_cuts(f,2)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(not notes.has("faint") and hits.is_empty() and not f.has_meta(&"ord_swoon"),"the averted lens passed harmlessly")
	await Kit.close(self,m)
	await _protected_bleeder()


func _protected_bleeder() -> void:
	# The lens must meet an active crown owned by a real paid cast.
	var m := await lab_match(BOOK["clear_mind"],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,6.03,5.0)
	var f := m.wizard(0).f
	var first: int = m.casters[0].events.size()
	var crown := await cast_pair(m,BOOK["clear_mind"],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(crown,"clear_mind","imbue") and t.check(m.casters[0].events.size()==first+1 and m.casters[0].last_event==crown.ev and f.has_meta(&"ord_clear_mind") and f.get_meta(&"ord_clear_mind")==crown,"one live crown on its owner"):
		aim_at(m,m.wizard(1).f.torso.global_position)
		_cuts(f,2)
		var hits := gravity_hits(m,f,ORDER)
		var lens := await rival_casts(m,BOOK[ID])
		if windy_paid(lens,ID,"bolt") and t.check(lens.source==m.wizard(1).f,"a real opposing Swoon"):
			var notes: Dictionary = lens.told
			await Kit.steps(self,HZ)
			t.check(is_instance_valid(crown) and f.has_meta(&"ord_clear_mind") and f.get_meta(&"ord_clear_mind")==crown,"the crown lasts through the shot")
			t.check(not notes.has("faint") and not notes.has("pressure") and hits.is_empty() and not f.has_meta(&"ord_swoon"),"the protected lens passed harmlessly")
	await Kit.close(self,m)


func test_continued_eye_contact_deepens_the_tint_only_once_and_cannot_reset_the_clock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.82,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	_cuts(f,1)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("faint")),"short actual faint"):
			var limit: float = RuneTrap._cc_until[f.get_instance_id()]
			t.check(await until(HZ,func():return notes.has("awake")),"awake during the same beam")
			await Kit.steps(self,12)
			t.check(hits.size()==1 and RuneTrap._cc_until[f.get_instance_id()]==limit and not f.has_meta(&"ord_swoon"),"one brow snap and one immunity clock")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
