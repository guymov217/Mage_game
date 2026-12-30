extends "res://scripts/duel/pairs/grave_deck.gd"
## One throw, with the actual charged object as the tell. Bespoke
## stocks (ice, pools, keystones) keep their native contact preflight.
const Cards := preload("res://scripts/duel/pairs/prop_draw_lots.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Supply := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const MARKS := {
	"fire":["brazier","torch","candle"],"water":["bucket","pail","barrel"],"light":["lantern","lamp"],
	"metal":["armour","armor","iron","bronze"],"beasts":["book","paper"],"psychic":["book","paper"],
	"space":["box","chest","cupboard","crate"],"blades":["rack","sword"],"nature":["pot","planter"],
	"air":["fan","paper"],"time":["clock"],"sound":["bell","gong"],"animation":["doll"],
	"shadow":["curtain","stool"],"alchemy":["flask","bottle"],"life":["bench","wood"],"arcane":["wand","scroll"]}
var pile := false
var chosen := {}
var offered := []
var origin := Vector3.INF
var choice := ""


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
	var tint := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[GOLD,PINK,tint],"sparks":[GOLD,tint],"light":tint,"n":13}


func _possible(first: bool) -> bool:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(ev.caster) or ev.caster.f!=source or ev.slot!=source.slot:
		return false
	if ticket.get("origin","")!=spec.subject+"+"+spec.payload or ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("form","")!=spec.form or ticket.get("tickets",[]).size()!=1:
		return false
	var cards := Cards.pool(home.table(),spec.form,first,int(ticket.stock),bool(ticket.slots),false,bool(ticket.arm))
	var card: Dictionary = ticket.tickets[0]
	if card.id not in cards or card.order!=Cards.order(card.id,first) or (first and card.hint not in cards) or (not first and card.hint!="chaos"):
		return false
	if bool(ticket.blood)!=(card.order=="blood+animation"):
		return false
	if ticket.blood:
		var price := float(Grammar.extras(spec).get("blood_price",0.0))
		if price<=0.0 or ev.blood_debt+0.0001<price or ev.wound_bleed+0.0001<price*Tuning.f("blood.debt_bleed_per_mana") or ev.has_meta(&"paid_from_bowl"):
			return false
	return true


func _match_item(q: Dictionary,id: String) -> bool:
	var b: Node3D = q.body
	if b.get_meta(&"school","")==id or b.get_meta(&"affinity","")==id:
		return true
	var text := (str(q.model)+" "+str(q.kind)+" "+str(b.name)).to_lower()
	for tag: String in MARKS.get(id,[]):
		if text.contains(tag):
			return true
	return false


func _select(id: String) -> void:
	var at := source.torso.global_position
	var list := Supply.row(self,at,at,float(Tuning.value("combo.animation").prop_reach))
	for q: Dictionary in list:
		var b: Node3D = q.body
		if not is_instance_valid(b) or b.has_meta(&"through") or b.has_meta(&"through_layer") or Stock._busy_piece(b):
			continue
		if offered.size()<7:
			offered.append(q.at)
		if chosen.is_empty() and _match_item(q,id) and id not in ["gravity","telekinesis","earth","blood","ice","space"]:
			chosen = q
	if not chosen.is_empty():
		origin = chosen.at
		note("selected",chosen.body.get_instance_id())
		note("tagged",id)


func _open_hand(first: bool) -> void:
	_seed()
	if not _possible(first):
		retire()
		return
	choice = ticket.tickets[0].id
	if not first:
		_select(choice)


func start() -> void:
	_open_hand(spec.subject=="chaos")
	if retired:
		return
	super()
	if retired or not is_instance_valid(actor):
		return
	if "prop" in actor and actor.prop is Dictionary and not actor.prop.is_empty():
		origin = actor.prop.at
		note("carrier",actor.prop.get("id",told.get("selected",0)))
	elif told.has("lifted") and told.lifted is Vector3:
		origin = told.lifted
	if origin.is_finite():
		note("read_prop",choice)


func _event(rolled: SpellSpec,_index: int,_total: int) -> CastEvent:
	var draw := CastEvent.new()
	for field: Dictionary in ev.get_property_list():
		if int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
			draw.set(field.name,ev.get(field.name))
	for key: StringName in ev.get_meta_list():
		draw.set_meta(key,ev.get_meta(key))
	draw.spec = rolled
	if not caster_first and not chosen.is_empty():
		draw.set_meta(&"ord_prop_pick",chosen)
	return draw


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _marks(out: Array) -> void:
	if not retired and spec.form=="beam":
		for gleam_play: Node in _live_plays():
			if not "held" in gleam_play or float(gleam_play.get("held"))<0.0:
				continue
			for gleam_key: String in ["jet","strand","ray"]:
				if not gleam_key in gleam_play:
					continue
				var gleam_path: Variant = gleam_play.get(gleam_key)
				if not gleam_path is Dictionary or not gleam_path.get("from") is Vector3 or not gleam_path.get("to") is Vector3 or not gleam_path.get("hit",{}) is Dictionary or gleam_path.has("turn"):
					continue
				var gleam_from: Vector3 = gleam_path.from
				var gleam_to: Vector3 = gleam_path.to
				var gleam_axis := gleam_from.direction_to(gleam_to)
				var gleam_span := gleam_from.distance_to(gleam_to)
				var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
				var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
				var gleam_phase := 0.0 if quiet else age*2.81
				for facet_ix: int in gleam_steps:
					var facet_u := (facet_ix+0.5)/float(gleam_steps)
					var facet_lit := fposmod(facet_u*5.0-gleam_phase,1.0)<0.21
					var facet_p := gleam_from.lerp(gleam_to,facet_u)
					out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("fff6cf") if facet_lit else Color("e99545"),1.39 if facet_lit else 0.81))
				# A stopped ray folds back against the pane. Open air gets no impact burst.
				var gleam_hit: Dictionary = gleam_path.get("hit",{})
				if gleam_hit.get("ward",false) and gleam_span>0.24:
					for fold_side: int in [-1,1]:
						for fold_ix: int in 4:
							var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
							out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
				break
	# Gild the corners of the actual standing item, never a suggested site.
	if spec.form=="wall":
		for lucky_play: Node in _live_plays():
			if not "gate" in lucky_play:
				continue
			var lucky_gate: Variant = lucky_play.get("gate")
			if not is_instance_valid(lucky_gate) or not lucky_gate is Breakable or lucky_gate.broken:
				continue
			var lucky_high := float(lucky_play.cfg.get("wall_height_m",0.0))
			var lucky_wide := float(lucky_play.cfg.get("wall_half_m",0.0))
			if lucky_high<=0.0 or lucky_wide<=0.0:
				continue
			var lucky_axis := flat_aim().cross(UP)
			for lucky_ix: int in [-1,1]:
				var lucky_corner: Vector3 = lucky_gate.global_position+lucky_axis*lucky_ix*lucky_wide
				var lucky_tip := lucky_corner+UP*lucky_high
				Etch.line(out,lucky_corner,lucky_tip,0.124,GOLD,0.74)
				Etch.line(out,lucky_tip,lucky_tip-lucky_axis*lucky_ix*0.39+UP*0.37,0.13,PINK,1.17)
				out.append(VoxelShape.cube(lucky_tip+UP*0.089,0.222,GOLD,1.28))
	if retired or choice.is_empty() or age>=float(cfg.mark_s):
		return
	var side := flat_aim().cross(UP)
	var u := smoothstep(0.0,float(cfg.mark_s),age)
	for a: Vector3 in offered:
		if a==origin or u>0.48:
			continue
		Etch.line(out,a+UP*0.24,a+UP*0.39,0.069,PINK,1.07)
	if not origin.is_finite():
		return
	var shade := Die.color(choice)
	var t := 0.0 if quiet else age
	for i in range(-1,2):
		var a := origin+side*float(i)*0.149+UP*(0.39+u*0.24)
		var b := a+UP*(0.22+0.043*sin(8.31*t+i))
		Etch.line(out,a,b,0.082,shade,1.17)
		Etch.line(out,a,b-side*0.08,0.046,GOLD,0.88)
	for child: Node in _live_plays():
		if "thrown" in child:
			for p: SolidPieces.Piece in child.thrown:
				if p.in_flight() and p.caster==source and not p.has_meta(&"catcher_hold"):
					var d := p.vel.normalized()
					Etch.line(out,p.pos-d*0.41,p.pos+side*0.1,0.084,shade,1.34)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if not caster_first and school=="time":
		for c: Node in _live_plays():
			if _hit_roll(c,at,r):
				note("fixed",choice)
		return
	super(school,at,r,energy,from)
