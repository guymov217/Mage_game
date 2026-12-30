extends "res://tests/drop_draw_kit.gd"
const ID := "falling_lot"
const ORDER := "chaos+gravity"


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


func test_empty_after_an_early_sidestep() -> void:
	await drop_match(ID,ORDER,"alchemy","step")


func test_live_overhead_roster_keeps_missing_rows_out() -> void:
	drop_audit(ORDER)
	var choices := SkyLots.pool(Pairs.table(),"bolt",true,true)
	for id: String in Tuning.value("combo.chaos.gravity_pool"):
		var key := SkyLots.order(id,true)
		var row: Dictionary = Pairs.table().get(key,{})
		var registered: bool = not row.is_empty() and "bolt" in row.forms and ResourceLoader.exists(row.script)
		t.check(choices.has(id)==registered,"native availability for "+key)


func test_true_drop_follows_the_body_trace() -> void:
	await drop_match(ID,ORDER,"earth","land")


func test_well_bead_uses_an_actual_high_release() -> void:
	var m := await duel({"seed":drop_seed(ORDER,"alchemy","bolt",true)})
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(not c.warnings().is_empty(),"real warning"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.warnings().front().at
		t.check(c.plays.is_empty() and c.hint!="alchemy","a misleading trace cannot launch a second body")
		if t.check(await until(HZ*2,func():return notes.has("ceiling")),"marker opens"):
			drop_paid(c,ORDER)
			var child: Node = c.plays.front()
			t.check(child.ev.tip.y>at.y+2.2 and child.ev.aim_dir.dot(-UP)>0.99,"the native bead travels down")
			t.check(child.spec.subject=="alchemy" and notes.true_colour=="alchemy","the reveal is truthful")
	await Kit.close(self,m)


func test_mark_rewinds_without_a_second_roll() -> void:
	await drop_match(ID,ORDER,"earth","time")


func test_lifting_a_mark_never_activates_its_stock() -> void:
	await drop_match(ID,ORDER,"earth","lift")


func test_a_new_roof_cancels_body_and_damage() -> void:
	var m := await duel({"seed":drop_seed(ORDER,"earth")})
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.warnings().size()==1,"the ceiling is initially open"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.warnings().front().at
		var slab := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.9,0.16,1.9)
		col.shape = shape
		slab.add_child(col)
		slab.collision_layer = VoxelPart.LAYER_WORLD
		m.court.add_child(slab)
		slab.global_position = at+UP*2.47
		await Kit.steps(self,HZ*2)
		t.check(notes.has("roof") and not notes.has("ceiling") and hits.is_empty(),"no fallback impact through new cover")
	await Kit.close(self,m)


func test_the_last_summon_seat_can_disappear_between_the_draw_and_the_descent() -> void:
	var m := await duel({"seed":drop_seed(ORDER,"beasts")})
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.warnings().size()==1,"a paid falling body was announced"):
		var notes: Dictionary = c.told
		t.eq(c.ticket.tickets[0].id,"beasts","the paid winner is a bird")
		drop_paid(c,ORDER)
		var old := []
		for i: int in Tuning.i("duel.max_summons"):
			var seat := Node.new()
			seat.set_meta(&"raised_by",me.get_instance_id())
			m.court.add_child(seat)
			old.append(seat)
		await Kit.steps(self,HZ*2)
		t.check(notes.has("full") and not notes.has("ceiling") and hits.is_empty(),"no late bird, substitute body or free hit")
		t.check(old.all(func(p):return is_instance_valid(p) and not p.is_queued_for_deletion()),"no existing summon was evicted")
	await Kit.close(self,m)
