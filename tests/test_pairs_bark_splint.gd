extends "res://tests/dark_floor_kit.gd"
const ID := "bark_splint"
const ORDER := "nature+life"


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


func test_high_aim_splints_the_wand_hinge_without_distorting_free_look_or_feet() -> void:
	var m := await duel()
	await lane(m,5.56,5.0)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var hand := ci.wand_hand()
	var arm: VoxelPart = f.arm[CastBody.side_of(hand)].fore
	var motion := Vector2(42,-18)
	var pen := ci.mouse_delta(motion,true)
	var look := ci.mouse_delta(motion,false)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",arm.to_global(arm.ca))
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("elbow")),"a paid high line splinted the wand elbow"):
			var k := Tuning.f("combo.nature_life.stiff_mult")
			t.check(notes.elbow==arm and notes.thorn in RuneTrap.shins_of(f),"the thorn is low but the aim chooses the splint")
			t.check(ci.mouse_delta(motion,true).is_equal_approx(pen*k) and ci.mouse_delta(motion,false).is_equal_approx(look),"the active nib slows with no camera effect")
			t.check(c.stride_rate(f)==1.0 and c.quill_rate(f,1-hand)==1.0 and not f.has_meta(&"ord_drag_root"),"the other hand and knee are free")
			pairs_of(m).touch("fire","blunt",arm.to_global(arm.ca))
			t.check(notes.has("burnt") and ci.mouse_delta(motion,true).is_equal_approx(pen),"fire on the joint restores the pen immediately")
			await Kit.steps(self,4)
			t.check(hits.size()==1 and not RuneTrap.claim_control(f,0.1),"one thorn and one control only")
	await Kit.close(self,m)


func _tap_knee(m: DuelMatch,f: Fighter,p: VoxelPart) -> void:
	var h := HitEvent.new()
	h.caster_id = 0
	h.school = "earth"
	h.kind = "blunt"
	h.mass_kg = 1.0
	h.velocity = Vector3.RIGHT*4.6
	h.can_sever = false
	HitQueue.current.push(h,f,p,h.momentum(),p.global_position-Vector3.RIGHT*0.051,246,Vector3.RIGHT)
	m.court.hits.drain()


func test_low_aim_leaves_the_wand_free_and_only_a_blow_to_the_right_joint_breaks_it() -> void:
	var m := await duel()
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var legs := RuneTrap.shins_of(f)
	var ci: CasterInput = m.inputs[1]
	var nib := ci.mouse_delta(Vector2.LEFT*43.0,true)
	var c := await cast_pair(m,BOOK[ID],"bolt",legs[0].global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("knee")),"the runner caught a knee"):
			var p: VoxelPart = notes.knee
			t.check(p in legs and c.stride_rate(f)<1.0 and ci.mouse_delta(Vector2.LEFT*43.0,true).is_equal_approx(nib),"one leg drags while the pen stays free")
			_tap_knee(m,f,legs[1] if p==legs[0] else legs[0])
			t.check(f.has_meta(&"ord_bark_joint") and not notes.has("cracked"),"another shin is a miss")
			_tap_knee(m,f,p)
			t.check(notes.has("cracked") and not f.has_meta(&"ord_bark_joint") and c.stride_rate(f)==1.0,"a blunt blow frees the hinge")
	await Kit.close(self,m)


func test_a_friendly_ground_runner_closes_one_existing_wound_and_catches_one_local_edge() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var p: VoxelPart = f.arm.L.fore
	var point := Vector3.BACK*p.half_ext.z
	p.bleed = 3.52
	p.open_wound(point,Vector3.BACK,false)
	f.torso.bleed = 0.89
	var before := _voxels(f)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("sealed")),"a real allied wound accepted bark"):
			t.check(notes.sealed==p and p.bleed==0.0 and f.torso.bleed>0.0,"worst cut only")
			t.check(not notes.has("paid_off") and hits.is_empty() and _voxels(f)==before and not f.has_meta(&"ord_bark_joint"),"friend took no hit, joint penalty or launch")
			var edge := {"type":"edge","point":p.to_global(point),"dir":-p.global_basis.z.normalized(),"axis":p.global_basis.x.normalized(),"impulse":3.0,"hardness":0.7,"sharpness":0.82,"nosever":true,"bone_safe":true}
			var stopped := f.apply_hit(p,edge.duplicate())
			t.check(stopped.get("blocked",false) and stopped.get("armor_mat","")=="wood" and _voxels(f)==before and notes.has("turned"),"the actual edge caught the bark on this wound")
			notes.erase("turned")
			var second := f.apply_hit(p,edge.duplicate())
			t.check(not notes.has("turned") and second.get("armor_mat","")!="wood" and not p.has_meta(&"ord_bark_patch"),"the same spot cannot take a second cut for free")
	await Kit.close(self,m)


func test_cut_or_burn_the_running_root_before_it_reaches_a_body() -> void:
	for school: String in ["fire","blades"]:
		var m := await duel()
		await lane(m,7.53,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ/3,func():return not c.races.is_empty() and c.races[0].road.size()>5),"a real runner is exposed"):
				var p: Vector3 = c.races[0].road[-2]
				pairs_of(m).touch(school,"cut" if school=="blades" else "blunt",p+UP*0.057)
				await Kit.steps(self,HZ)
				t.check(notes.has("cut" if school=="blades" else "burnt") and hits.is_empty() and not f.has_meta(&"ord_bark_joint"),"a severed root cannot bark the opponent")
		await Kit.close(self,m)


func test_a_blocked_knock_leaves_the_joint_in_place() -> void:
	var m := await duel()
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var legs := RuneTrap.shins_of(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",legs[0].global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("knee")),"a paid runner reached the knee"):
			var p: VoxelPart = notes.knee
			var outcomes := []
			m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,part: VoxelPart,res: Dictionary):
				if h.school=="earth" and target==f and part==p:
					outcomes.append(res.get("blocked",false)))
			f.untouchable = true
			_tap_knee(m,f,p)
			f.untouchable = false
			t.check(outcomes==[true] and not notes.has("cracked") and c.stride_rate(f)<1.0,"blocked impact did not reach bark")
			_tap_knee(m,f,p)
			t.check(outcomes==[true,false] and notes.has("cracked") and c.stride_rate(f)==1.0,"same exposed knee can break free")
	await Kit.close(self,m)


func test_a_mouse_motion_slows_only_the_pen_of_a_splinted_hand() -> void:
	var m := await duel()
	await lane(m,5.56,5.0)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var hand := ci.wand_hand()
	var arm: VoxelPart = f.arm[CastBody.side_of(hand)].fore
	var motion := Vector2(42,-18)
	var pen := ci.mouse_delta(motion,true)
	var c := await cast_pair(m,BOOK[ID],"bolt",arm.to_global(arm.ca))
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("elbow")==arm),"the real hinge caught the splint"):
			var human := ci.human
			var capture := ci.capture_mouse
			ci.human = true
			ci.capture_mouse = false
			ci.press(hand)
			if t.check(ci.drawing,"the splinted hand can still draw"):
				var start := ci.pen
				var look := ci.cam.look_dir()
				var e := InputEventMouseMotion.new()
				e.relative = motion
				ci._input(e)
				var expected := pen*Tuning.f("combo.nature_life.stiff_mult")*(1.0-ci.arm_load)
				t.check(expected.length()>1.0 and (ci.pen-start).distance_to(expected)<0.002,"mouse motion scaled once at the pen")
				t.check(ci.cam.look_dir().is_equal_approx(look),"view unchanged through the stroke")
				ci.cancel("button")
			ci.human = human
			ci.capture_mouse = capture
	await Kit.close(self,m)
