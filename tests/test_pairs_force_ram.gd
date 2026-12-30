extends "res://tests/clutter_kit.gd"
const ID := "force_ram"
const ORDER := "animation+arcane"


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
	await _moving(ID,ORDER)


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


func _behind(m: DuelMatch,f: Fighter,gap: float) -> Breakable:
	var d := (f.torso.global_position-m.wizard(0).f.torso.global_position).slide(UP).normalized()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.47,2.57,3.28) if absf(d.x)>absf(d.z) else Vector3(3.28,2.57,0.47)
	var wall := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+d*gap,0.0,shape,UP*1.29,[],{},false)
	wall.has_chunk_model = false
	return wall


func test_a_wall_takes_the_same_real_ram_and_costs_the_remaining_budget() -> void:
	var m := await duel()
	await lane(m,5.77,5.0)
	var f := m.wizard(1).f
	var wall := _behind(m,f,1.47)
	await Kit.steps(self,4)
	var origin := f.torso.global_position
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("stone") and hits.size()==2),"real contact carried the target into stone"):
			t.check(notes.nose==c.prop.id and hits[1].h.get_meta(&"force_ram_wall",-1)==c.prop.id,"entry and wall share one prop and two real receipts")
			t.check((f.torso.global_position-origin).dot(notes.axis)>0.2 and notes.stone.distance_to(wall.global_position)<2.16,"a physical shove, no remote wall damage")
			t.check(c.left_for(f)>=-0.001 and notes.slam_budget>0.0 and not f.has_meta(&"ord_ram_nose"),"one shared impact budget and release")
	await Kit.close(self,m)


func test_an_open_lane_has_real_transport_but_never_invents_a_wall() -> void:
	var m := await duel()
	await lane(m,5.77,5.0)
	var f := m.wizard(1).f
	var origin := f.torso.global_position
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("travel")),"one completed bound"):
			t.check(notes.has("ran_out") and float(notes.travel)>0.27 and float(notes.travel)<=Tuning.f("combo.ram.max_m")+0.13,"bounded actual travel")
			t.check(hits.size()==1 and not notes.has("stone") and not f.has_meta(&"ord_ram_nose"),"there is no second contact in empty air")
			t.check(absf((f.torso.global_position-origin).dot(notes.axis.cross(UP)))<0.52,"no homing or turn after the impact")
	await Kit.close(self,m)


func test_space_or_necromancy_at_the_rider_ends_the_drive_before_stone() -> void:
	for school: String in ["space","necromancy"]:
		var m := await duel()
		await lane(m,5.69,5.0)
		var f := m.wizard(1).f
		_behind(m,f,1.87)
		await Kit.steps(self,3)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("carried")),"the target is pinned"):
				pairs_of(m).touch(school,"bolt",f.torso.global_position)
				t.check(notes.has("unbound" if school=="space" else "seized") and not f.has_meta(&"ord_ram_nose"),"the rider came free")
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and not notes.has("stone"),"the broken binding cannot deliver a later slam")
		await Kit.close(self,m)


func test_empty_floor_and_occupied_control_slot_have_different_outcomes() -> void:
	for empty: bool in [false,true]:
		var m := await duel()
		await lane(m,6.13,5.0)
		if empty:
			await _no_chairs(m,m.wizard(0).f.torso.global_position)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if not empty:
				t.check(RuneTrap.claim_control(f,0.61),"another real control owns this target")
			await Kit.steps(self,HZ)
			t.check(hits.size()==(0 if empty else 1) and notes.has("no_prop")==empty,"real furniture is required for any hit")
			t.check(not notes.has("carried") and not f.has_meta(&"ord_ram_nose") and _slots(m,0)==0,"no stacked control, summon or automatic wall blow")
		await Kit.close(self,m)


func _rejected_ram(tag: String,order: String,guard: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var evidence := {}
	var result := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,part: VoxelPart,res: Dictionary):
		if target==f and h.get_meta(&"pair","")==order:
			result.append({"res":res,"ev":h,"part":part}))
	var c := await cast_pair(m,BOOK[tag],"bolt",f.torso.global_position)
	if windy_paid(c,tag,"bolt"):
		var notes: Dictionary = c.told
		var previous := f.untouchable
		var serial: int = c.cast_id
		# The projectile has to earn a real queued body contact. Stage
		# the defender independently before Fighter tests that impact.
		# The paid body effect is emitted only AFTER acceptance. Observe
		# the actual prop after it queues a hit and before the queue drains.
		var observe := func(piece: SolidPieces.Piece,contact: Dictionary) -> void:
			if contact.get("fighter")!=f or not is_instance_valid(c) or not c._same_charge(piece) or piece.ward_hit or not contact.get("first",false):
				return
			for row: Dictionary in m.court.hits._q:
				if row.f!=f or row.get("cast",-1)!=serial or row.ev.get_meta(&"pair","")!=order:
					continue
				evidence["ev"] = row.ev
				evidence["part"] = row.part
				if guard=="stone":
					evidence["set"] = Stone.petrify(f,"torso",-1,null,true) and row.part.stone
				elif guard=="shield":
					var side := "L" if f.weapons.L==null else "R"
					if f.weapons[side]!=null:
						return
					f.equip(side,Data.preset("roundShield"))
					var shield: Weapon = f.weapons[side]
					if not is_instance_valid(shield) or not shield.is_shield or shield.holder!=f:
						return
					var box := shield.local_box()
					var center: Vector3 = row.ev.point-SpellHits.dir_of(row.ev)*0.26*f.S
					shield.global_position = center-shield.global_basis*box.get_center()
					evidence["set"] = box.has_point(shield.to_local(center))
				else:
					f.untouchable = true
					evidence["set"] = f.untouchable
				return
		m.court.solid.contacted.connect(observe)
		var arrived := await until(HZ,func():return not result.is_empty())
		m.court.solid.contacted.disconnect(observe)
		f.untouchable = previous
		t.check(evidence.get("set",false),guard+" prepared against an actual queued contact")
		if t.check(arrived and result.size()==1,guard+" one paid impact entered the body resolver"):
			t.check(result[0].ev==evidence.get("ev") and result[0].part==evidence.get("part"),guard+" identical receipt and part")
			t.check(result[0].res.get("blocked",false) and bool(result[0].res.get("stone",false))==(guard=="stone"),guard+" normal body rejection")
		await Kit.steps(self,HZ)
		t.check(result.size()==1 and result[0].ev.momentum()>0.0 and result[0].ev.caster_id==m.wizard(0).f.slot and not notes.has("paid_off") and not notes.has("pressure") and not notes.has("carried") and not notes.has("stone") and not f.has_meta(&"ord_ram_nose"),"the blocked ram cannot take a body or score a second hit")
	await Kit.close(self,m)


func test_a_shield_that_catches_the_first_impact_stops_the_drive() -> void:
	await _rejected_ram(ID,ORDER,"shield")


func test_raised_ram_reuses_its_prop_without_occupying_or_displacing_a_summon() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.71,5.0)
	var f := m.wizard(1).f
	var existing := []
	for i: int in Tuning.i("duel.max_summons"):
		var post := preload("res://scripts/duel/pairs/prop_drive.gd").Post.new()
		post.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
		m.court.add_child(post)
		existing.append(post)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f)+Vector3.LEFT*1.57)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		t.check(notes.has("post") and notes.has("lifted") and c.prop.has("id") and not is_instance_valid(c.post),"one moving item and a launch site")
		t.check(await until(HZ*2,func():return not hits.is_empty()),"the original furniture can still reach the opponent")
		for post: Node in existing:
			t.check(is_instance_valid(post) and not post.is_queued_for_deletion() and post.has_meta(&"raised_by"),"the old seat remains intact")
		t.check(_slots(m,0)==existing.size(),"the Ram did not add a creature")
	await Kit.close(self,m)
