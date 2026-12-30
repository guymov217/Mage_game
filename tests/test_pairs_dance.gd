extends "res://tests/clutter_kit.gd"
const ID := "dance"
const ORDER := "sound+animation"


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
	await _moving(ID,ORDER)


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


func _drop_on(m: DuelMatch,body: Node3D,school: String,kind: String) -> void:
	m.court.solid.spawn({"mat":"stone_pebble","cast":914998,"school":school,"kind":kind,"form":"bolt","caster":m.wizard(1).f,
		"pos":body.global_position+Vector3.UP*0.83,"vel":Vector3.DOWN*28.3,"mass_kg":0.71,"size_m":0.09,"g":0.0,"draw":false})


func test_the_front_makes_an_actual_stationary_obstacle_that_hits_on_its_own_beat() -> void:
	var m := await duel()
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var prop := _bench(m,foot_of(f)+Vector3.BACK*0.77)
	var id := prop.get_instance_id()
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("hopping")),"pressure reached a loose stool"):
			var body: Node3D = c.dancers.front()
			var anchor := body.global_position
			t.check(c.lasting and c.spent.has(id) and _slots(m,0)==0 and body.collision_layer!=0,"one physical zone and no summons")
			await Kit.steps(self,HZ/6)
			var delta := body.global_position-anchor
			t.check(delta.y>0.31 and delta.slide(UP).length()<0.03,"the chair hopped at the same floor point")
			if t.check(await until(HZ*2,func():return notes.has("tripped") and hits.size()>=2),"one concussion and a real physical toe"):
				var j := 0.0
				for q: Dictionary in hits:
					j += q.h.momentum()
				t.check(hits.size()==2 and hits.back().h.get_meta(&"origin_piece",-1)==id and j<=cap+0.01,"same stock and one capped budget")
				var tag: Dictionary = notes.get("dance_contact",{})
				t.check(tag.get("piece",-1)==id and tag.get("limb","")==hits.back().h.part and hits.back().h.point.is_equal_approx(body.toe_at) and hits.back().h.point.is_equal_approx(tag.at),"the extended toe and accepted blow coincide")
				t.check(c.controlled.size()<=1 and c.tripped.size()==1,"the second hit cannot stack another stagger")
	await Kit.close(self,m)


func test_real_necromancy_contact_stops_the_chair_and_releases_its_mass() -> void:
	var m := await duel()
	await lane(m,6.29,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hopping")),"one moving prop"):
			var body: Node3D = c.dancers.front()
			var id: int = body.piece.id
			_drop_on(m,body,"necromancy","blunt")
			t.check(await until(HZ/3,func():return notes.has("stilled")),"a real projectile contacted the raised board")
			t.check(notes.get("stilled",-1)==id and _slots(m,0)==0 and (not is_instance_valid(body) or body.collision_layer==0),"the exact obstacle is no longer solid")
	await Kit.close(self,m)


func test_a_bare_lane_still_gets_the_pressure_but_no_flying_objects() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and hits.front().h.school=="sound" and not notes.has("hopping"),"sound has its own paid consequence")
	await Kit.close(self,m)


func test_a_gust_dispels_the_approaching_wave_before_the_footfall() -> void:
	var m := await duel()
	await lane(m,7.4,5.0)
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var f := m.wizard(1).f
	var b := _bench(m,foot_of(f)+Vector3.BACK*1.2)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.fronts.is_empty(),"wave still approaching"):
		var notes: Dictionary = c.told
		c.gust(c.fronts[0].at,0.86)
		await Kit.steps(self,HZ)
		t.check(notes.has("dispersed") and not b.broken and hits.is_empty() and not notes.has("hop"),"no latent dancers or injury after Air")
	await Kit.close(self,m)


func test_a_real_lower_floor_cannot_keep_a_chair_bouncing_in_air() -> void:
	var m := await duel()
	await lane(m,6.37,5.0)
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var f := m.wizard(1).f
	var site := foot_of(f)+Vector3.BACK*1.16
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.91,0.35,0.86)
	var deck := Breakable.make(m.court,"ac_low_wall","stone",site,0.0,shape,UP*0.175,[],{},false,0.6)
	deck.has_chunk_model = false
	var stool := _bench(m,site+UP*0.35)
	var id := stool.get_instance_id()
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return c.spent.has(id)),"the wave took the stool on the ledge"):
		var body: Node3D = c.dancers.front()
		t.check(body.support==deck.get_rid() and body._grounded(),"the paid chair has a real support")
		deck.away()
		await Kit.steps(self,3)
		t.check(not is_instance_valid(body) or body.dead,"no bouncing in air above the lower floor")
	await Kit.close(self,m)
