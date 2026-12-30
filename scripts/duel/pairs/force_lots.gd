extends RefCounted
## Roll the two directions from the authored matrix. Ticket and tariff
## travel together on the original stroke. The loser never spends blood.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const PetSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const TICKET := &"ord_force_roll"


static func order(id: String,first: bool) -> String:
	return id+"+arcane" if first else "arcane+"+id


static func pool(table: Dictionary,form: String,first: bool,stock: bool,free_slot := true) -> Array:
	var row: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if row.is_empty() or form not in row.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.arcane_bodies" if first else "combo.chaos.arcane_contacts")
	for id: String in ids:
		if id in ["arcane","chaos"] or id in out or (not first and id=="space"):
			continue
		# Force Guard animates a pet. Force Ram only throws an object.
		if (id=="animation" and not stock) or ((id=="beasts" or (id=="animation" and not first)) and not free_slot):
			continue
		var native: Dictionary = table.get(order(id,first),{})
		if native.is_empty() or native.get("script","")=="" or form not in native.forms:
			continue
		if first and form=="burst" and "bolt" not in native.forms:
			continue
		if not ResourceLoader.exists(native.script) or Grammar.matrix_entry(id if first else "arcane","arcane" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func winner(a: String,b: String) -> String:
	# Compare the schools, not the complete two-school receipt. The
	# fixed Arcane floor would otherwise hide differences in cheap cards.
	return b if float(Grammar.school(b).base_cost)>float(Grammar.school(a).base_cost) else a


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.size()<2:
		return {}
	var die := VfxSeed.rng(serial,("force.body." if first else "force.contact.")+str(index),seed_value)
	var a := Die.pick(options,die)
	var b := Die.pick(options,die) if first else ""
	var first_hint := a if die.randf()<float(cfg.tell) else Die.pick(options,die,a)
	var second_hint := ""
	if first:
		second_hint = b if die.randf()<float(cfg.tell) else Die.pick(options,die,b)
	var id := winner(a,b) if first else a
	return {"id":id,"order":order(id,first),"a":a,"b":b,"first_hint":first_hint,"second_hint":second_hint,
		"hint":first_hint if id==a else second_hint}


static func deal(manager: Node,s: SpellSpec,f: Fighter,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key!=order("chaos",first) or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return {}
	var stock := not Stock.nearest(manager.court,f.torso.global_position,false).is_empty()
	var slots := PetSeats.summon_space(manager,f)
	var options := pool(manager.table(),s.form,first,stock,slots)
	if options.size()<2:
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var result := {"origin":key,"form":s.form,"serial":serial,"stock":int(stock),"slots":slots,"count":options.size(),"tickets":[],"blood":false}
	var n := 3 if first and s.form=="burst" else 1
	for i: int in n:
		var card := draw(options,cfg,serial,manager.room.seed_of(),first,i)
		var price := Price.tariff(card.order)
		if not first:
			price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
			price.total = float(price.base)*float(price.tier)
		if not result.has("price") or float(price.total)>float(result.price.total):
			result["price"] = price
		result.tickets.append(card)
		if card.order=="blood+arcane":
			result.blood = true
	return result


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty():
		return
	var card: Dictionary = ticket.tickets[0]
	var a := Caster.school_color(card.first_hint)
	if s.subject=="chaos":
		var b := Caster.school_color(card.second_hint)
		for i: int in tr.part_count():
			tr.set_part_gradient(i,a,b)
	elif tr.part_count()==1:
		tr.set_part_gradient(0,Color.WHITE,a)
	else:
		for i in range(1,tr.part_count()):
			tr.set_part_color(i,a)


static func quote(manager: Node,s: SpellSpec,f: Fighter,stroke: Stroke,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0:
		return
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	var ticket: Dictionary = stroke.get_meta(TICKET,{}) if stroke!=null else {}
	if ticket.get("origin","")!=s.subject+"+"+s.payload or ticket.get("form","")!=s.form:
		ticket = deal(manager,s,f,manager.serial+1)
		if ticket.is_empty():
			return
		if stroke!=null:
			stroke.set_meta(TICKET,ticket)
	var price: Dictionary = ticket.price
	var ratio := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	# A Blood winner still opens one wound. The higher base is mana.
	# Use the existing split-payment path, including channel drains.
	var total := s.mana_cost*ratio
	var blood := 0.0
	if ticket.blood:
		blood = total*minf(1.0,float(Grammar.school("blood").base_cost)/maxf(1.0,float(price.base)))
		extra["paid_in_blood"] = true
		extra["hound_price"] = true
		extra["blood_price"] = blood*Tuning.f("blood.debt_rate")
		if s.form=="beam":
			extra["beam_blood_per_s"] = float(extra.blood_price)*Tuning.f("beam.drain_cost_per_s")
	s.mana_cost = maxf(0.0,total-blood)
	s.blood_debt = float(extra.get("blood_price",0.0))+maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)
