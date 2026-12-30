extends "res://tests/dark_floor_kit.gd"
const ID := "treetop"
const ORDER := "nature+levitation"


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


func test_live_tree_rides_to_a_capped_peak_then_loses_real_height_once() -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var y := f.torso.global_position.y
	var gravity := f.torso.gravity_scale
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("lifted")),"one paid crown"):
			var expiry: float = RuneTrap._cc_until[id]
			var q: Dictionary = c.riders[id]
			if t.check(await until(HZ,func():return f.torso.global_position.y>y+1.71),"rider rose into the branches"):
				t.check(c.roots.has(q.stem) and q.stem.high>1.54 and m.court.solid.blade_walls.has(c),"living trunk in the projectile sweep")
				t.check(hits.size()==1 and not notes.has("landing"),"a single initial thorn wound")
			t.check(await until(HZ*3,func():return notes.has("landing")),"landing after release")
			await Kit.steps(self,9)
			t.check(float(notes.get("lost_height",0.0))>1.4 and float(notes.get("lost_height",INF))<=Tuning.f("combo.nature_levitation.height_m"),"actual capped descent")
			t.check(hits.size()==2 and RuneTrap._cc_until[id]==expiry and not f.has_meta(&"ord_treetop"),"one fall and one shared control")
			t.check(is_equal_approx(gravity,f.torso.gravity_scale) and f.torso.global_position.y<y+0.39,"no permanent suspension")
	await Kit.close(self,m)


func test_a_blade_parts_the_trunk_and_gravity_can_prevent_the_high_fall() -> void:
	for school: String in ["blades","gravity"]:
		var m := await duel()
		await lane(m,6.11,5.0)
		var f := m.wizard(1).f
		var y := f.torso.global_position.y
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("lifted")),"trunk grew"):
				var q: Dictionary = c.riders[f.get_instance_id()]
				var middle: Vector3 = q.stem.at+Vector3.UP*0.12
				pairs_of(m).touch(school,"cut" if school=="blades" else "blunt",middle)
				t.check(notes.has("cut" if school=="blades" else "grounded") and c.roots.is_empty() and c.riders.is_empty(),"separate early counter")
				await Kit.steps(self,HZ)
				t.check(f.torso.global_position.y<y+0.31 and not notes.has("landing") and hits.size()==1,"no unearned fall blow")
		await Kit.close(self,m)


func test_a_low_gallery_stops_the_crown_without_moving_a_roof() -> void:
	var m := await duel()
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	var roof := StaticBody3D.new()
	roof.collision_layer = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(2.5,0.22,2.5)
	var shape := CollisionShape3D.new()
	shape.shape = box
	roof.add_child(shape)
	m.court.add_child(roof)
	roof.global_position = f.head.global_position+Vector3.UP*(f.head.half_ext.y+0.58)
	var at := roof.global_position
	await Kit.steps(self,4)
	var y := f.torso.global_position.y
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("roof")),"branch reaches the actual overhang")
		await Kit.steps(self,HZ/2)
		t.check(f.torso.global_position.y<y+0.66 and roof.global_position==at,"no push through gallery")
		await Kit.steps(self,HZ*2)
		t.check(not notes.has("landing") and not f.has_meta(&"ord_treetop"),"too short for fall damage")
	await Kit.close(self,m)


func test_immune_shins_take_the_first_thorn_but_never_one_more_control() -> void:
	var m := await duel()
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	t.check(RuneTrap.claim_control(f,2.8),"prior control")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.get("pressure")==f.get_instance_id() and notes.has("thorn") and not notes.has("lifted"),"contact through immunity, no ride")
	await Kit.close(self,m)


func test_gravity_needs_a_clear_path_to_the_trunk_or_rider() -> void:
	var m := await duel()
	await lane(m,6.11,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ,func():return notes.has("lifted")),"a live rider on a real stem"):
			var foot: Vector3 = c.riders[id].stem.at+Vector3.UP*0.19
			var shape := BoxShape3D.new()
			shape.size = Vector3(1.94,2.55,0.13)
			Breakable.make(m.court,"ac_column","stone",foot+Vector3.FORWARD*0.63,0.0,shape,Vector3.UP*1.04,[],{},false,1.0)
			await Kit.steps(self,3)
			var hidden := foot+Vector3.FORWARD*1.09
			t.check(not c.sees(hidden,foot) and not c.sees(hidden,f.torso.global_position),"both endpoints are shielded")
			c.felt("gravity",hidden,1.14,1.0,c.ev.tip)
			t.check(c.riders.has(id) and not notes.has("grounded") and f.has_meta(&"ord_treetop"),"no remote release behind the slab")
			c.felt("gravity",foot,0.29,1.0,c.ev.tip)
			t.check(not c.riders.has(id) and notes.has("grounded") and not f.has_meta(&"ord_treetop"),"the exposed trunk releases its rider")
	await Kit.close(self,m)
