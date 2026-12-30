extends RefCounted
## The loom uses only authored native handlers that support this form.
## Roll once from the paid hand and keep the same ticket for preview.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const RoomSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const People := preload("res://scripts/duel/pairs/growth.gd")
const TICKET := &"ord_brass_roll"


static func order(id: String,first: bool) -> String:
	return id+"+alchemy" if first else "alchemy+"+id


static func pool(table: Dictionary,form: String,first: bool,stock: bool,slots := true,_ally := false,arm := true) -> Array:
	var origin: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if origin.is_empty() or form not in origin.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.alchemy_pool" if first else "combo.chaos.alchemy_contacts")
	for id: String in ids:
		if id in ["alchemy","chaos"] or id in out:
			continue
		if first and id=="blood" and not arm:
			continue
		if id=="animation" and (not stock or (not first and not slots)):
			continue
		if id=="beasts" and not slots:
			continue
		var native: Dictionary = table.get(order(id,first),{})
		if native.is_empty() or form not in native.forms or not ResourceLoader.exists(native.get("script","")):
			continue
		if Grammar.matrix_entry(id if first else "alchemy","alchemy" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.is_empty():
		return {}
	var die := VfxSeed.rng(serial,("brass.body." if first else "brass.contact.")+str(index),seed_value)
	var deck := options.duplicate()
	var chosen := Die.pick(deck,die)
	var hint := "chaos"
	if first:
		hint = chosen if options.size()==1 or die.randf()<float(cfg.tell) else Die.pick(options,die,chosen)
	return {"id":chosen,"order":order(chosen,first),"hint":hint}


static func can_pay(f: Fighter) -> bool:
	if f.blood<=1.0:
		return false
	for side: String in ["L","R"]:
		if not f.arm.has(side):
			return false
		var p: VoxelPart = f.arm[side].fore
		if not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
			return false
	return true


static func deal(manager: Node,s: SpellSpec,f: Fighter,_at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key!=order("chaos",first) or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var stock := not Stock.nearest(manager.court,f.torso.global_position,false).is_empty()
	var slots := RoomSeats.summon_space(manager,f)
	var arm := can_pay(f)
	var ally := false
	if not first:
		stock = not preload("res://scripts/duel/pairs/iron_stock.gd").wood(manager.court,f.torso.global_position).is_empty()
	var options := pool(manager.table(),s.form,first,stock,slots,ally,arm)
	if options.is_empty():
		return {}
	var result := {"origin":key,"form":s.form,"serial":serial,"stock":int(stock),"slots":slots,
		"count":options.size(),"tickets":[],"payer":f.get_instance_id(),"blood":false,"arm":arm,"ally":ally}
	for i in 1:
		var card := draw(options,cfg,serial,manager.room.seed_of(),first,i)
		var price := Price.tariff(card.order)
		if not first:
			price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
			price.total = float(price.base)*float(price.tier)
		if not result.has("price") or float(price.total)>float(result.price.total):
			result["price"] = price
		result.tickets.append(card)
		if card.order=="blood+alchemy":
			result.blood = true
		options.erase(card.id)
	return result


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty() or s.subject!="chaos":
		return
	var hue := Caster.school_color(ticket.tickets[0].hint)
	for i: int in tr.part_count():
		tr.set_part_gradient(i,Color("f3bd44"),hue)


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
