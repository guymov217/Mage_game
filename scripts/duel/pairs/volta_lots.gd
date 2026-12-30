extends RefCounted
## The loom uses only authored native handlers that support this form.
## Roll once from the paid hand and keep the same ticket for preview.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const RoomSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const People := preload("res://scripts/duel/pairs/growth.gd")
const Supply := preload("res://scripts/duel/pairs/live_metal.gd")
const TICKET := &"ord_volta_roll"


static func order(id: String,first: bool) -> String:
	return id+"+lightning" if first else "lightning+"+id


static func pool(table: Dictionary,form: String,first: bool,stock: bool,slots := true,_ally := false,arm := true) -> Array:
	var origin: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if origin.is_empty() or form not in origin.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.lt_pool" if first else "combo.chaos.lt_contacts")
	for id: String in ids:
		if id in ["lightning","chaos"] or id in out:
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
		if Grammar.matrix_entry(id if first else "lightning","lightning" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0,charged := false) -> Dictionary:
	if options.is_empty():
		return {}
	var die := VfxSeed.rng(serial,("volta.body." if first else "volta.contact.")+str(index),seed_value)
	var deck := options.duplicate()
	if first:
		var preferred: Array = Tuning.value("combo.chaos.lt_wet" if charged else "combo.chaos.lt_dry")
		for id: String in options:
			if id in preferred:
				for i: int in int(cfg.priority)-1:
					deck.append(id)
	var chosen: String = deck[die.randi_range(0,deck.size()-1)]
	var hint := chosen if options.size()==1 or die.randf()<float(cfg.tell) else Die.pick(options,die,chosen)
	return {"id":chosen,"order":order(chosen,first),"hint":hint,"charged":charged}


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


static func loaded(manager: Node,f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or f.has_meta(&"shiver_ice"):
		return false
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.has_meta(&"ord_rubber_carom"):
			continue
		if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet)>0.05:
			return true
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if not Fighter._cosmetic(ad.id) and ClashSound.is_metal(ad.mat) and 1 in ad.on:
				return true
	if not f is Creature and ClothLayer.on() and ClothLayer.soak_k(f)>0.06:
		return true
	for c: Node in manager._alive():
		if not c.retired and c.has_method(&"iron_wet") and c.iron_wet(f):
			return true
	if not f.in_air():
		for sole: Vector3 in People.feet(f):
			if manager.soaked(sole):
				return true
	return false


static func target(manager: Node,f: Fighter,dir: Vector3) -> Fighter:
	var a := f.torso.global_position
	var best: Fighter
	var distance := 22.0
	var side := dir.slide(Vector3.UP).normalized()
	for body: Fighter in People.bodies():
		if not is_instance_valid(body) or body==f or not body.alive or not is_instance_valid(body.torso) or not manager.can_hit(body) or DuelDodge.passing(body):
			continue
		if not body.torso.is_inside_tree() or body.torso.get_world_3d()!=manager.court.get_world_3d() or not manager.court.is_ancestor_of(body.torso):
			continue
		if body is Creature:
			var owner := int(body.memory.get("summoner",-1))
			if owner>=0 and (owner==f.slot or SpellHits.teammate(owner,f)):
				continue
		elif SpellHits.teammate(f.slot,body):
			continue
		var b := body.torso.global_position
		var gap := b-a
		if gap.length()>distance or side.dot(gap.slide(Vector3.UP).normalized())<0.984:
			continue
		var line := PhysicsRayQueryParameters3D.create(a,b,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE)
		if not manager.court.get_world_3d().direct_space_state.intersect_ray(line).is_empty():
			continue
		distance = gap.length()
		best = body
	return best


static func deal(manager: Node,s: SpellSpec,f: Fighter,at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key!=order("chaos",first) or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var origin := f.torso.global_position
	var dir := origin.direction_to(at) if at.is_finite() else Vector3.FORWARD
	var stock := not Stock.nearest(manager.court,origin,false).is_empty() if first else not Supply.row(manager.court,origin,dir,s.form in ["nova","imbue"]).is_empty()
	var slots := RoomSeats.summon_space(manager,f)
	var arm := can_pay(f)
	var options := pool(manager.table(),s.form,first,stock,slots,false,arm)
	if options.is_empty():
		return {}
	var result := {"origin":key,"form":s.form,"serial":serial,"stock":int(stock),"slots":slots,
		"count":options.size(),"tickets":[],"payer":f.get_instance_id(),"blood":false,"arm":arm,"seed":manager.room.seed_of(),"deck":options.duplicate()}
	var count := 3 if first and s.form=="burst" else 1
	for i: int in count:
		var axis := dir.rotated(Vector3.UP,float([0,-1,1][i])*float(cfg.fan_rad)) if count>1 else dir
		var charged := first and loaded(manager,target(manager,f,axis))
		var card := draw(options,cfg,serial,manager.room.seed_of(),first,i,charged)
		var price := Price.tariff(card.order)
		if not first:
			price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
			price.total = float(price.base)*float(price.tier)
		if not result.has("price") or float(price.total)>float(result.price.total):
			result["price"] = price
		result.tickets.append(card)
		if card.order=="blood+lightning":
			result.blood = true
		if count>1:
			options.erase(card.id)
			if options.is_empty():
				return {}
	return result


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty():
		return
	var hue := Caster.school_color(ticket.tickets[0].hint)
	for i: int in tr.part_count():
		tr.set_part_gradient(i,Color("fff069"),hue)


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
		extra["vein_spark_price"] = true
		extra["blood_price"] = blood*Tuning.f("blood.debt_rate")
		if s.form=="beam":
			extra["beam_blood_per_s"] = float(extra.blood_price)*Tuning.f("beam.drain_cost_per_s")
	s.mana_cost = maxf(0.0,total-blood)
	s.blood_debt = float(extra.get("blood_price",0.0))+maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)
