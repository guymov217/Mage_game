extends "res://tests/root_floor_kit.gd"
const ID := "vine_curtain"
const ORDER := "gravity+life"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_warn_then_step_or_roof() -> void:
	await gravity_warning(ID,ORDER)



func _veil(mode: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(not c.marks.is_empty(),"fixed warning first"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks.front()
		var mid: Vector3 = q.at+UP*1.31
		var a: Vector3 = mid-q.axis*1.1
		var b: Vector3 = mid+q.axis*1.1
		t.check(not c.obscures(a,b),"warning alone does not hide a foe")
		if mode!="waist":
			f.teleport(q.at+q.side*2.36,true)
		if t.check(await until(HZ*2,func():return notes.has("screen")),"one unrolled screen"):
			t.check(c.obscures(a,b) and c.obscures(b,a),"both seats lose sight")
			t.check(c.sees(a,b),"the same ray passes physical collision")
			t.check(is_instance_valid(c.stand.cover) and not c.stand.cover.done,"a real wall reservation")
			if mode=="waist":
				if t.check(await until(HZ/3,func():return notes.has("wrapped")),"earned waist grip"):
					var knot: Node = c.folds[f.get_instance_id()].grip
					t.check(knot.limbs==[f.torso] and hits.size()==1,"one downward contact wraps the torso")
					c.blade(mid-q.side*2.0,mid+q.side*2.0,0.13)
					t.check(knot.done and not c.obscures(a,b),"cut the attached stem to escape")
			elif mode=="gap":
				var side: Vector3 = q.side*0.85
				c.blade(mid-UP,mid+UP,0.14)
				t.check(notes.has("sliced") and not c.obscures(a,b),"the gap is real")
				t.check(c.obscures(a+side,b+side),"a neighbouring shoot still hides its lane")
			elif mode=="glow":
				c.felt("lightning",mid,0.34,1.0,c.ev.tip)
				t.check(notes.has("conduct") and c.obscures(a,b),"wet growth conducts without a breach")
				c.flame(mid,0.33)
				t.check(notes.has("smoulder") and c.obscures(a,b),"a wet braid smoulders first")
				if t.check(await until(HZ,func():return notes.has("burnt")),"the braid burns away"):
					t.check(not c.obscures(a,b) and hits.is_empty(),"neither conduction nor heat invents a hit")
			elif mode=="slot":
				c.stand.cover.finish_now()
				t.check(not c.obscures(a,b),"losing the slot ends sight coverage immediately")
				f.teleport(q.at,true)
				await Kit.steps(self,HZ/3)
				t.check(hits.is_empty() and not notes.has("crossed"),"no stale grip after eviction")
			else:
				t.check(hits.is_empty(),"sidestep leaves a non-damaging curtain")
				f.teleport(q.at,true)
				if t.check(await until(HZ,func():return notes.has("crossed")),"a later crossing finds the shins"):
					t.check(c.folds.has(f.get_instance_id()) and not notes.has("wrapped"),"late entry uses the light grip")
					await Kit.steps(self,HZ)
					f.teleport(q.at,true)
					await Kit.steps(self,12)
					t.check(c.folds.is_empty() and hits.is_empty(),"no second grip or damage from the same row")
	await Kit.close(self,m)


func test_landing_and_waist_escape() -> void:
	await _veil("waist")


func test_cut_one_real_gap_but_keep_the_neighbour() -> void:
	await _veil("gap")


func test_wet_growth_conducts_and_burns_slowly() -> void:
	await _veil("glow")


func test_an_evicted_wall_loses_sight_and_contact() -> void:
	await _veil("slot")


func test_step_aside_and_only_the_first_return_grips() -> void:
	await _veil("cross")


func test_levitating_the_warning_never_spends_a_wall_slot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(not c.marks.is_empty(),"one raised bud"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks.front()
		c.felt("levitation",q.at+UP*0.49,0.32,1.0,c.ev.tip)
		await Kit.steps(self,HZ)
		t.check(notes.has("held_up") and not notes.has("screen") and hits.is_empty(),"no substitute blind after a suspended drop")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
