extends RefCounted
## The loom uses only authored native handlers that support this form.
## Roll once from the paid hand and keep the same ticket for preview.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const TICKET := &"ord_wheel_roll"


static func order(id: String,first: bool) -> String:
	return id+"+levitation" if first else "levitation+"+id


static func pool(table: Dictionary,form: String,first: bool) -> Array:
	var origin: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if origin.is_empty() or form not in origin.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.lev_pool" if first else "combo.chaos.roulette_pool")
	for id: String in ids:
		if id in ["levitation","chaos"] or id in out:
			continue
		var native: Dictionary = table.get(order(id,first),{})
		if native.is_empty() or form not in native.forms or not ResourceLoader.exists(native.get("script","")):
			continue
		if Grammar.matrix_entry(id if first else "levitation","levitation" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.is_empty():
		return {}
	var die := VfxSeed.rng(serial,("wheel.body." if first else "wheel.contact.")+str(index),seed_value)
	var deck := options.duplicate()
	var chosen := Die.pick(deck,die)
	var hint := "chaos"
	if first:
		hint = chosen if options.size()==1 or die.randf()<float(cfg.tell) else Die.pick(options,die,chosen)
	return {"id":chosen,"order":order(chosen,first),"hint":hint}


static func deal(manager: Node,s: SpellSpec,f: Fighter,_at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key!=order("chaos",first) or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var options := pool(manager.table(),s.form,first)
	if options.is_empty():
		return {}
	var result := {"origin":key,"form":s.form,"serial":serial,"stock":0,"count":options.size(),
		"tickets":[],"payer":f.get_instance_id(),"blood":false}
	if first:
		var card := draw(options,cfg,serial,manager.room.seed_of(),true)
		result.tickets.append(card)
		result["price"] = Price.tariff(card.order)
	else:
		# The body caller buys one wheel, not the eventual winner.
		# No locked payload is stored on the pen.
		var price := Price.tariff(key)
		for id: String in options:
			var quote := Price.tariff(order(id,false))
			price.tier = maxf(float(price.tier),float(quote.tier))
		price.total = float(price.base)*float(price.tier)
		result["price"] = price
	return result


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty() or s.subject!="chaos":
		return
	var hue := Caster.school_color(ticket.tickets[0].hint)
	for i: int in tr.part_count():
		tr.set_part_gradient(i,Color("e6d8ff"),hue)


static func quote(manager: Node,s: SpellSpec,f: Fighter,at: Vector3,stroke: Stroke,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0:
		return
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	var ticket: Dictionary = stroke.get_meta(TICKET,{}) if stroke!=null else {}
	if ticket.get("origin","")!=s.subject+"+"+s.payload or ticket.get("form","")!=s.form or ticket.get("payer",-1)!=f.get_instance_id():
		ticket = deal(manager,s,f,at,manager.serial+1)
		if ticket.is_empty():
			return
		if stroke!=null:
			stroke.set_meta(TICKET,ticket)
	var price: Dictionary = ticket.price
	var ratio := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	var total := s.mana_cost*ratio
	s.mana_cost = total
	s.blood_debt = float(extra.get("blood_price",0.0))+maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)
