extends RefCounted
## The visible target affects only the wager. No follow-up is pointed
## back at a wound. An independent seed chooses the deliberately fallible clue.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const VeinSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Cuts := preload("res://scripts/duel/pairs/life_suture.gd")
const TICKET := &"ord_vein_roll"


static func order(id: String,first: bool) -> String:
	return id+"+blood" if first else "blood+"+id


static func pool(table: Dictionary,form: String,first: bool,stock: bool,slots := true) -> Array:
	var key := order("chaos",first)
	var out := []
	if not table.has(key) or form not in table[key].forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.blood_deck")
	for id: String in ids:
		if id in ["blood","chaos"] or id in out:
			continue
		if (id=="animation" and (not stock or (not first and not slots))) or (id=="beasts" and not slots):
			continue
		var row: Dictionary = table.get(order(id,first),{})
		if row.is_empty() or row.get("script","")=="" or form not in row.forms or not ResourceLoader.exists(row.script):
			continue
		if not Grammar.matrix_entry(id if first else "blood","blood" if first else id).is_empty():
			out.append(id)
	return out


static func marked(options: Array,n: int) -> Array:
	var copy := options.duplicate()
	var schools: Array = Tuning.value("combo.chaos.blood_targets")
	var weight := mini(3,maxi(0,n))*Tuning.i("combo.chaos.blood_wound_bias")
	for id: String in schools:
		if id in options:
			for i: int in weight:
				copy.append(id)
	return copy


static func bid(options: Array,blood: float,dice: RandomNumberGenerator) -> Dictionary:
	var offers := []
	for band: Dictionary in Tuning.value("combo.chaos.blood_price"):
		if blood<float(band.reserve):
			continue
		var group := []
		for id: String in options:
			var base := float(Grammar.school(id).base_cost)
			if base>=float(band.low) and base<=float(band.high):
				group.append(id)
		if not group.is_empty():
			offers.append({"base_cut":float(band.cut),"group":group,"level":int(band.level)})
	return {} if offers.is_empty() else offers[dice.randi_range(0,offers.size()-1)]


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,n := 0,blood := 100.0) -> Dictionary:
	if options.size()<2:
		return {}
	var rng := VfxSeed.rng(serial,"bloody.bid" if first else "bloody.bias",seed_value)
	var ticket := bid(options,blood,rng) if first else {"base_cut":float(Grammar.school("blood").base_cost),"group":marked(options,n),"level":0}
	if ticket.is_empty():
		return {}
	var id := Die.pick(ticket.group,rng)
	var hint := id if rng.randf()<float(cfg.tell) else Die.pick(options,rng,id)
	return {"id":id,"hint":hint,"order":order(id,first),"base_cut":ticket.base_cut,"level":ticket.level}


static func read_wounds(manager: Node,f: Fighter,at: Vector3) -> Dictionary:
	var clear := {"target":0,"parts":[]}
	if not at.is_finite() or manager.room.hand(f.slot)==null:
		return clear
	var hand: Caster = manager.room.hand(f.slot)
	if not is_instance_valid(hand.wizard) or hand.wizard.f!=f:
		return clear
	var a := hand.wizard.tip()
	if a.distance_to(at)<0.02:
		return clear
	var d := a.direction_to(at)
	var check := SpellPhysics.beam_contact(a,at+d*0.23,f)
	var target: Fighter = check.get("fighter")
	if not is_instance_valid(target) or target==f or not manager.can_hit(target) or check.get("ward",false) or DuelWard.covers(target,d) or manager.obscures(a,check.at):
		return clear
	var summoner_id := int(target.memory.get("summoner",-1)) if target is Creature else target.slot
	if summoner_id>=0 and (summoner_id==f.slot or SpellHits.teammate(summoner_id,f)):
		return clear
	for p: VoxelPart in Cuts.wounds(target):
		if clear.parts.size()==3:
			break
		clear.parts.append(p.get_instance_id())
	if not clear.parts.is_empty():
		clear.target = target.get_instance_id()
	return clear


static func deal(manager: Node,s: SpellSpec,f: Fighter,at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key!=order("chaos",first) or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		return {}
	var stock := not Stock.nearest(manager.court,f.torso.global_position,false).is_empty()
	if first and not stock:
		# Risen Pool accepts only a visible, supported mark. Red Springs
		# needs an actual implement and a free summon slot.
		const Supply := preload("res://scripts/duel/pairs/risen_supply.gd")
		stock = not Supply.nearest(manager,f.torso.global_position).is_empty()
	var slots := VeinSeats.summon_space(manager,f)
	var options := pool(manager.table(),s.form,first,stock,slots)
	if options.size()<2:
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var marks := {"target":0,"parts":[]} if first else read_wounds(manager,f,at)
	var card := draw(options,cfg,serial,manager.room.seed_of(),first,marks.parts.size(),f.blood)
	if card.is_empty():
		return {}
	return {"payer":f.get_instance_id(),"origin":key,"form":s.form,"serial":serial,"stock":int(stock),"slots":slots,
		"tickets":[card],"count":options.size(),"marks":marks,"price":Price.tariff(card.order),"base_cut":card.base_cut}


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty():
		return
	var tint := Caster.school_color(ticket.tickets[0].hint)
	var blood := Caster.school_color("blood")
	for i: int in tr.part_count():
		if s.subject=="chaos":
			tr.set_part_gradient(i,Caster.school_color("chaos"),blood.lerp(tint,0.72))
		elif i>0 or tr.part_count()==1:
			tr.set_part_gradient(i,blood,tint)


static func quote(manager: Node,s: SpellSpec,f: Fighter,at: Vector3,stroke: Stroke,mana: float) -> void:
	if s.has_meta(TICKET) or s.power<=0.0:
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
	parts.base = price.base
	parts.tier = price.tier
	var total := 1.0
	for factor: float in parts.values():
		total *= float(factor)
	var blood := total*minf(1.0,float(ticket.base_cut)/float(price.base))
	extra["paid_in_blood"] = true
	extra["hound_price"] = true
	extra["blood_price"] = blood*Tuning.f("blood.debt_rate")
	s.mana_cost = maxf(0.0,total-blood)
	s.blood_debt = float(extra.blood_price)+maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_blood_per_s"] = float(extra.blood_price)*Tuning.f("beam.drain_cost_per_s")
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	if s.subject=="chaos" and s.form=="imbue":
		# Commit the mana portion now. The first real answering contact
		# opens the visible cut on the original forearm.
		extra["bid_due"] = float(extra.blood_price)
		extra["blood_price"] = 0.0
		s.blood_debt = maxf(0.0,s.mana_cost-maxf(mana,0.0))
	s.set_meta(TICKET,ticket)
