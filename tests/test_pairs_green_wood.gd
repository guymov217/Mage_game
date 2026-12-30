extends "res://tests/clutter_kit.gd"
const ID := "green_wood"
const ORDER := "animation+life"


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


func test_an_off_axis_wooden_shot_banks_without_steering_or_new_credit() -> void:
	var m := await duel()
	await lane(m,8.32,4.6)
	var a := m.wizard(0).f
	var f := m.wizard(1).f
	var d := (f.torso.global_position-a.torso.global_position).slide(Vector3.UP).normalized()
	var side := d.cross(Vector3.UP)
	var site := foot_of(a).lerp(foot_of(f),0.5)+side*2.31
	var hull := BoxShape3D.new()
	hull.size = Vector3(4.1,2.85,0.32) if absf(d.x)>absf(d.z) else Vector3(0.32,2.85,4.1)
	var wall := Breakable.make(m.court,"ac_low_wall","stone",site,0.0,hull,Vector3.UP*1.43,[],{},false)
	wall.has_chunk_model = false
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",site+Vector3.UP*1.23)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var id: int = c.prop.id
		aim_at(m,f.torso.global_position-side*2.0)
		if t.check(await until(HZ*2,func():return notes.has("departed")),"a genuine oblique shot spent one bank"):
			var hit: Dictionary = notes.bank
			t.check(hit.n==1 and hit.id==id and hit.after<hit.before,"same debit lost energy")
			var after: Vector3 = hit.incoming.bounce(hit.normal.normalized()).normalized()
			t.check(after.dot(notes.departed)>0.999 and hit.normal.dot(after)>0.09,"the surface alone supplies the next heading")
			await Kit.steps(self,HZ*2)
			t.check(notes.bank.n<=Tuning.i("combo.green_wood.bounces") and not notes.has("woven"),"bounded bank count and no summons")
	await Kit.close(self,m)


func test_contact_grips_a_live_foe_and_a_ground_cut_frees_their_actual_leg() -> void:
	var m := await duel()
	await lane(m,6.02,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("gripped")),"the sap reached the leg after the body hit"):
			var g: Node = c.bonds.live[0]
			t.check(hits.size()==1 and g.f==f and g.span<=Tuning.f("life.grip_s") and _slots(m,0)==0,"one grounded grip, no summoned body")
			c.blade(g.anchor-Vector3.RIGHT,g.anchor+Vector3.RIGHT,0.32)
			t.check(g.done and notes.has("freed"),"a blade across the tie releases it")
	await Kit.close(self,m)


func test_green_sap_closes_one_cut_and_does_not_hurt_the_ally() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	for b: Fighter in [m.wizard(0).f,f]:
		b.set_meta(&"duel_players",4)
		b.set_meta(&"duel_side",0)
	var hits := gravity_hits(m,f,ORDER)
	var p: VoxelPart = f.arm.L.fore
	var q: VoxelPart = f.arm.R.fore
	p.artery = 1.71
	q.artery = 1.21
	var before := _voxels(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("stitched")),"one actual support contact"):
			t.check((p.artery==0.0)!=(q.artery==0.0) and hits.is_empty() and before==_voxels(f),"only one cut closed without a chipped voxel")
			t.check(not notes.has("gripped") and not notes.has("pressure"),"no accidental knock or restraint")
	await Kit.close(self,m)


func test_fire_and_necromancy_take_the_real_body_in_flight() -> void:
	for answer: String in ["fire","necromancy"]:
		var m := await duel()
		await lane(m,9.27,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return is_instance_valid(c) and not c.thrown.is_empty()),"a real charge"):
				pairs_of(m).touch(answer,"bolt",c.thrown[0].pos)
				await Kit.steps(self,HZ)
				t.check(notes.has("burnt" if answer=="fire" else "seized") and hits.is_empty() and not notes.has("bank"),"countered timber cannot ricochet back")
		await Kit.close(self,m)


func test_a_raised_spring_does_not_evict_a_different_walker() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.8,5.0)
	var f := m.wizard(1).f
	var posts := []
	for i: int in Tuning.i("duel.max_summons"):
		var post := preload("res://scripts/duel/pairs/prop_drive.gd").Post.new()
		post.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
		m.court.add_child(post)
		posts.append(post)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f)+Vector3.LEFT*1.57)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		t.check(notes.has("post") and not is_instance_valid(c.post),"one spring and no phantom creature")
		t.check(await until(HZ*2,func():return not hits.is_empty()),"real furniture reached the foe")
		for post: Node in posts:
			t.check(is_instance_valid(post) and not post.is_queued_for_deletion() and post.has_meta(&"raised_by"),"the earlier cost and summon are intact")
	await Kit.close(self,m)


func test_real_bot_needs_a_slot_for_living_furniture_and_only_stock_for_one_throw() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,7.04,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"both orders present in the actual book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offers := func() -> Array:
			var available := []
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair in [ORDER,"life+animation"] and row.form=="bolt":
					available.append(row.pair)
			return available
		t.check(ORDER in offers.call() and "life+animation" in offers.call(),"one real prop and room for a walker")
		for i: int in Tuning.i("duel.max_summons"):
			var seat := Node.new()
			seat.set_meta(&"raised_by",m.wizard(1).f.get_instance_id())
			m.court.add_child(seat)
		t.check(ORDER in offers.call() and "life+animation" not in offers.call(),"a throw alone fits the available seats")
		await _no_chairs(m,me.pos)
		t.check(offers.call().is_empty(),"neither actor can borrow invisible stock")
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
