extends "res://tests/dark_floor_kit.gd"
const ID := "sender_mine"
const ORDER := "levitation+space"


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
	await moving_aperture(ID,ORDER)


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
		t.eq(offer.call(),"wall","ground crossing")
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


func test_the_sender_keeps_moving_while_the_rival_comes_out_of_the_old_ring() -> void:
	var m := await duel()
	await lane(m,6.18,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var start: Vector3 = notes.sender
		me.teleport(start+Vector3.FORWARD*2.13,true)
		if t.check(await until(HZ*2,func():return notes.has("carried")),"a real touched mine transported its rival"):
			t.check(notes.exit.distance_to(start)<0.12 and foot_of(f).distance_to(start)<0.63,"old sender footprint")
			t.check(foot_of(me).distance_to(start)>1.44 and notes.carried==f.get_instance_id(),"the caster was never recalled")
			var anchors := 0
			for ft: Variant in f.feet.values():
				if ft!=null:
					anchors += 1
					t.check(((ft.anchor as Vector3)-start).slide(UP).length()<1.38,"the planted foot arrived with the body")
			t.check(anchors==2,"both foot anchors were checked")
			t.check(notes.kept_motion and hits.size()==1 and hits[0].h.school=="levitation","one physical contact and no spin or velocity reset")
	await Kit.close(self,m)


func test_arcane_at_the_old_ring_stops_transport_but_the_levitation_thump_remains() -> void:
	var m := await duel()
	await lane(m,6.11,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("arcane","blunt",notes.sender+UP*0.12)
		await Kit.steps(self,HZ*2)
		t.check(notes.has("sealed") and not notes.has("carried") and hits.size()==1,"only the exit closed")
		t.check(foot_of(f).distance_to(notes.sender)>3.61,"no transport after closing the far ring")
	await Kit.close(self,m)


func test_gravity_drops_the_actual_flying_mine() -> void:
	var m := await duel()
	await lane(m,7.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.gates[0]
		pairs_of(m).touch("gravity","blunt",q.at)
		await Kit.steps(self,HZ*2)
		t.check(notes.get("dropped")==q.id and q.mode=="fall" and hits.is_empty() and not notes.has("carried"),"no entry after the orb drops")
	await Kit.close(self,m)


func test_a_new_solid_block_over_the_return_ring_prevents_embedding() -> void:
	var m := await duel()
	await lane(m,6.67,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var start: Vector3 = notes.sender
		me.teleport(start+Vector3.FORWARD*2.53,true)
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.81,2.51,1.82)
		var solid := Breakable.make(m.court,"ac_low_wall","stone",start,0.0,shape,UP*1.26,[],{},false)
		solid.has_chunk_model = false
		await Kit.steps(self,HZ*2)
		t.check(notes.has("obstructed") and notes.has("pressure") and not notes.has("carried"),"check the full ragdoll at arrival")
	await Kit.close(self,m)


func test_sender_front_lip_cannot_skip_a_low_barrier() -> void:
	var m := await duel()
	await lane(m,6.23,5.93)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.19,0.45,1.47)
		var at: Vector3 = notes.sender+c.approach*0.97
		var sill := Breakable.make(m.court,"ac_low_wall","stone",at,0.0,shape,UP*0.23,[],{},false)
		sill.has_chunk_model = false
		await Kit.steps(self,2*HZ)
		t.check(notes.has("obstructed") and notes.has("pressure") and not notes.has("carried") and hits.size()==1,"the low stone blocks transfer but leaves the levitation hit")
	await Kit.close(self,m)


func test_sender_open_front_lip_has_one_transfer() -> void:
	var m := await duel()
	await lane(m,6.23,5.93)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,2*HZ)
		t.check(notes.has("pressure") and notes.get("carried")==f.get_instance_id() and notes.get("kept_motion",false) and hits.size()==1,"open lip lets one body through once")
	await Kit.close(self,m)
