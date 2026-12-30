extends "res://tests/clutter_kit.gd"
const ID := "evil_eye"
const ORDER := "psychic+animation"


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
		foe.facing = PI*0.5
		foe.open_cut = true
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		foe.facing = -PI*0.5
		t.eq(offer.call(),"","avoid spending on an averted face")
		foe.facing = PI*0.5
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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func _drop_on(m: DuelMatch,body: Node3D,school: String,kind: String) -> void:
	m.court.solid.spawn({"mat":"stone_pebble","cast":914998,"school":school,"kind":kind,"form":"bolt","caster":m.wizard(1).f,
		"pos":body.global_position+Vector3.UP*0.83,"vel":Vector3.DOWN*28.3,"mass_kg":0.71,"size_m":0.09,"g":0.0,"draw":false})


func test_a_watched_stool_charges_the_same_brow_and_shares_one_budget() -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("caught_eye")),"a visible item woke after an accepted brow hit"):
			var tool: Node3D = c.walkers.front()
			var id: int = tool.origin_id
			var kg: float = tool.kg
			t.check(tool.foe==f and not tool.stalking and tool.launched and _slots(m,0)==1,"one charge aimed at the witness")
			t.check(not is_instance_id_valid(id) or instance_from_id(id).broken,"the source was really spent")
			if t.check(await until(HZ*2,func():return hits.size()>=2),"brow followed by the stool"):
				t.check(hits.size()==2 and hits[0].part==f.head and hits[0].h.school=="psychic" and hits[1].h.school=="animation","the brow and board are separate real contacts")
				t.check(hits[1].h.get_meta(&"origin_piece",-1)==id and is_equal_approx(hits[1].h.mass_kg,kg) and hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.01,"real stock mass and one shared budget")
			t.eq(_slots(m,0),0,"charge used up its summon slot")
	await Kit.close(self,m)


func test_a_late_visible_prop_can_wake_but_looking_into_empty_sky_saves_it() -> void:
	for avert: bool in [true,false]:
		var m := await duel()
		await lane(m,6.76,5.0)
		var me := m.wizard(0).f
		var f := m.wizard(1).f
		await _no_chairs(m,me.torso.global_position)
		_watch(m,me.torso.global_position,true)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return not hits.is_empty()),"the brow can land without a prop"):
				m.inputs[1].cam.pitch = 1.23 if avert else -0.21
				var b := _bench(m,foot_of(me)+Vector3.BACK*0.91)
				var id := b.get_instance_id()
				await Kit.steps(self,HZ/3)
				if avert:
					await Kit.steps(self,HZ*2)
					t.check(not notes.has("woke") and not b.broken and hits.size()==1,"a real loose prop stayed idle outside the view")
				else:
					t.eq(notes.get("woke",-1),id,"one later glance found a real object")
		await Kit.close(self,m)


func test_necromancy_stills_the_charge_without_an_allegiance_swap() -> void:
	var m := await duel()
	await lane(m,6.44,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("caught_eye")),"charged stool"):
			_drop_on(m,c.walkers.front(),"necromancy","blunt")
			await Kit.steps(self,HZ)
			t.check(notes.has("stilled") and not notes.has("board") and not notes.has("seized") and hits.size()==1 and _slots(m,0)==0,"one brow only, stock released")
	await Kit.close(self,m)


func test_a_full_summon_cap_leaves_the_prop_and_the_brow_impact() -> void:
	var m := await duel()
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	_watch(m,me.torso.global_position,true)
	for i: int in Tuning.i("duel.max_summons"):
		var seat := Node.new()
		seat.set_meta(&"raised_by",me.get_instance_id())
		m.court.add_child(seat)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("full") and not notes.has("woke") and hits.size()==1,"cap stops only the secondary charge")
	await Kit.close(self,m)


func test_only_a_visible_unheld_piece_can_take_the_second_turn() -> void:
	var m := await duel()
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	await _no_chairs(m,me.torso.global_position)
	var chair := _bench(m,foot_of(me)+Vector3.BACK*1.14)
	var original := chair.get_instance_id()
	chair.set_meta(&"ord_tk_held",f.get_instance_id())
	_watch(m,me.torso.global_position,true)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return not hits.is_empty()),"a real brow blow began the search"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ/4)
		if t.check(is_instance_valid(chair) and not chair.broken and _slots(m,0)==0 and not notes.has("woke"),"there was no loose furniture"):
			chair.remove_meta(&"ord_tk_held")
			t.check(await until(HZ,func():return notes.get("woke",-1)==original),"the same piece only wakes when physically free")
	await Kit.close(self,m)


func test_the_real_chair_credits_one_swept_limb_after_landing() -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	for wearer: Fighter in [f,m.wizard(0).f]:
		var cells := wearer.armor_cells(wearer.by_name.keys())
		t.check(is_zero_approx(wearer.armor_weight()) and cells.all==0 and cells.on==0,"bare robe and wand")
	_watch(m,m.wizard(0).f.torso.global_position,true)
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
				t.check(direction.is_normalized() and direction.dot(incoming)>0.60 and direction.y>0.45,"distinct, bounded answer")
				print("CHAIR_CONTACT ",ID," ",landed.limb," ",landed.at," ",direction)
	await Kit.close(self,m)
