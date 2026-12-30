extends "res://scripts/duel/pairs/plate_arc.gd"
## One paid arc owns the entire route. Each real segment hands the hit
## directly to a registered contact without releasing another bolt.
const Cards := preload("res://scripts/duel/pairs/volta_lots.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Plan := preload("res://scripts/duel/school_bolt.gd")
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const PINK := Color("ff55c7")
var ticket := {}
var plays := []
var draws := []
var flashes := []
var turns := []
var dealt := []
var boost := 1.0
var locked := false
var beam_count := 0


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func _read() -> void:
	if ticket.is_empty():
		ticket = spec.get_meta(Cards.TICKET,{})
		if ticket.is_empty() and ev.stroke!=null:
			ticket = ev.stroke.get_meta(Cards.TICKET,{})


func release_look() -> Dictionary:
	_read()
	var tint := PINK if ticket.is_empty() else Die.color(ticket.tickets[0].hint)
	return {"chunks":[GOLD,PINK,tint],"sparks":[tint,WHITE],"light":GOLD,"n":14}


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	_read()
	if ticket.get("origin","")!="lightning+chaos" or ticket.get("form","")!=spec.form or ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("tickets",[]).size()!=1:
		retire()
		return
	var pool := Cards.pool(home.table(),spec.form,false,bool(ticket.stock),bool(ticket.slots))
	var card: Dictionary = ticket.tickets[0]
	if card.id not in pool or card.hint not in pool or card.order!=Cards.order(card.id,false) or ticket.deck!=pool:
		retire()
		return
	boost = Tuning.f("chaos.power_ranked" if duel!=null and duel.opts.get("ranked",false) else "chaos.power")
	budget = minf(budget*boost,float(home.room.limits().max_J))
	note("tell",card.hint)
	note("paid_orders",1)
	locked = not Tuning.value("combo.chaos.lt_per_link")
	super()


func eligible(f: Fighter) -> bool:
	return Garden.opponent(self,f) and super(f)


func _available(axis: Vector3) -> Array:
	# Later links can lose a conductor or a seat, but never gain a card
	# outside the quoted hand. Time cannot invent the missing prop either.
	var choices: Array = ticket.deck.duplicate()
	if not locked:
		for id: String in dealt:
			choices.erase(id)
	if "animation" in choices or "beasts" in choices:
		if not Cards.RoomSeats.summon_space(home,source):
			choices.erase("animation")
			choices.erase("beasts")
		elif "animation" in choices and Cards.Supply.row(court,source.torso.global_position,axis,spec.form in ["nova","imbue"]).is_empty():
			choices.erase("animation")
	return choices


func _card(axis: Vector3) -> Dictionary:
	var card: Dictionary = ticket.tickets[0]
	var choices := _available(axis)
	if choices.is_empty():
		return {}
	if not draws.is_empty() and not locked:
		card = Cards.draw(choices,cfg,int(ticket.serial),int(ticket.seed),false,draws.size())
	elif card.id not in choices:
		note("reservation_lost",card.id)
		return {}
	if not locked:
		dealt.append(card.id)
	draws.append(card.id)
	note("orders",draws.duplicate())
	return card


func _native(card: Dictionary,hit: Dictionary,k: float) -> Node:
	var row: Dictionary = home.table().get(card.order,{})
	if row.is_empty() or spec.form not in row.forms or card.id in ["lightning","chaos"] or card.order!=Cards.order(card.id,false):
		return null
	var rolled := SpellSpec.new()
	for key: String in spec.to_dict():
		rolled.set(key,spec.get(key))
	rolled.subject = "lightning"
	rolled.payload = card.id
	rolled.combo = Grammar.reaction_name(rolled.subject,rolled.payload)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	rolled.power = minf(2.25,spec.power*boost)*k
	var contact := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			contact.set(field.name,ev.get(field.name))
	for tag: StringName in ev.get_meta_list():
		contact.set_meta(tag,ev.get_meta(tag))
	contact.spec = rolled
	contact.tip = hit.a
	contact.aim_dir = (hit.a as Vector3).direction_to(hit.at)
	contact.lock_point = hit.at
	if is_instance_valid(hit.f):
		contact.set_meta(&"single_gust",hit.f.get_instance_id())
	var child: Node = load(row.script).new()
	child.home = home
	child.ev = contact
	child.spec = rolled
	child.source = source
	child.court = court
	child.duel = duel
	child.cfg = Tuning.value(row.tuning).duplicate(true)
	child.budget = budget*k if card.id=="earth" else budget
	child._given = _given
	child.blocked = blocked
	child.share = Plan.recipe(rolled,home.room.limits()).effects
	child.trial_id = trial_id
	child.cast_id = cast_id
	child.rng = VfxSeed.rng(cast_id,"volta.entry."+str(draws.size()),home.room.seed_of())
	child.set_meta(&"rolled_arrival",true)
	child.set_meta(&"rolled_receipt","lightning+chaos")
	child.body_affected.connect(_affected.bind(child))
	add_child(child)
	plays.append(child)
	child.start()
	if "quota" in child:
		child.quota = 0
	if "link_slots" in child:
		child.link_slots = 0
	if "links_left" in child:
		child.links_left = 0
	return child


func _affected(f: Fighter,child: Node) -> void:
	if retired or not is_instance_valid(child) or not is_instance_valid(f) or not child.struck.has(f.get_instance_id()) or not Garden.still_opposed(source,f):
		return
	var id := f.get_instance_id()
	var first := not struck.has(id)
	struck[id] = true
	if not told.has("pressure"):
		note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	if first:
		note("paid_off",f)
		body_affected.emit(f)


func _contact(child: Node,id: String,hit: Dictionary,k: float,linked: bool) -> void:
	var f: Fighter = hit.f
	var p: VoxelPart = hit.part
	var at: Vector3 = hit.at
	var a: Vector3 = hit.a
	var d := a.direction_to(at)
	hit.k = k
	match id:
		"water":
			child._linked = true
			child._land(at,hit.normal,d,f,p,k,float(child.cfg["splash_m"]))
		"fire","blades":
			child._resolve(hit,k if id=="fire" else 1.0)
		"air":
			child._landing(hit)
		"ice":
			child._land(hit,linked)
		"earth":
			if child._burn(f,p,at,d):
				var base: Vector3 = child._floor_at(at)
				if base.is_finite() and sees(at+hit.normal*0.06,base+UP*0.1):
					child._grow(base,float(child.cfg["radius_m"])*sqrt(k),0.51*k)
		"telekinesis":
			child._land_arc(hit,a if linked else Vector3.INF)
		"size","shadow","beasts","necromancy":
			if child._shock(f,p,at,d,k,false,1.0):
				if id=="shadow":
					child._lay(a,at,f.get_instance_id() if spec.form=="imbue" else 0)
				elif id=="beasts" and spec.form in ["nova","wall","raise"]:
					child._queue(at,d,f.get_instance_id())
				elif id=="necromancy":
					var remains: Array = child._pool(at,Tuning.f("lightning.chain_range_m"))
					for remnant: Dictionary in remains:
						if remnant.has("remnant") and sees(at,remnant.at):
							child._revive(remnant)
							break
		_:
			if not child.zap(f,p,at,d,k,linked):
				return
			match id:
				"gravity":
					child.fork(hit)
				"alchemy":
					child.inlay(hit)
				"illusion":
					child.remember(a,at)
				"animation":
					if not child.pending.is_empty() and not child._wire(child.pending.front()).is_empty():
						child.pending.resize(1)
						child.guard_id = f.get_instance_id() if spec.form=="imbue" else 0
						child.opening = true
						child.tick_images(0.0)
				"time":
					if linked:
						child._mark(at,k)


func route(q: Dictionary,previous := {},target := {},exact := false) -> Dictionary:
	var a: Vector3 = q.a
	var hit := Wire.segment(self,a,q.b,previous,target,exact)
	if hit.kind not in ["wet","body","metal","pool"]:
		arcs.append({"a":a,"b":hit.at,"born":age})
		return {}
	var linked := bool(q.get("linked",false))
	var f: Fighter = hit.f
	if is_instance_valid(f):
		var who := f.get_instance_id()
		if not eligible(f) or (int(q.get("only",0))!=0 and int(q.only)!=who) or (struck.has(who) and (linked or spec.form!="beam")) or left_for(f)<=0.07:
			return {}
	if spec.form=="beam" and not linked and beam_count>=int(cfg.beam_n):
		return {}
	var card := _card(a.direction_to(hit.at))
	if card.is_empty():
		return {}
	var k := float(q.k)
	if spec.form=="beam" and not linked:
		k *= 0.64 if beam_count==0 else 0.34
		beam_count += 1
	var child := _native(card,hit,k)
	if not is_instance_valid(child) or child.retired:
		return {}
	if is_instance_valid(f):
		_contact(child,card.id,hit,k,linked)
		if not child.struck.has(f.get_instance_id()):
			return {}
		_affected(f,child)
	elif card.id=="alchemy":
		child.inlay(hit)
	elif card.id=="water":
		child._linked = true
		child._land(hit.at,hit.normal,a.direction_to(hit.at),null,null,k,float(child.cfg["splash_m"]))
	elif card.id=="animation" and not child.pending.is_empty() and child.pending.front().body==hit.prop:
		child.pending.resize(1)
		child.opening = true
		child.tick_images(0.0)
	else:
		home.touch(card.id,"burn",hit.at,0.0,a,self,source.slot)
		note("relay",hit.at)
	flashes.append({"a":a,"b":hit.at,"tint":Die.color(card.id),"born":age})
	if linked:
		note("linked",hit.at)
	cue("fuse_spit",hit.at)
	hit["pause"] = Tuning.f("combo.lt_gravity.gather_s") if card.id=="gravity" else float(cfg.hop_s)
	return hit


func fork(hit: Dictionary,_skip := Vector3.INF) -> void:
	if hit.is_empty() or quota<=0 or spec.form=="imbue" or (spec.form=="beam" and beam_count>1):
		return
	turns.append({"root":hit,"due":age+float(hit.pause),"past":[hit.at]})


func _next(q: Dictionary) -> void:
	var old: Dictionary = q.root
	if quota<=0 or (old.f!=null and not is_instance_valid(old.f)):
		return
	var pool := []
	for point: Dictionary in Wire.conductors(self,old.at):
		if point.has("f") and (not eligible(point.f) or struck.has(point.f.get_instance_id())):
			continue
		if point.has("prop") and point.prop==old.get("prop"):
			continue
		if q.past.any(func(p):return p.distance_to(point.at)<0.14):
			continue
		pool.append(point)
	var best := Wire.nearest(self,pool,old.at,Tuning.f("lightning.chain_range_m"),Vector3.ZERO,old)
	if best.is_empty():
		return
	quota -= 1
	var hit := route({"a":old.at,"b":best.at,"k":Tuning.f("combo.chain_link_share"),"linked":true},old,best,true)
	if not hit.is_empty() and quota>0:
		q.past.append(hit.at)
		q.root = hit
		q.due = age+float(hit.pause)
		turns.append(q)


func tick_images(_dt: float) -> void:
	for q: Dictionary in turns.duplicate():
		if age>=float(q.due):
			turns.erase(q)
			_next(q)
	flashes = flashes.filter(func(q):return age-float(q.born)<float(cfg.flash_s))
	plays = plays.filter(func(c):return is_instance_valid(c) and not c.is_queued_for_deletion() and not c.retired)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired:
		return
	if school in ["earth","time"]:
		for q: Dictionary in turns.duplicate():
			if at.distance_to(q.root.at)<=r+0.24:
				if school=="earth":
					turns.erase(q)
					note("grounded",at)
				else:
					locked = true
					note("locked",at)
		if school=="time" and (not trap.is_empty() and at.distance_to(trap.at)<=r+0.31 or posts.any(func(a):return a.distance_to(at)<=r+0.24)):
			locked = true
			note("locked",at)
	for c: Variant in plays:
		if is_instance_valid(c) and not c.retired:
			c.felt(school,at,r,energy,from)


func unmake(at: Vector3,r: float) -> void:
	for c: Variant in plays:
		if is_instance_valid(c) and not c.retired and c.has_method("unmake"):
			c.unmake(at,r)


func lingering() -> bool:
	return not turns.is_empty() or not plays.is_empty() or not flashes.is_empty()


func end_images() -> void:
	for c: Variant in plays:
		if is_instance_valid(c) and not c.retired:
			c.retire()
	plays.clear()
	turns.clear()
	flashes.clear()


func paint(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("ec73be"),Color("d2ffff"),6)
	super(out)
	for q: Dictionary in flashes:
		var t := clampf((age-float(q.born))/float(cfg.flash_s),0.0,1.0)
		flash(out,q.a,q.b,PINK.lerp(q.tint,smoothstep(0.01,0.31,t)),1.47,int(q.born*29.0))
		for i in 5:
			var a: Vector3 = q.b+flat_aim().rotated(UP,TAU*i/5.0)*0.09
			var b := a+a.direction_to(q.b)*(-0.18-0.12*t)+UP*(0.067+0.36*t)
			Ink.line(out,a,b,0.055,q.tint,1.08)
