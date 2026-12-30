extends RefCounted
## Ordered choices come from the generated matrix. These capabilities
## only filter or weight a native choice that actually supports the form.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Tariff := preload("res://scripts/duel/pairs/grave_lots.gd")
const TICKET := &"ord_menagerie"
const PACK := ["necromancy","animation","nature","life","beasts","fire"]
const DIRECT := ["earth","ice","lightning","metal","arcane","blood"]


static func free_slots(manager: Node,f: Fighter) -> int:
	var free := Tuning.i("duel.max_summons")
	for item: Node in manager.court.get_children():
		if not item.is_queued_for_deletion() and item.get_meta(&"raised_by",0)==f.get_instance_id():
			free -= 1
	if manager.duel==null and not manager.room.d.projectiles.summon_space():
		return 0
	return maxi(0,free)


static func order(id: String,first: bool) -> String:
	return id+"+beasts" if first else "beasts+"+id


static func pool(cfg: Dictionary,table: Dictionary,form: String,first: bool,free: int,can_pay := true) -> Array:
	var choices := []
	for id: String in cfg.generated:
		if id=="chaos" or (first and id=="blood" and not can_pay):
			continue
		if free==0 and id=="fire":
			continue
		if first and ((free==0 and id not in DIRECT) or (free>0 and form=="raise" and id not in PACK)):
			continue
		var row: Dictionary = table.get(order(id,first),{})
		if row.is_empty() or form not in row.forms or row.get("script","")=="":
			continue
		if Grammar.matrix_entry(id if first else "beasts","beasts" if first else id).is_empty():
			continue
		choices.append(id)
	return choices


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,free: int,index: int) -> Dictionary:
	if options.is_empty():
		return {}
	var label := "menagerie.body." if first else "menagerie.fold."
	var dice := VfxSeed.rng(serial,label+str(index),seed_value)
	var bag := options.duplicate()
	if first and free>0:
		for id: String in options:
			if id in PACK:
				for i in range(1,int(cfg.free_weight)):
					bag.append(id)
	var id := Die.pick(bag,dice)
	var hint := id if options.size()==1 or dice.randf()<float(cfg.tell) else Die.pick(options,dice,id)
	return {"id":id,"hint":hint,"order":order(id,first)}


static func deal(manager: Node,s: SpellSpec,f: Fighter,at: Vector3,serial: int,can_pay := true) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	var table: Dictionary = manager.table()
	if key not in ["chaos+beasts","beasts+chaos"] or not table.has(key) or s.form not in table[key].forms:
		return {}
	var cfg: Dictionary = Tuning.value(table[key].tuning)
	var free := free_slots(manager,f)
	var choices := pool(cfg,table,s.form,first,free,can_pay)
	if choices.is_empty():
		return {}
	var n := mini(free,int(cfg.lines)) if first and free>0 and s.form=="burst" else 1
	var cards := []
	var price := {"total":0.0}
	var vein := false
	for i: int in n:
		var card := draw(choices,cfg,serial,manager.room.seed_of(),first,free,i)
		# Resolve availability before pricing. The shepherd needs a real
		# prop and separate leases for the dog and its moving furniture.
		# Two Burst lanes also cannot spend the same book twice.
		if card.id=="animation":
			var occupied := cards.any(func(q):return q.id=="animation")
			var missing := not first and free<2
			if not occupied and not missing:
				missing = preload("res://scripts/duel/pairs/prop_stock.gd").nearest(manager.court,f.torso.global_position,false,first).is_empty()
			if occupied or missing:
				var rest := choices.duplicate()
				rest.erase("animation")
				if rest.is_empty():
					return {}
				card = draw(rest,cfg,serial,manager.room.seed_of(),first,free,i)
		var cost := Tariff.tariff(card.order)
		if card.order=="blood+beasts":
			vein = true
		if float(cost.total)>float(price.total):
			price = cost
		cards.append(card)
	return {"tickets":cards,"serial":serial,"price":price,"sample":at,"stock":free,"count":choices.size(),"vein":vein}


static func quote(manager: Node,s: SpellSpec,f: Fighter,point: Vector3,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0 or not is_instance_valid(f.torso):
		return
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	var ticket := deal(manager,s,f,point,manager.serial+1)
	if ticket.is_empty():
		return
	var price: Dictionary = ticket.price
	var ratio := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	var total := s.mana_cost*ratio
	var vein := 0.0
	if ticket.vein:
		# Use the same split and wound as Blood Hound. Never spend again
		# inside a child, even when more than one Burst line draws this.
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
