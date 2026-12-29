extends "res://tests/dark_floor_kit.gd"
const ID := "false_current"
const ORDER := "lightning+illusion"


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


func test_the_apparent_second_chain_is_completely_dry() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.67,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("entry") and hits.size()==1),"the first arc reached real skin"):
			t.check(hits[0].part==notes.entry and notes.entry.fighter==f and hits[0].h.charge_e>0.0 and hits[0].h.kind=="burn","actual entry burn and charge")
			await Kit.steps(self,HZ/3)
			t.check(c.arcs.is_empty() and not c.lattice.is_empty(),"the paid arc went dark before its image")
			var q: Dictionary = c.lattice[0]
			var at: Vector3 = q.a.lerp(q.b,0.47)
			f.teleport(c.ground(at),true)
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and c.thrown.is_empty(),"walking through silent current did not buy an extra hit")
	await Kit.close(self,m)


func test_light_reveals_the_spent_chain_without_reversing_its_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.lattice.is_empty(),"a paid conductor path"):
		var q: Dictionary = c.lattice[0]
		pairs_of(m).touch("light","bolt",q.a.lerp(q.b,0.53))
		t.check(c.exposed and c.lattice.is_empty() and c.told.has("entry"),"Light stripped only the painted wire")
		await Kit.steps(self,HZ/2)
		t.check(hits.size()==1,"the charge was neither cancelled nor duplicated")
	await Kit.close(self,m)


func test_a_live_pool_and_wet_body_supply_a_real_fork() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.38,5.0)
	var f := m.wizard(1).f
	var base := foot_of(f)+Vector3.LEFT*1.54
	var pool: Dictionary = pairs_of(m).water_floor.lay(base,0.53,3.2)
	Matter.current.wet_part(f.torso,1.0)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",base+UP*0.07)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(not pool.is_empty() and notes.has("bent") and notes.has("relay"),"the nearest real pool was reached")
		if t.check(await until(HZ,func():return not hits.is_empty()),"the wet target received a reduced hop"):
			t.check(hits[0].h.get_meta(&"current_link",false) and hits[0].part.fighter==f,"the next actual link hit only the wet body")
			t.check(c.lattice.size()>=2 and c.quota<Tuning.i("lightning.chain_links"),"the visual lattice follows the physical quota")
	await Kit.close(self,m)


func test_earth_shuts_a_real_wall_without_turning_the_images_into_traps() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.23,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"wall",foot_of(f)+Vector3.LEFT*2.54)
	if windy_paid(c,ID,"wall") and t.check(not c.posts.is_empty(),"live posts"):
		var at: Vector3 = c.posts[0]
		for foot: Vector3 in c.posts.duplicate():
			pairs_of(m).touch("earth","bolt",foot+UP*0.45)
		t.check(c.posts.is_empty() and c.told.has("grounded") and not c.lattice.is_empty(),"grounding leaves only a visible bluff")
		f.teleport(at,true)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"no live fence survived Earth")
	await Kit.close(self,m)
