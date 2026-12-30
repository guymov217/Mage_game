extends RefCounted
## Freeze visible evidence and paid history at quote, then replay its
## seed. Never take a preview, an unpaid stroke or somebody else's input.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const RoomSeats := preload("res://scripts/duel/pairs/mouth_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Stool := preload("res://scripts/duel/pairs/glancing_prop.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const TICKET := &"ord_mind_roll"
const FLOOR := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE


static func order(id: String,first: bool) -> String:
	return id+"+psychic" if first else "psychic+"+id


static func row(table: Dictionary,key: String) -> Dictionary:
	if key=="psychic+psychic" and not table.has(key):
		return {"script":"res://scripts/duel/pairs/rolled_echo_eye.gd","tuning":"lab.rolled_echo_eye","forms":["bolt","burst","beam","wall","nova","rune","raise","imbue"]}
	return table.get(key,{})


static func pool(table: Dictionary,form: String,first: bool,stock: bool,slots := true,arm := true) -> Array:
	var root: Dictionary = table.get(order("chaos",first),{})
	var out := []
	if root.is_empty() or form not in root.forms:
		return out
	var ids: Array = Tuning.value("combo.chaos.mind_pool" if first else "combo.chaos.mind_contacts")
	for id: String in ids:
		if id=="chaos" or id in out or (id=="blood" and first and not arm):
			continue
		if id=="animation" and (not stock or not slots):
			continue
		if id in ["beasts","necromancy"] and not slots:
			continue
		var reg := row(table,order(id,first))
		if reg.is_empty() or form not in reg.forms or not ResourceLoader.exists(reg.get("script","")):
			continue
		if Grammar.matrix_entry(id if first else "psychic","psychic" if first else id).is_empty():
			continue
		out.append(id)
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


static func history(manager: Node,f: Fighter) -> Array:
	var out := []
	if not is_instance_valid(f) or f is Creature or f.slot<0:
		return out
	var hand: Caster = manager.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.wizard) or hand.wizard.f!=f:
		return out
	for ev: CastEvent in hand.events:
		if ev==null or ev.caster!=hand.wizard or ev.slot!=f.slot or ev.spec==null or ev.spec.backfire or ev.spec.power<=0.0:
			continue
		if (ev.charged_at>=0.0 and ev.fired_at<0.0) or (ev.mana_before<=ev.mana_after and ev.blood_debt<=0.0):
			continue
		for id: String in [ev.spec.subject,ev.spec.payload]:
			if not id.is_empty() and id!="chaos" and id not in out:
				out.append(id)
	return out


static func _mark(manager: Node,view: Dictionary,school: String,at: Vector3) -> void:
	if school.is_empty() or school=="chaos" or view.seen.has(school) or not at.is_finite() or not view.eye.is_finite():
		return
	var delta: Vector3 = at-view.eye
	if delta.length()>float(view.reach) or delta.length()<0.09 or delta.normalized().dot(view.dir)<float(view.cone):
		return
	var ray := PhysicsRayQueryParameters3D.create(view.eye,at-delta.normalized()*minf(0.075,delta.length()*0.5),FLOOR)
	if manager.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		view.seen[school] = at


static func _mark_spec(manager: Node,view: Dictionary,s: SpellSpec,p: Vector3) -> void:
	if s==null:
		return
	_mark(manager,view,s.subject,p)
	_mark(manager,view,s.payload,p)


static func viewed(manager: Node,f: Fighter,reach: float) -> Dictionary:
	if not is_instance_valid(f) or not f.alive:
		return {}
	var view := {"seen":{},"eye":Sight.point(f),"dir":Garden.direction(manager,f),"reach":reach,
		"cone":cos(deg_to_rad(Tuning.f("combo.chaos.psychic_view_deg")))}
	for p: SolidPieces.Piece in manager.court.solid.pieces:
		if p.in_flight():
			_mark(manager,view,p.school,p.pos)
	for w: Wizard in manager.court.wizards:
		if not is_instance_valid(w) or not is_instance_valid(w.f) or not w.f.alive or w.f==f:
			continue
		var hand: Caster = manager.room.hand(w.slot)
		if is_instance_valid(hand) and hand.wizard==w and hand.charge!=null and hand.charge.ev!=null:
			_mark_spec(manager,view,hand.charge.ev.spec,hand.charge.ev.tip)
	for unit: Fighter in Growth.bodies():
		if unit is Creature and unit!=f and unit.alive and int(unit.memory.get("summoner",-1))>=0 and manager.court.is_ancestor_of(unit):
			_mark(manager,view,"necromancy" if String(unit.model_id).contains("bone") or String(unit.model_id).contains("skeleton") else "beasts",unit.pos())
	for obj: Node in manager.court.get_children():
		if obj is Node3D and obj.has_meta(&"raised_by") and not obj.is_queued_for_deletion():
			_mark(manager,view,"animation" if obj.has_meta(&"woken_id") else "necromancy",obj.global_position)
	for c: Variant in manager.casts:
		if not is_instance_valid(c) or c.retired or c.is_queued_for_deletion() or c.spec.subject=="chaos" or c.spec.payload=="chaos":
			continue
		if "trap" in c and c.trap is Dictionary and c.trap.get("at") is Vector3:
			_mark_spec(manager,view,c.spec,c.trap.at+Vector3.UP*0.11)
		if "coat" in c and (c.coat is float or c.coat is int) and c.coat>0.0 and is_instance_valid(c.source):
			_mark_spec(manager,view,c.spec,c.source.torso.global_position)
		for prop: String in ["fields","marks","posts","banks","zones","walls","clouds","panes"]:
			if not prop in c or not c.get(prop) is Array:
				continue
			for q: Variant in c.get(prop):
				if q is Vector3:
					_mark_spec(manager,view,c.spec,q+Vector3.UP*0.11)
				elif q is Dictionary and q.get("at") is Vector3 and not q.get("gone",false):
					_mark_spec(manager,view,c.spec,q.at+Vector3.UP*0.13)
				elif q is Node3D and is_instance_valid(q) and q.is_inside_tree():
					_mark_spec(manager,view,c.spec,q.global_position+Vector3.UP*0.17)
		if "gate" in c and c.gate is Node3D and is_instance_valid(c.gate):
			_mark_spec(manager,view,c.spec,c.gate.global_position+Vector3.UP*0.6)
	return view.seen


static func narrow(pool_: Array,known: Array,first: bool) -> Array:
	if known.is_empty() and not first:
		return pool_.duplicate()
	var out := []
	for school: String in pool_:
		if school in known:
			out.append(school)
	if out.is_empty() and "psychic" in pool_:
		out.append("psychic")
	return out


static func witnesses(manager: Node,f: Fighter,s: SpellSpec,at: Vector3,cfg: Dictionary) -> Array:
	var origin := f.torso.global_position
	var close := s.form in ["nova","burst","imbue"]
	var all := []
	for body: Fighter in Growth.bodies():
		if not is_instance_valid(body) or body==f or not body.alive or not is_instance_valid(body.torso) or not manager.can_hit(body) or DuelDodge.passing(body):
			continue
		if body is Creature:
			var owner := int(body.memory.get("summoner",-1))
			if owner>=0 and (owner==f.slot or SpellHits.teammate(owner,f)):
				continue
		elif SpellHits.teammate(f.slot,body):
			continue
		var dest := body.torso.global_position
		if origin.distance_to(dest)>float(cfg.nova_m if close else cfg.reach_m):
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin,dest,FLOOR)
		if not manager.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		all.append({"body":body,"gap":dest.distance_to(origin if close or not at.is_finite() else at)})
	all.sort_custom(func(a,b): return a.gap<b.gap)
	var out := []
	for q: Dictionary in all:
		out.append(q.body)
		if s.form!="nova" or out.size()>=8:
			break
	return out


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.is_empty():
		return {}
	var rng := VfxSeed.rng(serial,"mind."+("view." if first else "history.")+str(index),seed_value)
	var pick: String = options[rng.randi_range(0,options.size()-1)]
	var hint := pick if not first or options.size()==1 or rng.randf()<float(cfg.tell) else Die.pick(options,rng,pick)
	return {"id":pick,"hint":hint,"order":order(pick,first)}


static func deal(manager: Node,s: SpellSpec,f: Fighter,at: Vector3,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := order("chaos",first)
	if key!=s.subject+"+"+s.payload or not is_instance_valid(f) or not is_instance_valid(f.torso) or not manager.table().has(key):
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var stock := not Stock.nearest(manager.court,f.torso.global_position,false,false,0.0,Stool.free_piece).is_empty()
	var slots := RoomSeats.summon_space(manager,f)
	var arm := can_pay(f)
	var legal := pool(manager.table(),s.form,first,stock,slots,arm)
	if legal.is_empty():
		return {}
	var bodies := witnesses(manager,f,s,at,cfg)
	if bodies.is_empty():
		bodies.append(null)
	var result := {"origin":key,"form":s.form,"serial":serial,"stock":int(stock),"slots":slots,"arm":arm,"tickets":[],
		"payer":f.get_instance_id(),"seed":manager.room.seed_of(),"blood":false}
	for i: int in bodies.size():
		var body: Fighter = bodies[i]
		var seen := viewed(manager,body,cfg.reach_m) if first else {}
		var known := seen.keys() if first else history(manager,body)
		var deck := narrow(legal,known,first)
		if deck.is_empty():
			return {}
		var card := draw(deck,cfg,serial,manager.room.seed_of(),first,i)
		var tariff := Price.tariff(card.order)
		if not result.has("price") or float(tariff.total)>float(result.price.total):
			result["price"] = tariff
		if card.order=="blood+psychic":
			result.blood = true
		if i==0:
			result["deck"] = deck
			result["count"] = deck.size()
		card["known"] = known
		card["viewer"] = body.get_instance_id() if is_instance_valid(body) else 0
		card["seen"] = seen
		result.tickets.append(card)
	return result


static func valid(c: Node,ticket: Dictionary,first: bool) -> bool:
	if ticket.get("origin","")!=order("chaos",first) or ticket.get("form","")!=c.spec.form or ticket.get("payer",-1)!=c.source.get_instance_id():
		return false
	var n: int = ticket.get("tickets",[]).size()
	if n<1 or n>(8 if c.spec.form=="nova" else 1):
		return false
	var deck := pool(c.home.table(),c.spec.form,first,bool(ticket.stock),bool(ticket.slots),bool(ticket.arm))
	var viewers := {}
	var highest := {}
	var owed := false
	for i: int in n:
		var card: Dictionary = ticket.tickets[i]
		var options := narrow(deck,card.known,first)
		var check := draw(options,c.cfg,int(ticket.serial),int(ticket.seed),first,i)
		if check.is_empty() or card.order!=check.order or card.id!=check.id or card.hint!=check.hint or viewers.has(card.viewer):
			return false
		viewers[card.viewer] = true
		var tariff := Price.tariff(check.order)
		if highest.is_empty() or float(tariff.total)>float(highest.total):
			highest = tariff
		owed = owed or check.order=="blood+psychic"
		if card.id=="animation" and Stock.nearest(c.court,c.source.torso.global_position,false,false,0.0,Stool.free_piece).is_empty():
			return false
		if card.id in ["animation","beasts","necromancy"] and not RoomSeats.summon_space(c.home,c.source):
			return false
	return highest==ticket.get("price",{}) and owed==ticket.get("blood",false)


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var ticket: Dictionary = s.get_meta(TICKET,{})
	if ticket.is_empty() or ticket.tickets.is_empty():
		return
	var hue := Caster.school_color(ticket.tickets[0].hint) if s.subject=="chaos" else Color("fa96d6")
	for i: int in tr.part_count():
		tr.set_part_gradient(i,Color("fd58c9"),hue)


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
		extra["frenzy_price"] = true
		extra["blood_price"] = blood*Tuning.f("blood.debt_rate")
		if s.form=="beam":
			extra["beam_blood_per_s"] = float(extra.blood_price)*Tuning.f("beam.drain_cost_per_s")
	s.mana_cost = maxf(0.0,total-blood)
	s.blood_debt = float(extra.get("blood_price",0.0))+maxf(0.0,s.mana_cost-maxf(0.0,mana))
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
