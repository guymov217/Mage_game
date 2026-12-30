extends "res://scripts/duel/pairs/grave_deck.gd"
## A sealed trace precedes Life. The native seed keeps its own
## trajectory. Read the truthful bud only as terrain or a body nears.
const Cards := preload("res://scripts/duel/pairs/bloom_lots.gd")
const Petals := Color("a8ec60")
const STEM := Color("367739")
var reveal_at := INF
var last_tip := Vector3.INF


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if not ticket.is_empty() and not ticket.get("tickets",[]).is_empty():
		hint = ticket.tickets[0].hint


func _valid_ticket() -> bool:
	var first := spec.subject=="chaos"
	if ticket.get("origin","")!=spec.subject+"+"+spec.payload or ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("form","")!=spec.form:
		return false
	var options := Cards.pool(home.table(),spec.form,first,bool(ticket.stock),bool(ticket.slots),bool(ticket.ally),bool(ticket.arm))
	if ticket.tickets.is_empty() or ticket.tickets.size()>options.size() or (ticket.tickets.size()!=1 and (not first or spec.form!="nova")):
		return false
	var blood := false
	var people := {}
	for card: Dictionary in ticket.tickets:
		if card.id not in options or Cards.order(card.id,first)!=card.order or (first and card.hint not in options) or (not first and card.hint!="chaos"):
			return false
		if card.has("patient"):
			if not first or spec.form!="nova" or people.has(card.patient):
				return false
			people[card.patient] = true
		elif ticket.tickets.size()>1:
			return false
		if card.order=="blood+life":
			blood = true
		options.erase(card.id)
	return ticket.blood==blood and (not blood or ev.blood_debt>0.0)


func release_look() -> Dictionary:
	_seed()
	var tint := Petals if spec.subject=="life" or hint.is_empty() else Die.color(hint)
	return {"chunks":[STEM,Petals,tint],"light":tint,"sparks":[tint,Petals],"n":11}


func _event(rolled: SpellSpec,index: int,_total: int) -> CastEvent:
	var draw := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw.set_meta(key,ev.get_meta(key))
	draw.spec = rolled
	var card: Dictionary = ticket.tickets[index]
	if card.has("patient"):
		draw.set_meta(&"ord_bloom_patient",card.patient)
	return draw


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.power /= float(ticket.tickets.size())
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func start() -> void:
	_seed()
	if not _valid_ticket():
		note("invalid_ticket")
		retire()
		return
	super()
	if not retired and not caster_first:
		_sense_bud()


func _flight_buds() -> Array:
	var out := []
	if not is_instance_valid(court) or not is_instance_valid(court.solid):
		return out
	for p: SolidPieces.Piece in court.solid.of_cast(cast_id):
		if p.in_flight() and p.caster==source and not p.has_meta(&"catcher_hold"):
			out.append(p)
	return out


func _reveal(a: Vector3) -> void:
	last_tip = a
	if not is_finite(reveal_at):
		reveal_at = age
		note("bloom",ticket.tickets[0].id)
		note("bloom_at",a)
		cue("root_creep",a)


func _sense_bud() -> void:
	var flights := _flight_buds()
	var span := Tuning.f("combo.chaos.bloom_tell_s")
	if flights.is_empty():
		if not is_finite(reveal_at):
			var a := ev.tip if spec.form in ["beam","imbue","nova"] else ev.lock_point
			_reveal(a if a.is_finite() else ev.tip)
		return
	for p: SolidPieces.Piece in flights:
		last_tip = p.pos
		if is_finite(reveal_at):
			continue
		var future := p.pos+p.vel*span
		if ev.lock_point.distance_to(p.pos)<=p.vel.length()*span+p.radius or not sees(p.pos,future):
			_reveal(p.pos)
			continue
		for f: Fighter in others():
			if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
				continue
			var at := f.torso.global_position
			var close := Geometry3D.get_closest_point_to_segment(at,p.pos,future)
			if at.distance_to(close)<p.radius+float(cfg.focus_m):
				_reveal(p.pos)
				break


func step(dt: float) -> void:
	super(dt)
	if not retired and not caster_first:
		_sense_bud()


func _burn(at: Vector3,r: float) -> void:
	if retired:
		return
	var any_burnt := false
	for child: Node in _live_plays():
		if not _hit_roll(child,at,r):
			continue
		# A body transferred into a Catcher no longer belongs to us.
		if "thrown" in child and not child.thrown.is_empty() and child.thrown.all(func(p):return p.caster!=source or p.has_meta(&"catcher_hold")):
			continue
		any_burnt = true
		cleared[child.get_instance_id()] = true
		_erase_shot(child)
		child.retire()
	if any_burnt:
		note("scorched",at)
		cue("root_snap",at)
		if _live_plays().is_empty():
			retire()


func flame(at: Vector3,r: float) -> void:
	_burn(at,r)
	if not retired:
		super(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="fire":
		flame(at,r)
	elif not retired:
		super(school,at,r,energy,from)


func _flower(out: Array,a: Vector3,tint: Color,open: float,border: bool,phase: float) -> void:
	var side := flat_aim().cross(UP)
	var t := 0.0 if quiet else age
	var center := a+UP*0.117
	var bend := sin(t*5.37+phase)*0.051
	Etch.line(out,center-UP*0.33-side*bend,center,0.076,STEM,0.88)
	for i in 7:
		var angle := TAU*i/7.0+phase
		var d := side*cos(angle)+UP*sin(angle)
		var mid := center+d*(0.079+open*0.071)
		var tip := center+d*(0.123+open*0.196)+UP*(1.0-open)*0.084
		var bloom_ink := STEM.lerp(tint,open)
		Etch.line(out,center,mid,0.095,Petals,0.91)
		Etch.line(out,mid,tip,0.092,bloom_ink,1.27)
		if border:
			out.append(VoxelShape.cube(tip+d*0.051,0.069,Petals,1.49))
	out.append(VoxelShape.cube(center,0.132,GOLD,1.27))


func _marks(out: Array) -> void:
	if spec.form=="beam" and is_instance_valid(actor) and "jet" in actor and actor.jet is Dictionary and not actor.jet.is_empty() and actor.held>=0.0:
		var filament: Dictionary = actor.jet
		var ray_start: Vector3 = filament.from
		var ray_end: Vector3 = filament.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.072),1,288)
		var ray_scroll := 0.0 if quiet else age*3.34
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.092+(0.017 if ray_lit else 0.0),Color("fffaf0") if ray_lit else Petals,1.37 if ray_lit else 0.96))
	if retired or ticket.is_empty():
		return
	var open := clampf((age-reveal_at)/0.043,0.0,1.0) if is_finite(reveal_at) else 0.0
	var flights := _flight_buds()
	var tint := Die.color(ticket.tickets[0].id)
	if not flights.is_empty():
		for p: SolidPieces.Piece in flights:
			_flower(out,p.pos,tint,open,ticket.ally,0.36)
	elif last_tip.is_finite() and age-reveal_at<float(cfg.mark_s):
		_flower(out,last_tip,tint,open,ticket.ally,0.36)
