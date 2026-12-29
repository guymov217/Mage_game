extends "res://scripts/duel/pairs/grave_deck.gd"
## A false colour, never a fake physical receipt. Only the paid native
## actor can land. Each local Nova observer reads a different false suit.
const MirrorDie := preload("res://scripts/duel/pairs/mirror_lots.gd")
var card_id := ""
var inks := []
var revealed := false
var fixed := false
var impact := {}
var masks_off := false


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(MirrorDie.TICKET,{}).duplicate(true)
	if ticket.is_empty():
		ticket = MirrorDie.deal(home,spec,source,cast_id)
		if not ticket.is_empty() and ticket.tickets[0].order=="blood+illusion":
			ticket = {}
	var key := spec.subject+"+"+spec.payload
	if ticket.get("origin","")!=key or ticket.get("form","")!=spec.form or ticket.get("tickets",[]).size()!=1:
		ticket = {}
		return
	var q: Dictionary = ticket.tickets[0]
	card_id = q.id
	inks = q.inks.duplicate()
	hint = q.hint
	if spec.subject=="chaos" and spec.form=="nova" and duel!=null:
		hint = _nova_ink(int(duel.opts.get("local_slot",0)))


func _nova_ink(seat: int) -> String:
	var bag := Tuning.value("combo.chaos.mirror_pool") as Dictionary
	var colors: Array = bag.subject.duplicate()
	colors.erase(card_id)
	var start := colors.find(ticket.tickets[0].hint)
	return colors[posmod(start+seat,colors.size())]


func release_look() -> Dictionary:
	_seed()
	var tint := Die.color(hint) if not hint.is_empty() else PINK
	return {"chunks":[tint,GOLD],"sparks":[tint],"light":tint,"n":12}


func _actual(id: String) -> SpellSpec:
	var s := SpellSpec.new()
	for field: String in spec.to_dict():
		s.set(field,spec.get(field))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject = id if caster_first else "illusion"
	s.payload = "illusion" if caster_first else id
	s.combo = Grammar.reaction_name(s.subject,s.payload)
	s.color = Die.color(s.subject)
	s.power = minf(2.25,spec.power*boost)
	s.name = Grammar.name_from_parts(Grammar.name_parts(s.subject,s.payload,s.form,false,"",s.size_class))
	return s


func _play(card: Dictionary,index: int,total: int) -> void:
	if card.id not in MirrorDie.pool(home.table(),spec.form,caster_first,true):
		return
	super(card,index,total)


func start() -> void:
	super()
	if retired or not is_instance_valid(actor):
		return
	note("mask",hint)
	note("confidence",1.0 if caster_first else float(cfg.tell))


func _landed(f: Fighter) -> void:
	if retired or not is_instance_valid(f) or f==source or not struck.has(f.get_instance_id()):
		return
	if f is Creature:
		if int(f.memory.get("summoner",-1))==source.slot:
			return
	elif friend(f):
		return
	super(f)
	revealed = true
	if is_instance_valid(f.torso):
		impact = {"at":f.torso.global_position,"end":age+float(cfg.flash_s)}
	if is_instance_valid(actor):
		note("reveal",actor.spec.name)
		spec.name = "Chaos: "+actor.spec.name
	note("true_color",card_id)
	cue("prism_split",impact.get("at",ev.tip))


func _unmask() -> void:
	if masks_off:
		return
	masks_off = true
	hint = card_id
	note("lit",card_id)
	note("confidence",float(cfg.tell))


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if retired or masks_off or not is_instance_valid(source) or not is_instance_valid(source.torso):
		return
	var targets := [source.torso.global_position,ev.tip]
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			targets.append(p.pos)
	for pt: Vector3 in targets:
		var near := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pt,a,b)
		if skin==source or (pt.distance_to(near)<=width+0.48 and sees(near,pt)):
			_unmask()
			return


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	if school=="light":
		lit_segment(at,at,r,null)
	if school=="time" and not caster_first:
		if is_instance_valid(actor) and _hit_roll(actor,at,r):
			fixed = true
			note("time_fixed",card_id)
		return
	super(school,at,r,energy,from_)


func _tell_crest(out: Array,at: Vector3,ink: Color,k: float) -> void:
	var axis := flat_aim().cross(UP)
	for side: int in [-1,1]:
		for i in 8:
			var u := i/7.0
			var a := at+axis*side*k*0.32*sin(u*PI)+UP*k*(0.32-u*0.58)
			out.append(VoxelShape.cube(a,0.077*k,ink,1.23))
		out.append(VoxelShape.cube(at+axis*side*k*0.137,0.109*k,GOLD,0.61))


func _marks(out: Array) -> void:
	if retired or hint.is_empty():
		return
	var ink := Die.color(card_id if revealed or masks_off else hint)
	var flying := false
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			_tell_crest(out,p.pos,ink,1.21)
			flying = true
	if not flying and age<float(cfg.mark_s):
		_tell_crest(out,ev.tip+ev.aim_dir*0.72,ink,0.89)
	if not impact.is_empty() and age<float(impact.end):
		_tell_crest(out,impact.at,Die.color(card_id),1.32)
