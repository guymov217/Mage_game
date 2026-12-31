extends "res://tests/dark_floor_kit.gd"
const ID := "usurp"
const ORDER := "animation+necromancy"


var _supply_stock := false


func _bench_stock(yard: Courtyard, wizard_body: Fighter, aim: Vector3) -> void:
	const Shelf := preload("res://scripts/duel/pairs/prop_stock.gd")
	var at := wizard_body.torso.global_position
	if Shelf.nearest(yard,at,false).is_empty():
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var foot := foot_of(wizard_body) + at.direction_to(aim).cross(UP).normalized()*1.87
		Breakable.make(yard,"env_bench","wood",foot,0.0,slab,UP*0.37,[],{},false)
		await Kit.steps(self,3)
	t.check(not Shelf.nearest(yard,wizard_body.torso.global_position,false).is_empty(),"real reachable bench")


func lane(m: DuelMatch, gap := 10.0, z := 2.6) -> void:
	await super(m,gap,z)
	if _supply_stock:
		await _bench_stock(m.court,m.wizard(0).f,m.wizard(1).f.torso.global_position)


func rival_casts(m: DuelMatch, symbols: Array, form := "bolt", limb := "", size := 0.23) -> Node:
	if _supply_stock:
		await _bench_stock(m.court,m.wizard(1).f,m.wizard(0).f.torso.global_position)
	return await super(m,symbols,form,limb,size)


func cast_at(d: CreatureDirector, a: Creature, symbols: Array, form := "bolt") -> Node:
	if _supply_stock:
		await _bench_stock(d.yard,d.wizard.f,a.pos())
	return await super(d,a,symbols,form)


func coat_in_room(d: CreatureDirector, a: Creature, symbols: Array, first_tick := false) -> Node:
	if _supply_stock:
		await _bench_stock(d.yard,d.wizard.f,a.pos())
	return await super(d,a,symbols,first_tick)


func test_all_eight_endings_in_duel() -> void:
	_supply_stock = true
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])
	_supply_stock = false


func test_all_endings_on_a_moving_toad() -> void:
	_supply_stock = true
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	_supply_stock = false


func test_other_seat_and_real_ward() -> void:
	_supply_stock = true
	await from_the_other_seat([ID])
	await windy_ward(ID)
	_supply_stock = false


func test_coat_sender_identity_and_bystander() -> void:
	_supply_stock = true
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
	_supply_stock = false


func test_actual_moving_target() -> void:
	_supply_stock = true
	await moving_aperture(ID,ORDER)
	_supply_stock = false


func test_bot_opportunities() -> void:
	_supply_stock = true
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"burst","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)
	_supply_stock = false


func _bench(m: DuelMatch,at: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,0.62,0.46)
	var b := Breakable.make(m.court,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
	b.has_chunk_model = false
	return b


func _no_chairs(m: DuelMatch,at: Vector3) -> void:
	const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	for i in 120:
		var item := Stock.nearest(m.court,at,false)
		if item.is_empty():
			break
		Stock.take(item)
	await Kit.steps(self,3)


func _slots(m: DuelMatch,seat: int) -> int:
	var n := 0
	for child: Node in m.court.get_children():
		if not child.is_queued_for_deletion() and child.get_meta(&"raised_by",0)==m.wizard(seat).f.get_instance_id():
			n += 1
	return n


func test_enemy_prop_changes_hands_once_and_the_carrying_prop_is_exempt() -> void:
	var m := await lab_match(BOOK[ID], {"pairs_both_seats": true})
	await lane(m,3.24,5.0)
	_bench(m,foot_of(m.wizard(1).f)+Vector3.BACK*1.05)
	_bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.05)
	# The second seat otherwise keeps its duel-only endings. It is the
	# rival who needs to draw the Giant Prop mantle in this lab.
	m.casters[1].forms_allowed = Pairs.forms_of(BOOK.giant_prop).duplicate()
	var hostile := await rival_casts(m,BOOK.giant_prop,"imbue")
	if windy_paid(hostile,"giant_prop","imbue") and t.check(hostile.prop.has("id") and hostile.coat>0.0,"one hostile held piece"):
		var enemy_id: int = hostile.prop.id
		var old: Dictionary = hostile.told
		var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
		if windy_paid(c,ID,"nova"):
			var notes: Dictionary = c.told
			if t.check(notes.get("turned")==enemy_id and old.has("seized"),"a real foreign prop, not a duplicate"):
				t.check(c.prop.id!=enemy_id and c.tools.size()==1 and _slots(m,0)==1,"our carrier was exempt and the turncoat has a slot")
				t.check(c.tools[0].foe==m.wizard(1).f and c.tools[0].origin_id==enemy_id,"the old caster is the new target")
				t.check(await until(2*HZ,func():return notes.has("heading")),"the seized prop commits to the old caster")
				t.eq(c.transfers.size(),1,"the old cast can pay once")
	await Kit.close(self,m)


func test_a_real_impact_can_raise_one_local_arm_and_life_dissolves_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	_bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.16)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var bone := cold_arm(m,foot_of(f)+Vector3.BACK*1.22)
		t.check(not notes.has("risen") and not bone.has_meta(&"ossuary_spent"),"no payment in flight")
		if t.check(await until(HZ*2,func():return notes.has("risen")),"one bone at the collision"):
			var g: Node3D = c.guards[0]
			t.check(notes.get("receipt")==f.get_instance_id() and bone.has_meta(&"ossuary_spent") and _slots(m,0)==1,"an accepted wound plus one cold arm")
			pairs_of(m).touch("life","bolt",g.global_position+UP)
			t.check(notes.has("dust") and c.guards.is_empty() and _slots(m,0)==0,"Life immediately frees the guard")
	await Kit.close(self,m)


func test_empty_lane_and_spent_quota_never_create_an_object() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.51,5.0)
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("no_prop") and c.thrown.is_empty() and c.struck.is_empty() and c.tools.is_empty(),"no real prop, no charge")
	await Kit.close(self,m)


func test_a_full_roster_cannot_spend_a_remnant_or_steal_the_enemies_coat() -> void:
	var m := await lab_match(BOOK[ID], {"pairs_both_seats": true})
	await lane(m,3.19,5.0)
	for i: int in Tuning.i("duel.max_summons"):
		var node := Node.new()
		m.court.add_child(node)
		node.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	_bench(m,foot_of(m.wizard(1).f)+Vector3.BACK*1.02)
	_bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.09)
	# The second seat otherwise keeps its duel-only endings. It is the
	# rival who needs to draw the Giant Prop mantle in this lab.
	m.casters[1].forms_allowed = Pairs.forms_of(BOOK.giant_prop).duplicate()
	var hostile := await rival_casts(m,BOOK.giant_prop,"imbue")
	if windy_paid(hostile,"giant_prop","imbue"):
		var old: Dictionary = hostile.told
		var bone := cold_arm(m,foot_of(m.wizard(1).f)+Vector3.FORWARD*1.04)
		var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
		if windy_paid(c,ID,"nova"):
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ/3)
			t.check(notes.has("full") and not notes.has("turned") and not old.has("seized") and not bone.has_meta(&"ossuary_spent"),"no stolen slot or lost material")
	await Kit.close(self,m)


func test_beast_reaction_requires_both_cell_loss_and_a_real_prop() -> void:
	_supply_stock = true
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var id := beast.get_instance_id()
	var before: int = beast.visual.cell_count()
	var c := await cast_at(d,beast,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("receipt")==id),"the charged furniture marked that toad"):
			t.check(notes.has("lifted") and beast.visual.cell_count()<before,"the carrier is spent and actual cells were lost")
	await shut(d)
	_supply_stock = false
