extends "res://tests/dark_floor_kit.gd"
const ID := "gaze_tunnel"
const ORDER := "space+psychic"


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
	await _paid_view_reply(false)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func _form(id: String,form: String) -> void:
	if id==ID and form=="imbue":
		await _paid_view_reply(true)
		return
	await super(id,form)


func _paid_view_reply(field: bool) -> void:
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
	var torn := {}
	c.body_affected.connect(func(who: Fighter): replies.append(who.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent,body: Fighter,part: VoxelPart,res: Dictionary):
		if h.get_meta(&"pair","")!=ORDER or h.momentum()<=0.0:
			return
		t.check(is_instance_valid(part) and part.fighter==body and h.point.is_finite(),"a physical hit on the actual recipient")
		if body==me and h.caster_id==f.slot:
			contacts.append("incoming")
		elif body==f and h.caster_id==me.slot:
			t.check(part==f.head,"one answer at the attacker's brow")
			contacts.append("answer")
			for op: String in (res.get("cloth",{}) as Dictionary).get("ops",[]):
				torn[op]=true)
	# The initial warp leaves the stance targets behind. Plant the shooter
	# within range, looking at the wearer. Both spells come from live pens.
	_arc_stance(f,foot_of(me)+Vector3.RIGHT*2.03)
	await Kit.steps(self,10)
	aim_at(m,me.torso.global_position,1)
	aim_at(m,f.torso.global_position)
	await Kit.steps(self,4)
	var gap: float = c.flat_gap(f,c.feet_point())
	t.check(c.coat>0.0 and gap<=float(c.cfg.coat_m),"attacker inside the real sleeve radius")
	var first: int = m.casters[1].events.size()
	await rival_casts(m,BOOK[ID])
	var bolt: CastEvent = m.casters[1].last_event
	t.check(bolt!=null and bolt.stroke!=null and bolt.spec!=null and bolt.caster==m.casters[1].wizard
			and m.casters[1].events.size()==first+1 and bolt.mana_before>bolt.mana_after
			and bolt.spec.subject+"+"+bolt.spec.payload==ORDER and bolt.spec.form=="bolt","one paid opposing Bolt")
	var start := Time.get_ticks_usec()
	var ticks := roundi(HZ*2.5)
	var fast := 0.0
	var most := 0
	for i in ticks:
		await get_tree().physics_frame
		if not f.alive:
			break
		fast=maxf(fast,f.torso.linear_velocity.length())
		most=maxi(most,int(witness.before)-_voxels(f))
	var spent: float = given.get(uid,0.0)
	var opened := _open_cells(f)-int(witness.opened)
	if opened>0:
		torn["opened cells %d" % opened]=true
	if field:
		print("WAVE %-12s %-6s  %.1f of %.0f N s, %.1f m/s, voxels %d, robe %s, blood %.0f, %.2f ms/step, %s" % [ID,"imbue",spent,budget,fast,most,torn.keys(),f.blood,(Time.get_ticks_usec()-start)/1000.0/ticks,notes.keys()])
	print("VIEW_REPLY ",ID," ",gap," ",contacts," ",notes.keys()," ",replies)
	t.check(f.alive and is_finite(spent) and spent>0 and spent<=budget+0.001 and given.size()==1,"one budget on the living attacker")
	t.check(witness.affected and witness.landed and witness.struck.has(uid) and contacts==["incoming","answer"],"two real paid contacts in order")
	t.check(notes.has("shed") and notes.get("pressure")==uid and notes.get("returned")==uid and notes.get("paid_off")==f and replies==[uid],"the right wizard once")
	await Kit.close(self,m)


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


func _panel(m: DuelMatch) -> Breakable:
	var a := foot_of(m.wizard(0).f)
	var b := foot_of(m.wizard(1).f)
	var box := BoxShape3D.new()
	box.size = Vector3(0.29,2.68,2.72)
	var panel := Breakable.make(m.court,"ac_low_wall","stone",a.lerp(b,0.5),0.0,box,UP*1.34,[],{},false)
	panel.has_chunk_model = false
	return panel


# The normal reticle stops at the first solid surface. Aim the paid
# follow-up at the point on that panel between the live wand and torso,
# after the opening recoil. No permission or target is written to the Bolt.
func _through_panel(m: DuelMatch, f: Fighter, panel: Breakable) -> Node:
	var hand: CasterInput = m.inputs[0]
	var pen: Caster = m.casters[0]
	var before := pen.events.size()
	var symbols: Array = BOOK.hat_wick
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,pen,symbols,"bolt",func(first: int) -> Stroke: return pair_stroke(m,symbols,"bolt",0.17,first))
	if not t.check(hand.charged(),"independent Psychic Bolt ready"):
		return null
	await Kit.steps(self,6)
	var target := f.torso.global_position
	var shot := PhysicsRayQueryParameters3D.create(m.wizard(0).tip(),target,VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	var contact: Dictionary = panel.get_world_3d().direct_space_state.intersect_ray(shot)
	if not t.check(contact.get("collider")==panel,"the original panel is first on the line of fire"):
		return null
	aim_at(m,contact.position)
	await tap(m.court,hand.wand_hand())
	await Kit.steps(self,1)
	var ev: CastEvent = pen.last_event
	var bolt: Node = pairs_of(m).last
	if not t.check(is_instance_valid(bolt) and pen.events.size()==before+1 and ev!=null and bolt.ev==ev and ev.caster==pen.wizard and ev.fired_at>=0.0,"the second release is this shooter's"):
		return null
	print("VIEW_LENS ",ev.tip," ",ev.lock_point," ",target," ",contact.position)
	return bolt


func test_an_independently_paid_psychic_bolt_can_use_cover_only_while_linked() -> void:
	for seal: bool in [false,true]:
		var m := await duel()
		await lane(m,6.25,5.0)
		var owner := m.wizard(0).f
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var burns := gravity_hits(m,f,"psychic+fire")
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("connected") and hits.size()==1),"real opening blow"):
				var panel := _panel(m)
				await Kit.steps(self,3)
				t.check(not c.sees(owner.head.global_position,f.head.global_position) and c.joins(owner,f) and c.joins(f,owner),"both see a live tunnel through real cover")
				if seal:
					pairs_of(m).touch("arcane","blunt",f.head.global_position)
				var bolt := await _through_panel(m,f,panel)
				if windy_paid(bolt,"hat_wick","bolt"):
					var receipts: Dictionary = bolt.told
					await Kit.steps(self,HZ)
					t.eq(receipts.has("through_tunnel"),not seal,"only the open route can carry this lens")
					if not seal:
						t.eq(receipts.get("through_tunnel",-1),f.get_instance_id(),"the survivor is the original linked viewer")
					t.check(panel.collision_layer!=0 and hits.size()==1,"the panel stays solid and the original blow did not repeat")
					if seal:
						t.check(burns.is_empty(),"no bypass through a sealed ring")
					elif t.check(not burns.is_empty(),"the new paid hit arrived"):
						t.check(burns[0].part==f.head and burns[0].h.school=="psychic" and burns[0].h.caster_id==owner.slot,"the next lens owns its own wound")
		await Kit.close(self,m)


func test_the_recipient_do_not_inherit_the_opener_permission() -> void:
	var m := await duel()
	await lane(m,6.29,5.0)
	var owner := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := gravity_hits(m,owner,"psychic+fire")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("connected")),"both eyes were lit"):
			_panel(m)
			await Kit.steps(self,3)
			var reply := await rival_casts(m,BOOK.hat_wick)
			if windy_paid(reply,"hat_wick","bolt"):
				var receipts: Dictionary = reply.told
				await Kit.steps(self,HZ)
				t.check(hits.is_empty() and not receipts.has("through_tunnel"),"the defender sees the opener but has no right to send")
			await Kit.steps(self,HZ*3)
			t.check(not f.has_meta(&"ord_gaze_tunnel") and not owner.has_meta(&"ord_gaze_tunnel"),"both sides expire")
	await Kit.close(self,m)


func test_stepping_out_and_light_break_both_ends_without_extra_damage() -> void:
	for counter: String in ["light","step","retire"]:
		var m := await duel()
		await lane(m,6.14,5.0)
		var f := m.wizard(1).f
		var owner := m.wizard(0).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("connected") and hits.size()==1),"paired live ring"):
				if counter=="light":
					pairs_of(m).touch("light","blunt",owner.head.global_position)
				elif counter=="step":
					f.teleport(foot_of(f)+Vector3.FORWARD*2.86,true)
				else:
					c.queue_free()
				await Kit.steps(self,4)
				t.check(hits.size()==1 and not f.has_meta(&"ord_gaze_tunnel") and not owner.has_meta(&"ord_gaze_tunnel"),counter+" clears both permissions")
		await Kit.close(self,m)


func test_a_paid_tunnel_reads_the_viewer_at_opening() -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one announced exit"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("connected"),"turning away during the chime denies the lens")
	await Kit.close(self,m)


func test_an_open_tunnel_still_obeys_the_bot_view_direction() -> void:
	var m := await duel()
	await lane(m,6.25,5.0)
	var owner := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("connected")),"real paired sight"):
			_panel(m)
			await Kit.steps(self,3)
			var eyes := BotEyes.new(0.0)
			var gaze := func(now: float) -> Dictionary:
				eyes.see(m.court,m.inputs[0],now)
				return eyes.see(m.court,m.inputs[0],now+eyes.reaction_s+0.001)
			t.check(not c.sees(owner.head.global_position,f.head.global_position) and not gaze.call(0.0).foe.is_empty(),"visible through solid cover")
			aim_at(m,owner.torso.global_position+Vector3.LEFT*9.0)
			t.check(c.joins(owner,f) and gaze.call(1.0).foe.is_empty(),"an active route gives no rear vision")
	await Kit.close(self,m)
