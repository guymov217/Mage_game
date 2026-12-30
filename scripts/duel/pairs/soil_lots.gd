extends RefCounted
## A floor reading only samples the arena. No wood, bone or pool is
## consumed until an installed actor really receives its own turn.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const RoomSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")
const Timber := preload("res://scripts/duel/pairs/iron_stock.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const TICKET := &"ord_soil_roll"
const FLOOR := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE


static func order(id: String,first: bool) -> String:
	return id+"+nature" if first else "nature+"+id


static func row(table: Dictionary,key: String) -> Dictionary:
	if key=="nature+nature" and not table.has(key):
		return {"script":"res://scripts/duel/pairs/rolled_bramble.gd","tuning":"lab.rolled_bramble","forms":["bolt","burst","beam","wall","nova","rune","raise","imbue"]}
	return table.get(key,{})


static func pool(table: Dictionary,form: String,first: bool,stock: bool,slots := true) -> Array:
	var root: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if root.is_empty() or form not in root.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.nature_pool" if first else "combo.chaos.nature_contacts")
	for id: String in ids:
		if id=="chaos" or id in out or (not first and id=="nature"):
			continue
		if id=="animation" and ((first and not stock) or (not slots and (not first or form=="raise"))):
			continue
		if id in ["beasts","necromancy"] and not slots:
			continue
		var reg := row(table,order(id,first))
		if reg.is_empty() or form not in reg.forms or not ResourceLoader.exists(reg.get("script","")):
			continue
		if Grammar.matrix_entry(id if first else "nature","nature" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func terrain(manager: Node,at: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = manager.court.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.22,at-Vector3.UP*3.21,FLOOR)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y<0.53:
		return {"tile":"plain","at":Vector3.INF}
	var a: Vector3 = hit.position
	if manager.soaked(a):
		return {"tile":"water","at":a}
	for loose: SolidPieces.Piece in manager.court.solid.pieces:
		if loose.cls!="bone" or loose.in_flight() or loose.pos.distance_to(a)>0.83:
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(a+Vector3.UP*0.14,loose.pos+Vector3.UP*0.03,FLOOR)).is_empty():
			return {"tile":"bone","at":a}
	var b := SolidPieces.breakable_of(hit.collider)
	if is_instance_valid(b) and b.kind in ["wood","paper","straw"]:
		return {"tile":"wood","at":a}
	return {"tile":"stone","at":a}


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,tile := "plain") -> Dictionary:
	if options.is_empty():
		return {}
	var rng := VfxSeed.rng(serial,"soil.body" if first else "soil.contact",seed_value)
	var weighted := options.duplicate()
	var material: Dictionary = Tuning.value("combo.chaos.nature_ground_bias")
	if not first:
		for id: String in material.get(tile,[]):
			if id in options:
				for i: int in int(cfg.priority)-1:
					weighted.append(id)
	var pick: String = weighted[rng.randi_range(0,weighted.size()-1)]
	var hint := pick if options.size()==1 or rng.randf()<float(cfg.tell) else Die.pick(options,rng,pick)
	return {"id":pick,"hint":hint,"order":order(pick,first)}


static func deal(manager: Node,s: SpellSpec,f: Fighter,at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := order("chaos",first)
	if key!=s.subject+"+"+s.payload or not is_instance_valid(f) or not is_instance_valid(f.torso) or not manager.table().has(key):
		return {}
	var origin := f.torso.global_position
	var sample := terrain(manager,origin if not at.is_finite() or s.form in ["nova","imbue"] else at)
	var stock := not Timber.loose_roots(manager.court,origin).is_empty()
	var slots := RoomSeats.summon_space(manager,f)
	var options := pool(manager.table(),s.form,first,stock,slots)
	if options.is_empty():
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var card := draw(options,cfg,serial,manager.room.seed_of(),first,sample.tile)
	var price := Price.tariff(card.order)
	return {"origin":key,"form":s.form,"serial":serial,"stock":int(stock),"slots":slots,"tile":sample.tile,"at":sample.at,
		"count":options.size(),"tickets":[card],"payer":f.get_instance_id(),"price":price,"seed":manager.room.seed_of(),"deck":options}


static func valid(c: Node,ticket: Dictionary,first: bool) -> bool:
	if c.retired or not is_instance_valid(c.source) or not c.source.alive or not is_instance_valid(c.source.torso):
		return false
	if ticket.get("origin","")!=order("chaos",first) or ticket.get("form","")!=c.spec.form or ticket.get("payer",-1)!=c.source.get_instance_id() or ticket.get("tickets",[]).size()!=1:
		return false
	var deck := pool(c.home.table(),c.spec.form,first,bool(ticket.stock),bool(ticket.slots))
	var card: Dictionary = ticket.tickets.front()
	if deck!=ticket.deck or card!=draw(deck,c.cfg,int(ticket.serial),int(ticket.seed),first,ticket.tile):
		return false
	if ticket.get("price",{})!=Price.tariff(card.order):
		return false
	if first and card.id=="animation" and Timber.loose_roots(c.court,c.source.torso.global_position).is_empty():
		return false
	if (card.id in ["beasts","necromancy"] or (card.id=="animation" and (not first or c.spec.form=="raise"))) and not RoomSeats.summon_space(c.home,c.source):
		return false
	return true


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty():
		return
	var hue := Caster.school_color(ticket.tickets[0].hint)
	for i: int in tr.part_count():
		tr.set_part_gradient(i,Color("fd58c9") if s.subject=="chaos" else Color("76b853"),hue)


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



static func event(ev: CastEvent,rolled: SpellSpec) -> CastEvent:
	var draw_ev := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw_ev.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw_ev.set_meta(key,ev.get_meta(key))
	draw_ev.spec = rolled
	return draw_ev


static func target(manager: Node,f: Fighter,dir: Vector3) -> Fighter:
	var a := f.torso.global_position
	var best: Fighter
	var distance := 22.0
	var side := dir.slide(Vector3.UP).normalized()
	for body: Fighter in Growth.bodies():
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
