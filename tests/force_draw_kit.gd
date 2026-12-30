extends "res://tests/root_floor_kit.gd"
const ForceCards := preload("res://scripts/duel/pairs/force_lots.gd")


func force_seed(key: String,id: String,form := "bolt",wrong := false,prior := 0) -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var dry := ForceCards.pool(Pairs.table(),form,first,false)
	var wood := ForceCards.pool(Pairs.table(),form,first,true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1+prior
	fresh.free()
	for seed_value in range(1,40001):
		var a := ForceCards.draw(dry,cfg,serial,seed_value,first)
		if a.id!=id or (wrong and a.hint==id):
			continue
		var b := ForceCards.draw(wood,cfg,serial,seed_value,first)
		if b.id==id and (not wrong or b.hint!=id):
			return seed_value
	t.check(false,"a native draw with and without available props")
	return -1


func force_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(ForceCards.TICKET) and c.ticket.origin==key,"one recorded quote")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"paid base and tier")
	var mana: float = c.spec.mana_cost
	var wound: float = c.spec.blood_debt
	ForceCards.quote(c.home,c.spec,c.source,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost) and is_equal_approx(wound,c.spec.blood_debt),"another preview cannot buy a second draw")
	var spent := 0.0
	for child: Node in c.plays:
		spent += float(child.budget)
		t.check(child.source==c.source and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.spec==child.ev.spec,"one physical hand and trial")
		t.check(child.get_meta(&"rolled_receipt")==key and child.spec.subject!="chaos" and child.spec.payload!="chaos","native non-recursive result")
		t.check(is_equal_approx(float(child.spec.power),minf(c.spec.power*c.boost,2.25)/c.plays.size()),"one amplification across all lines")
	t.check(spent<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one budget under the room cap")


func force_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var blocked := ForceCards.pool(Pairs.table(),"bolt",first,true,false)
	t.check("beasts" not in blocked and ("animation" in blocked)==first and "animation" not in ForceCards.pool(Pairs.table(),"bolt",first,false),"pets require room, a thrown prop only requires stock")
	for form: String in ["bolt","burst","beam","wall","nova","rune","raise","imbue"]:
		var options := ForceCards.pool(Pairs.table(),form,first,true)
		t.check(options.size()>12 and "chaos" not in options and "arcane" not in options and ("space" in options)==first,"correct body and contact restrictions")
		for id: String in options:
			var row: Dictionary = Pairs.table()[ForceCards.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"native actor for "+id+" "+form)
	var options := ForceCards.pool(Pairs.table(),"bolt",first,true)
	var seen := {}
	var correct := 0
	for i in range(1,3001):
		var card := ForceCards.draw(options,cfg,97,i,first)
		if not t.check(card==ForceCards.draw(options,cfg,97,i,first),"repeatable serial and seed"):
			return
		seen[card.a] = true
		if card.id==card.hint:
			correct += 1
	t.check(seen.size()==options.size() and correct>=1620 and correct<=1980,"all legal schools and a fallible hint")


func force_stop(id: String,key: String) -> void:
	for kind: String in ["space","time"]:
		var m := await lab_match(BOOK[id],{"seed":force_seed(key,"metal")})
		await lane(m,7.91,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,key)
		var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position,0.23,1)
		if windy_paid(c,id,"bolt") and t.check(c.settled==ForceCards.order("metal",key.begins_with("chaos+")) and c.thrown.size()==1,"one launched piece"):
			var p: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			pairs_of(m).touch(kind,"blunt",p.pos+UP*2.5)
			t.check(p.in_flight(),"a counter too far away cannot reach it")
			pairs_of(m).touch(kind,"blunt",p.pos)
			t.check(not p.in_flight() and notes.has("swallowed" if kind=="space" else "rewound"),"counter intersected the actual paid flight")
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("pressure"),"no phantom contact after the counter")
		await Kit.close(self,m)


func force_ward(id: String,key: String,school := "metal") -> void:
	var m := await duel({"seed":force_seed(key,school)})
	await lane(m,5.8,5.0)
	var ci := m.court.caster
	var hits := gravity_hits(m,m.wizard(0).f,key)
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[id])
	if windy_paid(c,id,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.settled==ForceCards.order(school,key.begins_with("chaos+")),"the intended winner is tested against the Ward")
		await Kit.steps(self,HZ)
		t.check(notes.has("ward") and hits.is_empty() and not notes.has("pressure"),"a real facing Ward stops this ordered child")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)
