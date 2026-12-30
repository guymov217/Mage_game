extends "res://tests/clutter_kit.gd"
const ID := "unwatched"
const ORDER := "animation+psychic"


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
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func _drop_on(m: DuelMatch,body: Node3D,school: String,kind: String) -> void:
	m.court.solid.spawn({"mat":"stone_pebble","cast":914998,"school":school,"kind":kind,"form":"bolt","caster":m.wizard(1).f,
		"pos":body.global_position+Vector3.UP*0.83,"vel":Vector3.DOWN*28.3,"mass_kg":0.71,"size_m":0.09,"g":0.0,"draw":false})


# The shared hostile-contact sweeps use the explicit Light counter to
# force the straight run even as a test dummy stares right down the lane.
# The independent paid tests below switch off that fixture.
var lit_fixture := true


func _expose(c: Node,event: String) -> void:
	if lit_fixture and event=="quarry" and c.spec.subject+"+"+c.spec.payload==ORDER:
		var tool: Node3D = c.walkers.back()
		c.lit_segment(tool.global_position-UP*0.11,tool.global_position+UP*0.16,0.18)


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	# Long runs need an unobstructed route for the real chair's hull.
	# Leave close-range spells and explicit scenery cases unchanged.
	await super(m,gap,5.93 if lit_fixture and z==2.6 and gap>=4.9 else z)
	if not pairs_of(m).said.is_connected(_expose):
		pairs_of(m).said.connect(_expose)


func room(key: String) -> CreatureDirector:
	var d := await super(key)
	pairs_in(d).said.connect(_expose)
	return d


func test_the_target_can_freeze_then_release_then_dodge_the_same_stool() -> void:
	lit_fixture = false
	var m := await duel()
	await lane(m,7.13,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.walkers.size()==1,"real watcher"):
		var notes: Dictionary = c.told
		var tool: Node3D = c.walkers.front()
		var at := tool.global_position
		_watch(m,at,true)
		await Kit.steps(self,HZ/2)
		t.check(tool.frozen and tool.global_position.is_equal_approx(at) and hits.is_empty(),"watching the stool actually pinned its feet")
		_watch(m,at,false)
		await Kit.steps(self,HZ/3)
		var next := tool.global_position
		t.check(notes.has("crept") and next.distance_to(at)>0.61 and not tool.launched,"unwatched measured motion")
		_watch(m,next,true)
		await Kit.steps(self,HZ/5)
		t.check(tool.frozen and next.is_equal_approx(tool.global_position),"a second glance pins it at the new place")
		_watch(m,next,false)
		if t.check(await until(HZ*3,func():return notes.has("rush")),"straight lunge committed"):
			var run: Vector3 = notes.rush
			f.teleport(foot_of(f)+run.cross(UP)*2.37,true)
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("board"),"a sidestep after the lunge avoided the blow")
	await Kit.close(self,m)
	lit_fixture = true


func test_a_real_unseen_run_lands_with_its_source_mass_and_no_free_repeat() -> void:
	lit_fixture = false
	var m := await duel()
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,false)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.walkers.size()==1,"one real stool"):
		var notes: Dictionary = c.told
		var id: int = c.walkers.front().origin_id
		var kg: float = c.walkers.front().kg
		var cap: float = c.budget
		if t.check(await until(HZ*3,func():return not hits.is_empty()),"it lunged and landed"):
			await Kit.steps(self,HZ/3)
			t.check(notes.has("crept") and not notes.has("unmasked") and notes.get("board",-1)==id,"the same real body crossed the room")
			t.check(hits.size()==1 and is_equal_approx(hits[0].h.mass_kg,kg) and hits[0].h.momentum()<=cap+0.01 and _slots(m,0)==0,"single mass-priced charge")
	await Kit.close(self,m)
	lit_fixture = true


func test_a_light_beam_breaks_the_stare_and_a_necromancer_steals_the_original_slot() -> void:
	lit_fixture = false
	for steal: bool in [true,false]:
		var m := await duel()
		await lane(m,6.6,5.0)
		var f := m.wizard(1).f
		_watch(m,m.wizard(0).f.torso.global_position,true)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.walkers.size()==1,"one stool"):
			var tool: Node3D = c.walkers.front()
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ/2)
			t.check(tool.frozen and hits.is_empty(),"frozen before the counter")
			if steal:
				_drop_on(m,tool,"necromancy","blunt")
				t.check(await until(HZ/5,func():return notes.has("seized")),"real opposing contact")
				t.check(tool.pilot==f and tool.foe==m.wizard(0).f and _slots(m,0)==0 and _slots(m,1)==1,"the same object changes ownership")
			else:
				c.lit_segment(tool.global_position-UP*0.11,tool.global_position+UP*0.18,0.17)
				t.check(await until(HZ,func():return not hits.is_empty()),"Light breaks the sight rule")
				t.check(notes.has("unmasked") and hits.size()==1 and not notes.has("crept"),"only a straight charge remains")
		await Kit.close(self,m)
	lit_fixture = true


func test_no_stock_no_target_damage() -> void:
	var m := await duel()
	await lane(m,6.6,5.0)
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("empty") and hits.is_empty() and _slots(m,0)==0,"no invented stool or spare damage")
	await Kit.close(self,m)


func test_a_held_stool_cannot_be_summoned_or_offered_as_stock() -> void:
	lit_fixture = false
	var m := await duel()
	await lane(m,6.48,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	# Clearing one layer of props can expose a previously hidden one
	# after the next physics update. Leave only the actual held stool.
	var supply := preload("res://scripts/duel/pairs/prop_stock.gd")
	for turn: int in 8:
		await _no_chairs(m,me.torso.global_position)
		if supply.nearest(m.court,me.torso.global_position,false).is_empty():
			break
	t.check(supply.nearest(m.court,me.torso.global_position,false).is_empty(),"no loose replacement before the hold")
	var chair := _bench(m,foot_of(me)+Vector3.BACK*1.1)
	chair.set_meta(&"ord_tk_held",f.get_instance_id())
	await Kit.steps(self,3)
	var stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	var loose := preload("res://scripts/duel/pairs/glancing_prop.gd")
	t.check(stock.nearest(m.court,me.torso.global_position,false,false,0.0,loose.free_piece).is_empty(),"no free prop for the bot")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ/3)
		t.check(notes.has("empty") and hits.is_empty() and not notes.has("quarry") and _slots(m,0)==0,"a paid spell never steals a held piece")
		if t.check(is_instance_valid(chair) and not chair.broken,"actual bench remains"):
			chair.remove_meta(&"ord_tk_held")
			t.check(stock.nearest(m.court,me.torso.global_position,false,false,0.0,loose.free_piece).get("body")==chair,"physically released prop now available")
	await Kit.close(self,m)
	lit_fixture = true


func test_the_real_chair_credits_one_swept_limb_after_landing() -> void:
	lit_fixture = false
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	for wearer: Fighter in [f,m.wizard(0).f]:
		var cells := wearer.armor_cells(wearer.by_name.keys())
		t.check(is_zero_approx(wearer.armor_weight()) and cells.all==0 and cells.on==0,"bare robe and wand")
	_watch(m,m.wizard(0).f.torso.global_position,false)
	var hits := gravity_hits(m,f,ORDER)
	var seen := []
	pairs_of(m).said.connect(func(actor: Node,event: String) -> void:
		if event=="chair_landed":
			seen.append(actor.told.chair_landed))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(3*HZ,func():return not seen.is_empty()),"real furniture landed"):
			await Kit.steps(self,HZ/2)
			var landed: Dictionary = seen.front()
			var tagged := hits.filter(func(q: Dictionary) -> bool:return q.h.has_meta(&"origin_piece"))
			if t.check(tagged.size()==1 and seen.size()==1,"one real impact, no repeated control"):
				var h: HitEvent = tagged[0].h
				t.check(h.caster_id==landed.pilot and h.caster_id==m.wizard(0).f.slot and h.get_meta(&"origin_piece")==landed.piece and landed.piece==notes.woke,"same object and pilot")
				t.check(h.part==landed.limb and landed.limb==String(tagged[0].part.part_name) and h.point.is_equal_approx(landed.at) and h.momentum()>0.0 and h.momentum()<=cap+0.01,"same swept limb, location and paid cap")
				var direction: Vector3 = landed.shove
				var incoming: Vector3 = landed.axis
				t.check(direction.is_normalized() and direction.dot(incoming)>0.60 and absf(direction.dot(incoming.cross(UP)))>0.5 and absf(direction.y)<0.01,"distinct, bounded answer")
				print("CHAIR_CONTACT ",ID," ",landed.limb," ",landed.at," ",direction)
	await Kit.close(self,m)
	lit_fixture = true
