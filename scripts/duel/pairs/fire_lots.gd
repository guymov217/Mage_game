extends RefCounted
## Fire's natural family is weighted, but a false tell still points to
## a playable school. No target, ward or wetness influences the die.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const TICKET := &"ord_fire_roll"


static func order(id: String,first: bool) -> String:
	return id+"+fire" if first else "fire+"+id


static func row(table: Dictionary,key: String) -> Dictionary:
	if key=="fire+fire" and not table.has(key):
		return {"forms":["bolt","burst","beam","nova","wall","rune","raise","imbue"],
			"script":"res://scripts/duel/pairs/rolled_inferno.gd","tuning":"lab.rolled_inferno"}
	return table.get(key,{})


static func pool(table: Dictionary,form: String,first: bool,wood: bool) -> Array:
	var key := order("chaos",first)
	var options := []
	if not table.has(key) or form not in table[key].forms:
		return options
	var cfg: Dictionary = Tuning.value(table[key].tuning)
	var choices: Array = Tuning.arr("combo.chaos.fire_pool") if first else cfg.generated
	for id: String in choices:
		if id=="chaos" or id in options or (first and id=="animation" and not wood):
			continue
		var native := row(table,order(id,first))
		if native.get("script","")=="" or form not in native.forms:
			continue
		if Grammar.matrix_entry(id if first else "fire","fire" if first else id).is_empty():
			continue
		options.append(id)
	return options


static func available(manager: Node,f: Fighter,form: String,first: bool) -> Array:
	var wood := false
	if first and is_instance_valid(f) and is_instance_valid(f.torso):
		var found := Stock.nearest(manager.court,f.torso.global_position,false)
		wood = found.get("kind","") in ["wood","paper","straw"]
		if wood and found.get("body") is Breakable and is_instance_valid(Matter.current):
			wood = float(Matter.current.prop_state(found.body).wet)<Tuning.f("matter.douse_wet")
	var playable := pool(manager.table(),form,first,wood)
	if "beasts" in playable and (not is_instance_valid(f) or preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(manager,f)<1):
		playable.erase("beasts")
	return playable


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.is_empty():
		return {}
	var dice := VfxSeed.rng(serial,("fuel.body." if first else "fire.prism.")+str(index),seed_value)
	var bag := options.duplicate()
	if not first:
		for id: String in options:
			if id in cfg.family:
				for i in range(1,Tuning.i("combo.chaos.family_weight")):
					bag.append(id)
	var id := Die.pick(bag,dice)
	var hint := id if options.size()==1 or dice.randf()<float(cfg.tell) else Die.pick(options,dice,id)
	return {"id":id,"hint":hint,"order":order(id,first)}


static func tariff(key: String,first: bool) -> Dictionary:
	var price := Price.tariff(key)
	if not first:
		price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
		price.total = float(price.base)*float(price.tier)
	return price


static func deal(manager: Node,s: SpellSpec,f: Fighter,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key not in ["fire+chaos","chaos+fire"]:
		return {}
	var options := available(manager,f,s.form,first)
	if options.is_empty():
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var seed_value: int = manager.room.seed_of()
	var card := draw(options,cfg,serial,seed_value,first)
	var price := tariff(card.order,first)
	var delayed := first and s.form=="rune"
	# Only a tariff is reserved at the glyph. The stepped rune chooses
	# within that tariff, so a delayed result cannot overdraw or refund.
	var band := []
	if delayed:
		for id: String in options:
			if tariff(order(id,true),true)==price:
				band.append(id)
	return {"origin":key,"form":s.form,"serial":serial,"roll_seed":seed_value,
		"tickets":[] if delayed else [card],"band":band,"price":price,
		"stock":int("animation" in options),"count":options.size()}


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
	s.blood_debt = maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)


static func soaked(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return false
	if is_instance_valid(Matter.current):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and float(Matter.current.read(p).wet)>=Tuning.f("matter.douse_wet"):
				return true
	return false
