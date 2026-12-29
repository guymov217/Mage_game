extends "res://scripts/duel/pairs/grave_deck.gd"
## A single native ordered reaction owns matter, recoil and contact.
## The paid parent retains the Ward ledger, room ownership and cap.
const Cards := preload("res://scripts/duel/pairs/grip_lots.gd")
const Hand := preload("res://scripts/duel/pairs/weight_hand.gd")
var lifting := false
var true_colour := ""


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty():
		ticket = Cards.deal(home,spec,cast_id)
	if not ticket.is_empty():
		hint = ticket.tickets[0].hint
		true_colour = ticket.tickets[0].id


func release_look() -> Dictionary:
	_seed()
	var color := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[Hand.LILAC,color,Hand.HOT],"sparks":[Hand.HOT,color],"light":color,"n":13}


func _setup() -> void:
	# A closed palm has already acquired its ticket before the launch.
	if not lasting:
		super()
	if true_colour=="telekinesis":
		boost = maxf(boost,Tuning.f("combo.double_power"))


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "telekinesis"
	s.payload = "telekinesis" if caster_first else id
	s.combo = Grammar.reaction_name(s.subject,s.payload)
	s.color = Die.color(s.subject)
	s.power = minf(2.25,spec.power*boost)
	var parts := Grammar.name_parts(s.subject,s.payload,s.form,false,"",s.size_class)
	s.name = Grammar.name_from_parts(parts)
	return s


func _landed(f: Fighter) -> void:
	if retired or not is_instance_valid(f) or not is_instance_valid(source) or f==source:
		return
	if f is Creature:
		if int(f.memory.get("summoner",-1))==source.slot:
			return
	elif friend(f):
		return
	super(f)


func _play(card: Dictionary,index: int,total: int) -> void:
	if card.id not in Cards.pool(home.table(),spec.form,caster_first):
		return
	super(card,index,total)


func start() -> void:
	if not lasting:
		_setup()
		if ticket.is_empty():
			retire()
			return
		note("painted",true_colour)
		cue("hand_close",ev.tip)
		if spec.form in ["bolt","burst"]:
			lifting = true
			return
	super()


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	if lifting and age>=float(cfg.lift_s):
		lifting = false
		start()


func over() -> bool:
	return false if lifting and not retired else super()


func _seat(i: int) -> Vector3:
	var side := flat_aim().cross(UP)
	var k := smoothstep(0.0,float(cfg.lift_s),age)
	return ev.tip+side*((i-1)*0.39 if spec.form=="burst" else 0.0)+ev.aim_dir*0.32+UP*(0.27*k-0.15)


func _on_hand(at: Vector3,r: float) -> bool:
	if not lifting:
		return false
	for i: int in (3 if spec.form=="burst" else 1):
		if _seat(i).distance_to(at)<r+0.28:
			return true
	return false


func arcane(at: Vector3,r: float) -> void:
	if _on_hand(at,r):
		lifting = false
		note("broken",at)
		retire()
		return
	super(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	if school=="time":
		if _on_hand(at,r) or (is_instance_valid(actor) and _hit_roll(actor,at,r)):
			note("time_fixed",true_colour)
		return
	super(school,at,r,energy,from_)


func _painted(out: Array,p: Vector3,ink: Color) -> void:
	var side := flat_aim().cross(UP)
	var shine := 0.0 if quiet else age
	for j in 7:
		var a := TAU*j/7.0
		var radial := side*cos(a)+UP*sin(a)
		var point := p+radial*0.107
		var tip := point+ev.aim_dir*0.081
		match true_colour:
			"fire","lightning": tip += UP*(0.087+0.041*sin(j+25.0*shine))
			"blood","alchemy": tip += Vector3.DOWN*(0.048+0.077*fposmod(shine*3.9+j*0.31,1.0))
			"ice","metal","blades": tip += radial*0.079
			"life","necromancy": tip += side*cos(j+13.0*shine)*0.069
			_: tip -= ev.aim_dir*(0.17+0.055*sin(13.0*shine))
		Etch.line(out,point,tip,0.067,ink,1.04)
		out.append(VoxelShape.cube(point,0.049,Hand.HOT if j%3==0 else ink,0.72))


func _marks(out: Array) -> void:
	if true_colour.is_empty() or not is_instance_valid(source):
		return
	var ink := Die.color(true_colour)
	if lifting or (spec.form not in ["bolt","burst"] and age<float(cfg.mark_s)):
		for i: int in (3 if spec.form=="burst" else 1):
			var p := _seat(i)
			Hand.palm(out,p+UP*0.14,flat_aim(),0.37,smoothstep(0.0,float(cfg.lift_s),age))
			_painted(out,p,ink)
			out.append(VoxelShape.cube(p,0.178,ink,0.82))
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			_painted(out,p.pos,ink)
