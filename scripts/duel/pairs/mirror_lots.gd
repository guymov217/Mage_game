extends RefCounted
## Both orientations are generated from the complete matrix. Filtering
## is done against registered actors, available forms and real stock.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const TICKET := &"ord_mirror_roll"


static func order(id: String,first: bool) -> String:
	return id+"+illusion" if first else "illusion+"+id


static func row(table: Dictionary,key: String) -> Dictionary:
	if key=="illusion+illusion" and not table.has(key):
		return {"forms":["bolt","burst","beam","nova","wall","rune","raise","imbue"],
			"script":"res://scripts/duel/pairs/rolled_troupe.gd","tuning":"lab.rolled_troupe"}
	return table.get(key,{})


static func pool(table: Dictionary,form: String,first: bool,stock: bool) -> Array:
	var key := order("chaos",first)
	var options := []
	if not table.has(key) or form not in table[key].forms:
		return options
	var choices: Dictionary = Tuning.value("combo.chaos.mirror_pool")
	for id: String in choices["subject" if first else "payload"]:
		if id=="chaos" or id in options or (first and id=="animation" and not stock):
			continue
		var native := row(table,order(id,first))
		if native.get("script","")=="" or form not in native.forms:
			continue
		if Grammar.matrix_entry(id if first else "illusion","illusion" if first else id).is_empty():
			continue
		options.append(id)
	return options


static func available(manager: Node,f: Fighter,form: String,first: bool) -> Array:
	var stock := first and is_instance_valid(f) and is_instance_valid(f.torso) and not Stock.nearest(manager.court,f.torso.global_position,false).is_empty()
	return pool(manager.table(),form,first,stock)


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.size()<4:
		return {}
	var dice := VfxSeed.rng(serial,("mirror.body." if first else "mirror.ink.")+str(index),seed_value)
	var id := Die.pick(options,dice)
	var rest := options.duplicate()
	rest.erase(id)
	var colors := [id]
	for i in 3:
		colors.append(rest.pop_at(dice.randi_range(0,rest.size()-1)))
	var lie := bool(Tuning.value("combo.chaos.illusion_lie"))
	var hint: String = colors[1] if (first and lie) or dice.randf()>=float(cfg.tell) else id
	return {"id":id,"hint":hint,"order":order(id,first),"inks":colors}


static func tariff(key: String,first: bool) -> Dictionary:
	var price := Price.tariff(key)
	if not first:
		price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
		price.total = float(price.base)*float(price.tier)
	return price


static func deal(manager: Node,s: SpellSpec,f: Fighter,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key not in ["chaos+illusion","illusion+chaos"]:
		return {}
	var options := available(manager,f,s.form,first)
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var card := draw(options,cfg,serial,manager.room.seed_of(),first)
	if card.is_empty():
		return {}
	return {"origin":key,"form":s.form,"serial":serial,"tickets":[card],"price":tariff(card.order,first),
		"stock":int("animation" in options),"count":options.size()}


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var draw_: Dictionary = s.get_meta(TICKET,{})
	if draw_.is_empty() or draw_.tickets.is_empty():
		return
	var q: Dictionary = draw_.tickets[0]
	var ink: String = q.hint
	if s.subject=="illusion":
		var phase := int(Engine.get_physics_frames()/10)%4
		ink = q.inks[(q.inks.find(ink)+phase)%4]
	var tint := Caster.school_color(ink)
	if s.subject=="chaos":
		for i: int in tr.part_count():
			tr.set_part_color(i,tint)
	elif tr.part_count()==1:
		tr.set_part_gradient(0,Caster.school_color(s.subject),tint)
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
	var total := s.mana_cost*ratio
	var blood := 0.0
	if ticket.tickets[0].order=="blood+illusion":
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
