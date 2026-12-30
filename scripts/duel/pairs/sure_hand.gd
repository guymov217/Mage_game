extends "res://scripts/duel/pairs/grave_deck.gd"
## Bind one native contact to the drawn force. The original caster owns
## the price, authority, target checks and trial. There is no bonus hit.
const Cards := preload("res://scripts/duel/pairs/force_lots.gd")
const PEARL := Color("fffdf2")


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if not ticket.is_empty() and not ticket.get("tickets",[]).is_empty():
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var tint := PINK if hint.is_empty() else Die.color(hint)
	return {"chunks":[PEARL,PEARL,tint],"sparks":[PEARL,tint],"light":PEARL,"n":13}


func _valid_ticket() -> bool:
	var first := spec.subject=="chaos"
	if ticket.get("origin","")!=spec.subject+"+"+spec.payload or ticket.get("form","")!=spec.form:
		return false
	var n := 3 if first and spec.form=="burst" else 1
	if ticket.get("tickets",[]).size()!=n:
		return false
	var options := Cards.pool(home.table(),spec.form,first,bool(ticket.stock),bool(ticket.slots))
	var blood := false
	for card: Dictionary in ticket.tickets:
		if card.a not in options or card.first_hint not in options or card.order!=Cards.order(card.id,first):
			return false
		if first:
			if card.b not in options or card.second_hint not in options or card.id!=Cards.winner(card.a,card.b):
				return false
		elif card.b!="" or card.id!=card.a:
			return false
		if card.order=="blood+arcane":
			blood = true
	return ticket.blood==blood and (not blood or ev.blood_debt>0.0)


func start() -> void:
	_seed()
	if not _valid_ticket():
		note("invalid_ticket")
		retire()
		return
	super()


func _event(rolled: SpellSpec,_index: int,_total: int) -> CastEvent:
	var draw := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw.set_meta(key,ev.get_meta(key))
	draw.spec = rolled
	return draw


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	if not caster_first:
		# The rate is explicitly zero. Neither the paid impulse nor the
		# native payload share gets a second range curve in flight.
		var rate := Tuning.f("combo.arcane_chaos.range_falloff")
		var distance := ev.tip.distance_to(ev.lock_point) if ev.lock_point.is_finite() else 0.0
		rolled.power *= clampf(1.0-rate*distance,0.0,1.0)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _flights(child: Node) -> Array:
	var list := []
	if "thrown" in child:
		for p: SolidPieces.Piece in child.thrown:
			if p.in_flight() and p.cast==cast_id and p.caster==source:
				list.append(p)
	return list


func _hit_roll(child: Node,at: Vector3,r: float) -> bool:
	var flying := _flights(child)
	if flying.is_empty():
		return super(child,at,r)
	for p: SolidPieces.Piece in flying:
		if p.pos.distance_to(at)<=r+p.radius:
			return true
	return false


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired or not is_instance_valid(source):
		return
	if school!="space":
		super(school,at,r,energy,from_)
		return
	# Space swallows only the material it touches. A neighbouring
	# Burst line can still hit, and an ongoing field keeps its counter.
	for child: Node in _live_plays():
		var flying := _flights(child)
		var ate := false
		for p: SolidPieces.Piece in flying:
			if p.pos.distance_to(at)<=r+p.radius:
				p.state = SolidPieces.GONE
				ate = true
		if ate:
			cue("bubble_pop",at)
			note("swallowed",at)
			if _flights(child).is_empty() and spec.form in ["bolt","burst"] and struck.is_empty():
				child.retire()
		elif flying.is_empty() and _hit_roll(child,at,r):
			child.retire()
			note("swallowed",at)
		else:
			child.felt(school,at,r,energy,from_)
	if _live_plays().is_empty():
		retire()


func _marks(out: Array) -> void:
	if ticket.is_empty() or not is_instance_valid(source):
		return
	var ink := Die.color(hint)
	var side := flat_aim().cross(UP)
	var spin := 0.0 if quiet else age*8.8
	var pulse := 0.65 if quiet else 0.65+0.26*sin(13.0*age)
	var glow := PEARL.lerp(ink,pulse)
	for child: Node in _live_plays():
		var centers := []
		for p: SolidPieces.Piece in _flights(child):
			centers.append(p.pos)
		if centers.is_empty() and age<float(cfg.mark_s):
			centers.append(ev.tip+ev.aim_dir*0.31)
		for center: Vector3 in centers:
			out.append(VoxelShape.cube(center,0.146,PEARL,1.2))
			for ring in 3:
				var z := TAU*ring/3.0
				for k in 5:
					var angle := spin+z-0.18*k
					var up := UP*sin(angle)
					var way := side*cos(angle)
					var offset := (up+way)*0.185+ev.aim_dir*0.079*cos(angle*2.0+z)
					out.append(VoxelShape.cube(center+offset,0.064-0.009*k,glow if k>0 else PEARL,1.1))
