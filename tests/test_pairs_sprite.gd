extends "res://tests/root_floor_kit.gd"
const ID := "sprite"
const ORDER := "levitation+lightning"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _spark(case_: String) -> void:
	var m := await duel()
	await lane(m,6.21,2.6 if case_ in ["wet","dry"] else 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	if case_!="dry":
		m.casters[0].cast.connect(func(_ev: CastEvent): Matter.current.wet_part(f.torso,1.0), CONNECT_ONE_SHOT)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.gates.is_empty(),"a live drifting ball"):
		var notes: Dictionary = c.told
		if case_ in ["gravity","earth"]:
			c.felt(case_,c.gates[0].at,0.47,1.0,c.ev.tip)
		await Kit.steps(self,HZ*2)
		if case_=="gravity":
			t.check(hits.is_empty() and notes.has("dropped"),"a falling spark cannot reach the rival")
		elif case_=="wet":
			t.check(notes.has("shocked") and float(notes.get("spark_gap",0.0))>0.86,"the first arc crosses clear air before contact")
			t.check(hits.size()>=1 and hits.size()<=2 and hits[0].h.school=="lightning","one target cannot drain all the cells")
			t.check(int(notes.get("reserve",-1))>=1,"finite shared charge remains")
		else:
			t.check(hits.size()==1 and hits[0].h.school=="levitation","a contact thump and no ranged arc")
			if case_=="dry":
				t.check(notes.has("brush") and not notes.has("shocked"),"dry cloth still receives contact static")
			else:
				t.check(notes.has("discharged") and not notes.has("brush"),"earth drains the charge before contact")
	await Kit.close(self,m)


func test_wet_skin_takes_an_arc_before_the_ball_can_touch() -> void:
	await _spark("wet")


func test_dry_skin_needs_a_real_touch() -> void:
	await _spark("dry")


func test_gravity_drops_the_whole_orb() -> void:
	await _spark("gravity")


func test_earth_grounds_only_the_lightning() -> void:
	await _spark("earth")


func test_a_fan_has_a_shared_discharge_limit() -> void:
	var m := await duel()
	await lane(m,4.11,5.0)
	var f := m.wizard(1).f
	m.casters[0].cast.connect(func(_ev: CastEvent): Matter.current.wet_part(f.torso,1.0), CONNECT_ONE_SHOT)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.size()>=1 and hits.size()<=2 and notes.has("shocked"),"three sparks share the same victim limit")
	await Kit.close(self,m)


func test_gravity_does_not_pass_through_a_wall_to_the_sprite() -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"real moving sphere"):
		var q: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.7,2.36,0.11)
		Breakable.make(m.court,"ac_column","stone",q.at+Vector3.FORWARD*0.48,0.0,shape,Vector3.ZERO,[],{},false,1.0)
		await Kit.steps(self,3)
		var behind: Vector3 = q.at+Vector3.FORWARD*0.89
		t.check(not c.sees(behind,q.at) and behind.distance_to(q.at)<float(q.r)+0.69,"the sphere is in range but hidden by the slab")
		c.felt("gravity",behind,0.69,1.0,c.ev.tip)
		t.check(q.mode!="fall" and q in c.gates and not notes.has("dropped"),"no loss through cover")
		c.felt("gravity",q.at,0.23,1.0,c.ev.tip)
		t.check(q.mode=="fall" and notes.get("dropped",-1)==q.id,"a visible counter brings that same sphere down")
	await Kit.close(self,m)


func test_a_dry_steel_plate_conducts_before_contact() -> void:
	var m := await duel()
	await lane(m,6.21,2.6)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	await Kit.steps(self,6)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("shocked") and not hits.is_empty()),"the worn steel supplied the conductor")
		if not hits.is_empty():
			t.check(hits[0].h.school=="lightning" and float(notes.get("spark_gap",0.0))>0.86,"the first burn crossed open air")
		await Kit.steps(self,HZ)
		t.check(hits.size()<=2 and int(notes.get("reserve",-1))>=1,"one wearer cannot empty every cell")
	await Kit.close(self,m)


func test_a_real_pool_spends_a_charge_before_any_wizard() -> void:
	var m := await duel()
	await lane(m,8.13,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var water: Dictionary = pairs_of(m).water_floor.lay(Vector3(-1.87,0.02,5.41),0.53,8.0)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not water.is_empty(),"a real puddle in the approach"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("earthed")),"the spark actually reached water"):
			var point: Vector3 = notes.earthed
			t.check(point.distance_to(water.at)<0.19 and hits.is_empty() and not notes.has("pressure"),"water is a sink and never an opponent")
			t.eq(c.charge_left,Tuning.i("combo.sprite.charges")-1,"one lost cell in the shared reserve")
	await Kit.close(self,m)
