extends "res://tests/dark_floor_kit.gd"
const ID := "force_brace"
const ORDER := "arcane+life"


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


func test_a_true_friendly_splint_supports_both_bones_without_changing_either() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hand: int = m.inputs[1].wand_hand()
	var side := CastBody.side_of(hand)
	var p: VoxelPart = f.arm[side].fore
	var up: VoxelPart = f.arm[side].upper
	p.fracture = 2
	p.fractured = true
	up.fracture = 1
	p.bleed = 1.94
	var strength := p.function()
	var hits := gravity_hits(m,f,ORDER)
	var voxels := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("supported")),"the worst broken limb received the brace"):
			t.check(notes.supported==p and not f.arm_broken(side) and p.function()>strength and CastBody.arm_fracture(m.wizard(1),side)==0,"fracture penalties suspended on the supported arm")
			t.check(p.fracture==2 and p.fractured and up.fracture==1 and p.bleed>0.0 and _voxels(f)==voxels and hits.is_empty(),"no repair, closure, wound or second blow")
			pairs_of(m).touch("space","bolt",p.global_position)
			t.check(notes.has("unbound") and p.function()==strength and f.arm_broken(side) and CastBody.arm_fracture(m.wizard(1),side)==2,"Space restored the original broken-arm penalties immediately")
	await Kit.close(self,m)


func test_armed_floor_press_stops_a_jump_keeps_the_pen_free_and_burns_off() -> void:
	var m := await duel()
	await lane(m,5.72,5.0)
	var w := m.wizard(1)
	var f := w.f
	var ci: CasterInput = m.inputs[1]
	var pen := ci.mouse_delta(Vector2.RIGHT*33.0,true)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("knee")),"the stepper's joint straightened"):
			var knee: VoxelPart = notes.knee
			t.check(knee in RuneTrap.shins_of(f) and knee.has_meta(&"ord_straight") and c.stride_rate(f)<1.0 and not w.jump(),"the braced knee cannot launch")
			t.check(ci.mouse_delta(Vector2.RIGHT*33.0,true).is_equal_approx(pen) and not f.has_meta(&"ord_bark_joint"),"no arm effect or bark splint")
			pairs_of(m).touch("fire","bolt",knee.global_position)
			t.check(not f.has_meta(&"ord_braced_knee") and not knee.has_meta(&"ord_straight") and c.stride_rate(f)==1.0,"the first flame released this knee")
			t.check(await until(HZ,func():return w.jump()),"the real jump action works again")
	await Kit.close(self,m)


func test_paid_arm_contact_changes_only_the_appropriate_pen_and_real_elbow() -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var hand := ci.wand_hand()
	var p: VoxelPart = f.arm[CastBody.side_of(hand)].fore
	var d := Vector2(41.0,-17.0)
	var look := ci.mouse_delta(d,false)
	var nib := ci.mouse_delta(d,true)
	# The wand settles during the drawing. Sight the actual elbow at
	# release rather than the forearm position before the stroke.
	var pen: CasterInput = m.court.caster
	var hits := gravity_hits(m,f,ORDER)
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"beam",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"beam",0.23,first))
	if not t.check(pen.charged(),"the paid jet waits for its aim"):
		await Kit.close(self,m)
		return
	await Kit.steps(self,6)
	aim_at(m,p.to_global(p.ca).lerp(p.parent_part.global_position,0.35))
	pen.press(pen.wand_hand())
	await frames(1)
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("elbow")),"a real jet caught the upper arm"):
			await Kit.steps(self,13)
			t.check(hits.size()==1 and notes.get("hit") in [p,p.parent_part] and notes.elbow==p and p.has_meta(&"elbow_set") and p.has_meta(&"ord_straight"),"physical hinge stayed straight")
			t.check(ci.mouse_delta(d,false).is_equal_approx(look) and ci.mouse_delta(d,true).is_equal_approx(nib*Tuning.f("combo.brace.stiff_draw")),"a straight elbow affects only pen speed")
			t.check(c.quill_rate(f,1-hand)==1.0 and c.stride_rate(f)==1.0 and not RuneTrap.claim_control(f,0.1),"the other hand and legs are free, one control consumed")
			c.retire()
			t.check(not p.has_meta(&"ord_straight") and ci.mouse_delta(d,true).is_equal_approx(nib),"immediate release on interruption")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_active_immunity_still_allows_the_force_body_and_denies_the_hinge() -> void:
	var m := await duel()
	await lane(m,6.01,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,0.5),"reserve the target's control slot")
		if t.check(await until(HZ,func():return not hits.is_empty()),"a real blunt hit landed"):
			t.check(notes.has("pressure") and not notes.has("elbow") and not notes.has("knee") and not f.has_meta(&"ord_brace_joint"),"no doubled control or hidden lock")
	await Kit.close(self,m)
