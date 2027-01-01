extends "res://tests/clutter_kit.gd"
const ID := "freight_gate"
const ORDER := "space+animation"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


# Charge normally and aim at the exposed strip beside the living target.
# The Rune drops from overhead. Its walker must have a clear landing box
# 0.74 m beyond the mark, away from both the body and the supply bench.
var _sighting_freight := false


func look(d: CreatureDirector,at: Vector3) -> void:
	if _sighting_freight and d.yard.caster.charged():
		var axis := (at-d.player()).slide(UP).normalized()
		var radius := float(Tuning.value("lab.freight_gate").rune_m)
		at = at.slide(UP)-axis.cross(UP)*(radius*0.82)
	super(d,at)


func cast_at(d: CreatureDirector,a: Creature,symbols: Array,form := "bolt") -> Node:
	if form!="rune" or symbols!=BOOK[ID]:
		return await super(d,a,symbols,form)
	var prior: bool = d.caster.draw_then_aim
	d.caster.draw_then_aim = true
	_sighting_freight = true
	var c: Node = await super(d,a,symbols,form)
	_sighting_freight = false
	d.caster.draw_then_aim = prior
	if not t.check(is_instance_valid(c) and c.spec.form=="rune" and not c.trap.is_empty()
			and is_instance_valid(c.entry.get("body")) and c.entry.body is Breakable
			and c.entry.body.collision_layer!=0 and c.entry.body.kind=="wood","freight_gate rune reserved visible wood"):
		return c
	var stock: int = c.entry.body.get_instance_id()
	var trial: int = c.trial_id
	var target := a.get_instance_id()
	var owner: int = d.wizard.f.slot
	var notes: Dictionary = c.told
	print("FREIGHT_AIM stock=",stock," mark=",c.trap.at," toad=",a.pos()," v=",a.torso.linear_velocity)
	pairs_in(d).said.connect(func(actor: Node,tag: String):
		if actor!=c or tag!="paid_off" or notes.has("pressure"):
			return
		var parcel := false
		for e: Dictionary in actor.home.room.waiting:
			if e.cast!=actor or e.id!=trial or e.a!=a or e.J<=0.0:
				continue
			var h: HitEvent = e.contact
			if h.caster_id==owner and h.school=="animation" and h.velocity.y<0.0 and h.momentum()>0.0 and h.get_meta(&"pair","")==ORDER and h.get_meta(&"origin_piece",0)==stock:
				parcel=true
		print("FREIGHT_CONTACT stock=",stock," trial=",trial," target=",target," matched=",parcel)
		t.check(trial>0 and parcel and notes.get("parcel")==stock and notes.get("woke")==stock
				and notes.get("sprung")==a and notes.get("paid_off")==a and a.get_instance_id()==target
				and notes.has("exit") and not notes.has("lost"),"freight_gate rune delivered the reserved parcel to its live trigger"))
	return c


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await _turn_to_exit()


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


func _turn_to_exit() -> void:
	for turn: bool in [false,true]:
		var m := await duel()
		await lane(m,5.73,5.0)
		var ci := m.court.caster
		var hits := gravity_hits(m,m.wizard(0).f,ORDER)
		ci.press(1-ci.wand_hand())
		await Kit.steps(self,22)
		var c := await rival_casts(m,BOOK[ID])
		if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one readable shipping label"):
			var q: Dictionary = c.marks[0]
			var notes: Dictionary = c.told
			if turn:
				aim_at(m,q.exit)
			await Kit.steps(self,HZ)
			t.check(q.gate.passes==1 and notes.has("ward")==turn,"the ward has to face the actual parcel")
			t.check(hits.size()==(0 if turn else 1) and notes.has("pressure")!=turn,"one real impact or a broken parcel")
		ci.unpress(1-ci.wand_hand())
		await Kit.close(self,m)


func test_one_reserved_prop_emerges_then_lands_a_second_hit_under_one_budget() -> void:
	var m := await duel()
	await lane(m,5.0,2.6)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.entry.is_empty() and c.marks.size()==1,"paid passage and real matter"):
		var notes: Dictionary = c.told
		var id: int = c.entry.body.get_instance_id()
		var mass: float = c.entry.kg
		var q: Dictionary = c.marks[0]
		t.check(c.entry.body.collision_layer!=0 and _slots(m,0)==0,"furniture is still targetable during the chime")
		if t.check(await until(HZ,func():return not hits.is_empty()),"a real side hit"):
			var body: Node = c.walkers[0]
			t.check(body.origin_id==id and notes.parcel==id and q.gate.passes==1 and _slots(m,0)==1,"one body, one pass and one slot")
			t.check(is_equal_approx(body.kg,mass) and is_equal_approx(body.hp,float(c.cfg.tool_hp)*(0.54+float(c.entry.k)*0.46)*Tuning.f("combo.payload_share")),"original weight and reduced summon health")
			var remaining: float = c.left_for(f)
			if t.check(await until(HZ*3,func():return hits.size()>=2),"the delivered parcel actually walks and fights"):
				t.check(notes.ram==id and c.left_for(f)<remaining and c.left_for(f)>=-0.0001,"the second wound spends the same budget")
				t.eq(_slots(m,0),0,"the spent parcel is no longer a summon")
	await Kit.close(self,m)


func test_preflight_counters_do_not_substitute_a_second_piece() -> void:
	for counter: String in ["break","arcane","full"]:
		var m := await duel()
		await lane(m,5.67,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(not c.entry.is_empty() and c.marks.size()==1,"there is a first parcel"):
			var notes: Dictionary = c.told
			var b: Node = c.entry.body
			if counter=="break":
				b.queue_free()
			elif counter=="arcane":
				pairs_of(m).touch("arcane","blunt",c.marks[0].exit)
			else:
				for i: int in Tuning.i("duel.max_summons"):
					var seat := Node.new()
					seat.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
					m.court.add_child(seat)
			await Kit.steps(self,HZ)
			t.check(notes.has({"break":"lost","arcane":"sealed","full":"full"}[counter]) and not notes.has("parcel") and hits.is_empty(),"interrupted shipment — "+counter)
			if counter!="break":
				t.check(is_instance_valid(b) and b.collision_layer!=0,"no payment in furniture for a cancelled trip")
		await Kit.close(self,m)


func test_necromancy_at_the_landing_ends_the_original_summons_pursuit() -> void:
	var m := await duel()
	await lane(m,6.51,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("parcel")),"actual delivered body"):
			pairs_of(m).touch("necromancy","blunt",c.walkers[0].global_position)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("unbound") and not notes.has("ram") and hits.size()==1 and _slots(m,0)==0,"the counter leaves only the original contact")
	await Kit.close(self,m)


func test_empty_room_cannot_supply_a_free_hunter() -> void:
	var m := await duel()
	await lane(m,5.97,5.0)
	# (From both of them and from the wand: a thing behind something else is not seen from one place alone.)
	for at: Vector3 in [m.wizard(0).f.torso.global_position,m.wizard(1).f.torso.global_position,m.wizard(0).tip(),m.wizard(0).tip()+Vector3.UP*0.6,m.wizard(0).f.torso.global_position+Vector3.RIGHT*0.7]:
		await _no_chairs(m,at)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("no_prop") and not notes.has("parcel") and hits.is_empty() and _slots(m,0)==0,"a chime cannot invent a chair: %s, %d hits" % [notes.keys(),hits.size()])
	await Kit.close(self,m)
