extends "res://tests/dark_floor_kit.gd"
const MouthCards := preload("res://scripts/duel/pairs/mouth_lots.gd")


func _seed_for(key: String,id: String,side := "",form := "bolt") -> int:
	var first := key.begins_with("chaos+")
	var rules: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var a := MouthCards.pool(Pairs.table(),form,first,false)
	var b := MouthCards.pool(Pairs.table(),form,first,true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_ in range(1,20001):
		var x := MouthCards.draw(a,rules,serial,seed_,first)
		if x.id!=id or (side!="" and x.side!=side):
			continue
		var y := MouthCards.draw(b,rules,serial,seed_,first)
		if y.id==id and (side=="" or y.side==side):
			return seed_
	t.check(false,"a real room seed produces this native card with and without supply")
	return -1


func windy_paid(c: Node,id: String,form: String) -> bool:
	if not is_instance_valid(c) or not c.spec.has_meta(MouthCards.TICKET) or not c.ticket.get("blood",false):
		return super(c,id,form)
	return t.check(c.ev.stroke!=null and c.spec.form==form and c.spec.subject=="chaos" and c.spec.payload=="space" and c.ev.blood_debt>0.0 and c.ev.wound_bleed>0.0 and is_equal_approx(c.ev.mana_after,c.ev.mana_before),"a real forearm payment")


func _audit_mouth_pool(key: String) -> void:
	var first := key.begins_with("chaos+")
	var rules: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var dry := MouthCards.pool(Pairs.table(),"bolt",first,false)
	var blocked := MouthCards.pool(Pairs.table(),"bolt",first,true,false)
	t.check(not "animation" in dry and not "animation" in blocked and not "beasts" in blocked,"no furniture from nowhere and no saturated summon")
	for form: String in ["bolt","burst","beam","wall","nova","rune","raise","imbue"]:
		var choices := MouthCards.pool(Pairs.table(),form,first,true)
		t.check(not choices.is_empty() and not "chaos" in choices and not "space" in choices,"installed distinct orders only")
		for id: String in choices:
			var row: Dictionary = Pairs.table()[MouthCards.order(id,first)]
			t.check(ResourceLoader.exists(row.script) and form in row.forms and ("bolt" in row.forms or not first),"real native form "+id+" "+form)
	var choices := MouthCards.pool(Pairs.table(),"bolt",first,true)
	var seen := {}
	var faces := {}
	var tells := 0
	for seed_ in range(1,2001):
		var a := MouthCards.draw(choices,rules,41,seed_,first)
		if not t.check(a==MouthCards.draw(choices,rules,41,seed_,first),"stable serial and seed"):
			return
		seen[a.id] = true
		faces[a.side] = true
		if a.id==a.hint:
			tells += 1
	t.check(seen.size()==choices.size(),"each available result can occur")
	t.check(faces.size()==(1 if first else 4),"all legal directions")
	if first:
		t.check(choices.size()==13 and tells==0,"the projectile stays hidden until the rim")
	else:
		t.check(tells>1090 and tells<1320,"the payload tell keeps its intended probability")


func _paid_once(c: Node) -> void:
	var cost: float = c.spec.mana_cost
	var debt: float = c.spec.blood_debt
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	MouthCards.quote(c.home,c.spec,c.source,c.ev.stroke,0.0)
	t.check(c.spec.has_meta(MouthCards.TICKET) and is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"charged the actual order tier")
	t.check(is_equal_approx(cost,c.spec.mana_cost) and is_equal_approx(debt,c.spec.blood_debt),"preview cannot double bill")
	t.check(c.budget<=float(c.home.room.limits().max_J)+0.001,"one room cap")
	for child: Node in c.plays:
		t.check(child.source==c.source and child.trial_id==c.trial_id and child.cast_id==c.cast_id and child.ev.spec==child.spec,"same paid source and round")
		t.check(child.get_meta(&"rolled_receipt")==c.spec.subject+"+"+c.spec.payload and child.spec.subject!="chaos" and child.spec.payload!="chaos","real nonrecursive order")
		t.check(is_equal_approx(float(child.spec.power),minf(2.25,c.spec.power*c.boost)),"one amplification")


func _mouth_ward(id: String,key: String) -> void:
	for turn: bool in [false,true]:
		var m := await duel({"seed":_seed_for(key,"water","beside")})
		await lane(m,5.81,5.0)
		var ci := m.court.caster
		var hits := gravity_hits(m,m.wizard(0).f,key)
		ci.press(1-ci.wand_hand())
		await Kit.steps(self,22)
		var c := await rival_casts(m,BOOK[id])
		if windy_paid(c,id,"bolt") and t.check(c.fold_mouths().size()==1,"one visible mouth"):
			var notes: Dictionary = c.told
			if turn:
				aim_at(m,c.fold_mouths()[0])
			await Kit.steps(self,HZ*2)
			t.check(notes.has("ward")==turn and notes.has("pressure")!=turn,"shield must turn to the actual ring")
			t.check(hits.is_empty()==turn,"the shield stopped the native reaction")
		ci.unpress(1-ci.wand_hand())
		await Kit.close(self,m)


func _stop_mouth(id: String,key: String) -> void:
	for kind: String in ["arcane","time"]:
		var m := await duel({"seed":_seed_for(key,"water","beside")})
		await lane(m,5.81,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,key)
		var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
		if windy_paid(c,id,"bolt") and t.check(c.fold_mouths().size()==1,"visible telegraph before the strike"):
			var notes: Dictionary = c.told
			pairs_of(m).touch(kind,"blunt",c.fold_mouths()[0])
			await Kit.steps(self,HZ*2)
			t.check(notes.has("rewound" if kind=="time" else "sealed") and hits.is_empty() and not notes.has("pressure"),"the real gate was stopped by "+kind)
		await Kit.close(self,m)
