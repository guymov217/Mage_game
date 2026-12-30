extends "res://scripts/duel/pairs/grave_deck.gd"
## The quote, room and ledger belong to the paid hand. Only the
## physical exit can emit the ordered projectile. The reverse draws
## one existing Space actor and changes its warned approach instead.
const Cards := preload("res://scripts/duel/pairs/mouth_lots.gd")
const Outlet := preload("res://scripts/duel/pairs/projectile_outlet.gd")
const Mouth := preload("res://scripts/duel/pairs/portal_mouth.gd")
var outlet: Outlet
var departure := {}
var face := ""


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty():
		ticket = Cards.deal(home,spec,source,cast_id)
	if not ticket.is_empty():
		hint = ticket.tickets[0].hint
		face = ticket.tickets[0].side


func release_look() -> Dictionary:
	_seed()
	var tint := PINK if spec.subject=="chaos" or hint.is_empty() else Die.color(hint)
	return {"chunks":[PINK,Color("53f8d9"),tint],"sparks":[tint,PINK],"light":tint,"n":14}


func _valid_ticket() -> bool:
	var key := spec.subject+"+"+spec.payload
	if ticket.is_empty() or ticket.get("origin","")!=key or ticket.get("form","")!=spec.form:
		return false
	var first := spec.subject=="chaos"
	var n := 3 if first and spec.form=="burst" else 1
	if ticket.tickets.size()!=n:
		return false
	var options := Cards.pool(home.table(),spec.form,first,bool(ticket.stock),bool(ticket.slots))
	for card: Dictionary in ticket.tickets:
		if card.id not in options or card.order!=Cards.order(card.id,first) or card.side not in Tuning.value("combo.chaos.space_sides"):
			return false
		options.erase(card.id)
	return true


func _event(rolled: SpellSpec,_index: int,_total: int) -> CastEvent:
	var draw := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw.set_meta(key,ev.get_meta(key))
	draw.spec = rolled
	if not caster_first:
		draw.set_meta(&"ord_rolled_mouth",ticket.tickets[0].duplicate())
	if caster_first and not departure.is_empty():
		draw.tip = departure.exit
		draw.lock_point = departure.goal
		draw.press_point = departure.goal
		draw.aim_dir = draw.tip.direction_to(draw.lock_point)
	return draw


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	if caster_first:
		rolled.form = "bolt"
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func start() -> void:
	if spec.subject=="space":
		_seed()
		if not _valid_ticket():
			note("invalid_ticket")
			retire()
			return
		super()
		return
	_setup()
	if not _valid_ticket():
		note("invalid_ticket")
		retire()
		return
	budget = minf(float(home.room.limits().max_J),budget*boost)
	note("paid_orders",ticket.tickets.size())
	note("pool_size",ticket.count)
	var door := SpellSpec.new()
	for field: String in spec.to_dict():
		door.set(field,spec.get(field))
	door.subject = "space"
	door.payload = "chaos"
	outlet = Outlet.new()
	outlet.sender = self
	outlet.home = home
	outlet.ev = ev
	outlet.spec = door
	outlet.source = source
	outlet.court = court
	outlet.duel = duel
	outlet.cfg = cfg
	outlet.budget = budget
	outlet.share = share
	outlet.trial_id = trial_id
	outlet.cast_id = cast_id
	outlet.rng = rng
	outlet.struck = struck
	outlet.blocked = blocked
	outlet.told = told
	actor = outlet
	add_child(outlet)
	outlet.start()
	awake = true


func dispatch(q: Dictionary) -> void:
	if retired or not is_instance_valid(outlet) or outlet.retired or not _valid_ticket() or int(q.gate.passes)!=1:
		return
	departure = q
	var card: Dictionary = ticket.tickets[q.index]
	var before := plays.size()
	_play(card,q.index,ticket.tickets.size())
	departure = {}
	if plays.size()<=before:
		return
	_keep_identity()
	settled = roll_ids[0]
	note("rolled",settled)
	note("orders",roll_ids.duplicate())
	note("from_ring",q.exit)
	cue("bubble_out",q.exit)


func _landed(f: Fighter) -> void:
	if not retired and is_instance_valid(f) and struck.has(f.get_instance_id()):
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
		super(f)


func fold_mouths() -> Array:
	var mouths := []
	if is_instance_valid(outlet) and not outlet.retired:
		for q: Dictionary in outlet.marks:
			mouths.append(q.exit)
	for child: Node in _live_plays():
		for field: String in ["marks","gates","fields"]:
			if not field in child or not child.get(field) is Array:
				continue
			for q: Variant in child.get(field):
				if q is Dictionary and q.get("exit") is Vector3:
					mouths.append(q.exit)
	return mouths


func arcane(at: Vector3,r: float) -> void:
	if not retired and is_instance_valid(outlet) and not outlet.retired:
		outlet.arcane(at,r)
	super(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	if school=="time":
		for point: Vector3 in fold_mouths():
			if point.distance_to(at)<=r+0.61:
				marker = point
				end_at = age+float(cfg.fade_s)
				note("rewound",at)
				retire()
				return
	super(school,at,r,energy,from_)


func _marks(_out: Array) -> void:
	pass


func paint(out: Array) -> void:
	if is_instance_valid(outlet) and not outlet.retired:
		outlet.paint(out)
	super(out)


func over() -> bool:
	return not is_instance_valid(outlet) and super()


func retire() -> void:
	if is_instance_valid(outlet) and not outlet.retired:
		outlet.retire()
	super()
