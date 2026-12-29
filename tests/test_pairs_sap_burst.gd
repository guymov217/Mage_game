extends "res://tests/root_floor_kit.gd"
const ID := "sap_burst"
const ORDER := "nature+lightning"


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
	await _sap_runner(ID,ORDER)


func _sap_runner(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"a real Bolt is waiting"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"actual motion at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var notes: Dictionary = c.told
			var cap: float = c.budget
			t.check(await until(HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			var initial := 0
			var total := 0.0
			for item: Dictionary in hits:
				if not item.h.has_meta(&"sap_chip"):
					initial += 1
				total += item.h.momentum()
			t.check(notes.has("pressure") and initial==1 and total<=cap+0.001,"one primary hit plus independently budgeted splinters")
	await Kit.close(self,m)


func test_the_tip_launches_real_finite_wooden_matter() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("splinters")),"burst on the floor"):
			var shots: Array = c.thrown.duplicate()
			t.check(not shots.is_empty() and shots.size()<=c.limit,"bounded swept matter")
			for p: SolidPieces.Piece in shots:
				t.check(p.mat=="thorn" and p.caster==c.source and p.kind=="point" and not p.can_sever,"wooden point with owner")
			await Kit.steps(self,HZ/2)
			for p: SolidPieces.Piece in shots:
				t.check(not p.in_flight(),"no continuing projectile beyond the short spray")
	await Kit.close(self,m)


func test_grounding_prevents_the_followup_without_erasing_the_root() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.01,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.races.is_empty(),"travelling stem"):
		var notes: Dictionary = c.told
		c.felt("earth",c.races[0].road[0]+UP*0.1,0.34,1.0,c.ev.tip)
		await Kit.steps(self,HZ)
		t.check(notes.has("grounded") and notes.has("thorn") and hits.size()==1 and not notes.has("splinters") and not notes.has("limp"),"wood still strikes")
	await Kit.close(self,m)


func test_fire_stops_the_root_before_it_reaches_a_shin() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.04,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.races.is_empty(),"race in progress"):
		var q: Dictionary = c.races[0]
		var notes: Dictionary = c.told
		if t.check(await until(HZ/5,func():return q.road.size()>2),"exposed root"):
			c.flame(q.road[1],0.23)
			await Kit.steps(self,HZ)
			t.check(notes.has("burnt") and hits.is_empty() and not notes.has("splinters"),"no remote detonation")
	await Kit.close(self,m)


func test_armed_hedge_can_only_discharge_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.05,5.0)
	var c := await cast_pair(m,BOOK[ID],"wall",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"wall") and t.check(not c.posts.is_empty(),"wooden wall"):
		var a: Vector3 = c.posts[0]+UP*0.34
		c.spark(a,0.4)
		var before: int = c.thrown.size()
		c.spark(a,0.4)
		t.check(before>0 and c.discharged and c.thrown.size()==before,"sap spent by the first arc")
	await Kit.close(self,m)


func test_a_direct_contact_has_a_single_limp_window() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.05,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("limp")),"actual shock")
		t.check(notes.limp==f.get_instance_id() and not notes.has("ankle"),"no root grip on top")
	await Kit.close(self,m)


func test_coat_listens_only_to_its_attacker() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
