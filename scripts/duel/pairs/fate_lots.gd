extends RefCounted
## Recognition and release share the ticket on this Stroke. A later
## cast, a change of aim or an Echo cannot sample another outcome.
const TICKET := &"ord_fate"
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")


static func choices(table: Dictionary) -> Array:
	var options := []
	if not table.has("time+chaos"):
		return options
	var cfg: Dictionary = Tuning.value(table["time+chaos"].tuning)
	for id: String in cfg.generated:
		if id in ["chaos","time"] or id in options:
			continue
		var row: Dictionary = table.get("time+"+id,{})
		if row.get("script","")=="" or row.forms.size()!=8 or Grammar.matrix_entry("time",id).is_empty():
			continue
		options.append(id)
	return options


static func draw(options: Array,serial: int,seed_value: int) -> Dictionary:
	if options.is_empty():
		return {}
	var id := Die.pick(options,VfxSeed.rng(serial,"fate.lock",seed_value))
	var base := maxf(float(Grammar.school("time").base_cost),float(Grammar.school("chaos").base_cost))
	base = maxf(base,float(Grammar.school(id).base_cost))
	var tier := Tuning.f("combo.tier_cost_control")
	var card := {"id":id,"hint":id,"order":"time+"+id}
	return {"tickets":[card],"serial":serial,"price":{"base":base,"tier":tier,"total":base*tier},"count":options.size(),"stock":0}


static func quote(manager: Node,s: SpellSpec,stroke: Stroke,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0 or s.subject!="time" or s.payload!="chaos":
		return
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	var ticket: Dictionary = stroke.get_meta(TICKET,{}) if stroke!=null else {}
	if ticket.is_empty():
		ticket = draw(choices(manager.table()),manager.serial+1,manager.room.seed_of())
		if ticket.is_empty():
			return
		if stroke!=null:
			stroke.set_meta(TICKET,ticket)
	var price: Dictionary = ticket.price
	var ratio := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	s.mana_cost *= ratio
	s.blood_debt = maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)
