extends "res://scripts/duel/pairs/grave_deck.gd"
## The price is decided on the pen. The colour is decided for the
## viewer only at a live attachment, never by an unconfirmed hit.
const Cards := preload("res://scripts/duel/pairs/iron_lottery.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const STEEL := Color("9fb3c8")
const Socket := preload("res://scripts/duel/pairs/ferrous_load.gd")
var shown := false
var changes: Dictionary:
	get:
		return actor.changes if is_instance_valid(actor) and actor.has_method(&"live_rod") else {}


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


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
	var tint := Die.color(hint) if not hint.is_empty() else STEEL
	return {"chunks":[STEEL,tint],"sparks":[tint,STEEL],"light":tint,"n":12}


func note(event: String,value: Variant = true) -> void:
	if spec.subject=="metal" and not shown and event in ["rolled","orders"]:
		return
	super(event,value)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	_seed()
	if not Cards.valid(self,ticket):
		note("lost_stock")
		retire()
		return
	super()
	_anchor_shots()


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
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _foreign(p: SolidPieces.Piece) -> bool:
	if p==null or not p.in_flight():
		return false
	return p.has_meta(&"catcher_hold") or p.has_meta(&"catcher_return") or p.caster!=source or p.cast!=cast_id


func _detach_foreign() -> void:
	# A mitt takes control before it rewrites the owner id. Forget the
	# old references before native steering, counters and retirement.
	for c: Node in _live_plays():
		if "thrown" in c:
			for p: SolidPieces.Piece in c.thrown.duplicate():
				if _foreign(p):
					c.thrown.erase(p)
		if "shots" in c:
			for row: Variant in c.shots.duplicate():
				if row is Dictionary and row.get("p") is SolidPieces.Piece and _foreign(row.p):
					c.shots.erase(row)


func retire() -> void:
	_detach_foreign()
	super()


func _slugs() -> Array:
	_detach_foreign()
	var list := []
	for c: Node in _live_plays():
		if "thrown" in c:
			list.append_array(c.thrown)
		if "shots" in c:
			for row: Variant in c.shots:
				if row is Dictionary and row.has("p") and row.p is SolidPieces.Piece:
					list.append(row.p)
	return list


func _contact(p: SolidPieces.Piece,hit: Dictionary,original: Callable) -> void:
	if retired or not original.is_valid() or p.caster!=source or p.cast!=cast_id or p.has_meta(&"catcher_hold"):
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f) and not Garden.opponent(self,f):
		return
	original.call(p,hit)


func _plain(t: float,_speed: float) -> Array:
	var out := []
	for i in 5:
		var d := UP.rotated(Vector3.FORWARD,TAU*i/5.0+(0.0 if quiet else t*5.4))
		out.append(VoxelShape.cube(d*0.082,0.106,STEEL,0.73))
		out.append(VoxelShape.cube(d*0.071+Vector3.BACK*0.132,0.077,Etch.BLUE,0.59))
	out.append(VoxelShape.cube(Vector3.FORWARD*0.084,0.139,Etch.WHITE,1.09))
	return out


func _anchor_shots() -> void:
	for p: SolidPieces.Piece in _slugs():
		if not p.in_flight() or p.cast!=cast_id or p.caster!=source or p.has_meta(&"scrap_owned") or not p.on_contact.is_valid():
			continue
		p.set_meta(&"scrap_owned",get_instance_id())
		p.on_contact = _contact.bind(p.on_contact)
	if not caster_first and is_instance_valid(actor) and DisplayServer.get_name()!="headless":
		for child: Node in actor.get_children():
			if child is Carrier:
				child.paint = _plain
				child.glow = STEEL


func _held() -> Array:
	var out := []
	if not is_instance_valid(actor) or actor.retired or actor.cast_id!=cast_id or actor.source!=source or actor not in plays:
		return out
	if "changes" in actor:
		for q: Dictionary in actor.changes.values():
			if is_instance_valid(q.f) and Garden.opponent(self,q.f) and is_instance_valid(q.p) and not q.p.severed and not q.p.missing and q.at.is_finite():
				var pin: SolidPieces.Piece = q.get("piece")
				if pin!=null:
					if Socket.ours(actor,q.f,q.p,pin) and not pin.ward_hit and not pin.has_meta(&"catcher_hold"):
						var hole: Vector3 = pin.local*(Vector3.FORWARD*(pin.size_m*0.5-pin.depth))
						out.append(q.p.to_global(hole))
				elif q.get("cell")!=null and q.cell.holds():
					out.append(q.cell.at())
				elif not q.get("ad",{}).is_empty() and actor.has_method(&"_worn") and actor._worn(q.p,q.ad):
					out.append(q.at)
	if "slugs" in actor:
		for q: Dictionary in actor.slugs:
			if q.has("link"):
				if q.link.holds() and Garden.opponent(self,q.link.f):
					out.append(q.link.at())
			elif not q.fell and Socket.live(q.f,q.part) and Garden.opponent(self,q.f):
				out.append(q.part.to_global(q.local))
	if actor.has_method(&"_clamp") and "lock" in actor and actor.lock!=null:
		for q: Dictionary in actor.lock.active:
			if q.on.holds() and Garden.opponent(self,q.f):
				out.append(q.on.at())
	if "rebels" in actor:
		for q: Dictionary in actor.rebels.values():
			if is_instance_valid(q.body):
				out.append(q.body.global_position)
	if "waves" in actor and actor.has_method(&"deafens"):
		for q: Dictionary in actor.waves:
			if is_instance_valid(q.piece):
				out.append(q.piece.global_position)
	return out


func live_rod(q: Dictionary,at: Vector3,seat: int) -> bool:
	return not retired and is_instance_valid(actor) and actor.has_method(&"live_rod") and actor.live_rod(q,at,seat)


func discharge(q: Dictionary,at: Vector3) -> void:
	if not retired and is_instance_valid(actor) and actor.has_method(&"live_rod"):
		actor.discharge(q,at)


func _near_iron(a: Vector3,b: Vector3,r: float) -> bool:
	return a.distance_to(b)<=r+0.25 and sees(a,b)


func spark(at: Vector3,r: float) -> void:
	if retired or not is_instance_valid(actor) or caster_first:
		return
	for p: SolidPieces.Piece in _slugs():
		if p.state==SolidPieces.FLY and not p.ward_hit and p.cast==cast_id and p.caster==source and not p.has_meta(&"lightning_bent") and _near_iron(at,p.pos,r):
			p.vel = p.vel.rotated(UP,1.17)*0.65
			p.set_meta(&"lightning_bent",true)
			note("bent",p.id)
	var near := false
	for a: Vector3 in _held():
		if _near_iron(at,a,r):
			near = true
			break
	if not near:
		return
	if "slugs" in actor:
		for q: Dictionary in actor.slugs.duplicate():
			if q.has("link") and q.link.holds() and _near_iron(at,q.link.at(),r):
				actor.shed(q,"knocked_free")
			elif q.has("local") and not q.fell and is_instance_valid(q.part) and _near_iron(at,q.part.to_global(q.local),r):
				actor._drop(q,"knocked_free")
	elif actor.has_method(&"_clamp") and "lock" in actor:
		for q: Dictionary in actor.lock.active.duplicate():
			if q.on.holds() and _near_iron(at,q.on.at(),r):
				actor.lock._off(q,"knocked_free")
	else:
		actor.spark(at,r)
		if actor.has_method(&"deafens"):
			for wave: Dictionary in actor.waves.duplicate():
				if is_instance_valid(wave.piece) and _near_iron(at,wave.piece.global_position,r):
					actor.waves.erase(wave)
					if is_instance_valid(wave.f):
						actor.ears.erase(wave.f.get_instance_id())
			actor.gust(at,r)
	note("dealt_back",at)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired or energy<=0.0:
		return
	_detach_foreign()
	if not caster_first and school=="lightning":
		spark(at,r)
		return
	if not caster_first and school=="time":
		for a: Vector3 in _held():
			if _near_iron(at,a,r):
				note("fixed",a)
				return
		for p: SolidPieces.Piece in _slugs():
			if p.state==SolidPieces.FLY and not p.ward_hit and p.caster==source and _near_iron(at,p.pos,r):
				note("fixed",p.pos)
				return
		return
	super(school,at,r,energy,from_)


func step(dt: float) -> void:
	_detach_foreign()
	super(dt)
	if retired:
		return
	_anchor_shots()
	if not caster_first and not shown:
		var sites := _held()
		if not sites.is_empty():
			shown = true
			note("rolled",settled)
			note("orders",roll_ids.duplicate())
			note("revealed",sites[0])
			cue("brand_clang",sites[0])


func _marks(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,2,Color("d06632"),Color("ffed97"))
	if not shown or ticket.is_empty():
		return
	var tint := Die.color(ticket.tickets[0].id)
	var t := 0.0 if quiet else age
	for a: Vector3 in _held():
		for i in 5:
			var d := UP.rotated(flat_aim(),i*TAU/5+t*3.0)
			Etch.line(out,a+d*0.117,a+d*0.231,0.063,tint,1.31)
			out.append(VoxelShape.cube(a+d*0.293,0.058,STEEL,0.68))
