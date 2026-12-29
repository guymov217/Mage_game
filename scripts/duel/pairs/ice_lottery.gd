extends "res://scripts/duel/pairs/grave_deck.gd"
## A single native ordered reaction owns matter, recoil and contact.
## The paid parent retains the Ward ledger, room ownership and cap.
const Frost := preload("res://scripts/duel/pairs/frost_lots.gd")
const RIME := Color("c6faff")
const CYAN := Color("44caec")
var true_colour := ""


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Frost.TICKET,{})
	if ticket.is_empty():
		ticket = Frost.deal(home,spec,cast_id)
	if not ticket.is_empty():
		hint = ticket.tickets[0].hint
		true_colour = ticket.tickets[0].id


func release_look() -> Dictionary:
	_seed()
	var color := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[CYAN,PINK,RIME],"sparks":[PINK,color],"light":color,"n":13}


func _setup() -> void:
	# A slow Bolt may already be drawing frost during windup.
	if not lasting:
		super()
	if true_colour=="ice":
		boost = maxf(boost,Tuning.f("combo.double_power"))


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "ice"
	s.payload = "ice" if caster_first else id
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
	if card.id not in Frost.pool(home.table(),spec.form,caster_first):
		return
	super(card,index,total)


func _live_ice() -> Array:
	var pieces := []
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			pieces.append(p)
	return pieces
