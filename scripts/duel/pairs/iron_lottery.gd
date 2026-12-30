extends RefCounted
## The same seed purchases, hints and resolves a single supported order.
## The lists come from the matrix. A same-school row needs a native
## dispatch to participate, just like a missing form or tool.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const RoomSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")
const Guard := preload("res://scripts/duel/pairs/iron_guard.gd")
const TICKET := &"ord_scrap_roll"


static func order(id: String,first: bool) -> String:
	return id+"+metal" if first else "metal+"+id


static func pool(table: Dictionary,form: String,first: bool,stock: bool,slots: bool) -> Array:
	var origin: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if origin.is_empty() or form not in origin.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.metal_pool" if first else "combo.chaos.metal_contacts")
	for id: String in ids:
		if id=="chaos" or id in out:
			continue
		if id=="animation" and ((first and not stock) or ((not first or form=="raise") and not slots)):
			continue
		if id=="beasts" and not slots:
			continue
		var row: Dictionary = table.get(order(id,first),{})
		if row.is_empty() or form not in row.forms or not ResourceLoader.exists(row.get("script","")):
			continue
		if Grammar.matrix_entry(id if first else "metal","metal" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool) -> Dictionary:
	if options.is_empty():
		return {}
	var die := VfxSeed.rng(serial,"scrap.body" if first else "scrap.contact",seed_value)
	var chosen: String = options[die.randi_range(0,options.size()-1)]
	var hint := ""
	if first:
		hint = chosen if options.size()==1 or die.randf()<float(cfg.tell) else Die.pick(options,die,chosen)
	return {"id":chosen,"order":order(chosen,first),"hint":hint}


static func deal(manager: Node,s: SpellSpec,f: Fighter,_at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key!=order("chaos",first) or not is_instance_valid(f) or not is_instance_valid(f.torso) or not manager.table().has(key):
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var stock := Guard.stock(manager.court,f.torso.global_position) if first else {}
	var slots := RoomSeats.summon_space(manager,f)
	var options := pool(manager.table(),s.form,first,not stock.is_empty(),slots)
	if options.is_empty():
		return {}
	var seed_value: int = manager.room.seed_of()
	var card := draw(options,cfg,serial,seed_value,first)
	var price := Price.tariff(card.order)
	if not first:
		price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
		price.total = float(price.base)*float(price.tier)
	return {"origin":key,"form":s.form,"serial":serial,"stock":int(stock.get("id",0)),"slots":slots,
		"count":options.size(),"tickets":[card],"payer":f.get_instance_id(),"seed":seed_value,"deck":options,"price":price}


static func valid(c: Node,ticket: Dictionary) -> bool:
	var first: bool = c.spec.subject=="chaos"
	if ticket.get("origin","")!=order("chaos",first) or ticket.get("form","")!=c.spec.form or ticket.get("payer",-1)!=c.source.get_instance_id() or ticket.get("tickets",[]).size()!=1:
		return false
	var options := pool(c.home.table(),c.spec.form,first,ticket.stock!=0,bool(ticket.slots))
	if options.is_empty() or options!=ticket.deck or draw(options,c.cfg,ticket.serial,ticket.seed,first)!=ticket.tickets[0]:
		return false
	var id: String = ticket.tickets[0].id
	if (id=="beasts" or (id=="animation" and (not first or c.spec.form=="raise"))) and not RoomSeats.summon_space(c.home,c.source):
		return false
	if first and id=="animation":
		var actual := Guard.stock(c.court,c.source.torso.global_position)
		if int(actual.get("id",0))!=int(ticket.stock):
			return false
	return true


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty():
		return
	var hue := Caster.school_color(ticket.tickets[0].hint) if s.subject=="chaos" else Color("9fb3c8")
	for i: int in tr.part_count():
		tr.set_part_gradient(i,Color("798aa4"),hue)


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
	s.mana_cost *= ratio
	s.blood_debt = maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)
