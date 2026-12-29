extends "res://scripts/duel/pairs/grave_deck.gd"
## The visible draw is the native Time actor. No second roll, replay,
## control window, bonus projectile or independent damage ledger.
const Fixed := preload("res://scripts/duel/pairs/fate_lots.gd")


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Fixed.TICKET,{})
	if ticket.is_empty():
		ticket = Fixed.draw(Fixed.choices(home.table()),cast_id,home.room.seed_of())
	if not ticket.is_empty():
		hint = ticket.tickets[0].id


func release_look() -> Dictionary:
	_seed()
	var tint := Die.color(hint) if not hint.is_empty() else GOLD
	return {"chunks":[GOLD,PINK,tint],"sparks":[tint,GOLD],"light":tint,"n":11}


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = "time"
	s.payload = id
	s.combo = Grammar.reaction_name(s.subject,id)
	s.color = Die.color(s.subject)
	s.power = minf(spec.power*boost,2.25)
	s.name = Grammar.name_from_parts(Grammar.name_parts(s.subject,id,s.form,false,"",s.size_class))
	return s


func start() -> void:
	super()
	if retired or not is_instance_valid(actor):
		return
	note("fixed",hint)
	note("reveal",actor.spec.name)
	spec.name = "Fate · "+actor.spec.name
	cue("prism_ray",ev.tip)


func felt(school: String,at: Vector3,r: float,energy: float,from_at: Vector3) -> void:
	# Time counters an ordinary chaos roll. Fate is already locked and
	# is itself a Time body. Chaos pops only an actual clock it reaches.
	_forward(&"felt",[school,at,r,energy,from_at])


func _dial(out: Array,at: Vector3,r: float,tint: Color) -> void:
	var right := flat_aim().cross(UP)
	var t := 0.0 if quiet else minf(1.0,age/float(cfg.settle_s))
	for i in 12:
		var a := float(i)*TAU/12.0
		var d := right*cos(a)+UP*sin(a)
		var depth := r*(0.66 if i%3==0 else 0.85)
		Etch.line(out,at+d*depth,at+d*r,0.045,GOLD if i%3 else tint)
	for side: float in [-1.0,1.0]:
		var tip := at+UP*r*0.55*side
		Etch.line(out,tip-right*r*0.37,tip+right*r*0.37,0.039,tint)
		for s: float in [-1.0,1.0]:
			Etch.line(out,tip+right*s*r*0.37,at,0.037,tint)
	out.append(VoxelShape.cube(at,r*0.38,PINK.lerp(tint,t),1.51))


func _marks(out: Array) -> void:
	if hint.is_empty():
		return
	var tint := Die.color(hint)
	if age<float(cfg.mark_s):
		var u := smoothstep(0.0,float(cfg.mark_s),age)
		_dial(out,ev.tip+ev.aim_dir*(0.24+u*0.79),0.38*(1.0-u*0.42),tint)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			_dial(out,p.pos,0.28,tint)
	if not trap.is_empty():
		_dial(out,trap.at+UP*0.43,0.37,tint)
	if coat>0.0 and is_instance_valid(casting_arm()):
		_dial(out,casting_arm().global_position+UP*0.29,0.24,tint)
