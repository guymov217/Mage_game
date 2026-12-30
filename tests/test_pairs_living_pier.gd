extends "res://tests/root_floor_kit.gd"
const ID := "living_pier"
const ORDER := "alchemy+nature"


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
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)



func _column(case_: String) -> void:
	var m := await duel()
	await lane(m,7.31,5.0)
	var f := m.wizard(1).f
	var spot := foot_of(f)-Vector3.RIGHT*2.46
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.61,2.61,1.99)
	var b := Breakable.make(m.court,"ac_low_wall","stone",spot,0.0,shape,UP*1.305,[],{},false,2.0)
	b.has_chunk_model = false
	b.masonry = true
	b.local_box = AABB(UP*1.305-shape.size*0.5,shape.size)
	var pid := b.pid
	var cs := b.whole_shape
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",spot+UP*1.28,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("trunk")),"a real bead lands on the upright stone"):
			t.check(hits.is_empty() and b.kind=="wood" and b.carrying and b.whole_shape==cs and b.pid==pid,"the same post bears its load and blocks the shot")
			var a := spot+UP*1.07-Vector3.RIGHT*0.35
			if t.check(c.stand.blocks.size()==1,"one shared canopy"):
				var roof: Breakable = c.stand.blocks.front().b
				t.check(roof.kind=="wood" and roof.whole_shape!=null and roof.global_position.y>spot.y+2.5,"a physical branch overhead")
				match case_:
					"chop":
						c.blade(a-Vector3.RIGHT*0.3,a,0.16)
						c.blade(a-Vector3.RIGHT*0.3,a,0.16)
						t.check(b.carrying and notes.get("notch")==1,"one sweep makes a single notch")
						await Kit.steps(self,int(HZ*0.37))
						c.blade(a-Vector3.RIGHT*0.3,a,0.16)
						t.check(notes.has("felled") and b.broken and not b.carrying,"the second cut goes through the support")
					"fire":
						c.flame(a,0.26)
						t.check(notes.has("ember") and b.carrying,"warning before a real failure")
						t.check(await until(HZ,func():return notes.has("felled")),"a burning support eventually falls")
					"reverse":
						b.hp -= 3.5
						var left := b.hp
						c.flame(a,0.26)
						c.unmake(a,0.4)
						await Kit.steps(self,HZ)
						t.check(b.kind=="stone" and b.hp==left and b.carrying and not notes.has("felled"),"reversal cancels the burn without repairing prior wear")
					_:
						c.retire()
						t.check(b.kind=="stone" and b.carrying and not b.has_meta(&"ord_living_pier"),"clean restoration")
				t.check(not is_instance_valid(roof) or roof.broken,"no unsupported branch survives")
	await Kit.close(self,m)


func test_support_carries_until_a_second_chop() -> void:
	await _column("chop")


func test_reversal_prevents_failure_without_repairing_support() -> void:
	await _column("reverse")


func test_fire_delays_a_real_collapse() -> void:
	await _column("fire")


func test_the_branch_cleanup_preserves_the_host() -> void:
	await _column("retire")


func _ankle(other: bool) -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("gripped")),"a landed bead grips on open ground") and t.check(c.grips.size()==1,"single active grip"):
			var q: Dictionary = c.grips.front()
			t.check(hits.size()==1 and q.p==hits.front().part and RuneTrap.has_status(f,"rooted"),"the binding belongs to this exact blow")
			if other:
				var later := RuneTrap.clock()+1.2
				RuneTrap._status[q.id]["rooted"] = later
				c.retire()
				t.eq(RuneTrap._status[q.id]["rooted"],later,"an independent later effect remains")
			else:
				c.blade(q.at+UP*0.11-Vector3.RIGHT*0.39,q.at+UP*0.11+Vector3.RIGHT*0.39,0.14)
				t.check(c.grips.is_empty() and not RuneTrap.has_status(f,"rooted"),"cut the live strand to leave")
	await Kit.close(self,m)


func test_open_ground_still_has_a_cuttable_grip() -> void:
	await _ankle(false)


func test_a_newer_root_survives_old_cleanup() -> void:
	await _ankle(true)


func test_a_round_courtyard_column_returns_to_its_original_marble() -> void:
	var m := await duel()
	await lane(m,7.31,5.0)
	var f := m.wizard(1).f
	var spot := foot_of(f)-Vector3.RIGHT*2.46
	var shaft := CylinderShape3D.new()
	shaft.radius = 0.32
	shaft.height = 4.5
	var b := Breakable.make(m.court,"ac_column","marble",spot,0.0,shaft,UP*2.25,[],{},false,Tuning.f("cover.column_hp_mul"))
	# This test exercises the intact cylindrical collider. A fracture
	# template replaces it by a set of convex rubble pieces on contact.
	b.has_chunk_model = false
	b.topples = true
	b.solid_rubble = true
	var pid := b.pid
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",spot+UP*1.28)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("trunk")==b),"the real round marble surface accepted the bead"):
			t.check(b.kind=="wood" and b.pid==pid and b.carrying and b.whole_shape.shape==shaft,"one unchanged load-bearing shape")
			var corner := spot+UP*0.95+Vector3(-0.315,0.0,0.315)
			t.check(not c._touches(b,corner,0.04).is_finite(),"an empty corner of the bounds is not timber")
			var hp := b.hp
			c.unmake(spot+UP*1.13+Vector3.LEFT*0.37,0.12)
			t.check(b.kind=="marble" and b.hp==hp and b.pid==pid and not b.has_meta(&"ord_living_pier") and b.carrying,"undo keeps the original material, wear and support")
	await Kit.close(self,m)
