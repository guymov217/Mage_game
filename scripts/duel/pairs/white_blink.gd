extends "res://scripts/duel/pairs/grave_deck.gd"
## White all through the drawing. The honest colour lasts one blink.
## Read it peripherally or risk the flash before the real body arrives.
const Cards := preload("res://scripts/duel/pairs/spectrum_lots.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Glare := preload("res://scripts/duel/pairs/glare_flash.gd")
const Optic := preload("res://scripts/duel/pairs/burning_ray.gd")
const WHITE := Color("fffefb")
var dark := []
var next_blink := 0.0
var lit_until := 0.0
var beats := 0
var lamp := Vector3.INF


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
	return {"chunks":[WHITE],"sparks":[WHITE],"light":WHITE,"n":12}


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	_seed()
	if not Cards.valid(self,ticket,true):
		retire()
		return
	super()


func _event(rolled: SpellSpec,_index: int,_total: int) -> CastEvent:
	return Cards.event(ev,rolled)


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _play(card: Dictionary,index: int,total: int) -> void:
	if spec.form in ["bolt","burst","beam"]:
		var f := Cards.target(home,source,ev.aim_dir)
		if is_instance_valid(f) and Garden.opponent(self,f) and DuelWard.covers(f,ev.aim_dir) and sees(ev.tip,f.torso.global_position):
			var pane := SpellPhysics.pane(f,ev.tip)
			if warded(f,ev.aim_dir,pane.at,"chaos"):
				return
	_blink(ev.tip)
	super(card,index,total)


func _blink(origin: Vector3) -> void:
	if not origin.is_finite() or retired or not is_instance_valid(source) or not source.alive:
		return
	lamp = origin
	beats += 1
	next_blink = age+float(cfg.beat_s)
	lit_until = age+Tuning.f("combo.chaos.light_blink_s")
	note("blink",ticket.tickets.front().id)
	note("beats",beats)
	cue("snow_glint",origin)
	for rival: Fighter in others():
		if not Garden.opponent(self,rival):
			continue
		var eye := Sight.point(rival)
		if not eye.is_finite() or eye.distance_to(origin)>float(cfg.hint_m) or not sees(origin,eye):
			continue
		var d := eye.direction_to(origin)
		if DuelWard.covers(rival,-d) or Garden.direction(self,rival).dot(d)<0.81:
			continue
		if Optic._shadow(self,origin,eye,false).at.is_finite():
			note("dim",rival)
			continue
		var n := Glare.flash(self,origin,float(cfg.hint_m),float(cfg.spot_s)*Tuning.f("combo.payload_share"),0.79,false,rival)
		if n>0:
			note("stared",rival.get_instance_id())


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	dark = dark.filter(func(q: Dictionary):return age<float(q.end))
	if spec.form!="beam" or age<next_blink or age>=spec.duration_s or not is_instance_valid(actor) or actor.retired or (ev.held_fn.is_valid() and not ev.held_fn.call()):
		return
	_blink(ev.caster.tip())


func shade(at: Vector3,r: float) -> void:
	if dark.size()>=8:
		dark.pop_front()
	dark.append({"at":at,"r":r,"end":age+float(cfg.mark_s)})
	super(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if not retired and school=="shadow":
		shade(at,r)
	super(school,at,r,energy,from)


func _marks(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,11,Color("a5a0e2"),Color("fffded"))
	if retired or not lamp.is_finite() or age>=lit_until:
		return
	var hue := Die.color(ticket.tickets.front().id)
	var u := clampf((lit_until-age)/Tuning.f("combo.chaos.light_blink_s"),0.0,1.0)
	for i in 8:
		var d := flat_aim().cross(UP).rotated(flat_aim(),TAU*i/8.0)
		var tip := lamp+d*(0.37 if quiet else 0.22+0.22*u)
		Etch.line(out,lamp,tip,0.072,hue,0.86 if quiet else 1.03)
		Etch.line(out,tip,lamp+d*0.18+flat_aim()*0.16,0.041,WHITE,0.68)
		out.append(VoxelShape.cube(tip,0.074,hue,0.85))
