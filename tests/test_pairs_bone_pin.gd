extends "res://tests/root_floor_kit.gd"
const ID := "bone_pin"
const ORDER := "metal+life"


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


func _same(m: DuelMatch) -> void:
	for body: Fighter in [m.wizard(1).f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)


const Arc := preload("res://scripts/duel/pairs/pulse_arc.gd")
const Sense := preload("res://scripts/duel/pairs/iron_sense.gd")


func _fit(case_: String) -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	_same(m)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var arm: VoxelPart = f.by_name.forearmL
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var mass := arm.mass
		if case_!="healthy":
			arm.fracture = 1 if case_=="crack" else 2
			arm.fractured = arm.fracture==2
		if case_=="bent" and t.check(not c.thrown.is_empty(),"real iron in flight"):
			var p: SolidPieces.Piece = c.thrown.front()
			c.spark(p.pos,0.41)
		var expects := case_ in ["crack","broken","extract"]
		if expects:
			if t.check(await until(HZ,func():return notes.has("set_limb")),"a visible crack takes a real pin"):
				t.check(arm.fracture==0 and not arm.fractured,"the limb is fully set")
				t.check(arm.has_meta(&"ord_bone_pin") and is_equal_approx(arm.mass,mass+Tuning.f("metal.lodge_mass")),"one fitting adds its actual mass")
				t.check(Arc.conductive(c,f),"the dry fitting conducts")
				f.remove_meta(&"duel_side")
				t.check(Sense.targets(c).any(func(row):return row.get("fitting")==arm),"a magnet finds the same arm")
				c.retire()
				await Kit.steps(self,4)
				t.check(arm.has_meta(&"ord_bone_pin"),"the fitting outlives the spell")
				if case_=="extract":
					var pin: Node = arm.get_meta(&"ord_bone_pin")
					t.check(pin.extract() and not pin.extract(),"only one mass receipt")
					t.check(is_equal_approx(arm.mass,mass) and arm.fracture==0,"the iron can leave while the repair stays")
		else:
			await Kit.steps(self,HZ)
			t.check(not notes.has("set_limb") and not arm.has_meta(&"ord_bone_pin") and is_equal_approx(arm.mass,mass),"no fitting without a paid intersection and a real fracture")
			if case_=="bent":
				t.check(notes.has("bent") and arm.fractured,"a deflected slug cannot repair the arm")
		t.check(hits.is_empty(),"no friendly hit")
	await Kit.close(self,m)


func test_set_a_crack() -> void:
	await _fit("crack")


func test_a_broken_arm_keeps_the_pin_after_the_cast() -> void:
	await _fit("broken")


func test_extract_once_without_rebreaking_the_bone() -> void:
	await _fit("extract")


func test_healthy_body_never_gains_weight() -> void:
	await _fit("healthy")


func test_lightning_spoils_the_fit() -> void:
	await _fit("bent")


func test_a_later_crack_inside_the_coat() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.04,5.0)
	var f := m.wizard(0).f
	var shin: VoxelPart = f.by_name.shinR
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"imbue") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid release from this hand"):
		var mass := shin.mass
		shin.fracture = 1
		await Kit.steps(self,3)
		t.check(shin.fracture==0 and shin.has_meta(&"ord_bone_pin"),"a new injury while coated is set")
		shin.fracture = 1
		await Kit.steps(self,3)
		t.check(shin.fracture==1 and is_equal_approx(shin.mass,mass+Tuning.f("metal.lodge_mass")),"one real fitting per limb with no invulnerability")
	await Kit.close(self,m)


func test_healthy_crossing_leaves_a_real_rune_for_a_later_patient() -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[ID],"rune",foot)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),ID+" paid live rune"):
		var notes: Dictionary = c.told
		var hits := gravity_hits(m,f,ORDER)
		_same(m)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		await Kit.steps(self,HZ/3)
		var waiting: bool = is_instance_valid(c) and not c.trap.is_empty()
		if t.check(waiting and not notes.has("sprung") and c.struck.is_empty(),ID+" no healthy receipt"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),ID+" teammate inside")
			var arm: VoxelPart = f.by_name.forearmL
			var mass := arm.mass
			arm.fracture = 1
			t.check(await until(HZ,func():return notes.has("set_limb")),"a new fracture needs the fitting")
			t.check(arm.has_meta(&"ord_bone_pin") and arm.fracture==0 and is_equal_approx(arm.mass,mass+Tuning.f("metal.lodge_mass")),"the repair has real weight")
			t.check(notes.get("sprung")==f and hits.is_empty(),ID+" same patient and no injury")
	await Kit.close(self,m)
