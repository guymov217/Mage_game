extends "res://tests/dark_floor_kit.gd"
const ID := "tidal_joint"
const ORDER := "light+gravity"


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
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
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
			t.check(hits.size()==(2 if notes.has("joint_hit") else 1) and notes.has("pressure"),"the point and only one actual joint bore the impulse")
	await Kit.close(self,m)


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


func test_the_knee_takes_one_local_differential_blow_and_lift_returns_the_jump() -> void:
	var m := await duel()
	# Enter an armed, unobstructed rune from outside, as in the live form sweep.
	await lane(m,5.0,5.93)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var landed := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, _p: VoxelPart, res: Dictionary) -> void:
		if body==f and h.get_meta(&"pair","")==ORDER:
			landed.append({"blocked":bool(res.get("blocked",false)),"deflected":bool(res.get("deflected",false)),
				"stopped":bool(res.get("stopped",false)),"kind":h.kind,"part":h.part}))
	var spot := f.torso.global_position.slide(UP)
	_arc_stance(f,spot+Vector3.FORWARD*4.4)
	var c := await cast_pair(m,BOOK[ID],"rune",spot)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		var active: Dictionary = c.joints
		if not t.check(not c.trap.is_empty() and hits.is_empty() and c.flat_gap(f,c.trap.at)>float(c.trap.r),"open and unspent before entry"):
			await Kit.close(self,m)
			return
		await Kit.steps(self,HZ)
		if not t.check(is_instance_valid(c) and not c.trap.is_empty() and c.age>=float(c.trap.arm) and c.struck.is_empty() and hits.is_empty(),"the armed rune waited for the crossing"):
			await Kit.close(self,m)
			return
		var centre: Vector3 = c.trap.at
		_arc_stance(f,spot)
		t.check(c.flat_gap(f,centre)<=float(c.trap.r),"the torso crossed the real footprint")
		var cap: float = c.budget
		var got := await until(HZ*2,func():return hits.size()>=2 and notes.has("joint_hit"))
		print("KNEE_RECEIPT at=",centre," spot=",spot," marks=",notes.keys()," live=",is_instance_valid(c)," receipt=",landed)
		if t.check(got and is_instance_valid(c) and active.has(f.get_instance_id()) and notes.get("sprung")==f and not notes.has("deflected")
				and landed.size()==2 and landed[0].kind=="burn" and not landed[0].blocked and not landed[0].deflected and not landed[0].stopped,
				"pinpoint and joint impact"):
			t.check(notes.kind=="leg" and f.has_meta(&"ord_tide_knee") and not m.wizard(1).jump(),"a real knee prevents the jump")
			t.check(hits[0].h.kind=="burn" and hits[1].h.kind=="blunt" and hits[1].part==notes.joint,"same leg takes the bruise")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001,"no second budget")
			pairs_of(m).touch("levitation","bolt",notes.joint.global_position)
			t.check(not f.has_meta(&"ord_tide_knee") and c.joints.is_empty(),"levitation immediately frees the leg")
			t.check(await until(HZ,func():return m.wizard(1).jump()),"the same wizard can actually jump after release")
			await Kit.steps(self,HZ)
			t.check(hits.size()==2,"no repeats after release")
	await Kit.close(self,m)


func test_one_wand_elbow_leaves_the_other_hand_and_look_available() -> void:
	var m := await duel()
	await lane(m,5.57,5.93)
	var w := m.wizard(1)
	var f := w.f
	var ci: CasterInput = m.inputs[1]
	var p: VoxelPart = f.arm[w.wand_side()].fore
	var aim := ci.cam.look_dir()
	# Aim at the held arm after drawing. It moves while the pen is down.
	var ci0 := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(ci0.charged(),"elbow shot ready"):
		await Kit.close(self,m)
		return
	aim_at(m,p.global_position)
	await tap(m.court,ci0.wand_hand())
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return p.has_meta(&"ord_tide_elbow")),"real held forearm"):
			t.check(ci.held_from("draw") and not f.has_meta(&"ord_tide_knee") and not p.fractured,"arm only, no broken bone")
			t.check(ci.cam.look_dir().is_equal_approx(aim) and ci.swap_hand(),"the other hand and normal view remain available")
			t.check(await until(HZ,func():return ci.swap_t<0.0),"switch finished")
			t.check(not ci.held_from("draw"),"other hand can draw")
			await Kit.steps(self,HZ)
			t.check(notes.has("freed") and not p.has_meta(&"ord_tide_elbow"),"temporary, even after changing hand")
	await Kit.close(self,m)


func test_imbue_braces_only_the_held_wand_and_releases_on_retirement() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.6,5.93)
	var owner := m.wizard(0)
	var other := m.wizard(1)
	var c := await cast_pair(m,BOOK[ID],"imbue",other.f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		t.check(c.keeps(owner,owner.held_wand(),owner.wand_side()),"real hand protected")
		t.check(not c.keeps(other,other.held_wand(),other.wand_side()),"a different wand gets nothing")
		c.retire()
		t.check(not owner.f.has_meta(&"ord_tide_grip") and not other.f.has_meta(&"ord_tide_grip"),"no stale brace")
	await Kit.close(self,m)


func test_a_braced_joint_keeps_the_burn_without_taking_a_second_control() -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.shinR
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"visible point"):
		var notes: Dictionary = c.told
		var side: Vector3 = c.flat_aim()
		for part: VoxelPart in [p,f.by_name.shinL]:
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.054,0.25,0.19)
			Breakable.make(m.court,"ac_low_wall","stone",part.global_position+side*0.153,0.0,shape,Vector3.ZERO,[],{},false)
		await Kit.steps(self,3)
		t.check(c._braced({"p":p,"d":side,"kind":"leg","side":"R","f":f}),"actual stone next to the leg")
		await Kit.steps(self,HZ)
		t.check(not notes.has("joint_hit") and not f.has_meta(&"ord_tide_knee"),"support or an intercepted seam prevents the wrench")
	await Kit.close(self,m)


func test_a_late_stone_support_frees_a_real_active_knee() -> void:
	var m := await duel()
	# Enter an armed, unobstructed rune from outside, as in the live form sweep.
	await lane(m,5.0,5.93)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var landed := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, _p: VoxelPart, res: Dictionary) -> void:
		if body==f and h.get_meta(&"pair","")==ORDER:
			landed.append({"blocked":bool(res.get("blocked",false)),"deflected":bool(res.get("deflected",false)),
				"stopped":bool(res.get("stopped",false)),"kind":h.kind,"part":h.part}))
	var spot := f.torso.global_position.slide(UP)
	_arc_stance(f,spot+Vector3.FORWARD*4.4)
	var c := await cast_pair(m,BOOK[ID],"rune",spot)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		var active: Dictionary = c.joints
		if not t.check(not c.trap.is_empty() and hits.is_empty() and c.flat_gap(f,c.trap.at)>float(c.trap.r),"open and unspent before entry"):
			await Kit.close(self,m)
			return
		await Kit.steps(self,HZ)
		if not t.check(is_instance_valid(c) and not c.trap.is_empty() and c.age>=float(c.trap.arm) and c.struck.is_empty() and hits.is_empty(),"the armed rune waited for the crossing"):
			await Kit.close(self,m)
			return
		var centre: Vector3 = c.trap.at
		_arc_stance(f,spot)
		t.check(c.flat_gap(f,centre)<=float(c.trap.r),"the torso crossed the real footprint")
		var id := f.get_instance_id()
		var got := await until(HZ*2,func():return hits.size()==2 and active.has(id))
		print("KNEE_RECEIPT at=",centre," spot=",spot," marks=",notes.keys()," live=",is_instance_valid(c)," receipt=",landed)
		if t.check(got and is_instance_valid(c) and active.has(f.get_instance_id()) and notes.get("sprung")==f and not notes.has("deflected")
				and landed.size()==2 and landed[0].kind=="burn" and not landed[0].blocked and not landed[0].deflected and not landed[0].stopped,
				"an actual knee was caught before support"):
			var q: Dictionary = active[id]
			var shin: VoxelPart = q.p
			var d: Vector3 = q.d.slide(UP).normalized()
			if d.is_zero_approx():
				d = c.flat_aim()
			var box := BoxShape3D.new()
			box.size = Vector3(0.21,0.28,0.038)
			var back := shin.global_position+d*float(c.cfg.brace_m)*f.S*0.82
			Breakable.make(m.court,"ac_low_wall","stone",back,atan2(d.x,d.z),box,Vector3.ZERO,[],{},false)
			await Kit.steps(self,4)
			t.check(notes.has("freed") and not f.has_meta(&"ord_tide_knee") and hits.size()==2,"real support ends control without a third blow")
	await Kit.close(self,m)
