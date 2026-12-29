extends "res://tests/root_floor_kit.gd"
const ID := "false_wounds"
const ORDER := "illusion+blood"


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


func _portrait(m: DuelMatch,hurt := true) -> Node:
	var f := m.wizard(1).f
	if hurt:
		f.head.bleed = 1.48
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		return null
	var marks: Dictionary = c.told
	if not t.check(await until(HZ,func():return marks.has("painted")),"three decoys on actual contact"):
		return null
	return c


func test_one_real_preexisting_wound_accelerates() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var c := await _portrait(m)
	if is_instance_valid(c):
		var p := f.head
		t.check(p.has_meta(&"ord_blood_paint") and c.told.opened_vein==p.part_name,"only earlier open cut owns the multiplier")
		var baseline := p.bleed+p.artery
		var total := p.bleed_step(0.0,0.0,0.0,0.0,0.0)
		t.check(total>baseline and total<=baseline+float(c.cfg.flow_cap)+0.0001,"actual limited flow, no synthetic bleeding state")
		t.check(is_equal_approx(p.bleed+p.artery,baseline),"rate untouched by read")
	await Kit.close(self,m)


func test_no_extra_bleed_from_the_glob_on_a_dry_rival() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _portrait(m,false)
	if is_instance_valid(c):
		t.check(hits.size()==1 and not c.told.has("opened_vein"),"one real impact without a preexisting cut")
		t.check(c.told.painted==3,"the three silent decoys still paint")
		for item: Dictionary in c.portraits[f.get_instance_id()].marks:
			t.check(is_zero_approx(item.p.bleed+item.p.artery),"pure visual, no floor drips")
	await Kit.close(self,m)


func test_spent_stitch_consumes_a_paint_mark_and_leaves_the_real_cut() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var c := await _portrait(m)
	if is_instance_valid(c):
		var q: Dictionary = c.portraits[f.get_instance_id()]
		var mark: Dictionary = q.marks[0]
		var pt: Vector3 = mark.p.to_global(mark.local)
		var amount := f.head.bleed
		var aid := preload("res://scripts/duel/pairs/water_garden.gd").new()
		aid.home = c.home
		t.check(aid.mend(f,pt) and aid.told.has("decoy") and not aid.told.has("mended"),"targeted Life consumed by a dry mark")
		t.check(q.marks.size()==2 and is_equal_approx(amount,f.head.bleed),"real cut still open")
		t.check(aid.mend(f,f.head.global_position) and aid.told.has("mended"),"aim at the actual cut")
		t.check(is_zero_approx(f.head.bleed),"stitch still works")
		aid.free()
		await Kit.steps(self,2)
		t.check(not f.head.has_meta(&"ord_blood_paint"),"old effect cannot transfer to a new injury")
	await Kit.close(self,m)


func test_light_washes_the_paint_but_the_real_wound_remains() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var c := await _portrait(m)
	if is_instance_valid(c):
		var q: Dictionary = c.portraits[f.get_instance_id()]
		var mark: Dictionary = q.marks.front()
		var at: Vector3 = mark.p.to_global(mark.local)
		c.lit_segment(at,at,0.16,null)
		t.check(q.marks.is_empty() and not c.take_stitch(f,at),"no phantom target after Light")
		t.check(c.paint_flow(f.head,f.head.bleed,0.0)>0.0 and f.head.bleed>0.0,"the real cut needs Life")
	await Kit.close(self,m)


func test_false_streams_have_a_silhouette_and_expire() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var c := await _portrait(m)
	if is_instance_valid(c):
		var out := []
		c.picture(out,0.0)
		t.check(out.size()>=36,"visible false streams")
		await Kit.steps(self,ceili(HZ*Tuning.f("combo.illusion_blood.s"))+9)
		t.check(not f.has_meta(&"ord_false_wound") and not f.head.has_meta(&"ord_blood_paint"),"expiration clears owner and flow")
	await Kit.close(self,m)


func test_interrupted_pictures_leave_no_hidden_heal_target() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var c := await _portrait(m)
	if is_instance_valid(c):
		c.retire()
		t.check(not f.has_meta(&"ord_false_wound") and not f.head.has_meta(&"ord_blood_paint"),"ownership cleared immediately")
		t.check(c.portraits.is_empty() and c.offsets.is_empty() and c.pictures.is_empty(),"no detached graphics")
	await Kit.close(self,m)
