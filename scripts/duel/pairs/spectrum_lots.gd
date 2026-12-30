extends RefCounted
## The loom uses only authored native handlers that support this form.
## Roll once from the paid hand and keep the same ticket for preview.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const RoomSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")
const People := preload("res://scripts/duel/pairs/growth.gd")
const TICKET := &"ord_spectrum_roll"


static func order(id: String,first: bool) -> String:
	return id+"+light" if first else "light+"+id


static func pool(table: Dictionary,form: String,first: bool,stock: bool,slots := true,_ally := false,arm := true) -> Array:
	var origin: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if origin.is_empty() or form not in origin.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.light_bodies" if first else "combo.chaos.light_contacts")
	for id: String in ids:
		if id in ["light","chaos"] or id in out:
			continue
		if first and id=="blood" and not arm:
			continue
		if id=="animation" and (not first or not stock or (form=="raise" and not slots)):
			continue
		if first and id in ["beasts","necromancy"] and not slots:
			continue
		var native: Dictionary = table.get(order(id,first),{})
		if native.is_empty() or form not in native.forms or not ResourceLoader.exists(native.get("script","")):
			continue
		if Grammar.matrix_entry(id if first else "light","light" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func draw(options: Array,_cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.is_empty():
		return {}
	var die := VfxSeed.rng(serial,("spectrum.body." if first else "spectrum.contact.")+str(index),seed_value)
	var chosen: String = options[die.randi_range(0,options.size()-1)]
	return {"id":chosen,"order":order(chosen,first),"hint":"" if first else chosen}


static func stock_in(manager: Node,origin: Vector3) -> bool:
	var row: Dictionary = manager.table().get("animation+light",{})
	if row.is_empty() or not ResourceLoader.exists(row.get("script","")):
		return false
	var lamp: Variant = load(row.script)
	return not lamp.stock(manager.court,origin).is_empty()


static func prism(options: Array,base: Dictionary,cfg: Dictionary,serial: int,seed_value: int,limit: float) -> Array:
	# Extra colours can never increase the quote. No spot of glass
	# is allowed to draw another charge, wound or summon.
	var usable := []
	for id: String in options:
		if id==base.id:
			continue
		var tariff := Price.tariff(order(id,false))
		if maxf(float(tariff.base),float(Grammar.school("chaos").base_cost))*float(tariff.tier)<=limit+0.001:
			usable.append(id)
	var out := [base]
	for i in 2:
		var card := draw(usable,cfg,serial,seed_value,false,i+1)
		if card.is_empty():
			return []
		out.append(card)
		usable.erase(card.id)
	return out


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


static func target(manager: Node,f: Fighter,dir: Vector3) -> Fighter:
	var a := f.torso.global_position
	var best: Fighter
	var distance := 22.0
	var side := dir.slide(Vector3.UP).normalized()
	for body: Fighter in People.bodies():
		if not is_instance_valid(body) or body==f or not body.alive or not is_instance_valid(body.torso) or not manager.can_hit(body) or DuelDodge.passing(body):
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


static func deal(manager: Node,s: SpellSpec,f: Fighter,_at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key!=order("chaos",first) or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var origin := f.torso.global_position
	var stock := first and stock_in(manager,origin)
	var slots := RoomSeats.summon_space(manager,f)
	var arm := can_pay(f)
	var options := pool(manager.table(),s.form,first,stock,slots,false,arm)
	if options.is_empty():
		return {}
	var result := {"origin":key,"form":s.form,"serial":serial,"stock":int(stock),"slots":slots,
		"count":options.size(),"tickets":[],"payer":f.get_instance_id(),"blood":false,"arm":arm,"seed":manager.room.seed_of(),"deck":options.duplicate()}
	var card := draw(options,cfg,serial,manager.room.seed_of(),first)
	var price := _tariff(card,first)
	result["price"] = price
	result.tickets.append(card)
	if card.order=="blood+light":
		result.blood = true
	if not first and s.form in ["bolt","burst","beam"]:
		result["prism"] = prism(options,result.tickets.front(),cfg,serial,manager.room.seed_of(),result.price.total)
	return result


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty():
		return
	var hue := Color("fffefb") if s.subject=="chaos" else Caster.school_color(ticket.tickets[0].id)
	for i: int in tr.part_count():
		tr.set_part_gradient(i,hue,hue)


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
	# Red Veil spends the complete quoted cost as blood.
	var total := s.mana_cost*ratio
	var blood := 0.0
	if ticket.blood:
		blood = total
		extra["paid_in_blood"] = true
		extra["blood_price"] = blood*Tuning.f("blood.debt_rate")
		if s.form=="beam":
			extra["beam_blood_per_s"] = float(extra.blood_price)*Tuning.f("beam.drain_cost_per_s")
	s.mana_cost = maxf(0.0,total-blood)
	s.blood_debt = float(extra.get("blood_price",0.0))+maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)



static func _tariff(card: Dictionary,first: bool) -> Dictionary:
	var price := Price.tariff(card.order)
	if not first:
		price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
		price.total = float(price.base)*float(price.tier)
	return price


static func valid(c: Node,ticket: Dictionary,first: bool) -> bool:
	var key := order("chaos",first)
	if ticket.get("origin","")!=key or ticket.get("form","")!=c.spec.form or ticket.get("payer",-1)!=c.source.get_instance_id() or ticket.get("tickets",[]).size()!=1:
		return false
	var deck := pool(c.home.table(),c.spec.form,first,bool(ticket.stock),bool(ticket.slots),false,bool(ticket.arm))
	var card: Dictionary = ticket.tickets.front()
	if deck!=ticket.deck or card!=draw(deck,c.cfg,int(ticket.serial),int(ticket.seed),first):
		return false
	if card.is_empty() or ticket.get("price",{})!=_tariff(card,first) or bool(ticket.get("blood",false))!=(card.order=="blood+light"):
		return false
	var extra := Grammar.extras(c.spec)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not is_equal_approx(float(parts.get("base",0.0))*float(parts.get("tier",0.0)),float(ticket.price.total)):
		return false
	if first and card.id=="blood" and (not extra.get("paid_in_blood",false) or c.ev.blood_debt<=0.0 or not is_zero_approx(c.spec.mana_cost) or not is_equal_approx(c.ev.mana_before,c.ev.mana_after)):
		return false
	if first and card.id=="animation" and not stock_in(c.home,c.source.torso.global_position):
		return false
	if first and (card.id in ["necromancy","beasts"] or (card.id=="animation" and c.spec.form=="raise")) and not RoomSeats.summon_space(c.home,c.source):
		return false
	if not first and ticket.has("prism") and ticket.prism!=prism(deck,card,c.cfg,int(ticket.serial),int(ticket.seed),float(ticket.price.total)):
		return false
	return true


static func event(ev: CastEvent,rolled: SpellSpec) -> CastEvent:
	var draw_ev := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw_ev.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw_ev.set_meta(key,ev.get_meta(key))
	draw_ev.spec = rolled
	return draw_ev
