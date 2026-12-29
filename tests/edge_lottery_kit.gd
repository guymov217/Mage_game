extends "res://tests/dark_floor_kit.gd"
const BladePool := preload("res://scripts/duel/pairs/blades_lots.gd")


func blade_seed(key: String,id: String,wrong := false,form := "bolt") -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var dry := BladePool.pool(Pairs.table(),form,first,false)
	var wood := BladePool.pool(Pairs.table(),form,first,true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_value in range(1,16001):
		var a := BladePool.draw(dry,cfg,serial,seed_value,first)
		if a.id!=id or (wrong and a.hint==id):
			continue
		var b := BladePool.draw(wood,cfg,serial,seed_value,first)
		if b.id==id and (not wrong or b.hint!=id):
			return seed_value
	t.check(false,"requested native reaction is reachable with and without prop stock")
	return -1


func audit_blade(key: String) -> void:
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var first := key.begins_with("chaos+")
	var bag := BladePool.pool(Pairs.table(),"bolt",first,true)
	var honest := 0
	var seen := {}
	for i in range(1,2201):
		var card := BladePool.draw(bag,cfg,i,2812,first)
		if card!=BladePool.draw(bag,cfg,i,2812,first):
			t.check(false,"same seed and ticket must agree")
			return
		seen[card.id] = true
		if card.id==card.hint:
			honest += 1
	t.check(seen.size()==bag.size() and "chaos" not in seen,"all installed choices reachable and none recursive")
	t.check(honest>1180 and honest<1450,"roughly three truthful tells in five")
	for form: String in Pairs.forms_of(BOOK.whistling_draw if first else BOOK.edge_lottery):
		var choices := BladePool.pool(Pairs.table(),form,first,true)
		t.check((first and "blades" in choices or not first and "fire" in choices) and choices.size()>=4,"usable roll on "+form)
		for id: String in choices:
			var row := BladePool.row(Pairs.table(),BladePool.order(id,first))
			t.check(form in row.forms and ResourceLoader.exists(row.script),"installed form "+id+" "+form)


func paid_blade(c: Node,key: String) -> void:
	var ex := Grammar.extras(c.spec)
	t.check(c.spec.has_meta(BladePool.TICKET) and c.ticket.tickets.size()==1 and c.plays.size()==1,"one card and one actor")
	t.check(is_equal_approx(float(c.ticket.price.total),float(ex.cost_parts.base)*float(ex.cost_parts.tier)),"settled base and tier")
	var cost: float = c.spec.mana_cost
	BladePool.quote(c.home,c.spec,c.source,c.ev.stroke,0.0)
	t.check(is_equal_approx(c.spec.mana_cost,cost),"preview cannot bill twice")
	var child: Node = c.actor
	t.check(child.source==c.source and child.trial_id==c.trial_id and child.cast_id==c.cast_id and child.get_meta(&"rolled_receipt")==key,"original paid contact")
	t.check(child.spec.subject+"+"+child.spec.payload==c.settled and c.settled.find("chaos")==-1,"real native ordered result")
	t.check(child.budget<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one room cap")
	t.check(is_equal_approx(float(child.spec.power),minf(2.25,c.spec.power*c.boost)),"one power gain")


func blade_offer(key: String,crossing: String) -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"bot book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var seen := {"pos":me.pos+Vector3.LEFT*8.7,"vel":Vector3.ZERO,"slot":0,"down":false,"ward":false,"drawing":false,"airborne":false}
		var ask := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,seen):
				if row.pair==key:
					return row.form
			return ""
		t.eq(ask.call(),"bolt","long lane")
		seen.ward = true
		t.eq(ask.call(),"","do not challenge Ward")
		seen.ward = false
		seen.pos = me.pos+Vector3.LEFT*5.0
		t.eq(ask.call(),"beam","a settled target")
		seen.vel = Vector3.RIGHT*4.1
		t.eq(ask.call(),crossing,"read the crossing")
		seen.airborne = true
		t.eq(ask.call(),"","wait for feet to land")
		seen.airborne = false
		seen.pos = me.pos+Vector3.LEFT*2.13
		t.eq(ask.call(),"nova","close rush")
		seen.ward = true
		t.eq(ask.call(),"","hold the charge")
	await Kit.close(self,m)


func blade_counter(id: String,key: String,body: String,event: String) -> void:
	var m := await lab_match(BOOK[id],{"seed":blade_seed(key,body)})
	await lane(m,7.87,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if windy_paid(c,id,"bolt") and t.check(not c.thrown.is_empty(),"the real flying carrier"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("earth","bolt",p.pos)
		t.check(c.told.has(event),"stone met the physical edge")
		if key=="chaos+blades":
			t.check(c.actor.has_meta(&"dull_lottery") and p.in_flight() and before.is_equal_approx(p.vel),"stone dulls the contact without deflecting chaos")
		else:
			t.check(not p.vel.is_equal_approx(before),"the physical crescent turns")
	await Kit.close(self,m)
