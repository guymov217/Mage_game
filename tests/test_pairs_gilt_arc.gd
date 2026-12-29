extends "res://tests/root_floor_kit.gd"
const ID := "gilt_arc"
const ORDER := "lightning+metal"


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


func _current(iron: bool) -> float:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"] if iron else [])
	await Kit.steps(self,4)
	var carried := 0.0
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not hits.is_empty()),"a physical burn"):
			var h: HitEvent = hits[0].h
			carried = h.charge_e
			t.check(notes.has("conducted")==iron and notes.has("plain")!=iron,"metal read from worn cells")
			t.check(hits.size()==1 and h.kind=="burn" and h.momentum()<=c.budget+0.001,"one capped burn")
			if iron:
				var art := []
				c.paint(art)
				t.check(not c.glints.is_empty() and art.size()>16,"live plate glows")
	await Kit.close(self,m)
	return carried


func test_worn_metal_doubles_only_the_carried_current() -> void:
	var bare := await _current(false)
	var plated := await _current(true)
	t.check(bare>0.0 and is_equal_approx(plated,bare*Tuning.f("combo.conduction.mult")),"the wearer is the conductor")


func test_removing_armor_clears_the_priority_target() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var wire := preload("res://scripts/duel/pairs/plate_arc.gd")
	f.set_armor_pieces(["lorica"])
	t.check(is_instance_valid(wire.plate(f)),"real steel")
	f.set_armor_pieces([])
	t.check(wire.plate(f)==null,"no virtual plate")
	await Kit.close(self,m)


func test_an_off_axis_wearer_does_not_pull_the_shot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var a: Vector3 = c.ev.tip
		var d := a.direction_to(f.torso.global_position)
		var off := d.rotated(Vector3.UP,deg_to_rad(Tuning.f("lightning.seek_cone_deg")+31.0))
		t.check(c.preferred(a,a+off*11.0).is_empty(),"the cone stays narrow")
	await Kit.close(self,m)


func test_a_wet_foe_can_take_a_reduced_link_from_a_pool() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.38,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var base := foot_of(f)+Vector3.LEFT*1.54
	var pool: Dictionary = pairs_of(m).water_floor.lay(base,0.53,3.2)
	Matter.current.wet_part(f.torso,1.0)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",base+UP*0.07)
	if windy_paid(c,ID,"bolt"):
		if t.check(await until(HZ,func():return not hits.is_empty()),"real relay"):
			t.check(not pool.is_empty() and c.told.has("relay") and hits[0].h.get_meta(&"current_link",false),"conductor before body")
			t.check(c.quota<Tuning.i("lightning.chain_links") and c.quota>=0,"one quota")
	await Kit.close(self,m)


func test_the_grounded_trap_is_spent_without_a_discharge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"a real charged plate"):
		var notes: Dictionary = c.told
		c.felt("earth",c.trap.at,0.28,1.0,c.ev.tip)
		await Kit.steps(self,HZ)
		t.check(notes.has("grounded") and not notes.has("pressure"),"grounded before arming")
	await Kit.close(self,m)


func test_coat_only_replies_to_its_actual_striker() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
