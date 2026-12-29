extends RefCounted
## One draw for preview, release, playback and Echo. A native card can
## never dispatch the lottery itself, including on an untrusted receipt.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Tariff := preload("res://scripts/duel/pairs/grave_lots.gd")
const TICKET := &"ord_grip_lots"


static func order(id: String,first: bool) -> String:
	return id+"+telekinesis" if first else "telekinesis+"+id


static func pool(table: Dictionary,form: String,first: bool) -> Array:
	var options := []
	var key := order("chaos",first)
	if not table.has(key) or form not in table[key].forms:
		return options
	var sets: Dictionary = Tuning.value("combo.chaos.tk_pool")
	var generated: Array = sets.bodies if first else sets.payloads
	for id: String in generated:
		if id=="chaos" or id in options:
			continue
		var row: Dictionary = table.get(order(id,first),{})
		if row.get("script","")=="" or form not in row.forms:
			continue
		var reaction := Grammar.matrix_entry(id if first else "telekinesis","telekinesis" if first else id)
		if reaction.is_empty():
			continue
		options.append(id)
	return options


static func draw(options: Array,serial: int,seed_value: int,first: bool,tell: float) -> Dictionary:
	if options.is_empty():
		return {}
	var die := VfxSeed.rng(serial,"grip.body" if first else "grip.palm",seed_value)
	var id := Die.pick(options,die)
	var hint := id if options.size()==1 or die.randf()<tell else Die.pick(options,die,id)
	return {"id":id,"hint":hint,"order":order(id,first)}


static func deal(manager: Node,s: SpellSpec,serial: int,paid := true) -> Dictionary:
	var first := s.subject=="chaos"
	var table: Dictionary = manager.table()
	var options := pool(table,s.form,first)
	if first and not paid:
		options.erase("blood")
	if options.is_empty():
		return {}
	var cfg: Dictionary = Tuning.value(table[order("chaos",first)].tuning)
	var card := draw(options,serial,manager.room.seed_of(),first,float(cfg.tell))
	return {"tickets":[card],"price":Tariff.tariff(card.order),"serial":serial,"count":options.size(),"stock":0,"origin":order("chaos",first),"form":s.form}


static func quote(manager: Node,s: SpellSpec,stroke: Stroke,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0:
		return
	var key := s.subject+"+"+s.payload
	if key not in ["chaos+telekinesis","telekinesis+chaos"]:
		return
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	var ticket: Dictionary = stroke.get_meta(TICKET,{}) if stroke!=null else {}
	if ticket.get("origin","")!=key or ticket.get("form","")!=s.form:
		ticket = deal(manager,s,manager.serial+1)
		if ticket.is_empty():
			return
		if stroke!=null:
			stroke.set_meta(TICKET,ticket)
	var price: Dictionary = ticket.price
	var ratio := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	var total := s.mana_cost*ratio
	var vein := 0.0
	if ticket.tickets[0].order=="blood+telekinesis":
		vein = total*minf(1.0,float(Grammar.school("blood").base_cost)/maxf(1.0,float(price.base)))
		extra["paid_in_blood"] = true
		extra["hound_price"] = true
		extra["blood_price"] = vein*Tuning.f("blood.debt_rate")
		if s.form=="beam":
			extra["beam_blood_per_s"] = float(extra.blood_price)*Tuning.f("beam.drain_cost_per_s")
	s.mana_cost = maxf(0.0,total-vein)
	s.blood_debt = float(extra.get("blood_price",0.0))+maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)
