extends "res://tests/clutter_kit.gd"
const ID := "iron_march"
const ORDER := "alchemy+animation"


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


func test_paid_bead_consumes_one_bench_and_one_slot_then_pays_a_second_blow() -> void:
	var m := await duel()
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("march")),"a real visible bench was consumed"):
			var tool: Node = c.walkers[0]
			t.check(tool.material=="iron" and tool.kg>tool.board_kg and _slots(m,0)==1,"the whole object became heavy iron")
			t.check(not is_instance_id_valid(tool.origin_id) or instance_from_id(tool.origin_id).broken,"the old body is gone")
			t.check(await until(HZ*2,func():return hits.size()>=2 and notes.has("hammer")),"paid bead plus blunt machine strike")
			t.check(notes.hammer==notes.march and notes.pressure==f.get_instance_id() and _slots(m,0)==0,"Bolt leaves no spare summon")
	await Kit.close(self,m)


func test_metal_ignores_cut_and_fire_but_stalls_then_breaks_under_a_real_rock() -> void:
	var m := await duel()
	await lane(m,11.0,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("march")),"marching stool"):
			var tool: Node3D = c.walkers[0]
			var hp: float = tool.hp
			var axis: Vector3 = tool.global_position
			pairs_of(m).touch("fire","bolt",axis)
			pairs_of(m).touch("lightning","bolt",axis)
			_drop_on(m,tool,"blades","cut")
			t.check(await until(HZ/2,func():return notes.has("skated")),"cut glances off the actual collider")
			await Kit.steps(self,HZ/3)
			t.check(notes.has("stalled") and tool.hp==hp and tool.global_position.distance_to(axis)<0.12,"lightning parks the conductor without destroying it")
			_drop_on(m,tool,"earth","blunt")
			var walker: WeakRef = weakref(tool)
			t.check(await until(HZ/2,func():return walker.get_ref()==null or walker.get_ref().dead),"blunt contact breaks iron")
	await Kit.close(self,m)


func test_taken_machine_keeps_one_controller_then_alchemy_restores_fuel() -> void:
	var m := await duel()
	await lane(m,9.8,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("march")),"a machine woke"):
			var tool: Node3D = c.walkers[0]
			var n: int = c.iron_knots().size()
			_drop_on(m,tool,"necromancy","blunt")
			if t.check(await until(HZ/2,func():return notes.has("seized")),"real opposite ownership"):
				t.check(_slots(m,1)==1 and tool._enemy(m.wizard(0).f) and not tool._enemy(m.wizard(1).f),"foe selection follows the new owner")
				pairs_of(m).alchemy_contact(tool.global_position)
				t.check(tool.material=="wood" and is_equal_approx(tool.kg,tool.board_kg) and c.iron_knots().size()<n,"the weight and metal arc point disappear together")
				pairs_of(m).touch("fire","bolt",tool.global_position)
				t.check(tool.dead and _slots(m,1)==0,"plain wood burns and releases the transferred slot")
	await Kit.close(self,m)


func test_marching_weight_breaks_only_the_through_board_and_falls_to_bedding() -> void:
	var m := await duel()
	await lane(m,10.9,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("march")),"paid guard"):
			var tool: Node3D = c.walkers[0]
			var slab := BoxShape3D.new()
			slab.size = Vector3(1.7,0.16,1.7)
			var a := tool.global_position+Vector3.UP*1.68
			var board := Breakable.make(m.court,"ac_low_wall","wood",a,0.0,slab,Vector3.ZERO,[],{},false,0.36)
			board.has_chunk_model = false
			board.set_meta(&"through",true)
			tool.global_position = a+Vector3.UP*0.53
			pairs_of(m).touch("lightning","bolt",tool.global_position)
			t.check(await until(HZ,func():return notes.has("broken_floor")),"a heavy step reaches the gallery support")
			t.check(await until(HZ*2,func():return is_instance_valid(tool) and tool.global_position.y<a.y-0.47),"the real kinematic body drops")
	await Kit.close(self,m)


func test_an_intercepted_paid_bead_leaves_the_real_bench_in_place() -> void:
	var m := await duel()
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var result := []
	var evidence := {}
	var wood := preload("res://scripts/duel/pairs/iron_stock.gd").wood(m.court,f.torso.global_position)
	t.check(not wood.is_empty(),"genuine nearby fuel before launch")
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,_part: VoxelPart,res: Dictionary):
		if target==f and h.get_meta(&"pair","")==ORDER:
			result.append({"ev":h,"res":res}))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var previous := f.untouchable
		var who := c.get_instance_id()
		var guard := func(target: Fighter) -> void:
			if target!=f:
				return
			for row: Dictionary in m.court.hits._q:
				if row.f==f and row.ev.get_meta(&"transmute_owner",0)==who:
					evidence["hit"] = row.ev
					f.untouchable = true
					return
		c.body_affected.connect(guard,CONNECT_ONE_SHOT)
		var arrived := await until(HZ,func():return not result.is_empty())
		f.untouchable = previous
		if t.check(arrived and result.size()==1,"one paid bead reached the body resolver"):
			t.check(result[0].ev==evidence.get("hit") and result[0].res.get("blocked",false),"that exact projectile met live protection")
		await Kit.steps(self,HZ)
		t.check(not notes.has("march") and not notes.has("timber") and _slots(m,0)==0,"no machine after rejection")
		t.check(wood.all(func(q):return is_instance_valid(q.body) and not q.body.broken),"the fuel survived")
	await Kit.close(self,m)


func test_bot_can_still_throw_an_iron_coat_when_every_summon_seat_is_occupied() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"stock-aware bot ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offers := func() -> Array:
			var available := []
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair in [ORDER,"animation+alchemy","gravity+animation","animation+gravity"] and row.form=="bolt":
					available.append(row.pair)
			return available
		t.check(offers.call().size()==4,"real benches at the hand and the distant mark")
		for i: int in Tuning.i("duel.max_summons"):
			var seat := Node.new()
			seat.set_meta(&"raised_by",m.wizard(1).f.get_instance_id())
			m.court.add_child(seat)
		t.eq(offers.call(),["animation+alchemy"],"only a direct throw needs no walker")
		await _no_chairs(m,me.pos)
		t.check(offers.call().is_empty(),"an empty yard prevents even that throw")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
