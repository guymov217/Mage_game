extends "res://scripts/duel/pairs/grave_deck.gd"
## The clue belongs to the wounds that biased this stroke. The released
## shot still follows the hand and the native ordered actor owns impact.
const Cards := preload("res://scripts/duel/pairs/vein_lots.gd")
const RED := Color("b51337")
const ROSE := Color("ff576b")
var fore: VoxelPart
var sites := []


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
	var ink := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[RED,ROSE,ink],"sparks":[RED,ink],"light":ink,"n":13}


func _paid_hand() -> bool:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(ev.caster) or ev.caster.f!=source or ev.slot!=source.slot:
		return false
	if ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("origin","")!=spec.subject+"+"+spec.payload or ticket.get("form","")!=spec.form or ticket.get("tickets",[]).size()!=1:
		return false
	var first := spec.subject=="chaos"
	var row: Dictionary = ticket.tickets[0]
	if row.order!=Cards.order(row.id,first) or row.id not in Cards.pool(home.table(),spec.form,first,bool(ticket.stock),bool(ticket.slots)):
		return false
	var charge := float(Grammar.extras(spec).get("blood_price",0.0))
	if charge<=0.0 or ev.blood_debt+0.0001<charge or ev.wound_bleed+0.0001<charge*Tuning.f("blood.debt_bleed_per_mana") or ev.has_meta(&"paid_from_bowl"):
		return false
	fore = casting_arm()
	if not is_instance_valid(fore) or fore.fighter!=source or fore.bleed<=0.0:
		return false
	ev.sync_cut(fore)
	return ev.open_cut>0.00001


func start() -> void:
	_seed()
	if not _paid_hand():
		note("unpaid_cut")
		retire()
		return
	super()
	if retired:
		return
	for f: Fighter in others():
		if f.get_instance_id()!=ticket.marks.target or not _opposed(f):
			continue
		for p: VoxelPart in Cards.Cuts.wounds(f):
			if p.get_instance_id() in ticket.marks.parts and sees(ev.tip,p.global_position):
				sites.append(p)
	note("lit_cuts",sites.size())
	note("arm_paid",fore)


func _opposed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not home.can_hit(f) or source==f or not is_instance_valid(source) or not source.alive or friend(f):
		return false
	if f is Creature:
		var seat := int(f.memory.get("summoner",-1))
		return seat<0 or (seat!=source.slot and not SpellHits.teammate(seat,source))
	return true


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
	# The native blood cut applies its own edge multiplier, never a
	# second multiplier to the carried share.
	if not caster_first:
		rolled.power = minf(2.25,spec.power*boost/maxf(1.0,Tuning.f("blood.power")))
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _hit_roll(child: Node,at: Vector3,r: float) -> bool:
	var live := false
	if "thrown" in child:
		for p: SolidPieces.Piece in child.thrown:
			if not p.in_flight() or p.cast!=cast_id or p.caster!=source:
				continue
			live = true
			if p.pos.distance_to(at)<=r+p.radius:
				return true
	return not live and super(child,at,r)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if not retired and school=="life" and not caster_first and is_instance_valid(fore) and casting_arm()==fore:
		close_price(at,r,"sealed")
		if told.has("sealed"):
			retire()
			return
	super(school,at,r,energy,origin)


func _bright(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing and p.bleed+p.artery>0.0 and is_instance_valid(p.fighter) and _opposed(p.fighter) and p.fighter.get_instance_id()==ticket.marks.target


func _drops(out: Array,at: Vector3,ink: Color,size: float) -> void:
	for i in 3:
		var a := (0.0 if quiet else age*7.42)+i*TAU/3.0
		var b := at+Vector3.RIGHT.rotated(UP,a)*0.115+UP*0.031*cos(a*2)
		Etch.line(out,b,b+UP*0.068,0.051*size,RED,0.83)
		out.append(VoxelShape.cube(b-UP*0.034,0.072*size,ink,1.13))


func _marks(out: Array) -> void:
	if retired or ticket.is_empty() or not is_instance_valid(source):
		return
	var tint := Die.color(hint)
	if age<float(cfg.mark_s):
		var glowing := 0
		for p: VoxelPart in sites:
			if _bright(p) and sees(ev.tip,p.global_position):
				_drops(out,p.global_position,tint,1.0)
				glowing += 1
		if glowing==0 and is_instance_valid(fore) and fore.fighter==source and not fore.severed:
			_drops(out,fore.global_position,tint,0.95)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			_drops(out,p.pos,tint,0.97)
