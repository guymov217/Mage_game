extends "res://tests/root_floor_kit.gd"
const ID := "twin_clasp"
const ORDER := "alchemy+metal"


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



func _link(case_: String) -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	var cloth := case_ in ["cloth","break_line","knock_out"]
	f.set_armor_pieces([] if cloth else ["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var id := f.get_instance_id()
		if cloth:
			if t.check(await until(HZ,func():return notes.get("pin_pair")==id) and c.pin_pairs.has(id) and is_zero_approx(f.armor_weight()),"one paid dart found a second pole without inventing armour"):
				var q: Dictionary = c.pin_pairs[id]
				var pin: SolidPieces.Piece = q.tip
				var wand := m.wizard(0).held_wand()
				t.check(hits.size()==1 and hits[0].part==pin.part and pin.part==q.p and pin in m.court.solid.lodged_on(f) and pin.owner_id==c.get_instance_id(),"the real metal tip stays on this injured part")
				t.check(q.other==null and is_instance_valid(wand) and q.wand==wand and not notes.has("clasp_snap"),"the caster's own held wand forms the other pole after warning")
				if case_=="break_line":
					var slab := StaticBody3D.new()
					var shape := CollisionShape3D.new()
					var box := BoxShape3D.new()
					box.size = Vector3(0.32,3.2,3.2)
					shape.shape = box
					slab.add_child(shape)
					slab.collision_layer = VoxelPart.LAYER_WORLD
					m.court.add_child(slab)
					slab.global_position = m.court.solid.world_xform(pin).origin.lerp(wand.tip_world(),0.5)
				elif case_=="knock_out":
					m.court.solid._fall_out(pin,true)
				if case_=="cloth":
					if t.check(await until(HZ,func():return notes.get("clasp_snap")==id),"a clear line pays one opposed tug"):
						t.check(not RuneTrap.claim_control(f,0.1) and c.used.has(id) and c.wand_spent,"one shared control charge, no replacement dart")
				else:
					await Kit.steps(self,HZ/4)
					t.check(not notes.has("clasp_snap") and not c.used.has(id),"losing an endpoint or line cancels before either impulse")
				t.check(pin.state!=SolidPieces.LODGED and not c.pin_pairs.has(id) and m.wizard(0).held_wand()==wand,"only this spent tip falls away, the held wand stays put")
			await Kit.steps(self,HZ/4)
			t.check(hits.size()==1 and not notes.has("coupled") and not notes.has("fixture"),"a real bead and no false garment")
		elif t.check(await until(HZ,func():return notes.get("coupled")==id),"the same body supplied both surfaces"):
			if t.check(c.pairs.has(id),"an active clasp"):
				var q: Dictionary = c.pairs[id]
				t.check(q.a.p!=q.b.p and q.a.f==f and q.b.f==f and q.gate.is_empty(),"two different attached parts and no external anchor")
				var at: Vector3 = q.b.p.to_global(q.b.lp)
				t.check(q.a.ad.get("forge_owner")==c.get_instance_id() and q.b.ad.get("forge_owner")==c.get_instance_id(),"both real pieces claimed")
				if case_=="lightning":
					c.spark(at+UP*0.04,0.4)
					t.check(notes.has("undone"),"touch the opposite pole to open both")
				elif case_=="reverse":
					c.unmake(at+UP*0.05,0.41)
					t.check(notes.has("undone"),"reversing the bead frees the wearer")
				elif case_=="replace":
					f.set_armor_pieces([])
					f.set_armor_pieces(["lorica","manica","greaves"])
					await Kit.steps(self,3)
				elif case_=="retire":
					c.retire()
				else:
					await Kit.steps(self,4)
					t.check(q.impulse>0.0 and not RuneTrap.claim_control(f,0.1),"internal opposed impulses and one immunity")
					await Kit.steps(self,HZ)
				t.check(not q.a.ad.has("forge_owner") and not q.b.ad.has("forge_owner"),"neither side keeps a lease")
				t.eq(hits.size(),1,"no second contact damage")
	await Kit.close(self,m)


func test_opposite_limb_moves_without_an_extra_hit() -> void:
	await _link("bind")


func test_remove_the_other_plate_and_re_equip() -> void:
	await _link("replace")


func test_lightning_opens_both_poles() -> void:
	await _link("lightning")


func test_reversed_bead_clears_the_whole_clasp() -> void:
	await _link("reverse")


func test_retirement_releases_both_owners() -> void:
	await _link("retire")


func test_bare_target_does_not_grow_a_clasp() -> void:
	await _link("cloth")
	await _link("break_line")
	await _link("knock_out")


func test_one_lorica_only_drags_to_unclaimed_iron() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	# Face the other way to expose the back of this one fitting.
	# A frontal shot can correctly lodge in the wand forearm instead.
	aim_at(m,f.torso.global_position+Vector3.RIGHT*6.0,1)
	await Kit.steps(self,45)
	var box := BoxShape3D.new()
	box.size = Vector3(0.32,1.91,0.32)
	var gate := Breakable.make(m.court,"ac_column","iron",foot_of(f)+Vector3.BACK*1.06,0.0,box,UP*0.96,[],{},false,2.0)
	await Kit.steps(self,5)
	var hits := gravity_hits(m,f,ORDER)
	# Aim at the live fitting at release, after the gesture.
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(ci.charged(),"bead read from the pen"):
		await Kit.close(self,m)
		return
	await Kit.steps(self,1)
	aim_at(m,f.torso.global_position+UP*0.07)
	await tap(m.court,ci.wand_hand())
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"bolt"):
		var id := f.get_instance_id()
		var notes: Dictionary = c.told
		var landed := await until(HZ*2,func():return notes.has("fixture"))
		var linked: bool = landed and is_instance_valid(c) and notes.get("fixture")==id and c.pairs.has(id)
		if t.check(linked,"the paid bead reached the only worn plate %s, part %s" % [notes.keys(),hits[0].part.name if hits.size()>0 else "no hit"]):
			t.check(hits.size()==1 and hits[0].part==f.torso,"the actual torso contact opened the clasp")
			var q: Dictionary = c.pairs[id]
			t.check(q.a.p==f.torso and q.b.is_empty() and q.gate.get("node")==gate,"one fitting can tug only toward the live fixture")
			await Kit.steps(self,4)
			t.check(q.impulse>0.0 and q.impulse<=float(c.cfg.weak_mps)+0.001,"one bounded external tug")
			gate.set_meta(&"ord_tk_held",m.wizard(0))
			await Kit.steps(self,3)
			t.check((not is_instance_valid(c) or not c.pairs.has(id)) and not q.a.ad.has("forge_owner") and hits.size()==1,"an intervening claim releases the existing fitting")
			gate.remove_meta(&"ord_tk_held")
	await Kit.close(self,m)
