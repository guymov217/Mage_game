extends "res://tests/dark_floor_kit.gd"
const ID := "swapped_eyes"
const ORDER := "psychic+space"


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
	await _friendly_eyes()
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


func _friendly_eyes() -> void:
	var m := await duel()
	await lane(m,6.11,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not f.has_meta(&"ord_swapped_eyes"),"teammates keep their eyes")
	await Kit.close(self,m)


func test_borrowed_render_pose_keeps_actual_aim_wand_and_camera_mask_unchanged() -> void:
	var m := await duel()
	await lane(m,6.27,5.0)
	var target := m.wizard(0).f
	var giver := m.wizard(1).f
	var hits := gravity_hits(m,target,ORDER)
	var cam: MagisterCam = m.court.caster.cam
	cam.make_current()
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("swapped") and hits.size()==1 and c.ready_eye),"a paid live ripple read the victim"):
			var xf := cam.global_transform
			var aim := cam.look_dir()
			var mask := cam.cull_mask
			var wand: int = m.court.caster.wand_hand()
			t.check(c.borrowed.origin.distance_to(giver.head.global_position)<0.48 and -c.borrowed.basis.z.dot(m.inputs[1].cam.look_dir())>0.98,"borrowed origin and orientation")
			if not is_instance_valid(m.court.hud) or not m.court.hud.reduce_motion:
				t.check(c._screen()==cam,"only the right local seat can be lent")
				c._lend()
				t.check(cam.current and cam.global_transform==xf and cam.look_dir()==aim and cam.cull_mask==mask and m.court.caster.wand_hand()==wand,"the renderer cannot redirect input")
				c._restore()
			t.check(hits[0].part==target.head and notes.brow==target.head,"actual brow injury")
			await Kit.steps(self,HZ*3)
			t.check(not target.has_meta(&"ord_swapped_eyes") and cam.current and hits.size()==1,"clean recovery without any further damage")
	await Kit.close(self,m)


func test_spectator_and_reduced_motion_never_inherit_a_borrowed_view() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(0).f
	var cam: MagisterCam = m.court.caster.cam
	cam.make_current()
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("swapped") and c.ready_eye),"active paid mark"):
			var spectator := Camera3D.new()
			m.court.add_child(spectator)
			spectator.make_current()
			c._lend()
			t.check(c.drawn==null and c._screen()==null and spectator.current,"the spectator sees their own view")
			cam.make_current()
			spectator.queue_free()
			if is_instance_valid(m.court.hud):
				var setting: bool = m.court.hud.reduce_motion
				m.court.hud.reduce_motion = true
				t.check(c._screen()==null,"no forced camera cut in Reduce Motion")
				m.court.hud.reduce_motion = setting
			c.queue_free()
			await Kit.steps(self,3)
			t.check(not f.has_meta(&"ord_swapped_eyes") and cam.current,"release on interruption")
	await Kit.close(self,m)


func _read_delayed(m: DuelMatch,eyes: BotEyes,now: float) -> Dictionary:
	# A new image spends the normal reaction time in the queue.
	eyes.see(m.court,m.inputs[1],now)
	return eyes.see(m.court,m.inputs[1],now+eyes.reaction_s+0.001)


func test_bot_no_longer_sees_the_caster_from_inside_the_borrowed_head() -> void:
	var m := await duel()
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	var eyes := BotEyes.new(0.0)
	var before := _read_delayed(m,eyes,0.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("swapped")),"a paid view exchange"):
			t.check(not before.foe.is_empty() and _read_delayed(m,eyes,1.0).foe.is_empty(),"bot sight loses only the borrowed caster")
			pairs_of(m).touch("arcane","blunt",f.head.global_position)
			t.check(not f.has_meta(&"ord_swapped_eyes") and not _read_delayed(m,eyes,2.0).foe.is_empty(),"Arcane releases sight immediately")
	await Kit.close(self,m)


func test_light_deflects_the_original_lens_before_contact() -> void:
	var m := await duel()
	await lane(m,7.16,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a real moving lens"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("light","blunt",c.thrown[0].pos)
		await Kit.steps(self,HZ*2)
		t.check(notes.has("deflected") and not notes.has("swapped") and hits.is_empty(),"Light bent the incoming ripple")
	await Kit.close(self,m)
