extends "res://tests/shine_kit.gd"
const ID := "lopsided"
const ORDER := "light+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await shine_bot(ORDER)
	await friendly_lens(ID, ORDER)



func test_advancing_rival() -> void:
	await moving_lens(ID, ORDER)


func test_a_single_lit_half_and_a_clean_counter() -> void:
	for back: bool in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.3,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		var hits := gravity_hits(m,f,ORDER)
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("lit_half")),"one side physically changed"):
				var side: String = notes.lit_half
				var other := "L" if side=="R" else "R"
				var part: VoxelPart = f.arm[side].fore
				var opposite: VoxelPart = f.arm[other].fore
				var k := float(part.get_meta(&"measure_bulk",1.0))
				t.check(k<1.0 if back else k>1.0,"mass follows the actual second glyph")
				t.check(not opposite.has_meta(&"measure_bulk") and not f.torso.has_meta(&"measure_bulk"),"no full-body inflation")
				var point := Vector3.FORWARD
				t.check(not point.is_equal_approx(c.tilt(f,point,side)) and point.is_equal_approx(c.tilt(f,point,other)),"the other hand aims straight")
				await Kit.steps(self,12)
				t.check(not point.is_equal_approx(c.walk_curve(f,point)) and hits.size()==1,"a curved stride and just one burn")
				var rise := Vector3.RIGHT.rotated(UP,f.yaw) + UP * 0.73
				var curve: Vector3 = c.walk_curve(f,rise)
				t.check(is_equal_approx(curve.y,rise.y) and not curve.slide(UP).is_equal_approx(rise.slide(UP)), "the lit half bends only the ground plane")
				c.felt("size",f.torso.global_position,0.39,1.0,aim)
				t.check(not f.has_meta(&"measure_owner") and not part.has_meta(&"measure_bulk") and c.halves.is_empty(),"the contact cancels all weight")
		await Kit.close(self,m)


const HalfProbeSource := preload("res://tests/test_pairs_at_provenance.gd")
const HalfResidue := preload("res://scripts/duel/pairs/payoff.gd")


func test_light_refused_in_the_queue_cannot_change_a_half() -> void:
	await _actual_half(true)


func test_light_accepted_in_the_queue_keeps_the_exact_contact() -> void:
	await _actual_half(false)


func _actual_half(refuse: bool) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.3,5.0)
	var target := m.wizard(1).f
	var target_id := target.get_instance_id()
	var mass := Knockback.body_mass(target)
	var probe := HalfProbeSource.ATRefusal.new()
	probe.hits = m.court.hits
	probe.target = target
	probe.caster_slot = m.wizard(0).f.slot
	probe.order = ORDER
	probe.refuse = refuse
	probe.process_physics_priority = probe.hits.process_physics_priority-1
	m.court.add_child(probe)
	var trace := {}
	var marks := []
	var home := pairs_of(m)
	home.child_entered_tree.connect(func(child: Node):
		var residue := child as HalfResidue
		if residue!=null and is_instance_valid(residue.f) and residue.f.get_instance_id()==target_id:
			marks.append({"part":residue.origin_part.get_instance_id() if is_instance_valid(residue.origin_part) else 0,
				"point":residue.impact_at()}))
	probe.hits.landed.connect(probe.read)
	var caster_slot := m.wizard(0).f.slot
	probe.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary):
		if f.get_instance_id()==target_id and h.caster_id==caster_slot and h.get_meta(&"pair","")==ORDER:
			trace["part"]=p.get_instance_id()
			trace["point"]=result.get("contact_point",h.point)
			trace["premature"]=f.has_meta(&"ord_lit_half") or not marks.is_empty())
	var witness := _watch_sweep(home,m.casters[0],target,ID,"bolt")
	var c := await cast_pair(m,BOOK[ID],"bolt",target.torso.global_position)
	if not windy_paid(c,ID,"bolt") or not _paid_sweep(witness,m.casters[0],c,ID):
		target.untouchable=false
		await Kit.close(self,m)
		return
	var serial: int = c.cast_id
	var notes: Dictionary = c.told
	var arrived := await until(HZ,func():return not trace.is_empty())
	target.untouchable=false
	if t.check(arrived and probe.serial==serial and probe.blocked==refuse and probe.landed==1
			and witness.struck.has(target_id) and not trace.premature,"one paid contact before any weight or push"):
		if refuse:
			await Kit.steps(self,HZ)
			t.check(not witness.affected and marks.is_empty() and not notes.has("paid_off") and not notes.has("pressure")
				and not notes.has("lit_half") and not notes.has("pit"),"refusal leaves no push, stain or temporary lease")
			t.check(not target.has_meta(&"ord_lit_half") and not target.has_meta(&"measure_owner")
				and is_equal_approx(Knockback.body_mass(target),mass),"no delayed change to the arms, legs or gait")
		else:
			t.check(witness.affected and witness.landed and notes.has("lit_half") and notes.get("pressure")==target_id
				and target.has_meta(&"ord_lit_half"),"the same hand gains real leverage after acceptance")
			t.check(marks.size()==1 and marks[0].part==trace.part and marks[0].point.is_finite()
				and marks[0].point.distance_to(trace.point)<0.001,"the stain starts on that section at the struck point")
		t.eq(probe.landed,1,"no second strike")
	await Kit.close(self,m)
