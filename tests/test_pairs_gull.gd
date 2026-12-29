extends "res://tests/dark_floor_kit.gd"
const ID := "gull"
const ORDER := "air+beasts"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("front",-1)==who and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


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
		t.eq(offer.call(),"bolt","far gust")
		foe.ward = true
		t.eq(offer.call(),"","do not spend a gust on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","prepare a long patrol")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no rune under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func _trinket(m: DuelMatch,pt: Vector3,kg: float) -> Breakable.Piece:
	var item := Breakable.Piece.new()
	item.collision_layer = Breakable.LAYER_RUBBLE
	item.collision_mask = VoxelPart.LAYER_WORLD
	item.mass = kg
	var shell := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.141,0.122,0.103)
	shell.shape = slab
	item.add_child(shell)
	item.set_meta(&"kind","wood")
	m.court.add_child(item)
	item.global_position = pt
	item.add_to_group(&"ammo")
	return item


func test_pressure_precedes_real_downwind_cuts_and_ground_phase() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.6,5.0)
	var f := m.wizard(1).f
	var blows := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bird") and not blows.is_empty()),"wind opens its lane"):
			t.check(blows.size()==1 and blows[0].h.kind=="blunt" and not notes.has("dives"),"one leading gust")
			var bird: Node3D = c.birds[0]
			t.check(bird.has_meta(&"raised_by") and is_equal_approx(bird.health,float(c.cfg.hp)*Tuning.f("combo.payload_share")),"one paid payload animal")
			if t.check(await until(HZ*2,func():return blows.size()>=2),"a physical follow-up"):
				t.check(blows[1].h.kind=="cut" and notes.has("pecks") and blows[1].h.velocity.dot(bird.axis)>0.0,"a cut travelling downwind")
			t.check(await until(5*HZ,func():return notes.has("grounded")),"no perpetual air patrol")
	await Kit.close(self,m)


func test_only_one_light_object_is_carried_to_the_downwind_end() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bird")),"one real lane"):
			# Resting rubble sets solid after one second. Leave both items
			# loose for the first dive, within the original two-second window.
			var deadline := Engine.get_physics_frames()+2*HZ
			if not t.check(await until(HZ,func():return notes.has("dives")),"the gull starts its dive"):
				await Kit.close(self,m)
				return
			var bird: Node3D = c.birds[0]
			var route: Dictionary = bird.route
			var origin: Vector3 = (route.end-route.along*2.21).slide(UP)
			var heavy := _trinket(m,origin+Vector3.BACK*0.41+UP*0.118,Tuning.f("combo.air_beasts.carry_kg")+0.3)
			var light := _trinket(m,origin+UP*0.118,0.317)
			var id := light.get_instance_id()
			t.check(c._eligible_item(light) and not c._eligible_item(heavy),"only the loose light piece qualifies")
			var left := deadline-Engine.get_physics_frames()
			if t.check(await until(left,func():return notes.get("snatched",-1)==id),"snatched the original light item"):
				t.check(light.freeze and not light.is_in_group(&"ammo") and not heavy.freeze and heavy.is_in_group(&"ammo"),"held object excluded from further loans")
				if t.check(await until(HZ,func():return notes.get("freed",-1)==id),"released original object"):
					t.check(not light.freeze and light.is_in_group(&"ammo") and light.collision_layer==Breakable.LAYER_RUBBLE,"collision and ownership restored")
					t.check(light.global_position.x>origin.x+0.88,"material travelled downwind")
	await Kit.close(self,m)


func test_a_new_physical_wall_between_passes_ends_the_lane() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.5,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bird")),"start before cover"):
			var bird: Node3D = c.birds[0]
			var wall := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var slab := BoxShape3D.new()
			slab.size = Vector3(0.28,3.4,2.6)
			shape.shape = slab
			wall.collision_layer = VoxelPart.LAYER_WORLD
			wall.add_child(shape)
			m.court.add_child(wall)
			wall.global_position = bird.route.start.lerp(bird.route.end,0.29)
			t.check(await until(HZ,func():return notes.has("crosswall")),"new cover actually intersects the wind")
			await Kit.steps(self,HZ)
			t.check(not notes.has("beak") and not is_instance_valid(bird),"no clip or retained slot")
	await Kit.close(self,m)


func test_psychic_releases_a_hunting_gull() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.65,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bird")),"a visible bird"):
			var body: Node3D = c.birds[0]
			pairs_of(m).touch("psychic","bolt",body.global_position)
			t.check(notes.has("scared") and not body.has_meta(&"raised_by") and c.birds.is_empty(),"repelled immediately")
			await Kit.steps(self,HZ*2)
			t.check(not notes.has("beak"),"no later dive from a retired body")
	await Kit.close(self,m)
