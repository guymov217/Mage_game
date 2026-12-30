extends "res://scripts/duel/pairs/grave_deck.gd"
## One original FX take at an exact school-specific pitch. No music,
## no second launch, no client-side random choice.
const Cards := preload("res://scripts/duel/pairs/tone_lots.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const MINT := Color("80ffe4")
var heard := false
var sounded := 0
var hum_at := INF
var locked := false
var signal_at := Vector3.INF
var signal_time := -1.0


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if not ticket.get("tickets",[]).is_empty():
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	var hue := Die.color(hint) if not hint.is_empty() else MINT
	return {"chunks":[MINT,hue],"sparks":[PINK,hue],"light":MINT,"n":12}


func _event(rolled: SpellSpec,_index: int,_total: int) -> CastEvent:
	return Cards.event(ev,rolled)


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func _signal(at: Vector3) -> void:
	if retired or not at.is_finite():
		return
	var id: String = ticket.tickets[0].id
	var info: Array = Tuning.value("combo.chaos.school_tone")[id]
	var pitch := float(info[1])
	var scene := VfxDirector.current
	if is_instance_valid(scene) and is_instance_valid(scene.cues) and DisplayServer.get_name()!="headless":
		if spec.subject=="chaos":
			scene.cues.schedule(info[0],scene.frame,at,cast_id+sounded)
		else:
			scene.cues.schedule_tone("splinter_hum",scene.frame,at,cast_id+sounded,pitch)
	sounded += 1
	heard = true
	signal_at = at
	signal_time = age
	hum_at = age+float(cfg.hum_s)
	note("true_cue",info[0] if spec.subject=="chaos" else "splinter_hum")
	note("tone",pitch)
	note("voice",id)


func _play(card: Dictionary,index: int,total: int) -> void:
	if not heard:
		_signal(ev.tip)
	super(card,index,total)


func start() -> void:
	_seed()
	if not Cards.valid(self,ticket,spec.subject=="chaos"):
		retire()
		return
	if spec.form=="bolt":
		var f := Cards.target(home,source,ev.aim_dir)
		if is_instance_valid(f) and Garden.opponent(self,f) and DuelWard.covers(f,ev.aim_dir) and sees(ev.tip,f.torso.global_position):
			if warded(f,ev.aim_dir,SpellPhysics.pane(f,ev.tip).at,spec.subject):
				retire()
				return
	super()


func step(dt: float) -> void:
	super(dt)
	if retired or age<hum_at or not heard or not is_instance_valid(actor) or actor.retired:
		return
	if spec.form=="rune" and not trap.is_empty() and trap.get("at") is Vector3:
		_signal(trap.at+UP*0.16)
	elif spec.form=="imbue" and coat>0.0:
		_signal(source.torso.global_position)
	elif spec.form=="beam" and ("held" in actor and actor.held>=0.0):
		_signal(signal_at if caster_first else ev.tip)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if not retired and school=="time" and not caster_first:
		for c: Node in _live_plays():
			if _hit_roll(c,at,r):
				locked = true
				note("locked",ticket.tickets[0].id)
		return
	super(school,at,r,energy,from)


func _marks(out: Array) -> void:
	if retired or not heard or not signal_at.is_finite() or age-signal_time>float(cfg.mark_s):
		return
	var t := 0.47 if quiet else (age-signal_time)/float(cfg.mark_s)
	var hue := Die.color(ticket.tickets[0].id if caster_first or locked else hint)
	var d := flat_aim().cross(UP)
	var score_shape: Array = RuneFx.template(String(ticket.tickets[0].id))
	var scale_ := 0.68 if quiet else 0.68+0.08*sin(PI*t)
	var mid := signal_at+UP*0.41
	var prior := Vector3.INF
	# A single thin stroke preserves both the cue's actual school and
	# the false carrier colour. Never stamp a school before its note.
	for j in range(0,score_shape.size(),2):
		var point_: Vector2 = score_shape[j]
		var mark := mid+d*(0.5-point_.x)*scale_+UP*(0.5-point_.y)*scale_
		if prior.is_finite():
			Etch.line(out,prior,mark,0.057,MINT,0.86)
		prior = mark
	if not score_shape.is_empty() and prior.is_finite():
		var last_point: Vector2 = score_shape.back()
		var last_mark := mid+d*(0.5-last_point.x)*scale_+UP*(0.5-last_point.y)*scale_
		Etch.line(out,prior,last_mark,0.057,MINT,0.86)
	for side: float in [-1.0,1.0]:
		for i in 6:
			var at := signal_at+d*side*(0.42+0.081*i+0.09*t)
			var size_ := 0.063+absf(cos(i*0.76-t*2.41))*0.171
			Etch.line(out,at-UP*size_,at+UP*size_,0.056,MINT if i%2 else hue,0.76)
