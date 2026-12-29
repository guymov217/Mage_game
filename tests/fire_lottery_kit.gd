extends "res://tests/dark_floor_kit.gd"
const FirePool := preload("res://scripts/duel/pairs/fire_lots.gd")


func fire_seed(key: String,id: String,wrong := false,form := "bolt") -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var dry := FirePool.pool(Pairs.table(),form,first,false)
	var wood := FirePool.pool(Pairs.table(),form,first,true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_value in range(1,16001):
		var a := FirePool.draw(dry,cfg,serial,seed_value,first)
		if a.id!=id or (wrong and a.hint==id):
			continue
		var b := FirePool.draw(wood,cfg,serial,seed_value,first)
		if b.id==id and (not wrong or b.hint!=id):
			return seed_value
	t.check(false,"requested native reaction is reachable with and without prop stock")
	return -1


func audit_fire(key: String) -> void:
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var first := key.begins_with("chaos+")
	var bag := FirePool.pool(Pairs.table(),"bolt",first,true)
	var honest := 0
	var close_kin := 0
	var seen := {}
	for i in range(1,2201):
		var card := FirePool.draw(bag,cfg,i,2812,first)
		if card!=FirePool.draw(bag,cfg,i,2812,first):
			t.check(false,"same seed and ticket must agree")
			return
		seen[card.id] = true
		if card.id==card.hint:
			honest += 1
		if not first and card.id in cfg.family:
			close_kin += 1
	t.check(seen.size()==bag.size() and "chaos" not in seen,"all installed choices reachable and none recursive")
	t.check(honest>1180 and honest<1450,"roughly three truthful tells in five")
	if not first:
		t.check(close_kin>1140 and close_kin<1725,"elements predominate without excluding other outcomes")
	for form: String in Pairs.forms_of(BOOK.fuel_roll if first else BOOK.prism_fire):
		var choices := FirePool.pool(Pairs.table(),form,first,true)
		t.check("fire" in choices and choices.size()>=4,"usable roll on "+form)
		for id: String in choices:
			var row := FirePool.row(Pairs.table(),FirePool.order(id,first))
			t.check(form in row.forms and ResourceLoader.exists(row.script),"installed form "+id+" "+form)


func paid_fire(c: Node,key: String) -> void:
	var ex := Grammar.extras(c.spec)
	t.check(c.spec.has_meta(FirePool.TICKET) and c.ticket.tickets.size()==1 and c.plays.size()==1,"one card and one actor")
	t.check(is_equal_approx(float(c.ticket.price.total),float(ex.cost_parts.base)*float(ex.cost_parts.tier)),"settled base and tier")
	var cost: float = c.spec.mana_cost
	FirePool.quote(c.home,c.spec,c.source,c.ev.stroke,0.0)
	t.check(is_equal_approx(c.spec.mana_cost,cost),"preview cannot bill twice")
	var child: Node = c.actor
	t.check(child.source==c.source and child.trial_id==c.trial_id and child.cast_id==c.cast_id and child.get_meta(&"rolled_receipt")==key,"original paid contact")
	t.check(child.spec.subject+"+"+child.spec.payload==c.settled and c.settled.find("chaos")==-1,"real native ordered result")
	t.check(child.budget<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one room cap")
	t.check(is_equal_approx(float(child.spec.power),minf(2.25,c.spec.power*c.boost)),"one power gain")


func fire_offer(key: String,crossing: String) -> void:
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


func fire_answer(id: String,key: String,school: String,expected: String) -> void:
	var m := await lab_match(BOOK[id],{"seed":fire_seed(key,"fire")})
	await lane(m,8.05,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,key)
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if windy_paid(c,id,"bolt") and t.check(not c.thrown.is_empty(),"a rolled white fireball"):
		paid_fire(c,key)
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch(school,"bolt",p.pos)
		t.check(not p.in_flight() and notes.has(expected),"that physical body was stopped")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"nothing landed after the counter")
	await Kit.close(self,m)
