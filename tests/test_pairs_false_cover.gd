extends "res://tests/dark_floor_kit.gd"
const ID := "false_cover"
const ORDER := "illusion+earth"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_the_real_projectile_can_be_turned_by_air() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.46,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one physical missile"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel.normalized()
		pairs_of(m).touch("air","bolt",p.pos)
		t.check(notes.has("diverted") and old.dot(p.vel.normalized())<0.81,"real trajectory turned")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"the original aim cannot still wound him")
	await Kit.close(self,m)


func _through(m: DuelMatch,point: Vector3,d: Vector3) -> Dictionary:
	var at := point+UP*0.64
	var ray := PhysicsRayQueryParameters3D.create(at-d*0.51,at+d*0.51,VoxelPart.LAYER_WORLD)
	return m.court.get_world_3d().direct_space_state.intersect_ray(ray)


func test_three_false_slabs_leave_the_line_open_and_one_solid_slab_stops_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.78,5.0)
	var spot := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.51)
	var c := await cast_pair(m,BOOK[ID],"bolt",spot)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.thrown.size()==1 and c.flights.size()==3,"a single real projectile")
		if t.check(await until(HZ,func():return notes.has("solid")),"a real landing"):
			await Kit.steps(self,3)
			var d: Vector3 = c.flat_aim()
			t.check(c.slab.masonry and c.origins.size()==3 and _through(m,c.face_at,d).get("collider")==c.slab,"the real slab blocks a physical query")
			for point: Vector3 in c.origins:
				t.check(_through(m,point,d).is_empty(),"a phantom gives no cover")
			pairs_of(m).touch("light","flash",c.origins[0]+UP*0.48)
			t.check(notes.has("shown") and c.origins.is_empty() and _through(m,c.face_at,d).get("collider")==c.slab,"Light dispels only the false shelter")
	await Kit.close(self,m)


func test_the_real_rock_hurts_once_before_the_cover_rises() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.43,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return not hits.is_empty()),"the real rock hit"):
			await Kit.steps(self,HZ/2)
			t.check(notes.has("solid") and notes.get("pressure")==f.get_instance_id(),"physical cover and pressure")
			t.check(hits.size()==1 and hits[0].h.school=="earth" and hits[0].h.momentum()<=cap+0.001 and hits[0].h.momentum()>=Tuning.f("combo.min_body_impact"),"one real bounded impact")
	await Kit.close(self,m)


func test_expiry_removes_both_the_body_and_the_wall_slot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.79,5.0)
	var spot := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.51)
	var c := await cast_pair(m,BOOK[ID],"wall",spot)
	if windy_paid(c,ID,"wall") and t.check(is_instance_valid(c.slab) and is_instance_valid(c.claim),"one standing wall"):
		var at: Vector3 = c.face_at
		var d: Vector3 = c.flat_aim()
		var slab: Breakable = c.slab
		var slot: SpellFx = c.claim
		await Kit.steps(self,ceili(Tuning.f("combo.illusion_earth.s")*HZ)+7)
		t.check(not is_instance_valid(slab) and not is_instance_valid(slot) and _through(m,at,d).is_empty(),"the lane is open again")
	await Kit.close(self,m)


func test_stone_armor_uses_the_wearers_current_geometry_without_an_extra_wall() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.82,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.gear.size()==3,"three silent armor images"):
		for image: Node3D in c.gear:
			t.check(image._caster==f and not is_instance_valid(image._light) and image.find_children("*","CollisionObject3D",true,false).is_empty(),"wearer's robe and wand only")
		t.check(not is_instance_valid(c.claim) and not is_instance_valid(c.slab),"no invisible cover")
		pairs_of(m).touch("light","flash",c.gear[0].global_position)
		t.check(c.gear.is_empty() and c.coat>0.0 and c.struck.is_empty(),"revealing deceits leaves the actual Imbue alone")
	await Kit.close(self,m)
