extends "res://tests/root_floor_kit.gd"
const ID := "marble_gaze"
const ORDER := "psychic+alchemy"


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



func _coat(case_: String) -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	if case_=="replace":
		f.set_armor_pieces(["lorica","manica","greaves"])
	else:
		t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"ordinary unarmored wizard")
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var kg := f.torso.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("collar")),"a real brow contact starts the collar") and t.check(c.statues.has(f.get_instance_id()),"a living statue"):
			var q: Dictionary = c.statues[f.get_instance_id()]
			t.check(hits.size()==1 and q.layers.size()==1 and q.layers.front().p==f.torso and f.torso.mass>kg,"one impact and one heavy collar")
			if hits.size()==1:
				var brow := preload("res://scripts/duel/pairs/psychic_sight.gd").brow(f)
				t.check(hits[0].part==brow and hits[0].h.momentum()>0.0 and hits[0].h.school=="psychic","the real brow was struck before the collar grew")
			if case_!="replace" and q.layers.size()==1:
				var collar: Dictionary = q.layers.front()
				t.check(collar.cell.is_empty() and is_instance_valid(collar.cloth) and collar.cloth==ClothLayer.surface(f.torso,false) and collar.cloth.is_cloth(collar.seed) and collar.cloth.over_live(collar.seed) and not collar.cloth.opened(collar.seed),"the collar holds only on the live robe")
				t.check(is_equal_approx(f.torso.mass,kg+float(collar.kg)) and float(collar.kg)<=float(c.cfg.cap_kg),"one capped collar load")
			match case_:
				"spread":
					t.check(await until(2*HZ,func():return notes.has("layer")),"another piece while looking")
					t.check(q.layers.size()==2 and q.layers[1].p!=f.torso and hits.size()==1,"a different limb without a second hit")
					c.unmake(f.torso.global_position,0.26)
				"turn":
					var w := m.wizard(1)
					var old := w.face_yaw
					w.face_yaw = old+PI
					c._spread(q,0.008)
					w.face_yaw = old
					await Kit.steps(self,int(HZ*1.27))
					t.check(notes.has("averted") and q.layers.size()==1 and not notes.has("layer"),"one glance away stops later spread")
					c.retire()
				"break":
					var res := f.apply_hit(f.torso,{"type":"blunt","point":f.torso.global_position,"dir":Vector3.RIGHT,"impulse":12.0})
					t.check(res.get("armor_mat","")=="marble" and res.get("blocked",false) and res.removed.is_empty(),"a single marble part breaks in place of skin")
				"tear":
					var layer: Dictionary = q.layers.front()
					if t.check(is_instance_valid(layer.cloth) and layer.cloth.open_cell(layer.seed),"the supporting garment cell tears"):
						await Kit.steps(self,4)
				"replace":
					f.set_armor_pieces([])
					f.set_armor_pieces(["lorica"])
					await Kit.steps(self,4)
				"light":
					t.check(not c.shell(f.torso,"blunt",0.2) and not c.shell(f.torso,"edge",27.0),"minor pressure and an edge cannot blunt-break marble")
					c.unmake(f.torso.global_position,0.25)
				_:
					c.retire()
			t.check(is_equal_approx(f.torso.mass,kg) and not f.has_meta(&"ord_marble_view") and not f.torso.has_meta(&"ord_tincture_piece"),"no stale weight or watcher")
	await Kit.close(self,m)


func test_a_full_look_reaches_a_second_limb() -> void:
	await _coat("spread")


func test_turn_away_to_end_the_spread() -> void:
	await _coat("turn")


func test_actual_blunt_contact_removes_only_a_layer() -> void:
	await _coat("break")


func test_weight_follows_the_real_garment() -> void:
	await _coat("tear")
	await _coat("replace")


func test_no_crack_on_soft_or_sharp_contact() -> void:
	await _coat("light")


func test_early_retirement_restores_load() -> void:
	await _coat("retire")


func test_paid_collar_stops_on_lost_sight_and_only_releases_its_own_load() -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"ordinary unarmored wizard")
	await Kit.steps(self,4)
	var before := f.torso.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return c.told.has("collar")),"first paid gaze"):
		var mid := f.torso.global_position.lerp(m.wizard(0).f.torso.global_position,0.5)
		var cover := BoxShape3D.new()
		cover.size = Vector3(1.6,3.08,1.6)
		var slab := Breakable.make(m.court,"ac_low_wall","stone",mid,0.0,cover,Vector3.ZERO,[],{},false,1.0)
		var q: Dictionary = c.statues.get(f.get_instance_id(),{})
		await Kit.steps(self,int(HZ*1.08))
		t.check(is_instance_valid(slab) and not slab.broken and q.get("layers",[]).size()==1 and not c.told.has("layer"),"no creeping through a wall after losing sight")
		f.torso.mass += 0.22
		c.retire()
		t.check(is_equal_approx(f.torso.mass,before+0.22) and not f.has_meta(&"ord_marble_view"),"the independent load stays on the original body")
	await Kit.close(self,m)
