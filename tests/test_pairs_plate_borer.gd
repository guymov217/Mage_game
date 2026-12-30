extends "res://tests/conductor_kit.gd"
const ID := "plate_borer"
const ORDER := "metal+arcane"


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


func _plate(case_: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	# The bronze galea leaves the jaw open. Use the armourer's steel
	# face grille, with a nonferrous cuirass underneath. The slug
	# keeps its actual homing, flight and first collision.
	var suit := ["murmilloHelm","goldLorica"] if case_=="plate" else ["lorica","manica","greaves"]
	f.set_armor_pieces([] if case_=="cloth" else suit)
	await Kit.steps(self,5)
	var cells := int(f.armor_cells(f.by_name.keys()).on)
	var hits := gravity_hits(m,f,ORDER)
	var aim := f.torso.global_position
	if case_=="plate":
		aim = f.head.global_position + Vector3.UP*0.125*f.S
	var c := await cast_pair(m,BOOK[ID],"bolt",aim)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var metal := {}
		if case_=="plate":
			c.body_affected.connect(func(target: Fighter):
				if target!=f:
					return
				for row: Dictionary in m.court.hits._q:
					if row.f!=f or row.get("cast",-1)!=c.cast_id or row.ev.get_meta(&"pair","")!=ORDER:
						continue
					var part: VoxelPart = row.part
					var local := part.to_local(row.ev.point)
					var radius := Tuning.f("combo.piercing_slug.hole_m")*f.S
					for cell: Array in f._armor_near(part,local,radius):
						if ClashSound.is_metal(cell[0].mat) and not Fighter._cosmetic(cell[0].id):
							metal.assign({"part":part,"ev":row.ev,"ad":cell[0],"i":cell[1]})
							break
					print("BORE spot ",part.part_name," local ",local," metal ",not metal.is_empty()),CONNECT_ONE_SHOT)
		if case_ in ["space","lightning"] and t.check(not c.thrown.is_empty(),"a flying force nail"):
			var piece: SolidPieces.Piece = c.thrown.front()
			if case_=="space":
				c.felt("space",piece.pos,0.37,1.0,c.ev.tip)
			else:
				c.spark(piece.pos,0.37)
		await Kit.steps(self,HZ)
		var left := int(f.armor_cells(f.by_name.keys()).on)
		if case_ in ["space","lightning"]:
			t.check(hits.is_empty() and left==cells and not notes.has("opening"),"the plate survives an intercepted projectile")
			t.check(notes.has("swallowed" if case_=="space" else "bent"),"distinct carrier counter")
		elif case_=="cloth":
			t.check(hits.size()==1 and notes.has("bare") and not notes.has("pierced"),"bare skin receives a normal iron blow")
		elif t.check(notes.has("pierced") and hits.size()==1,"an accepted plate contact drills a real hole"):
			t.check(left<cells and int(notes.opening)<=12 and cells-left>=int(notes.opening),"bounded real armour loss")
			var p: VoxelPart = hits[0].part
			t.check(metal.get("part")==p and metal.ev==hits[0].h and metal.ad.id in ["goldLorica","murmilloHelm"] and metal.ad.mat in ["gold","steel"] and metal.ad.on[metal.i]==0,"an intact cell at this contact was removed")
			t.check(notes.pierced==p.part_name and hits[0].h.school=="metal","the same part takes the body hit")
			t.check(hits[0].h.has_meta(&"ord_plate_bore"),"only the paid force slug has a drill receipt")
			var after_first := left
			if is_instance_valid(c):
				c.bore_contact(f,p,hits[0].h,{"point":p.global_position,"impulse":1.0})
				t.eq(f.armor_cells(f.by_name.keys()).on,after_first,"a consumed receipt cannot bore twice")
	await Kit.close(self,m)


func test_an_actual_plate_is_opened_at_the_contact() -> void:
	await _plate("plate")


func test_a_cloth_target_gets_no_free_plate_damage() -> void:
	await _plate("cloth")


func test_space_swallows_the_flying_nail() -> void:
	await _plate("space")


func test_lightning_deflects_the_shot_before_impact() -> void:
	await _plate("lightning")


func test_ordinary_iron_never_receives_the_drill_receipt() -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	var hits := gravity_hits(m,f,"metal+levitation")
	var c := await cast_pair(m,BOOK["keel"],"bolt",f.torso.global_position)
	if windy_paid(c,"keel","bolt"):
		t.check(await until(HZ,func():return not hits.is_empty()),"comparison slug lands")
		t.check(hits.size()==1 and not hits[0].h.has_meta(&"ord_plate_bore"),"ordinary iron still respects plate")
	await Kit.close(self,m)


func test_imbue_checks_the_owner_of_a_received_hit() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func _blocked_bore(guard: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,5)
	var cells := int(f.armor_cells(f.by_name.keys()).on)
	var evidence := {}
	var result := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,part: VoxelPart,res: Dictionary):
		if target==f and h.get_meta(&"pair","")==ORDER and h.has_meta(&"ord_plate_bore"):
			result.append({"res":res,"ev":h,"part":part}))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var previous := f.untouchable
		# The projectile has to earn a real queued body contact. Stage
		# the defender independently before Fighter tests that impact.
		var observe := func(target: Fighter) -> void:
			if target!=f:
				return
			for row: Dictionary in m.court.hits._q:
				if row.f!=f or row.get("cast",-1)!=c.cast_id or row.ev.get_meta(&"pair","")!=ORDER:
					continue
				evidence["ev"] = row.ev
				evidence["part"] = row.part
				if guard=="stone":
					evidence["set"] = Stone.petrify(f,"torso",-1,null,true) and row.part.stone
				elif guard=="shield":
					var side := "L" if f.weapons.L==null else "R"
					if f.weapons[side]!=null:
						return
					f.equip(side,Data.preset("roundShield"))
					var shield: Weapon = f.weapons[side]
					if not is_instance_valid(shield) or not shield.is_shield or shield.holder!=f:
						return
					var box := shield.local_box()
					var center: Vector3 = row.ev.point-SpellHits.dir_of(row.ev)*0.26*f.S
					shield.global_position = center-shield.global_basis*box.get_center()
					evidence["set"] = box.has_point(shield.to_local(center))
				else:
					f.untouchable = true
					evidence["set"] = f.untouchable
				return
		c.body_affected.connect(observe,CONNECT_ONE_SHOT)
		var arrived := await until(HZ,func():return not result.is_empty())
		f.untouchable = previous
		t.check(evidence.get("set",false),guard+" prepared against an actual queued contact")
		if t.check(arrived and result.size()==1,guard+" one paid impact entered the body resolver"):
			t.check(result[0].ev==evidence.get("ev") and result[0].part==evidence.get("part"),guard+" identical receipt and part")
			t.check(result[0].res.get("blocked",false) and bool(result[0].res.get("stone",false))==(guard=="stone"),guard+" normal body rejection")
		t.check(cells>0 and f.armor_cells(f.by_name.keys()).on==cells,guard+" real plates survived the rejected blow")
		t.check(not notes.has("pierced") and not notes.has("opening") and not notes.has("bare"),guard+" no drilling before body acceptance")
	await Kit.close(self,m)


func test_untouchable_body_rejects_the_drill() -> void:
	await _blocked_bore("untouchable")


func test_petrified_part_rejects_the_drill() -> void:
	await _blocked_bore("stone")


func test_physical_shield_rejects_the_drill() -> void:
	await _blocked_bore("shield")
