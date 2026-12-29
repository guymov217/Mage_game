extends "res://scripts/duel/pairs/grave_deck.gd"
## The actual school writes its own damage and gameplay. This paid owner
## handles the sealed ticket, the legibility of the roll and the wet trace.
const Tide := preload("res://scripts/duel/pairs/tide_lots.gd")
const Flood := preload("res://scripts/duel/pairs/rolled_flood.gd")
const BLUE := Color("3482ea")
const GLINT := Color("b6f3ff")
var truth := ""
var sample_at := 0.0
var fixed := false
var patches := []


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Tide.TICKET,{})
	if ticket.is_empty():
		ticket = Tide.deal(home,spec,cast_id)
	if ticket.is_empty() or ticket.origin!=spec.subject+"+"+spec.payload or ticket.form!=spec.form or ticket.tickets.size()!=1:
		ticket = {}
		return
	truth = ticket.tickets[0].id
	hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var hue := PINK if hint.is_empty() else Die.color(hint)
	return {"chunks":[BLUE,PINK,hue],"sparks":[GLINT,hue],"light":hue,"n":10}


func _setup() -> void:
	super()
	if truth=="water":
		boost = maxf(boost,Tuning.f("combo.double_power"))


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "water"
	s.payload = "water" if caster_first else id
	s.combo = Grammar.reaction_name(s.subject,s.payload)
	s.color = Die.color(s.subject)
	s.power = minf(2.25,spec.power*boost)
	s.name = Grammar.name_from_parts(Grammar.name_parts(s.subject,s.payload,s.form,false,"",s.size_class))
	return s


func _play(card: Dictionary,index: int,total: int) -> void:
	if total!=1 or card.id not in Tide.choices(home.table(),spec.form,caster_first) or card.order!=Tide.key(card.id,caster_first):
		return
	if card.id!="water":
		super(card,index,total)
		return
	# The ordinary Water double is handled outside the pair registry.
	# Keep this draw local to the same cast and trial as all other cards.
	var child := Flood.new()
	var rolled := _actual("water")
	child.home = home
	child.source = source
	child.spec = rolled
	child.ev = ev
	child.court = court
	child.duel = duel
	child.cfg = Tuning.value("lab.rolled_flood").duplicate(true)
	child.budget = budget
	child.share = Plan.recipe(rolled,home.room.limits()).effects
	child.trial_id = trial_id
	child.cast_id = cast_id
	child.rng = VfxSeed.rng(cast_id,"wet.flood",home.room.seed_of())
	child.struck = struck
	child.blocked = blocked
	child.told = told
	child.set_meta(&"rolled_receipt",spec.subject+"+"+spec.payload)
	child.body_affected.connect(_landed)
	child.tree_exiting.connect(_finished)
	actor = child
	plays.append(child)
	roll_ids.append(card.order)
	add_child(child)
	child.start()


func start() -> void:
	super()
	if retired or not is_instance_valid(actor):
		return
	note("outcome",truth)
	if not caster_first:
		spec.name = "Chaos · "+actor.spec.name
	elif spec.form=="nova":
		if truth=="water" and actor.has_method(&"_pool"):
			actor._pool(feet_point())
		_trail(feet_point(),false)
	scan()


func _landed(f: Fighter) -> void:
	if retired or not is_instance_valid(f) or f==source or not is_instance_valid(f.torso):
		return
	if (f is Creature and int(f.memory.get("summoner",-1))==source.slot) or (not f is Creature and friend(f)):
		return
	super(f)
	# MassFront signals the contact before the Torrent rider runs.
	# Establish the large native patch before attaching its tint.
	if truth=="water" and is_instance_valid(actor) and actor.has_method(&"_pool"):
		actor._pool(f.torso.global_position)
	_trail(f.torso.global_position,not caster_first)
	if caster_first and is_instance_valid(actor):
		spec.name = "Chaos · "+actor.spec.name
	scan()


func _trail(at: Vector3,tint: bool) -> void:
	if not at.is_finite() or patches.size()>=3 or truth.is_empty():
		return
	var ground_at := ground(at)
	if not ground_at.is_finite() or not sees(at+UP*0.13,ground_at+UP*0.093):
		return
	for old: Dictionary in patches:
		if old.at.distance_to(ground_at)<0.9:
			return
	var patch: Dictionary = told.get("flood",{})
	if not patch.is_empty() and patches.has(patch):
		return
	if patch.is_empty() or not patch.has("zone") or not home.water_floor.pools.has(patch):
		patch = home.water_floor.lay(ground_at,float(cfg.pool_m),float(cfg.patch_s))
	if patch.is_empty():
		return
	if tint:
		patch["ord_tint"] = Die.color(truth)
		note("puddle",patch)
	patches.append(patch)


func step(dt: float) -> void:
	super(dt)
	if retired or age<sample_at:
		return
	sample_at = age+float(cfg.read_s)
	patches = patches.filter(func(q):return q.has("zone") and home.water_floor.pools.has(q))
	scan()


func scan() -> void: pass


func _jet(out: Array,a: Vector3,d: Vector3,hue: Color) -> void:
	var t := 0.0 if quiet else age
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	for j in 15:
		var u := j/15.0
		var s := side.rotated(d,TAU*u+t*3.76)
		var tip := a-d*(u*0.97)+s*(0.066+u*0.078)
		out.append(VoxelShape.cube(tip,0.089*(1.0-u*0.43),BLUE if j%3 else GLINT,0.86))
		out.append(VoxelShape.cube(a-d*(u*0.97),0.075,hue if fixed or j%3 else PINK,1.16))
