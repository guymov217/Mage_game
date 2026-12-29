extends "res://tests/dark_floor_kit.gd"
const ID := "sawgrass"
const ORDER := "nature+blades"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	var id := ID
	var order := ORDER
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
			t.check(await until(4*HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			var own := true
			for entry: Dictionary in hits:
				own = own and entry.part.fighter==f
			t.check(notes.has("pressure") and own and hits.size()>=1 and hits.size()<=5,"only contacts on this runner")
	await Kit.close(self,m)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_physical_body_gate_and_shallow_edge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.hedge.is_empty()),"a ground-connected hedge"):
		await Kit.steps(self,HZ/3)
		var q: Dictionary = c.hedge[0]
		t.check(q.body.collision_layer==0 and q.body.collision_mask==VoxelPart.LAYER_BODY and q.shape.shape.size.y>0.76,"waist-height collision only with bodies")
		var at: Vector3 = q.a.lerp(q.b,0.5)+UP*0.44
		var d: Vector3 = c.flat_aim()
		t.check(c.sees(at-d*0.48,at+d*0.48),"real world ray travels through the leaves")
		t.check(is_instance_valid(c.cover) and not c.cover.done,"wall slot follows the whole hedge")
		var scar := false
		for hit: Dictionary in hits:
			if hit.h.kind=="cut":
				scar = true
				t.check(hit.part.fighter==f and not hit.h.can_sever,"shallow payload cannot sever")
		t.check(scar,"a real contact scratch")
	await Kit.close(self,m)


func test_fire_consumes_all_connected_leaves() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.48,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and c.hedge.size()>2),"several linked fence pieces"):
		var q: Dictionary = c.hedge[1]
		pairs_of(m).touch("fire","bolt",q.a+UP*0.04)
		t.check(c.told.has("burnt") and c.hedge.is_empty() and q.body.collision_mask==0,"one burning segment removes the whole fence")
	await Kit.close(self,m)


func test_earth_blunts_the_edges_without_deleting_the_fence() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.74,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.hedge.is_empty()),"physical leaf row"):
		var q: Dictionary = c.hedge[0]
		var before := int(c.told.get("nicks",0))
		pairs_of(m).touch("earth","bolt",q.a+UP*0.05)
		await Kit.steps(self,HZ/2)
		t.check(c.blunt and int(c.told.get("nicks",0))==before and q.body.collision_mask!=0,"edges stop but blocking remains")
	await Kit.close(self,m)


func test_cut_through_the_racing_stem_prevents_the_fence() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.14,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.races.is_empty() and c.races[0].road.size()>3),"live stem"):
		var notes: Dictionary = c.told
		var p: Vector3 = c.races[0].road[2]+UP*0.053
		c.blade(p-UP*0.11,p+UP*0.11,0.052)
		await Kit.steps(self,HZ)
		t.check(notes.has("cut") and not notes.has("hedge") and not notes.has("pressure"),"no orphaned fence or blow")
	await Kit.close(self,m)
