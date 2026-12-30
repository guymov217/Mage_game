extends "res://scripts/duel/pairs/grave_deck.gd"
## The inner actor owns its own marker, delay and counters. Until
## reveal the player can read where and when, but not the payload.
const Cards := preload("res://scripts/duel/pairs/drop_lots.gd")
const Plum := Color("b486ff")
var shown := false


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if ticket.get("tickets",[]).size()==1:
		hint = ticket.tickets[0].hint


func _valid_ticket() -> bool:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(ev.caster) or ev.caster.f!=source or ev.slot!=source.slot:
		return false
	var first := spec.subject=="chaos"
	if ticket.get("origin","")!=spec.subject+"+"+spec.payload or ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("form","")!=spec.form or ticket.get("tickets",[]).size()!=1:
		return false
	var list := Cards.pool(home.table(),spec.form,first,bool(ticket.stock),bool(ticket.slots),bool(ticket.arm))
	var card: Dictionary = ticket.tickets[0]
	if card.id not in list or card.order!=Cards.order(card.id,first) or (first and card.hint not in list) or (not first and card.hint!="chaos"):
		return false
	if bool(ticket.blood)!=(card.order=="gravity+blood"):
		return false
	if ticket.blood:
		var price := float(Grammar.extras(spec).get("blood_price",0.0))
		if price<=0.0 or ev.blood_debt+0.0001<price or ev.wound_bleed+0.0001<price*Tuning.f("blood.debt_bleed_per_mana") or ev.has_meta(&"paid_from_bowl"):
			return false
	return true


func release_look() -> Dictionary:
	_seed()
	var tint := Plum if hint.is_empty() or hint=="chaos" else Die.color(hint)
	return {"chunks":[Plum,PINK,tint],"sparks":[GOLD,tint],"light":tint,"n":12}


func _event(rolled: SpellSpec,_index: int,_total: int) -> CastEvent:
	var draw := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw.set(field.name,ev.get(field.name))
	for tag: StringName in ev.get_meta_list():
		draw.set_meta(tag,ev.get_meta(tag))
	draw.spec = rolled
	return draw


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func start() -> void:
	_seed()
	if not _valid_ticket():
		note("invalid_ticket")
		retire()
		return
	super()
	_rim()


func _hit_roll(c: Node,at: Vector3,r: float) -> bool:
	# Freefall stores its actual marker in wells, outside the ordinary
	# fields, marks and gates consumed by the inherited rewind test.
	if not caster_first and is_instance_valid(c) and not c.retired and c.spec.subject=="gravity" and c.spec.payload=="space":
		for q: Dictionary in c.wells:
			if c.age<float(q.end) and q.at.distance_to(at)<=r+float(q.r):
				return true
	return super(c,at,r)


func warnings() -> Array:
	var out := []
	for c: Node in _live_plays():
		for field: String in ["marks","wells","gates"]:
			if not (field in c) or not c.get(field) is Array:
				continue
			for mark: Variant in c.get(field):
				if not mark is Dictionary or not mark.get("at") is Vector3 or not mark.has("due") or mark.get("open",false) or mark.get("lifted",false):
					continue
				var left := float(mark.due)-float(c.age)
				if left<=0.0 or left>Tuning.f("combo.gravity_drop_delay_s")+0.002:
					continue
				var born := float(mark.get("born",float(mark.due)-Tuning.f("combo.gravity_drop_delay_s")))
				var span := maxf(0.01,float(mark.due)-born)
				out.append({"at":mark.at,"r":float(mark.get("r",1.0)),"left":left,"spent":span-left,"u":clampf(1.0-left/span,0.0,1.0)})
	return out


func _rim() -> void:
	if retired or not is_instance_valid(actor) or ticket.is_empty():
		return
	var points := warnings()
	for q: Dictionary in points:
		if not shown and q.spent>=Tuning.f("combo.chaos.gravity_reveal_s"):
			shown = true
			note("true_colour",ticket.tickets[0].id)
			note("warning_left",q.left)
			cue("palm_runes_seal",q.at)
	if "vox" in actor and is_instance_valid(actor.vox):
		actor.vox.visible = points.is_empty() or shown


func step(dt: float) -> void:
	super(dt)
	if not caster_first:
		_rim()


func obscures(a: Vector3,b: Vector3) -> bool:
	for c: Node in _live_plays():
		if c.obscures(a,b):
			return true
	return false


func paint(out: Array) -> void:
	if spec.form=="beam" and spec.subject=="gravity" and not shown and not warnings().is_empty() and is_instance_valid(actor) and "jet" in actor and actor.jet is Dictionary and not actor.jet.is_empty() and actor.held>=0.0:
		var filament: Dictionary = actor.jet
		var ray_start: Vector3 = filament.from
		var ray_end: Vector3 = filament.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.072),1,288)
		var ray_scroll := 0.0 if quiet else age*3.34
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.092+(0.017 if ray_lit else 0.0),Color("fffaf0") if ray_lit else Plum,1.37 if ray_lit else 0.96))
	for c: Node in _live_plays():
		if (shown or warnings().is_empty()) and c.has_method("paint"):
			c.paint(out)
	_marks(out)


func _marks(out: Array) -> void:
	if retired or ticket.is_empty():
		return
	for q: Dictionary in warnings():
		var clear: bool = q.spent>=Tuning.f("combo.chaos.gravity_reveal_s")
		var tint := Die.color(ticket.tickets[0].id) if clear else (Plum if quiet else Color.from_hsv(fposmod(q.spent*2.2,1.0),0.58,1.0))
		var at: Vector3 = q.at+UP*0.047
		for i in 18:
			var d := Vector3.RIGHT.rotated(UP,TAU*i/18.0)
			var point: Vector3 = at+d*float(q.r)
			var side := d.cross(UP)
			Etch.line(out,point,point-d*(0.28+0.31*float(q.u))+side*0.09,0.074,tint,0.89)
			if clear:
				Etch.line(out,point,point-d*0.23-side*0.11,0.071,tint,1.09)
		for i in 5:
			var y := 3.76-3.36*float(q.u)*float(q.u)
			var d := Vector3.RIGHT.rotated(UP,TAU*i/5.0)
			var tip := at+d*0.23+UP*y
			Etch.line(out,tip,tip+UP*0.34+d*0.21,0.083,tint,0.93)
			out.append(VoxelShape.cube(tip,0.121,Plum if not clear else GOLD,0.95))
