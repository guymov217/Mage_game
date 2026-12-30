extends "res://tests/dark_floor_kit.gd"
const ID := "fixation"
const ORDER := "light+psychic"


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


func test_the_actual_local_camera_and_aim_follow_the_robe_while_drawing_stays_free() -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var ci: CasterInput = m.inputs[1]
	var cam := ci.cam
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var yaw := cam.yaw
	var pitch := cam.pitch
	# The shot deliberately aims the attacker's camera twice. Compare
	# against its free direction at release, before any sustained pull.
	var fired := []
	m.casters[0].cast.connect(func(ev: CastEvent) -> void:
		fired.append({"ev":ev,"free":m.inputs[0].cam._free_direction()}),CONNECT_ONE_SHOT)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return notes.has("pin") and not hits.is_empty()),"a real ray pinned the watcher's gaze"):
			await Kit.steps(self,HZ/6)
			cam.place(0.0)
			var q: Dictionary = c.pins[f.get_instance_id()]
			var aim := cam.look_dir()
			var toward := cam.global_position.direction_to(q.point)
			t.check(aim.angle_to(toward)<cam._free_direction().angle_to(toward) and -cam.global_basis.z.dot(aim)>0.999,"same effective aim and rendered look")
			t.check(cam.flat_forward().dot(aim.slide(UP).normalized())>0.999,"walking follows the same view")
			t.check(cam.yaw==yaw and cam.pitch==pitch,"untouched raw yaw and pitch on the viewer")
			t.check(fired.size()==1 and fired[0].ev==c.ev and (fired[0].free as Vector3).is_equal_approx(m.inputs[0].cam.look_dir()) and not m.wizard(0).f.has_meta(&"ord_fixation"),"the attacking camera keeps its own release aim")
			ci.begin(ci.wand_hand())
			var at := ci.pen
			var rel := Vector2(23,-8)
			ci.look(rel)
			t.check(ci.drawing and (ci.pen-at).is_equal_approx(rel),"real pen remains free and upright")
			ci.cancel()
			c.retire()
			t.check(cam.look_dir().is_equal_approx(cam._free_direction()) and not f.has_meta(&"ord_fixation"),"interruption restores the same free ray")
	await Kit.close(self,m)


func test_averted_gaze_and_clear_mind_leave_only_the_ordinary_optical_hit() -> void:
	for crown: bool in [false,true]:
		var m := await duel()
		await lane(m,6.03,5.0)
		var f := m.wizard(1).f
		_watch(m,m.wizard(0).f.torso.global_position,crown)
		if crown:
			f.set_meta(&"ord_clear_mind",true)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			await Kit.steps(self,4)
			t.check(hits.size()==1 and c.told.has("pit") and not c.told.has("pin") and RuneTrap.claim_control(f,0.1),"ordinary light still hits without a hidden control")
		if crown:
			f.remove_meta(&"ord_clear_mind")
		await Kit.close(self,m)


func test_turn_smoke_or_a_light_contact_break_the_hold_and_leave_immunity() -> void:
	for counter: String in ["turned","hidden","cleared"]:
		var m := await duel()
		await lane(m,6.21,5.0)
		var f := m.wizard(1).f
		_watch(m,m.wizard(0).f.torso.global_position,true)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(notes.has("pin"),"instant fixation"):
				var q: Dictionary = c.pins[f.get_instance_id()]
				if counter=="turned":
					m.inputs[1].cam.turn(Vector2(127.0/Tuning.f("camera.sensitivity_deg_per_px"),0))
				elif counter=="hidden":
					pairs_of(m).scar.smoke(f.torso.global_position.lerp(m.wizard(0).f.torso.global_position,0.5),1.83,1.6)
				else:
					pairs_of(m).touch("light","bolt",q.point)
				t.check(await until(HZ/3,func():return notes.has(counter)),"working counter "+counter)
				t.check(not f.has_meta(&"ord_fixation") and not RuneTrap.claim_control(f,0.1),"released without chaining")
		await Kit.close(self,m)


func test_held_light_moves_the_target_without_renewing_a_control() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("pin")),"actual beam pin"):
			var end: float = RuneTrap._cc_until[f.get_instance_id()]
			t.check(await until(HZ/2,func():return notes.has("drag")),"a second optical sample kept the moving mark")
			t.check(await until(HZ*2,func():return not f.has_meta(&"ord_fixation")),"the held gaze still expired")
			t.check(RuneTrap._cc_until[f.get_instance_id()]==end,"no renewal")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_paid_pin_never_moves_a_second_camera_or_clobbers_the_next_claim() -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return notes.has("pin")),"real pin on the defender"):
			await Kit.steps(self,HZ/6)
			var real: MagisterCam = m.inputs[1].cam
			var witness := MagisterCam.new()
			witness.wizard = m.wizard(1)
			witness.yaw = real.yaw
			witness.pitch = real.pitch
			var free := real._free_direction()
			t.check(c.view_for(witness,f,real.global_position,free).is_equal_approx(free),"spectator sees a free ray even at the exact same position")
			witness.free()
			var replacement := Node.new()
			f.set_meta(&"ord_fixation",replacement)
			t.check(c.view_for(real,f,real.global_position,free).is_equal_approx(free),"old owner releases before the next tick")
			c.retire()
			t.check(f.get_meta(&"ord_fixation",null)==replacement,"old spell cleans up its own claim only")
			f.remove_meta(&"ord_fixation")
			replacement.free()
	await Kit.close(self,m)
