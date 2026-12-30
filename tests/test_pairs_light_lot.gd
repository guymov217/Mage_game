extends "res://tests/wheel_draw_kit.gd"
const ID := "light_lot"
const ORDER := "chaos+levitation"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await wheel_ward(ID,ORDER)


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
		t.eq(offer.call(),"rune","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	wheel_seed(m,ORDER,"telekinesis")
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
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await _wheel_rival(ID,ORDER)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	wheel_audit(ORDER)


func test_a_false_trace_cannot_change_the_paid_order_or_open_a_second_control() -> void:
	var m := await duel()
	await lane(m,5.77,5.0)
	wheel_seed(m,ORDER,"telekinesis","bolt",true)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		wheel_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.hint!="telekinesis" and c.settled=="telekinesis+levitation","a wrong hint still launched the real hand")
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and is_instance_valid(c.actor) and not c.actor.grips.is_empty()),"a native vertical grip reached the target"):
			t.check(c.actor.grips.size()==1 and is_equal_approx(notes.load_factor,1.0),"a bare torso takes a single native lift")
			var q: Dictionary = c.actor.grips[0]
			await Kit.steps(self,4)
			pairs_of(m).touch("gravity","bolt",q.at)
			await Kit.steps(self,2)
			t.check(hits.size()==1 and (not is_instance_valid(c) or not is_instance_valid(c.actor) or c.actor.grips.is_empty()),"gravity counters the continuing grip without another impact")
	await Kit.close(self,m)


func test_an_unarmored_rival_takes_the_full_native_grip() -> void:
	var m := await duel()
	await lane(m,6.17,5.0)
	wheel_seed(m,ORDER,"telekinesis")
	var f := m.wizard(1).f
	t.check(_bare_loadout(f) and _bare_loadout(m.wizard(0).f),"both ordinary wizards")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var uid := f.get_instance_id()
		if t.check(await until(HZ*2,func():return notes.has("load_factor") and notes.get("pressure")==uid),"actual unarmored rival at contact"):
			t.check(c.settled=="telekinesis+levitation" and is_equal_approx(notes.load_factor,1.0),"real unweighted native lift")
			if t.check(is_instance_valid(c.actor) and c.actor.grips.size()==1,"one live grip"):
				var q: Dictionary = c.actor.grips[0]
				t.check(float(q.end)>c.actor.age and _bare_loadout(f),"the grip remains on the unarmored target")
	await Kit.close(self,m)


func test_a_fixed_piece_prevents_native_take_but_a_loose_one_does_not() -> void:
	const LiftWeight := preload("res://scripts/duel/pairs/wing_weight.gd")
	const Press := preload("res://scripts/duel/pairs/press_lift.gd")
	var m := await duel()
	await lane(m,9.53,5.0)
	wheel_seed(m,ORDER,"telekinesis")
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,1.66,0.47)
	var post := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+Vector3.BACK*0.96,0.0,shape,Vector3.UP*0.83,[],{},false)
	var loose := RigidBody3D.new()
	m.court.add_child(loose)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var old: Variant = f.held_item
		f.held_item = {"type":"pot","id":"guard","node":post}
		Press.take(c.actor,f)
		t.check(c.actor.grips.is_empty() and c.told.has("anchored"),"a real fixed body resists the grip")
		f.held_item = {"type":"pot","id":"loose","node":loose}
		t.check(LiftWeight.factor(c.actor,f)>0.0,"a loose pot is not a fixture")
		f.held_item = old
	await Kit.close(self,m)


func test_a_time_contact_rewinds_an_actual_weightless_shot_before_entry() -> void:
	var m := await duel()
	await lane(m,9.4,5.0)
	wheel_seed(m,ORDER,"telekinesis")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one incoming hand"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",p.pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("rewound") and not p.in_flight() and hits.is_empty(),"the rewound shot never delivers damage or lift")
	await Kit.close(self,m)


func test_a_visible_post_alone_or_an_old_distant_handle_cannot_cancel_a_rolled_lift() -> void:
	const LiftWeight := preload("res://scripts/duel/pairs/wing_weight.gd")
	var m := await duel()
	await lane(m,6.17,5.0)
	wheel_seed(m,ORDER,"telekinesis")
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,1.66,0.47)
	var post := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+Vector3.BACK*0.96,0.0,shape,Vector3.UP*0.83,[],{},false)
	var far := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+Vector3.BACK*4.21,0.0,shape,Vector3.UP*0.83,[],{},false)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var saved: Variant = f.held_item
		var notes: Dictionary = c.told
		t.check(is_instance_valid(post) and LiftWeight.factor(c.actor,f)>0.0,"the nearby post is not being held")
		f.held_item = {"type":"pot","id":"stale","node":far}
		t.check(LiftWeight.factor(c.actor,f)>0.0 and not notes.has("anchored"),"the distant grip is stale")
		f.held_item = saved
		t.check(await until(HZ*2,func():return notes.has("lifting")),"the same physical hand reached the unbraced rival")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true


## The real rival pays for the incoming Bolt. Do not trigger the reply by hand.
func _wheel_rival(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,4.9,5.93)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	wheel_seed(m,order,"time","imbue")
	var c := await cast_pair(m,BOOK[id],"imbue",f.torso.global_position,0.16)
	if not windy_paid(c,id,"imbue"):
		await Kit.close(self,m)
		return
	var marks: Dictionary = c.told
	var incoming := []
	var applied := []
	var parts := []
	var uid := f.get_instance_id()
	c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent,who: Fighter,p: VoxelPart,res: Dictionary) -> void:
		if not is_instance_valid(p) or p.fighter!=who or not h.point.is_finite() or h.momentum()<=0.0 or res.is_empty() or res.get("blocked",false) or res.get("stopped",false) or res.get("cocoon",false) or res.get("clot",false) or res.get("deflected",false):
			return
		if who==me and h.caster_id==f.slot and h.get_meta(&"pair","")=="water+alchemy" and incoming.is_empty():
			t.check(applied.is_empty() and parts.is_empty(),"deferred reply, no re-entry from the incoming strike")
			incoming.append(p.part_name)
		elif who==f and h.caster_id==me.slot and h.get_meta(&"pair","")==order:
			parts.append(p.part_name))
	_arc_stance(f,foot_of(me)+Vector3.RIGHT*1.86)
	await Kit.steps(self,9)
	t.check(c.coat>0.0 and not marks.has("shed") and applied.is_empty() and parts.is_empty(),"armed only after the original payment")
	var first: int = m.casters[1].events.size()
	await rival_casts(m,BOOK["clay"])
	var paid: Array = m.casters[1].events.slice(first).filter(func(e: CastEvent):return e.mana_before>e.mana_after)
	t.check(paid.size()==1 and paid[0].caster==m.wizard(1) and paid[0].stroke!=null and paid[0].spec.subject=="water" and paid[0].spec.payload=="alchemy" and paid[0].spec.form=="bolt" and paid[0].has_meta(&"unique_pair"),"one paid attack from the other seat")
	t.check(await until(HZ,func():return not incoming.is_empty() and not parts.is_empty() and marks.has("returned")),"accepted attacking and returning body contacts")
	await Kit.steps(self,10)
	t.check(marks.has("shed") and (not is_instance_valid(c) or c.coat<=0.0) and applied==[uid] and marks.get("paid_off")==f and marks.get("returned")==uid and marks.get("pressure")==uid,"the right wizard once, original sleeve spent")
	print("WHEEL_RIVAL ",id," incoming=",incoming," return=",parts," applied=",applied," target=",uid," notes=",marks.keys())
	await Kit.close(self,m)
