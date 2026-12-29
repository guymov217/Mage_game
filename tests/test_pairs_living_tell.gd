extends "res://tests/dark_floor_kit.gd"
const ID := "living_tell"
const ORDER := "illusion+life"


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


func test_only_the_real_sprout_closes_and_spends_control_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("sprout")),"paid seed"):
			var q: Dictionary = c.planted[f.get_instance_id()]
			t.check(q.buds.size()==4 and c.knots.is_empty(),"one pending root and three pictures")
			pairs_of(m).touch("light","flash",c.pictures[0].at if not c.pictures.is_empty() else q.at)
			await Kit.steps(self,HZ/2)
			t.check(c.opened and c.knots.is_empty() and hits.size()==1,"Light removes false paths but the delayed root still warns")
			if t.check(await until(HZ,func():return notes.has("caught")),"the planted foe took one grip"):
				var g: Node = c.knots[0]
				t.check(g.f==f and c.knots.size()==1 and c.age-float(q.born)>=Tuning.f("combo.illusion_life.grow_s") and not RuneTrap.claim_control(f,0.1),"one delayed control in the shared immunity ledger")
				pairs_of(m).touch("fire","burn",g.anchor)
				t.check(await until(HZ/3,func():return not is_instance_valid(g) or g.done),"fire frees bound ankles")
	await Kit.close(self,m)


func test_a_step_or_fire_beats_the_visible_stem() -> void:
	for fire: bool in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.7,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("sprout")),"the sprout is readable"):
				var a: Vector3 = c.planted[f.get_instance_id()].at
				if fire:
					pairs_of(m).touch("fire","burn",a+UP*0.081)
				else:
					f.teleport(a+Vector3.BACK*3.55,true)
				await Kit.steps(self,HZ*2)
				t.check(notes.has("singed" if fire else "stepped_out") and not notes.has("caught") and hits.size()==1,"one initial impact but no late grip")
		await Kit.close(self,m)


func test_friendly_sprout_closes_only_one_real_wound_after_growth() -> void:
	var m := await duel()
	await lane(m,6.35,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var legs := RuneTrap.shins_of(f)
	if t.check(legs.size()>=2,"both shins"):
		legs[0].bleed = 1.3
		legs[1].bleed = 1.3
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("sprout")),"an ally can receive the real seed"):
				t.check(legs[0].bleed>0.0 and legs[1].bleed>0.0,"no instant healing")
				if t.check(await until(HZ*2,func():return notes.has("stitched")),"one real stitch"):
					t.check((legs[0].bleed==0.0)!=(legs[1].bleed==0.0) and hits.is_empty() and not notes.has("caught"),"only one cut closes and there is no friendly attack")
	await Kit.close(self,m)


func test_only_one_of_the_four_hedges_can_block_a_shot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.16,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"wall",foot_of(f)-Vector3.RIGHT*3.51)
	if windy_paid(c,ID,"wall") and t.check(c.offsets.size()==3 and not is_instance_valid(c.slab),"four pictures before growth"):
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and is_instance_valid(c.slab)),"the live hedge claims one physical wall"):
			var wood: Breakable = c.slab
			t.check(is_instance_valid(c.claim) and wood.has_meta(&"awake_wall"),"one wall claim")
			pairs_of(m).touch("fire","burn",wood.global_position+UP*0.81)
			t.check(not is_instance_valid(c.slab) and not is_instance_valid(c.claim),"a burnt hedge gives the slot back")
	await Kit.close(self,m)


func test_a_screen_protects_the_real_flying_seed_from_side_fire() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.16,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one swept seed"):
		var seed: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var slab := BoxShape3D.new()
		slab.size = Vector3(1.76,1.25,0.098)
		var block := CollisionShape3D.new()
		block.shape = slab
		wall.add_child(block)
		m.court.add_child(wall)
		wall.global_position = seed.pos+Vector3.BACK*0.58
		await Kit.steps(self,1)
		var heat := seed.pos+Vector3.BACK*0.96
		c.flame(heat,1.03)
		t.check(seed.in_flight() and not marks.has("singed"),"side fire cannot cross the new wall")
		t.check(await until(HZ*2,func():return marks.has("pressure") and marks.has("sprout")),"the physical seed reached the original target")
	await Kit.close(self,m)
