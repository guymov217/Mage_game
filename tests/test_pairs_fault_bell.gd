extends "res://tests/root_floor_kit.gd"
const ID := "fault_bell"
const ORDER := "gravity+sound"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_full_warning_roof_and_escape() -> void:
	await gravity_warning(ID,ORDER)



func _slab(m: DuelMatch,at: Vector3,mat: String) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.29,0.043,1.29)
	var b := Breakable.make(m.court,"ac_low_wall",mat,at,0.0,shape,UP*0.024,[],{},false,2.8)
	b.has_chunk_model = false
	b.local_box = AABB(UP*0.024-shape.size*0.5,shape.size)
	b.masonry = true
	return b


func _span(case_: String) -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"actual warning"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.marks.front().at
		var house := Structure.new()
		var original := Structure.current
		m.court.add_child(house)
		var a := _slab(m,at,"stone")
		var b := _slab(m,at+Vector3.BACK*1.3,"glass" if case_=="brittle" else "stone")
		var d := _slab(m,at-Vector3.BACK*1.3,"stone")
		var e := _slab(m,at+Vector3.BACK*2.6,"stone")
		var root := house.register(a,PackedInt32Array(),1,-1,true)
		var child := house.register(b,PackedInt32Array([root]),1)
		house.register(d,PackedInt32Array(),1,-1,true)
		house.register(e,PackedInt32Array([child]),1)
		t.check(house.finalize().is_empty(),"all real graph nodes start supported")
		var hp := a.hp
		var near_hp := b.hp
		if case_=="weak":
			a.hp = 1.0
		if case_=="air":
			c.gust(at+UP*0.44,0.38)
		if case_=="move":
			f.teleport(at+Vector3.BACK*1.57,true)
		await Kit.steps(self,int(HZ*0.23))
		t.check(hits.is_empty() and not notes.has("weakened"),"no premature contact")
		if t.check(await until(HZ,func():return notes.has("landed")),"the marked surface is reached"):
			await Kit.steps(self,2)
			if case_=="air":
				t.check(notes.has("muffled") and a.hp==hp and b.hp==near_hp and hits.size()==1 and not notes.has("rung"),"air removes the echo but leaves the real weight")
			elif case_=="weak":
				t.check(house.state[root]==Structure.GONE and house.state[child]==Structure.CREAK,"the original graph discovers the unsupported slab")
			elif case_=="brittle":
				t.check(notes.has("shattered") and house.state[child]==Structure.GONE,"connected glass shatters")
			elif case_=="move":
				t.check(hits.size()==1 and notes.has("rung"),"moving out of direct radius onto the joined slab leaves one local jolt")
			else:
				t.check(a.hp<hp and b.hp<near_hp and hits.size()==1,"one body receipt, primary and adjacent mortar touched")
				if case_=="independent":
					t.check(d.hp==d.hp_max and e.hp==e.hp_max,"neither a geometric neighbour nor a second graph hop rings")
		Structure.current = original
	await Kit.close(self,m)


func test_ordinary_connected_support() -> void:
	await _span("joined")


func test_only_one_graph_edge_and_no_geometric_jump() -> void:
	await _span("independent")


func test_weak_support_causes_normal_creak() -> void:
	await _span("weak")


func test_one_connected_glass_tile_breaks() -> void:
	await _span("brittle")


func test_air_muffles_only_the_echo() -> void:
	await _span("air")


func test_foot_on_the_joined_slab_takes_a_single_jolt() -> void:
	await _span("move")


func test_air_at_the_queued_weight_cancels_the_echo_only() -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"a paid overhead warning"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.marks.front().at
		var slab := _slab(m,at,"stone")
		var hp := slab.hp
		var arrived := []
		c.body_affected.connect(func(other: Fighter):
			if other==f and c.pending.size()==1:
				arrived.append(c.pending.keys().front())
				c.gust(at+UP*0.45,0.32))
		t.check(await until(HZ,func():return not hits.is_empty()),"the actual weight still hit")
		t.check(hits.size()==1 and arrived.size()==1 and hits.front().h.get_instance_id()==arrived.front(),"the exact pending event still landed")
		t.check(notes.has("muffled") and not notes.has("rung") and not notes.has("weakened") and slab.hp==hp,"no delayed daze or transmitted erosion")
	await Kit.close(self,m)
