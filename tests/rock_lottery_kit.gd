extends "res://tests/dark_floor_kit.gd"
const RockPool := preload("res://scripts/duel/pairs/earth_lots.gd")


func rock_seed(key: String,id: String,wrong := false,form := "bolt") -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var dry := RockPool.pool(Pairs.table(),form,first,false)
	var wood := RockPool.pool(Pairs.table(),form,first,true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_value in range(1,16001):
		var a := RockPool.draw(dry,cfg,serial,seed_value,first)
		if a.id!=id or (wrong and a.hint==id):
			continue
		var b := RockPool.draw(wood,cfg,serial,seed_value,first)
		if b.id==id and (not wrong or b.hint!=id):
			return seed_value
	t.check(false,"requested native reaction is reachable with and without prop stock")
	return -1


func audit_rock(key: String) -> void:
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var first := key.begins_with("chaos+")
	var bag := RockPool.pool(Pairs.table(),"bolt",first,true)
	var honest := 0
	var seen := {}
	for i in range(1,2201):
		var card := RockPool.draw(bag,cfg,i,2812,first)
		if card!=RockPool.draw(bag,cfg,i,2812,first):
			t.check(false,"same seed and ticket must agree")
			return
		seen[card.id] = true
		if card.id==card.hint:
			honest += 1
	t.check(seen.size()==bag.size() and "chaos" not in seen,"all installed choices reachable and none recursive")
	t.check(honest>1180 and honest<1450,"roughly three truthful tells in five")
	for form: String in Pairs.forms_of(BOOK.solid_cast if first else BOOK.die_rubble):
		var choices := RockPool.pool(Pairs.table(),form,first,true)
		t.check("earth" in choices and choices.size()>=4,"usable roll on "+form)
		for id: String in choices:
			var row := RockPool.row(Pairs.table(),RockPool.order(id,first))
			t.check(form in row.forms and ResourceLoader.exists(row.script),"installed form "+id+" "+form)


func paid_rock(c: Node,key: String) -> void:
	var ex := Grammar.extras(c.spec)
	t.check(c.spec.has_meta(RockPool.TICKET) and c.ticket.tickets.size()==1 and c.plays.size()==1,"one card and one actor")
	t.check(is_equal_approx(float(c.ticket.price.total),float(ex.cost_parts.base)*float(ex.cost_parts.tier)),"settled base and tier")
	var cost: float = c.spec.mana_cost
	RockPool.quote(c.home,c.spec,c.source,c.ev.stroke,0.0)
	t.check(is_equal_approx(c.spec.mana_cost,cost),"preview cannot bill twice")
	var child: Node = c.actor
	t.check(child.source==c.source and child.trial_id==c.trial_id and child.cast_id==c.cast_id and child.get_meta(&"rolled_receipt")==key,"original paid contact")
	t.check(child.spec.subject+"+"+child.spec.payload==c.settled and c.settled.find("chaos")==-1,"real native ordered result")
	t.check(child.budget<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one room cap")
	t.check(is_equal_approx(float(child.spec.power),minf(2.25,c.spec.power*c.boost)),"one power gain")


func rock_offer(key: String,crossing: String) -> void:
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


func settle_grain(id: String,key: String,school: String,expected: String) -> void:
	var m := await lab_match(BOOK[id],{"seed":rock_seed(key,school)})
	await lane(m,7.4,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if windy_paid(c,id,"bolt"):
		paid_rock(c,key)
		var marks: Dictionary = c.told
		if t.check(await until(3*HZ,func():return is_instance_valid(c) and not c.fallen.is_empty()),"loose spent matter"):
			var q: Dictionary = c.fallen[0]
			var p: SolidPieces.Piece = q.piece
			t.check(p.mat==expected and p.hits>p.bounces and not p.can_sever,"physical material without a free hit")
			if expected=="ice_chunk":
				var touch: Dictionary = marks.get("ice_contact",{})
				if t.check(c.settled=="earth+ice" and not touch.is_empty(),"the paid Permafrost stone caused this deposit"):
					var limb: VoxelPart = touch.part
					var h: HitEvent = touch.hit
					var paid_id: int = c.cast_id
					var match_hits := m.court.solid.blows.filter(func(e: Dictionary) -> bool:
						return e.cast==paid_id and e.fighter==f and e.part==String(limb.part_name) and e.at.is_equal_approx(touch.at))
					t.check(limb.fighter==f and h.caster_id==0 and h.school=="earth" and h.point.is_equal_approx(touch.at)
							and h.get_meta(&"pair","")=="earth+chaos" and h.get_meta(&"rolled_cast_id",-1)==paid_id
							and h.get_meta(&"rolled_trial",-1)==c.trial_id and h.get_meta(&"rolled_native",-1)==c.actor.get_instance_id()
							and match_hits.size()==1 and h.momentum()>0.0 and is_equal_approx(match_hits[0].J,h.momentum()),
							"one actual stone hit on the same limb, from the same hand")
					t.check(c.locations.size()==1 and c.locations[0].is_equal_approx(touch.at)
							and not marks.has("ward") and marks.get("pressure")==f.get_instance_id(),"one fixed deposit, no pass through Ward")
				c.flame(p.pos,0.69)
				t.check(p.state==SolidPieces.GONE and marks.has("melted"),"heat consumes ice")
			elif expected=="metal_ingot":
				var sites := []
				c.iron_sites(sites,null)
				t.check(sites.any(func(entry):return entry.at.is_equal_approx(p.pos)),"the actual metal location conducts")
			else:
				c.gust(p.pos,0.57)
				t.check(p.state==SolidPieces.LOOSE and p.vel.y>0.0 and marks.has("scattered"),"air physically scatters the loose stone")
	await Kit.close(self,m)
