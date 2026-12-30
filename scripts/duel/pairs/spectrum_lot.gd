extends "res://scripts/duel/pairs/grave_deck.gd"
## The trace is already the true school. Only a real, exposed pane
## opens the two extra colours reserved on the one paid ticket.
const Cards := preload("res://scripts/duel/pairs/spectrum_lots.gd")
const Path := preload("res://scripts/duel/pairs/light_path.gd")
const Lens := preload("res://scripts/duel/pairs/lens_sink.gd")
const Optic := preload("res://scripts/duel/pairs/burning_ray.gd")
const Pulse := preload("res://scripts/duel/pairs/pair_contacts.gd")
var dark := []
var pane := Vector3.INF
var locked := false
var chosen := []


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
	var hue := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[hue,PINK],"sparks":[hue,hue],"light":hue,"n":14}


func _pane() -> Vector3:
	if spec.form not in ["bolt","burst","beam"] or ticket.get("prism",[]).size()!=3:
		return Vector3.INF
	var a := ev.tip
	var d := ev.aim_dir.normalized()
	var hit := Path.segment(a,a+d*float(cfg.beam_m),source)
	if hit.is_empty() or hit.get("ward",false) or is_instance_valid(hit.get("fighter")):
		return Vector3.INF
	var col: CollisionObject3D = hit.get("collider")
	if not is_instance_valid(col):
		return Vector3.INF
	var piece := SolidPieces.breakable_of(col)
	if not col.has_meta(&"pair_ice") and not (is_instance_valid(piece) and piece.kind in ["ice","crystal"]) and not Optic._clear(self,col,piece):
		return Vector3.INF
	if not Lens.nearest(self,a,hit.at).is_empty() or Path.crossing(self,a,hit.at,d).turn.is_finite() or Optic._shadow(self,a,hit.at,false).at.is_finite():
		return Vector3.INF
	return hit.at


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	_seed()
	if not Cards.valid(self,ticket,false):
		retire()
		return
	ticket = ticket.duplicate(true)
	pane = _pane()
	if pane.is_finite():
		ticket.tickets = ticket.prism.duplicate(true)
		note("split",pane)
		cue("prism_split",pane)
		Pulse.light(self,ev.tip,pane)
	super()
	if not retired:
		note("spectrum",chosen.duplicate())


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	if pane.is_finite():
		rolled.power /= 3.0
		if spec.form=="burst":
			rolled.form = "bolt"
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	rolled.color = Die.color(id)
	return rolled


func _event(rolled: SpellSpec,index: int,_total: int) -> CastEvent:
	var draw := Cards.event(ev,rolled)
	if not pane.is_finite():
		return draw
	var rad := float([0,-1,1][index])*deg_to_rad(float(cfg.spread_deg))
	draw.aim_dir = ev.aim_dir.rotated(UP,rad)
	draw.tip = pane+draw.aim_dir*0.009
	draw.lock_point = draw.tip+draw.aim_dir*maxf(0.05,float(cfg.beam_m)-ev.tip.distance_to(pane))
	if spec.form=="beam":
		draw.aim_fn = func() -> Vector3:
			var start_at := ev.caster.tip()
			var live: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
			return start_at+(live-start_at).rotated(UP,rad)
	return draw


func _play(card: Dictionary,index: int,total: int) -> void:
	var size_before := plays.size()
	super(card,index,total)
	if plays.size()>size_before:
		chosen.append(card.id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="time":
		for child: Node in _live_plays():
			if _hit_roll(child,at,r):
				locked = true
				note("locked",chosen.duplicate())
				return
		return
	super(school,at,r,energy,from)


func _marks(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,10,Color("c8a1f8"),Color("fffdd5"))
	if retired or chosen.is_empty() or (age>float(cfg.mark_s) and spec.form!="beam"):
		return
	var hand := ev.caster.tip() if spec.form=="beam" else ev.tip
	var t := 0.0 if quiet else age*6.1
	var side := flat_aim().cross(UP)
	for i in 6:
		var axis := side.rotated(flat_aim(),t+TAU*i/6.0)
		var a := hand+axis*0.184
		var b := hand+axis*0.274+flat_aim()*0.228
		Etch.line(out,a,b,0.043,PINK,0.78)
		Etch.line(out,b,hand+flat_aim()*0.43,0.057,Die.color(chosen.front()),1.03)
	if not pane.is_finite() or age>float(cfg.mark_s):
		return
	Etch.line(out,ev.tip,pane,0.047,Die.color(chosen.front()),0.94)
	for i: int in chosen.size():
		var d := ev.aim_dir.rotated(UP,float([0,-1,1][i])*deg_to_rad(float(cfg.spread_deg)))
		var target := pane+d*1.24
		var end := Path.segment(pane+d*0.009,target,source)
		Etch.line(out,pane,end.get("at",target),0.062,Die.color(chosen[i]),1.07)
