extends "res://scripts/duel/pairs/grave_deck.gd"
## One receipt, one real ordered reaction. The flame gives the same
## uncertain hint on the ball and exposes the settled hue on impact.
const FireDie := preload("res://scripts/duel/pairs/fire_lots.gd")
const AMBER := Color("ff761e")
const WICK := Color("fff5ca")
var card_id := ""
var fixed := false
var victims := {}
var stamp := Vector3.INF


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(FireDie.TICKET,{}).duplicate(true)
	if ticket.is_empty():
		ticket = FireDie.deal(home,spec,source,cast_id)
	var key := spec.subject+"+"+spec.payload
	if ticket.get("origin","")!=key or ticket.get("form","")!=spec.form:
		ticket = {}
		return
	if not ticket.tickets.is_empty():
		card_id = ticket.tickets[0].id
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var tint := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[AMBER,tint,WICK],"sparks":[WICK,tint],"light":AMBER,"n":13}


func _setup() -> void:
	if not lasting:
		super()
	if card_id=="fire":
		boost = maxf(boost if caster_first else Tuning.f("chaos.power_ranked"),Tuning.f("combo.double_power"))


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "fire"
	s.payload = "fire" if caster_first else id
	s.combo = Grammar.reaction_name(s.subject,s.payload)
	s.color = Die.color(s.subject)
	s.power = minf(2.25,spec.power*boost)
	var parts := Grammar.name_parts(s.subject,s.payload,s.form,false,"",s.size_class)
	s.name = Grammar.name_from_parts(parts)
	return s


func _play(card: Dictionary,index: int,total: int) -> void:
	if card.id not in FireDie.pool(home.table(),spec.form,caster_first,true):
		return
	super(card,index,total)


func start() -> void:
	super()
	if retired or not is_instance_valid(actor):
		return
	note("reveal",actor.spec.name)
	spec.name = "Chaos: "+actor.spec.name
	cue("prism_split",ev.tip)


func _keep_identity() -> void:
	if caster_first:
		super()
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source and not p.has_meta(&"fire_face"):
			p.set_meta(&"fire_face",p.school)
			p.school = "fire"


func _landed(f: Fighter) -> void:
	if retired or not is_instance_valid(f) or not is_instance_valid(source) or not is_instance_valid(f.torso) or f==source:
		return
	if f is Creature:
		if int(f.memory.get("summoner",-1))==source.slot:
			return
	elif friend(f):
		return
	if not struck.has(f.get_instance_id()):
		return
	super(f)
	victims[f.get_instance_id()] = {"f":f,"until":age+float(cfg.brand_s)}
	_settle(f.torso.global_position)


func _settle(at: Vector3) -> void:
	if not at.is_finite() or card_id.is_empty():
		return
	stamp = at
	if not fixed:
		fixed = true
		note("settled_hue",card_id)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="time" and not caster_first:
		if not retired and is_instance_valid(actor) and _hit_roll(actor,at,r):
			_settle(at)
			note("time_fixed",card_id)
		return
	super(school,at,r,energy,from_)


func water(at: Vector3,r: float) -> void:
	if retired:
		return
	if not caster_first:
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.cast==cast_id and p.caster==source and p.pos.distance_to(at)<r+p.radius:
				p.state = SolidPieces.GONE
				cue("steam_hiss",p.pos)
				note("doused",p.pos)
	for id: int in victims.keys():
		var f: Fighter = victims[id].f
		if not is_instance_valid(f) or brushes(f,at,r)!=null:
			victims.erase(id)
	super(at,r)


func _sites() -> Array:
	var locations := []
	if not is_instance_valid(actor) or actor.retired:
		return locations
	for name_: String in ["fields","pools","posts","vents","marks","banks","pops"]:
		if not name_ in actor or not actor.get(name_) is Array:
			continue
		for item: Variant in actor.get(name_):
			var point: Variant = item.get("at") if item is Dictionary else item
			if point is Vector3 and point.is_finite():
				locations.append(point)
				if locations.size()>=5:
					return locations
	return locations


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	for id: int in victims.keys():
		var q: Dictionary = victims[id]
		if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or age>=float(q.until):
			victims.erase(id)
	if not fixed and age>=float(cfg.settle_s):
		var sites := _sites()
		if not sites.is_empty():
			_settle(sites[0])


func over() -> bool:
	return (retired or victims.is_empty()) and super()


func _tongue(out: Array,at: Vector3,axis: Vector3,tint: Color,k: float) -> void:
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	var across := axis.cross(side).normalized()
	for j in 3:
		var a := TAU*j/3.0
		var trail := at
		for i in range(1,7):
			var u := float(i)/6.0
			var bend := a+u*2.49+(0.0 if quiet else 0.48*sin(13.3*age+a))
			var wave := (side*cos(bend)+across*sin(bend))*sin(u*PI)*0.126
			var tip := at+(axis*u*(0.34+0.08*j)+wave)*k
			Etch.line(out,trail,tip,k*lerpf(0.073,0.022,u),tint if j else WICK,0.92)
			trail = tip


func _marks(out: Array) -> void:
	if card_id.is_empty() or retired:
		return
	var tint := Die.color(card_id if fixed else hint)
	if not fixed:
		tint = AMBER.lerp(tint,smoothstep(0.0,float(cfg.flare_s),age))
	var moving := false
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.caster!=source or p.cast!=cast_id:
			continue
		moving = true
		_tongue(out,p.pos,-p.vel.normalized(),tint,1.17)
	if not moving and age<float(cfg.mark_s):
		_tongue(out,ev.tip+ev.aim_dir*0.38,ev.aim_dir,tint,0.8)
	for q: Dictionary in victims.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			_tongue(out,q.f.torso.global_position-flat_aim()*0.18,UP,tint,0.94)
	for at: Vector3 in _sites():
		_tongue(out,at+UP*0.08,UP,tint,0.88)
