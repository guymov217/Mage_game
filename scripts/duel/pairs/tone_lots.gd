extends RefCounted
## Both decks derive from the same matrix. The loud subset additionally
## uses the real flight cue levels and the fixed school sound table.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const RoomSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")

const Growth := preload("res://scripts/duel/pairs/growth.gd")
const TICKET := &"ord_tone_roll"



static func order(id: String,first: bool) -> String:
	return id+"+sound" if first else "sound+"+id


static func row(table: Dictionary,key: String) -> Dictionary:
	if key=="sound+sound" and not table.has(key):
		return {"script":"res://scripts/duel/pairs/rolled_resonance.gd","tuning":"lab.rolled_resonance","forms":["bolt","burst","beam","wall","nova","rune","raise","imbue"]}
	return table.get(key,{})


static func pool(table: Dictionary,form: String,first: bool,_stock: bool,slots := true) -> Array:
	var root: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if root.is_empty() or form not in root.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.sound_pool" if first else "combo.chaos.sound_contacts")
	for id: String in ids:
		if id=="chaos" or id in out:
			continue
		if id in ["beasts","necromancy"] and not slots:
			continue
		var reg := row(table,order(id,first))
		if reg.is_empty() or form not in reg.forms or not ResourceLoader.exists(reg.get("script","")):
			continue
		if Grammar.matrix_entry(id if first else "sound","sound" if first else id).is_empty():
			continue
		out.append(id)
	return out


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool) -> Dictionary:
	if options.is_empty():
		return {}
	var rng := VfxSeed.rng(serial,"tone.body" if first else "tone.contact",seed_value)
	var pick: String = options[rng.randi_range(0,options.size()-1)]
	var hint := "" if first else (pick if options.size()==1 or rng.randf()<float(cfg.tell) else Die.pick(options,rng,pick))
	return {"id":pick,"hint":hint,"order":order(pick,first)}


static func deal(manager: Node,s: SpellSpec,f: Fighter,_at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := order("chaos",first)
	if key!=s.subject+"+"+s.payload or not is_instance_valid(f) or not is_instance_valid(f.torso) or not manager.table().has(key):
		return {}
	var slots := RoomSeats.summon_space(manager,f)
	var options := pool(manager.table(),s.form,first,true,slots)
	if options.is_empty():
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var card := draw(options,cfg,serial,manager.room.seed_of(),first)
	return {"origin":key,"form":s.form,"serial":serial,"stock":0,"slots":slots,
		"count":options.size(),"tickets":[card],"payer":f.get_instance_id(),"price":Price.tariff(card.order),"seed":manager.room.seed_of(),"deck":options}


static func valid(c: Node,ticket: Dictionary,first: bool) -> bool:
	if ticket.get("origin","")!=order("chaos",first) or ticket.get("form","")!=c.spec.form or ticket.get("payer",-1)!=c.source.get_instance_id() or ticket.get("tickets",[]).size()!=1:
		return false
	var deck := pool(c.home.table(),c.spec.form,first,true,bool(ticket.slots))
	var card: Dictionary = ticket.tickets.front()
	if deck!=ticket.get("deck",[]) or int(ticket.get("count",-1))!=deck.size() or card!=draw(deck,c.cfg,int(ticket.serial),int(ticket.seed),first):
		return false
	if ticket.get("price",{})!=Price.tariff(card.order):
		return false
	if card.id in ["beasts","necromancy"] and not RoomSeats.summon_space(c.home,c.source):
		return false
	return true


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty():
		return
	var hidden := s.subject=="chaos"
	var hue := Color("d0d0d0") if hidden else Caster.school_color(ticket.tickets[0].hint)
	for i: int in tr.part_count():
		tr.set_part_gradient(i,Color("909090") if hidden else Color("82e6e5"),hue)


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
