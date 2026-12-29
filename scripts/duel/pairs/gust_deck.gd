extends "res://scripts/duel/pairs/grave_deck.gd"
## The actual school writes its own damage and gameplay. This paid owner
## handles the sealed ticket, the legibility of the roll and the gust.
const Gust := preload("res://scripts/duel/pairs/gust_lots.gd")
const Cyclone := preload("res://scripts/duel/pairs/rolled_cyclone.gd")
const MINT := Color("9be6d6")
const GLINT := Color("b6f3ff")
var truth := ""
var fixed := false



func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Gust.TICKET,{})
	if ticket.is_empty():
		ticket = Gust.deal(home,spec,source,ev.lock_point,cast_id,false)
	if ticket.is_empty() or ticket.origin!=spec.subject+"+"+spec.payload or ticket.form!=spec.form or ticket.tickets.is_empty():
		ticket = {}
		return
	truth = ticket.tickets[0].id
	hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var hue := PINK if hint.is_empty() else Die.color(hint)
	return {"chunks":[MINT,PINK,hue],"sparks":[GLINT,hue],"light":hue,"n":10}


func _setup() -> void:
	if not lasting:
		super()
	if truth=="air" and ticket.tickets.size()==1:
		boost = maxf(boost,Tuning.f("combo.double_power"))


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "air"
	s.payload = "air" if caster_first else id
	s.combo = Grammar.reaction_name(s.subject,s.payload)
	s.color = Die.color(s.subject)
	s.power = minf(2.25,spec.power*boost)
	s.name = Grammar.name_from_parts(Grammar.name_parts(s.subject,s.payload,s.form,false,"",s.size_class))
	return s


func _event(rolled: SpellSpec,index: int,total: int) -> CastEvent:
	var card: Dictionary = ticket.tickets[index]
	if not card.has("who"):
		return super(rolled,index,total)
	# Copy even the single-target case. Never mark the public cast event.
	var draw := super(rolled,index,maxi(2,total))
	draw.set_meta(&"single_gust",card.who)
	return draw


func _play(card: Dictionary,index: int,total: int) -> void:
	if card.id not in Gust.choices(home.table(),spec.form,caster_first) or card.order!=Gust.key(card.id,caster_first):
		return
	if card.id!="air":
		super(card,index,total)
		return
	# The ordinary Air double is handled outside the pair registry.
	# Keep this draw local to the same cast and trial as all other cards.
	var child := Cyclone.new()
	var rolled := _actual("air")
	child.home = home
	child.source = source
	child.spec = rolled
	child.ev = _event(rolled,index,total)
	child.court = court
	child.duel = duel
	child.cfg = Tuning.value("lab.rolled_cyclone").duplicate(true)
	child.budget = budget/total
	child.share = Plan.recipe(rolled,home.room.limits()).effects
	child.trial_id = trial_id
	child.cast_id = cast_id
	child.rng = VfxSeed.rng(cast_id,"gust.spin",home.room.seed_of())
	child.struck = struck
	child.blocked = blocked
	child.set_meta(&"rolled_receipt",spec.subject+"+"+spec.payload)
	child.body_affected.connect(_landed)
	child.set_meta(&"grave_index",index)
	if plays.is_empty():
		actor = child
		child.told = told
		child.tree_exiting.connect(_finished)
	plays.append(child)
	roll_ids.append(card.order)
	add_child(child)
	child.start()


func start() -> void:
	super()
	if retired or not is_instance_valid(actor):
		return
	note("carried",truth)
	if not caster_first:
		spec.name = "Chaos · "+actor.spec.name


func _landed(f: Fighter) -> void:
	if retired or not is_instance_valid(f) or f==source or not is_instance_valid(f.torso):
		return
	if (f is Creature and int(f.memory.get("summoner",-1))==source.slot) or (not f is Creature and friend(f)):
		return
	super(f)
	if caster_first and is_instance_valid(actor):
		spec.name = "Chaos · "+actor.spec.name
