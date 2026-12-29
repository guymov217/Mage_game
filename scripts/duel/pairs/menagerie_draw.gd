extends "res://scripts/duel/pairs/grave_deck.gd"
## The native ordered actor supplies its own motion, hit tests, bite and
## counters. It sits under one paid cast and never launches through Caster.
const Cards := preload("res://scripts/duel/pairs/menagerie_lots.gd")
const VELLUM := Color("fff1bb")
const PLUM := Color("592566")
var seen_at := {}


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty():
		# A reconstructed event cannot pay for a new Blood Hound wound.
		ticket = Cards.deal(home,spec,source,ev.lock_point,cast_id,false)
	if not ticket.is_empty():
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var color := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[VELLUM,PLUM,PINK],"sparks":[PINK,color],"light":color,"n":12}


func _setup() -> void:
	super()
	if ticket.is_empty():
		return
	if ticket.tickets.size()==1 and ticket.tickets[0].id=="beasts":
		boost = maxf(boost,Tuning.f("combo.double_power"))


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "beasts"
	s.payload = "beasts" if caster_first else id
	s.combo = Grammar.reaction_name(s.subject,s.payload)
	s.color = Die.color(s.subject)
	var gain := maxf(boost,Tuning.f("combo.double_power")) if id=="beasts" else boost
	s.power = minf(2.25,spec.power*gain)
	var parts := Grammar.name_parts(s.subject,s.payload,s.form,false,"",s.size_class)
	s.name = Grammar.name_from_parts(parts)
	return s


func _event(rolled: SpellSpec,index: int,total: int) -> CastEvent:
	var draw := super(rolled,index,total)
	if total>1 and spec.form=="burst":
		var spread := (float(index)-0.5*float(total-1))*float(cfg.fan_rad)
		draw.aim_dir = ev.aim_dir.rotated(UP,spread)
		draw.lock_point = ev.tip+draw.aim_dir*ev.tip.distance_to(ev.lock_point)
	return draw


func start() -> void:
	super()
	if retired or not is_instance_valid(actor):
		return
	note("slots",ticket.stock)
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


func _hit_roll(c: Node,at: Vector3,r: float) -> bool:
	if super(c,at,r):
		return true
	for field: String in ["roots","stems","ridge","shutters","bells","anchors"]:
		if not field in c or not c.get(field) is Array:
			continue
		for q: Variant in c.get(field):
			if not q is Dictionary:
				continue
			var mark: Variant = q.get("a",q.get("at",q.get("anchor")))
			if mark is Vector3 and mark.is_finite() and mark.distance_to(at)<=r+0.25:
				return true
	return false


func conduct(at: Vector3,r: float,seat: int) -> void:
	for c: Node in _live_plays():
		if c.has_method("conduct"):
			c.conduct(at,r,seat)
		else:
			c.spark(at,r)


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	for c: Node in _live_plays():
		for animal: Node3D in _owned(c):
			var id := animal.get_instance_id()
			if not seen_at.has(id):
				seen_at[id] = age
				note("unfolded",id)
				cue("rain_blown",animal.global_position)


func _marks(out: Array) -> void:
	if ticket.is_empty() or not is_instance_valid(source) or age>float(cfg.mark_s):
		return
	var d := flat_aim()
	var side := d.cross(UP)
	var t := smoothstep(0.0,float(cfg.mark_s),age)
	for i: int in ticket.tickets.size():
		var card: Dictionary = ticket.tickets[i]
		var u := smoothstep(0.0,float(cfg.settle_s),age)
		var ink := Die.color(card.hint).lerp(Die.color(card.id),u)
		var base := ev.tip+side*(float(i)-0.5*float(ticket.tickets.size()-1))*0.44
		for j in 5:
			var k := j*0.2
			var p := base+d*(t*1.58+k*0.57)+UP*(0.18*sin(k*PI+t*PI))
			var back := p-d*0.129
			for sign_: float in [-1.0,1.0]:
				var fold := p+side*sign_*(0.093+0.21*u)+UP*(0.19*(1.0-u)+0.046*sin(k*PI))
				Etch.line(out,back,fold,0.046,ink)
				Etch.line(out,fold,p+d*0.122,0.05,PINK if j%2 else VELLUM)


func _crease(out: Array,a: Vector3,d: Vector3,u: float,tint: Color) -> void:
	var side := d.cross(UP)
	var width := 0.37*(1.0-u)
	var center := a+UP*(0.29*u)-d*(0.36*u)
	for sign_: float in [-1.0,1.0]:
		var at := center+side*sign_*width
		var tip := at+UP*(0.18+0.36*u)-d*(0.135+0.29*u)
		Etch.line(out,center+d*width,tip,0.068,PINK)
		Etch.line(out,tip,at-d*width,0.064,VELLUM)
		for j in 3:
			var start := center.lerp(at,0.25+j*0.25)
			Etch.line(out,start+d*width*0.76,tip,0.076,tint)
