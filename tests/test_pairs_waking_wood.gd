extends "res://tests/twin_kit.gd"
const NativeRaise := preload("res://scripts/spells/duel_raise.gd")
const ID := "waking_wood"
const ORDER := "sound+nature"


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


func _garden(m: DuelMatch) -> Node:
	await lane(m,6.2,5.0)
	var a := foot_of(m.wizard(1).f)+Vector3.BACK*2.76+Vector3.LEFT*1.1
	var b := stool(m,a)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",a+Vector3.UP*0.64)
	if not windy_paid(c,ID,"bolt"):
		return null
	var notes: Dictionary = c.told
	if not t.check(await until(HZ,func():return notes.has("sprouted")),"pressure reached the spare bench"):
		return null
	t.check(c.charred.has(b.get_instance_id()) and not b.broken,"a living patch on actual intact wood")
	t.check(not notes.has("tied") and not notes.has("pressure"),"distant body outside the wave is free")
	return c


func test_a_real_bench_ties_once_on_touch_not_at_range() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _garden(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var bed: Dictionary = c.beds[0]
		var a: Vector3 = bed.wood.global_position
		var notes: Dictionary = c.told
		var face: Vector3 = bed.normal.slide(Vector3.UP).normalized()
		if face.is_zero_approx():
			face = Vector3.LEFT
		f.teleport(a+face*0.49,true)
		if t.check(await until(HZ,func():return notes.has("tied")),"step into the awakened surface"):
			t.eq(notes.tied,f.get_instance_id(),"correct recipient")
			t.check(is_instance_valid(c.tether) and c.tether.limbs.size()==1,"one contacted limb")
			c.blade(bed.at+Vector3.LEFT,bed.at+Vector3.RIGHT,0.1)
			t.check(notes.has("cut") and c.tether.done and c.tether.why=="cut","a blade frees him")
			t.check(not c._can_tie(f),"one grip spent")
	await Kit.close(self,m)


func test_fire_destroys_the_patch_without_lighting_the_rival() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _garden(m)
	if is_instance_valid(c):
		var at: Vector3 = c.beds[0].at
		c.flame(at,0.27)
		t.check(c.told.has("burnt") and c.beds.is_empty() and not c.told.has("lit"),"no patch or ignited target")
	await Kit.close(self,m)


func test_losing_the_host_erases_the_trap() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _garden(m)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		c.beds[0].wood.away()
		t.check(await until(HZ,func():return notes.has("ended")),"no snag left in empty air")
		t.check(not notes.has("tied"),"no distant grip")
	await Kit.close(self,m)


func test_wind_stops_the_crest_before_wood_or_body() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.1,5.0)
	var f := m.wizard(1).f
	stool(m,foot_of(f)+Vector3.BACK*0.84)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.fronts.is_empty(),"an advancing front"):
		var notes: Dictionary = c.told
		c.gust(c.fronts[0].at,0.52)
		await Kit.steps(self,HZ)
		t.check(notes.has("dispersed") and hits.is_empty() and not notes.has("sprouted"),"neither motion nor growth past Air")
	await Kit.close(self,m)


func test_stone_in_the_front_cannot_sprout() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.2,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*1.1+Vector3.BACK*2.76
	var box := BoxShape3D.new()
	box.size = Vector3(0.54,0.95,0.52)
	var b := Breakable.make(m.court,"ac_low_wall","stone",at,0.0,box,Vector3.UP*0.49,[],{},false,0.31)
	b.has_chunk_model = false
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",at+Vector3.UP*0.64)
	if windy_paid(c,ID,"bolt"):
		var touched: Dictionary = c.charred
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("rolling") and not touched.has(b.get_instance_id()) and not b.broken,"bare stone stays bare")
	await Kit.close(self,m)


func test_a_live_shoot_gets_exactly_one_crawler_step() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _garden(m)
	if is_instance_valid(c):
		var tree := preload("res://scripts/duel/pairs/growth.gd").new({"nodes_max":21,"root_mps":2.3,"girth_m":0.057,"step_m":0.19},191,m.wizard(0).f)
		c.add_child(tree)
		var a := foot_of(m.wizard(0).f)+Vector3.UP*0.12+Vector3.RIGHT*1.42
		var arm := tree.arm(tree.add(a),Vector3.RIGHT,1.23)
		var q := {"from":a+Vector3.LEFT,"at":a,"dir":Vector3.RIGHT,"r":1.04,"ring":false}
		c._wake(tree,q,0.0,1.1)
		c._wake(tree,q,0.0,1.1)
		t.check(c.told.has("grew") and is_equal_approx(float(arm.carry),0.19),"one step even through a repeated crest")
	await Kit.close(self,m)


func test_one_live_academy_raise_drives_the_ordered_field() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.24,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var at := foot_of(f)-Vector3(1.6,0.0,0.8)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var count := 0
		for node: Node in m.court.get_children():
			if node is NativeRaise and node.spec==c.spec:
				count += 1
		if t.check(count==1 and is_instance_valid(c.platform) and c.sites.size()==1,"one real platform and one pressure field"):
			var floor_cast: NativeRaise = c.platform
			t.check(floor_cast.ordered==c and floor_cast.coupling==null and not floor_cast.trial and floor_cast.caster==m.wizard(0).f,"only the pair owns the mechanics")
			t.check(floor_cast.fx.relief!=null and floor_cast.fx.at.is_equal_approx(c.sites[0].at),"field follows the native relief")
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return notes.has("pressure") and hits.size()==1),"the real crest reached a rival")
			await Kit.steps(self,HZ)
			if t.check(hits.size()==1 and is_instance_valid(floor_cast) and floor_cast.lifted.is_empty(),"no generic lift or second wound"):
				floor_cast.retire()
				await Kit.steps(self,3)
				t.check(not is_instance_valid(c) or (c.sites.is_empty() and not c.anchored),"removing support ends the emitter")
	await Kit.close(self,m)
