extends "res://tests/root_floor_kit.gd"
const ID := "mercury_cuff"
const ORDER := "alchemy+psychic"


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



func _bead(case_: String) -> void:
	var m := await duel()
	await lane(m,6.47,5.0)
	var f := m.wizard(1).f
	if case_=="strip":
		f.set_armor_pieces(["lorica","manica","greaves"])
	else:
		t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"ordinary unarmored wizard")
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var mass := {}
	for p: VoxelPart in f.parts:
		mass[p] = p.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("sloshing")),"visible bead reaches the approaching wearer") and t.check(c.coats.has(f.get_instance_id()),"one live cuff"):
			var q: Dictionary = c.coats[f.get_instance_id()]
			var a: Dictionary = q.layers.front()
			var p: VoxelPart = a.p
			t.check(hits.size()==1 and hits.front().part==p and q.layers.size()==1,"one real payment, one hit and one affected part")
			t.check(p.mass>float(mass[p]) and c.conductor(f)==p,"the covered limb is heavier and conductive")
			if case_!="strip":
				t.check(a.cell.is_empty() and is_instance_valid(a.cloth) and a.cloth==ClothLayer.surface(p,false) and a.cloth.is_cloth(a.seed) and a.cloth.over_live(a.seed) and not a.cloth.opened(a.seed),"the cuff anchors on surviving cloth of the struck limb")
				t.check(is_equal_approx(p.mass,float(mass[p])+float(a.kg)) and float(a.kg)<=float(c.cfg.cap_kg),"the single capped load is measurable on that limb")
			match case_:
				"light":
					c.felt("light",p.global_position,0.23,1.0,c.ev.tip)
					t.check(not q.awake and p.mass>float(mass[p]) and notes.has("cleared"),"light stills only the pull")
					c.unmake(p.global_position,0.24)
				"lag":
					a.last = p.linear_velocity-Vector3.RIGHT*0.9
					a.lag = Vector3.ZERO
					c._lag(a,q,0.012)
					t.check(a.swing.x<0.0 and q.kicks>0.0 and q.kicks<=float(c.cfg.total_mps),"visible slosh lags acceleration under one spending cap")
					c.retire()
				"behind":
					var w := m.wizard(1)
					var old := w.face_yaw
					w.face_yaw = old+PI
					await Kit.steps(self,2)
					t.check(q.awake,"turning after a seen bead cannot undo the past")
					w.face_yaw = old
					c.retire()
				"pool":
					t.check(await until(HZ*3,func():return notes.has("poured")),"silver drops to real floor")
					if t.check(not c.pools.is_empty(),"a finite conductive puddle"):
						var drop: Dictionary = c.pools.front()
						c.spark(drop.at+UP*0.15,0.24)
						var stamp := float(drop.lit)
						await Kit.steps(self,3)
						c.spark(drop.at+UP*0.15,0.24)
						t.check(drop.spent and stamp==drop.lit and hits.size()==1,"one current and no second wound")
				"tear":
					if t.check(is_instance_valid(a.cloth) and a.cloth.open_cell(a.seed),"the actual supporting thread tears"):
						await Kit.steps(self,3)
						t.check(not is_instance_valid(c) or c.conductor(f)==null,"no silver reaches through a missing thread")
				"strip":
					t.check(not a.cell.is_empty() and c.liquid(p,a.cell.ad),"only this real plate loses cutting resistance")
					f.set_armor_pieces([])
					await Kit.steps(self,3)
				_:
					c.retire()
			t.check(not p.has_meta(&"ord_tincture_piece") and not f.has_meta(&"ord_mercury_cuff") and is_equal_approx(p.mass,float(mass[p])),"no stale physical load")
	await Kit.close(self,m)


func test_light_clears_the_mind_then_reverse_clears_the_mass() -> void:
	await _bead("light")


func test_local_acceleration_is_opposed() -> void:
	await _bead("lag")


func test_turning_after_landing_does_not_clear_an_active_cuff() -> void:
	await _bead("behind")


func test_the_pool_can_conduct_once() -> void:
	await _bead("pool")


func test_unequip_the_real_fitting() -> void:
	await _bead("tear")
	await _bead("strip")


func test_retire_returns_only_the_added_mass() -> void:
	await _bead("retire")


func test_unseen_bead_weights_one_piece_without_inverting_or_leaking_to_a_new_fitting() -> void:
	await _rear_cuff(false)
	await _rear_cuff(true)


func _rear_cuff(plate: bool) -> void:
	var m := await duel()
	await lane(m,6.47,5.0)
	var w := m.wizard(1)
	var f := w.f
	var away := f.torso.global_position-m.wizard(0).f.torso.global_position
	w.face_yaw = atan2(away.x,away.z)
	m.inputs[1].cam.yaw = w.face_yaw
	if plate:
		f.set_armor_pieces(["lorica","manica","greaves"])
	else:
		t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"ordinary unarmored wizard")
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var mass := {}
	for p: VoxelPart in f.parts:
		mass[p] = p.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return c.told.has("weight")),"a rear bead landed"):
		var q: Dictionary = c.coats[f.get_instance_id()]
		var p: VoxelPart = q.layers.front().p
		var arc := preload("res://scripts/duel/pairs/plate_arc.gd")
		t.check(hits.size()==1 and hits.front().part==p and p.mass>float(mass[p]) and arc.plate(f)==p,"the exact heavy piece conducts")
		w.face_yaw += PI
		p.apply_central_impulse(Vector3.RIGHT*p.mass*0.67)
		await Kit.steps(self,6)
		t.check(not q.awake and is_zero_approx(float(q.kicks)) and not c.told.has("sloshing"),"looking back later never buys inversion")
		if plate:
			f.set_armor_pieces([])
		else:
			var thread: Dictionary = q.layers.front()
			if t.check(thread.cell.is_empty() and is_instance_valid(thread.cloth) and thread.cloth==ClothLayer.surface(p,false),"rear current belongs to this garment"):
				t.check(thread.cloth.open_cell(thread.seed),"a torn thread ends the conductor")
				t.check(arc.plate(f)==null and c.conductor(f)==null,"no current survives the tear, even before the next step")
		await Kit.steps(self,3)
		t.check(arc.plate(f)==null and is_equal_approx(p.mass,float(mass[p])) and c.conductor(f)==null,"no phantom silver after the real fitting falls")
	await Kit.close(self,m)
