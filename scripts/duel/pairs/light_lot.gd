extends "res://scripts/duel/pairs/grave_deck.gd"
## A single native lift keeps the body's own aim, contact and counter.
## Its source of force is scaled where the actual lift opens.
const Cards := preload("res://scripts/duel/pairs/wheel_lots.gd")
const Worn := preload("res://scripts/duel/pairs/wing_weight.gd")
const LILAC := Color("e6d8ff")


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
	return {"chunks":[GOLD,PINK,tint],"sparks":[tint,GOLD],"light":tint,"n":13}


func start() -> void:
	_seed()
	if ticket.get("origin","")!="chaos+levitation" or ticket.get("form","")!=spec.form or ticket.get("payer",-1)!=source.get_instance_id() or ticket.get("tickets",[]).size()!=1:
		retire()
		return
	var card: Dictionary = ticket.tickets[0]
	var pool := Cards.pool(home.table(),spec.form,true)
	if card.id not in pool or card.hint not in pool or card.order!=Cards.order(card.id,true):
		retire()
		return
	super()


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
					var facet_lit := fposmod(facet_u*6.0-gleam_phase,1.0)<0.21
					var facet_p := gleam_from.lerp(gleam_to,facet_u)
					out.append(VoxelShape.cube(facet_p,0.111 if facet_lit else 0.092,Color("f9e5ff") if facet_lit else Color("87e5d7"),1.39 if facet_lit else 0.81))
				# A stopped ray folds back against the pane. Open air gets no impact burst.
				var gleam_hit: Dictionary = gleam_path.get("hit",{})
				if gleam_hit.get("ward",false) and gleam_span>0.24:
					for fold_side: int in [-1,1]:
						for fold_ix: int in 4:
							var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
							out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
				break
	# Raise twin vanes from the live rolled partner's floor anchors.
	if spec.form=="wall" and not retired:
		for vane_child: Node in _live_plays():
			if not "posts" in vane_child:
				continue
			var vane_posts: Variant = vane_child.get("posts")
			if not vane_posts is Array:
				continue
			for vane_at: Variant in vane_posts:
				if not vane_at is Vector3 or not vane_at.is_finite():
					continue
				var vane_axis := flat_aim().cross(UP)
				var vane_heel: Vector3 = vane_at+UP*0.135
				for vane_sign: int in [-1,1]:
					var vane_tip := vane_heel+UP*0.91+vane_axis*vane_sign*0.411
					Etch.line(out,vane_heel,vane_tip,0.092,LILAC,0.9)
					for vane_ix: int in 4:
						var vane_link := vane_heel.lerp(vane_tip,0.29+vane_ix*0.17)
						Etch.line(out,vane_link,vane_link+UP*0.25-vane_axis*vane_sign*0.088,0.069,PINK,1.16)
	if retired or ticket.is_empty():
		return
	var t := 0.0 if quiet else age
	var side := flat_aim().cross(UP)
	if age<float(cfg.mark_s):
		var mix := smoothstep(0.0,float(cfg.settle_s),age)
		var tint := Die.color(hint).lerp(Die.color(ticket.tickets[0].id),mix)
		for i in 5:
			var a := ev.tip+side*0.067*(i-2)+UP*(mix*0.42+0.023*sin(t*5.4+i))
			var b := a+UP*(0.34-0.069*absf(i-2))
			Etch.line(out,a,b,0.054,LILAC,0.84)
			out.append(VoxelShape.cube(b,0.081,tint,1.31))
	if age>float(cfg.mark_s)+0.91:
		return
	for f: Fighter in others():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not struck.has(f.get_instance_id()):
			continue
		var a := f.torso.global_position
		var u := clampf(age/float(cfg.mark_s),0.0,1.0)
		for sign_: float in [-1.0,1.0]:
			var start := a+side*sign_*0.38-UP*0.39
			var peak := start+UP*(0.51+u*0.47)+side*sign_*0.12
			Etch.line(out,start,peak,0.071,PINK,0.86)
			Etch.line(out,peak,peak-UP*0.19-side*sign_*0.17,0.057,LILAC,1.17)
