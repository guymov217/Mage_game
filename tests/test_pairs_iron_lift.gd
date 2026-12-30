extends "res://tests/root_floor_kit.gd"
const ID := "iron_lift"
const ORDER := "levitation+metal"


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


func _plate(case_: String) -> void:
	var m := await duel()
	await lane(m,5.76,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([] if case_=="cloth" else ["lorica","manica"])
	if case_!="cloth":
		# A front-facing wand hand parks the Bolt before the chest can
		# enter the column. Present the back of the worn lorica.
		aim_at(m,f.torso.global_position+Vector3.RIGHT*3.0,1)
		await Kit.steps(self,HZ)
	await Kit.steps(self,6)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="cloth":
			await Kit.steps(self,2*HZ)
			t.check(hits.size()==1 and not notes.has("on_toes"),"cloth takes the body without the column hold")
		elif t.check(await until(HZ*2,func():return notes.has("on_toes")),"real iron pulls on its wearer"):
			var dash := DuelDodge.of_fighter(f)
			var s: Dictionary = c.toes[f.get_instance_id()]
			t.check(s.f==f and s.p.fighter==f and c._under(s.gate,f,s.p),"worn iron is inside this live column")
			t.check(f.get_meta(&"ord_iron_lift")==c and f.get_meta(&"ord_brace_gap")==c,"the same receiver owns both restrictions")
			t.check(notes.has("lift") and s.kg>0.0 and not m.wizard(1).jump(),"weighted plate tugs upward with no jump")
			if is_instance_valid(dash):
				t.check(not dash.can_dash(),"no dash while the plate is suspended")
			match case_:
				"strip": f.set_armor_pieces([])
				"gravity","lightning": c.felt(case_,s.gate.at,0.38,1.0,c.ev.tip)
				"retire": c.retire()
			await Kit.steps(self,3)
			t.check(not f.has_meta(&"ord_iron_lift") and not f.has_meta(&"ord_brace_gap"),"the carrier releases both restrictions together")
	await Kit.close(self,m)


func test_undressed_wizards_do_not_have_a_magnetic_brace() -> void:
	await _plate("cloth")


func test_shedding_plate_restores_footwork() -> void:
	await _plate("strip")


func test_lightning_demagnetises_the_column() -> void:
	await _plate("lightning")


func test_gravity_drops_the_orb_not_the_player() -> void:
	await _plate("gravity")


func test_retirement_releases_both_tags() -> void:
	await _plate("retire")


func test_the_coat_carries_iron_without_deleting_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.4,5.0)
	var f := m.wizard(0).f
	f.set_armor_pieces(["lorica","manica"])
	await Kit.steps(self,4)
	var kg := f.carried_kg()
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		t.check(f.carried_kg()<kg and f.armor_weight()>0.0,"movement sees less load without stripping the plate")
		c.retire()
		t.check(is_equal_approx(kg,f.carried_kg()) and not f.has_meta(&"ord_iron_lift_coat"),"the original load returns")
	await Kit.close(self,m)


func test_gravity_does_not_pass_through_a_wall_to_the_iron_lift() -> void:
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


func test_ev_bare_lift_slot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.4,5.0)
	var f := m.wizard(0).f
	await Kit.steps(self,4)
	var kg := f.carried_kg()
	var bare := func() -> bool:
		var cells := f.armor_cells(f.by_name.keys())
		return cells.on==0 and cells.all==0 and is_zero_approx(f.armor_weight()) and is_equal_approx(kg,f.carried_kg()) and not f.has_meta(&"ord_iron_coat")
	t.check(bare.call() and not f.has_meta(&"ord_iron_lift_coat"),"ordinary wizard, neither spell active")
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		t.check(c.source==f and c.ev.caster==m.wizard(0) and c.ev.mana_before>c.ev.mana_after and c.coat>0.0,"paid Iron Lift on the original wand hand")
		t.check(f.get_meta(&"ord_iron_lift_coat",null)==c and is_zero_approx(c.iron_kg(f)) and bare.call(),"Iron Lift alone grants no weight or protection")
		print("EV_BARE_LIFT ",kg," ",f.carried_kg()," ",f.armor_weight()," ",c.cast_id)
		c.retire()
		t.check(bare.call() and not f.has_meta(&"ord_iron_lift_coat"),"ordinary load restored, no residual tags")
	await Kit.close(self,m)
