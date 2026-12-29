extends RefCounted
## These pools are projections of interactions.json, intersected with
## actually available eight-form orders. Each Nova sector gets one native actor.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE
const TICKET := &"ord_gust"


static func key(id: String,first: bool) -> String:
	return id+"+air" if first else "air+"+id


static func choices(table: Dictionary,form: String,first: bool,wall := false) -> Dictionary:
	var weights := {}
	if not table.has(key("chaos",first)) or form not in table[key("chaos",first)].forms:
		return weights
	var cfg: Dictionary = Tuning.value(table[key("chaos",first)].tuning)
	var generated: Array = cfg.generated if first else Tuning.arr("combo.chaos.air_pool")
	for id: String in generated:
		if id=="chaos" or weights.has(id) or (first and id=="blood" and form=="rune"):
			# A deferred switch cannot convert a mana price into a wound.
			continue
		var row: Dictionary = table.get(key(id,first),{})
		if id!="air" and (row.get("script","")=="" or row.forms.size()!=8 or form not in row.forms):
			continue
		if Grammar.matrix_entry(id if first else "air","air" if first else id).is_empty():
			continue
		weights[id] = float(cfg.bias) if first and id in (cfg.wall if wall else cfg.far) else 1.0
	return weights


static func draw(weights: Dictionary,serial: int,seed_value: int,first: bool,form: String,index := 0) -> Dictionary:
	if weights.is_empty():
		return {}
	var dice := VfxSeed.rng(serial,("air.push." if first else "air.carry.")+str(index),seed_value)
	var total := 0.0
	for amount: float in weights.values():
		total += amount
	var value := dice.randf()*total
	var pick := ""
	for id: String in weights:
		pick = id
		value -= float(weights[id])
		if value<=0.0:
			break
	var reveal := pick
	if weights.size()>1 and dice.randf()>=float(Tuning.value("lab.wind_draw").tell):
		reveal = Die.pick(weights.keys(),dice,pick)
	var card := {"id":pick,"hint":reveal,"order":key(pick,first)}
	var price := Price.tariff(card.order)
	if not first:
		price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
		price.total = price.base*price.tier
	return {"tickets":[card],"price":price,"serial":serial,"form":form,"origin":key("chaos",first),"stock":0,"count":weights.size()}


static func behind(manager: Node,from: Vector3,at: Vector3) -> Dictionary:
	var d := (at-from).slide(UP).normalized()
	var end := at+d*Tuning.f("combo.chaos.air_behind_m")
	var ray := PhysicsRayQueryParameters3D.create(at,end,MASK)
	var hit: Dictionary = manager.court.get_world_3d().direct_space_state.intersect_ray(ray) if not d.is_zero_approx() else {}
	var wall: bool = not hit.is_empty() and hit.normal.dot(d)<-0.22
	return {"at":at,"tip":hit.position if wall else end,"wall":wall}


static func hostile(manager: Node,f: Fighter,source: Fighter) -> bool:
	if not is_instance_valid(f) or f==source or not manager.can_hit(f) or not is_instance_valid(f.torso) or not manager.court.is_ancestor_of(f.torso):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not SpellHits.teammate(source.slot,f)


static func sample(manager: Node,s: SpellSpec,f: Fighter,point: Vector3) -> Array:
	if s.subject!="chaos" or s.form=="rune":
		return [{"wall":false}]
	var from := f.torso.global_position
	var dir := from.direction_to(point) if point.is_finite() else Vector3.ZERO
	var best := INF
	var result := []
	var multi := s.form=="nova"
	var cfg: Dictionary = Tuning.value("lab.backdraft_lots")
	for other: Fighter in Growth.bodies():
		if not hostile(manager,other,f):
			continue
		var at := other.torso.global_position
		var dist := from.distance_to(at)
		var off := (at-Geometry3D.get_closest_point_to_segment(at,from,from+dir*float(cfg.beam_m))).length()
		if multi and dist>float(cfg.nova_m):
			continue
		var score := off+0.031*dist
		if not multi and (score>=best or (off>float(cfg.margin_m) and not dir.is_zero_approx())):
			continue
		var view := PhysicsRayQueryParameters3D.create(from,at,MASK)
		if not manager.court.get_world_3d().direct_space_state.intersect_ray(view).is_empty():
			continue
		var sample_ := behind(manager,from,at)
		if multi:
			sample_["who"] = other.get_instance_id()
		else:
			best = score
			result.clear()
		result.append(sample_)
	if result.is_empty():
		result.append(behind(manager,from,point) if point.is_finite() else {"wall":false})
	return result


static func deal(manager: Node,s: SpellSpec,f: Fighter,point: Vector3,serial: int,paid := true) -> Dictionary:
	var first := s.subject=="chaos"
	var shots := sample(manager,s,f,point)
	var bill := {"tickets":[],"price":{"total":0.0},"origin":key("chaos",first),"serial":serial,"form":s.form,"stock":0,"count":0,"roll_seed":manager.room.seed_of()}
	for i: int in shots.size():
		var weights := choices(manager.table(),s.form,first,shots[i].wall)
		if first and not paid:
			weights.erase("blood")
		var pick := draw(weights,serial,bill.roll_seed,first,s.form,i)
		if pick.is_empty():
			return {}
		var card: Dictionary = pick.tickets[0]
		card.merge(shots[i])
		bill.tickets.append(card)
		bill.count = weights.size()
		if float(pick.price.total)>float(bill.price.total):
			bill.price = pick.price
	return bill


static func quote(manager: Node,s: SpellSpec,f: Fighter,point: Vector3,stroke: Stroke,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0:
		return
	var origin := s.subject+"+"+s.payload
	if not is_instance_valid(f.torso) or origin not in ["air+chaos","chaos+air"]:
		return
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	var ticket: Dictionary = stroke.get_meta(TICKET,{}) if stroke!=null else {}
	if s.subject=="chaos" or ticket.get("origin","")!=origin or ticket.get("form","")!=s.form:
		ticket = deal(manager,s,f,point,int(ticket.get("serial",manager.serial+1)))
		if ticket.is_empty():
			return
		if stroke!=null:
			stroke.set_meta(TICKET,ticket)
	var price: Dictionary = ticket.price
	var ratio := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	var total := s.mana_cost*ratio
	var blood := 0
	for card: Dictionary in ticket.tickets:
		if card.order=="blood+air":
			blood += 1
	var vein := 0.0
	if blood>0:
		vein = total*minf(1.0,float(Grammar.school("blood").base_cost)/maxf(1.0,float(price.base)))*blood/ticket.tickets.size()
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


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var draw_: Dictionary = s.get_meta(TICKET,{})
	if draw_.is_empty() or draw_.tickets.is_empty():
		return
	var tint := Caster.school_color(draw_.tickets[0].hint)
	if tr.part_count()==1:
		tr.set_part_gradient(0,Caster.school_color(s.subject),tint)
	else:
		for i in range(1,tr.part_count()):
			tr.set_part_color(i,tint)
