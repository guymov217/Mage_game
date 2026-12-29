extends "res://scripts/duel/pairs/grave_deck.gd"
## The wound's rim follows the struck flesh, never an aim point or
## a freshly chosen body. No marker is awarded for an intact robe.
const EdgeDie := preload("res://scripts/duel/pairs/blades_lots.gd")
const RIM := Color("fff096")
var card_id := ""
var fixed := false
var rims := {}


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(EdgeDie.TICKET,{}).duplicate(true)
	if ticket.is_empty():
		ticket = EdgeDie.deal(home,spec,source,cast_id)
		if not ticket.is_empty() and ticket.tickets[0].order=="blood+blades":
			# A reconstructed event must never create a free Crimson wound.
			ticket = {}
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
	return {"chunks":[RIM,tint,PINK],"sparks":[PINK,tint],"light":RIM,"n":13}


func _setup() -> void:
	if not lasting:
		super()
	if card_id=="blades":
		boost = maxf(boost,Tuning.f("combo.double_power"))


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "blades"
	s.payload = "blades" if caster_first else id
	s.combo = Grammar.reaction_name(s.subject,s.payload)
	s.color = Die.color(s.subject)
	s.power = minf(2.25,spec.power*boost)
	var parts := Grammar.name_parts(s.subject,s.payload,s.form,false,"",s.size_class)
	s.name = Grammar.name_from_parts(parts)
	return s


func _play(card: Dictionary,index: int,total: int) -> void:
	if card.id not in EdgeDie.pool(home.table(),spec.form,caster_first,true):
		return
	super(card,index,total)


func start() -> void:
	court.hits.landed.connect(_rim)
	super()
	if retired or not is_instance_valid(actor):
		return
	note("reveal",actor.spec.name)
	spec.name = "Chaos: "+actor.spec.name
	cue("prism_split",ev.tip)


func _landed(f: Fighter) -> void:
	if retired or not is_instance_valid(f) or not is_instance_valid(source) or f==source or not struck.has(f.get_instance_id()):
		return
	if f is Creature:
		if int(f.memory.get("summoner",-1))==source.slot:
			return
	elif friend(f):
		return
	super(f)
	fixed = true
	note("edge_colour",card_id)


func _rim(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or h.kind!="cut" or int(h.get_meta(&"blade_draw",-1))!=cast_id or h.get_meta(&"pair","")!=spec.subject+"+"+spec.payload:
		return
	if not is_instance_valid(f) or not is_instance_valid(p) or p.severed or p.missing or not f.alive or not is_instance_valid(source):
		return
	if f==source or friend(f) or res.is_empty() or res.get("blocked",false) or res.get("stopped",false) or res.get("cloth_only",false):
		return
	if res.get("removed",[]).is_empty() and float(res.get("dmg",0.0))<=0.0:
		return
	var anchor := preload("res://scripts/duel/pairs/lodged.gd").new(f,p,h.point,h.normal)
	if not anchor.holds():
		return
	var edge := SpellHits.edge_line(h,-anchor.out())
	rims[p.get_instance_id()] = {"pin":anchor,"axis":p.global_basis.inverse()*edge,
		"until":age+float(cfg.rim_s),"born":age}
	fixed = true
	note("rim",p)
	note("edge_colour",card_id)


func step(dt: float) -> void:
	super(dt)
	for id: int in rims.keys():
		var q: Dictionary = rims[id]
		if retired or age>=float(q.until) or not q.pin.holds():
			rims.erase(id)


func over() -> bool:
	return (retired or rims.is_empty()) and super()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school=="time" and not caster_first:
		if not retired and is_instance_valid(actor) and _hit_roll(actor,at,r):
			fixed = true
			note("time_fixed",card_id)
		return
	super(school,at,r,energy,from_)


func _colour() -> Color:
	if card_id.is_empty():
		return PINK
	if fixed or quiet or caster_first:
		return Die.color(card_id if fixed else hint)
	var base := Die.color(hint)
	var pool := Tuning.arr("combo.chaos.wound_pool")
	var i := (cast_id+floori(age*12.0))%pool.size()
	return base.lerp(Die.color(pool[i]),0.2+0.14*sin(age*27.0))


func _edge(out: Array,at: Vector3,d: Vector3,tint: Color,m: float) -> void:
	var x := d.cross(UP).normalized()
	if x.is_zero_approx():
		x = d.cross(Vector3.RIGHT).normalized()
	x = x.rotated(d,PI/6.0)
	var last := at-x*m-d*m*0.37
	for i in range(1,13):
		var u := 2.0*i/12.0-1.0
		var p := at+(x*u-d*u*u*0.37)*m
		Etch.line(out,last,p,0.034,RIM,1.14)
		Etch.line(out,last+d*0.048,p+d*0.048,0.057,tint,1.18)
		last = p


func _marks(out: Array) -> void:
	if retired or card_id.is_empty():
		return
	var tint := _colour()
	var flying := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			_edge(out,p.pos,p.vel.normalized(),tint,0.27)
			flying = true
	if not flying and age<float(cfg.mark_s):
		_edge(out,ev.tip+ev.aim_dir*0.62,ev.aim_dir,tint,0.19)
	for q: Dictionary in rims.values():
		if not q.pin.holds():
			continue
		var n: Vector3 = q.pin.out()
		var x: Vector3 = (q.pin.part.global_basis*q.axis).normalized()
		var v := x.cross(n).normalized()
		var at: Vector3 = q.pin.at()+n*0.039
		var k := clampf((float(q.until)-age)/0.33,0.0,1.0)
		for j: int in [-1,1]:
			var last := at-x*0.13
			for i in range(1,10):
				var u := i/9.0
				var tip := at+x*lerpf(-0.13,0.13,u)+v*j*0.032*sin(u*PI)
				Etch.line(out,last,tip,k*0.028,tint,1.15)
				last = tip
