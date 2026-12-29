extends "res://tests/dark_floor_kit.gd"
const Frost := preload("res://scripts/duel/pairs/frost_lots.gd")


func frost_seed(key: String,id: String,mislead := false) -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var options := Frost.pool(Pairs.table(),"bolt",first)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for value in range(1,4001):
		var card := Frost.draw(options,serial,value,first,float(cfg.tell))
		if card.id==id and (not mislead or card.hint!=id):
			return value
	t.check(false,"installed actor reachable "+id)
	return -1


func verify_frost_pool(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var raw: Array = Tuning.arr("combo.chaos.ice_pool") if first else cfg.generated
	var options := Frost.pool(Pairs.table(),"bolt",first)
	var seen := {}
	var correct := 0
	for serial in range(1,1651):
		var card := Frost.draw(options,serial,3212,first,float(cfg.tell))
		if card!=Frost.draw(options,serial,3212,first,float(cfg.tell)):
			t.check(false,"same seed and cast must repeat")
			return
		seen[card.id] = true
		if card.hint==card.id:
			correct += 1
	t.check(correct>895 and correct<1098,"roughly three honest hints in five")
	t.check(not seen.has("chaos") and seen.size()==options.size() and seen.size()>=8,"installed reactions reachable, no recursion")
	for id: String in options:
		var row: Dictionary = Pairs.table()[Frost.order(id,first)]
		t.check(id in raw and row.forms.size()==8 and ResourceLoader.exists(row.script),"native spell has all endings")
		if not first:
			t.check(Grammar.matrix_entry("ice",id).get("name","")!="","the payload is named")


func paid_frost(c: Node,key: String) -> void:
	var ex := Grammar.extras(c.spec)
	t.check(c.spec.has_meta(Frost.TICKET) and c.ticket.tickets.size()==1 and c.plays.size()==1,"one receipt, one body")
	t.check(is_equal_approx(float(c.ticket.price.total),float(ex.cost_parts.base)*float(ex.cost_parts.tier)),"rolled cost and tier")
	var before: float = c.spec.mana_cost
	Frost.quote(c.home,c.spec,c.ev.stroke,0.0)
	t.check(is_equal_approx(before,c.spec.mana_cost),"a second read never compounds the charge")
	var child: Node = c.actor
	t.check(child.get_meta(&"rolled_receipt")==key and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.source==c.source,"same cast, trial and shooter")
	t.check(child.budget<=float(c.home.room.limits().max_J)+0.001 and is_equal_approx(child.budget,c.budget),"one capped budget")
	t.check(is_equal_approx(float(child.spec.power),minf(2.25,c.spec.power*c.boost)),"one power gain")


func thaw_in_flight(key: String,id: String,body: String,event: String) -> void:
	var m := await lab_match(BOOK[id],{"seed":frost_seed(key,body)})
	await lane(m,7.93,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,key)
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if windy_paid(c,id,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.thrown.is_empty()),"a live shot"):
		var notes: Dictionary = c.told
		var q: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("fire","bolt",q.pos)
		t.check(notes.has(event) and not q.in_flight(),"fire removed that exact shard")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"no thawed projectile hits")
	await Kit.close(self,m)
