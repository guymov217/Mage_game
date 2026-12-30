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
	await _paid_view_reply()
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func _paid_view_reply() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,2.14,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var uid := f.get_instance_id()
	var pen: Caster = m.casters[0]
	var witness := _watch_sweep(pairs_of(m),pen,f,ID,"imbue")
	# Preserve the hook's sampled physics ticks. A paid Rune is a failed
	# attempt, even if a later Imbue could answer the next shot.
	aim_at(m,f.torso.global_position)
	var ci: CasterInput = m.inputs[0]
	var path := pair_stroke(m,BOOK[ID],"imbue",0.16)
	await draw_wall_grid([ci],[path])
	var paid := _grid_receipt(ci,path,BOOK[ID],first_hand,witness.first,"imbue")
	await Kit.steps(self,3)
	var c: Node = pairs_of(m).last
	if not t.check(paid and is_instance_valid(c) and c.ev==pen.last_event and c.coat>0.0,"one paid live hook") or not _paid_sweep(witness,pen,c,ID+" imbue"):
		await Kit.close(self,m)
		return
	var notes: Dictionary = c.told
	var given: Dictionary = c._given
	var budget: float = c.budget
	var replies := []
	var contacts := []
	c.body_affected.connect(func(who: Fighter): replies.append(who.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent,body: Fighter,part: VoxelPart,_res: Dictionary):
		if h.get_meta(&"pair","")!=ORDER or h.momentum()<=0.0:
			return
		t.check(is_instance_valid(part) and part.fighter==body and h.point.is_finite(),"a physical hit on the actual recipient")
		if body==me and h.caster_id==f.slot:
			contacts.append("incoming")
		elif body==f and h.caster_id==me.slot:
			t.check(part==f.head,"one answer at the attacker's brow")
			contacts.append("answer"))
	# The initial warp leaves the stance targets behind. Plant the shooter
	# within range, looking at the wearer. Both spells come from live pens.
	_arc_stance(f,foot_of(me)+Vector3.RIGHT*1.43)
	await Kit.steps(self,10)
	aim_at(m,me.torso.global_position,1)
	aim_at(m,f.torso.global_position)
	await Kit.steps(self,4)
	var gap: float = c.flat_gap(f,c.feet_point())
	t.check(c.coat>0.0 and gap<=float(c.gaze.coat_m) and c.facing(f),"attacker inside the real sleeve radius")
	var first: int = m.casters[1].events.size()
	await rival_casts(m,BOOK[ID])
	var bolt: CastEvent = m.casters[1].last_event
	t.check(bolt!=null and bolt.stroke!=null and bolt.spec!=null and bolt.caster==m.casters[1].wizard
			and m.casters[1].events.size()==first+1 and bolt.mana_before>bolt.mana_after
			and bolt.spec.subject+"+"+bolt.spec.payload==ORDER and bolt.spec.form=="bolt","one paid opposing Bolt")
	await Kit.steps(self,2*HZ)
	var spent: float = given.get(uid,0.0)
	print("VIEW_REPLY ",ID," ",gap," ",contacts," ",notes.keys()," ",replies)
	t.check(f.alive and is_finite(spent) and spent>0 and spent<=budget+0.001 and given.size()==1,"one budget on the living attacker")
	t.check(witness.affected and witness.landed and witness.struck.has(uid) and contacts==["incoming","answer"],"two real paid contacts in order")
	t.check(notes.has("shed") and notes.get("pressure")==uid and notes.get("returned")==uid and notes.get("paid_off")==f and replies==[uid],"the right wizard once")
	await Kit.close(self,m)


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
