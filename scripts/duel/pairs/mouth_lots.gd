extends RefCounted
## One quote follows the stroke through preview, release and Echo.
## A physical resource lost after the quote cannot buy a fresh roll.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const TICKET := &"ord_mouth_roll"


static func order(id: String,first: bool) -> String:
	return id+"+space" if first else "space+"+id


static func _registered(table: Dictionary,key: String,form: String,need_bolt: bool) -> bool:
	var row: Variant = table.get(key)
	if not row is Dictionary or not row.get("forms") is Array or not row.get("script") is String:
		return false
	if form not in row.forms or (need_bolt and "bolt" not in row.forms):
		return false
	return row.script.begins_with("res://") and ResourceLoader.exists(row.script,"Script")


static func pool(table: Dictionary,form: String,first: bool,stock: bool,free_slot := true) -> Array:
	var key := order("chaos",first)
	var out := []
	if not _registered(table,key,form,false):
		return out
	var choices: Array = Tuning.value("combo.chaos.space_pool" if first else "combo.chaos.space_payloads")
	for id: String in choices:
		if id in ["chaos","space"] or id in out or (id=="animation" and not stock) or (id in ["beasts","animation"] and not free_slot):
			continue
		if not _registered(table,order(id,first),form,first):
			continue
		if Grammar.matrix_entry(id if first else "space","space" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.size()<2:
		return {}
	var dice := VfxSeed.rng(serial,("mouth.flight." if first else "mouth.side.")+str(index),seed_value)
	var id := Die.pick(options,dice)
	var hint := "chaos" if first else (id if dice.randf()<float(cfg.tell) else Die.pick(options,dice,id))
	var sides: Array = Tuning.value("combo.chaos.space_sides")
	return {"id":id,"hint":hint,"order":order(id,first),"side":"beside" if first else Die.pick(sides,dice),"flip":1.0 if dice.randf()<0.5 else -1.0}


static func summon_space(manager: Node,f: Fighter) -> bool:
	if manager.duel==null:
		return manager.room.d.projectiles.summon_space()
	var count := 0
	for node: Node in manager.court.get_children():
		if not node.is_queued_for_deletion() and node.get_meta(&"raised_by",-1)==f.get_instance_id():
			count += 1
	return count<Tuning.i("duel.max_summons")


static func deal(manager: Node,s: SpellSpec,f: Fighter,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key not in ["chaos+space","space+chaos"] or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return {}
	var stock := not first and not Stock.nearest(manager.court,f.torso.global_position,false).is_empty()
	var slots := first or summon_space(manager,f)
	var options := pool(manager.table(),s.form,first,stock,slots)
	var n := 3 if first and s.form=="burst" else 1
	if options.size()<n+1:
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var result := {"origin":key,"form":s.form,"serial":serial,"stock":int(stock),"slots":slots,"count":options.size(),"tickets":[],"blood":false}
	for i: int in n:
		var card := draw(options,cfg,serial,manager.room.seed_of(),first,i)
		var price := Price.tariff(card.order)
		if not first:
			price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
			price.tier = Tuning.f("combo.tier_cost_control")
			price.total = float(price.base)*float(price.tier)
		if not result.has("price") or float(price.total)>float(result.price.total):
			result["price"] = price
		result.tickets.append(card)
		options.erase(card.id)
		if card.order=="blood+space":
			result.blood = true
	return result


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty():
		return
	var tint := Caster.school_color(ticket.tickets[0].hint)
	if s.subject=="chaos":
		for i: int in tr.part_count():
			tr.set_part_color(i,tint)
	elif tr.part_count()==1:
		tr.set_part_gradient(0,Caster.school_color("space"),tint)
	else:
		for i in range(1,tr.part_count()):
			tr.set_part_color(i,tint)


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
	s.mana_cost *= ratio
	if ticket.blood:
		extra["paid_in_blood"] = true
		extra["blood_price"] = s.mana_cost*Tuning.f("blood.debt_rate")
		s.mana_cost = 0.0
	s.blood_debt = float(extra.get("blood_price",0.0))+maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
		if ticket.blood:
			extra["beam_blood_per_s"] = float(extra.blood_price)*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)
