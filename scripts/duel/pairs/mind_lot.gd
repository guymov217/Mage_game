extends "res://scripts/duel/pairs/grave_deck.gd"
## The only outcome is an installed native child. The quote fixes
## evidence, price and viewer. A Nova splits the same bounded budget.
const Cards := preload("res://scripts/duel/pairs/mind_lots.gd")
const Trace := preload("res://scripts/duel/pairs/private_whisper.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var private_pages := []
var locked := false


func _seed() -> void:
	if not ticket.is_empty():
		return
	ticket = spec.get_meta(Cards.TICKET,{})
	if ticket.is_empty() and ev.stroke!=null:
		ticket = ev.stroke.get_meta(Cards.TICKET,{})
	if spec.subject=="chaos" and not ticket.get("tickets",[]).is_empty():
		hint = ticket.tickets[0].hint


func release_look() -> Dictionary:
	_seed()
	return {"chunks":[PINK,Color("652354")],"sparks":[PINK,Color("ffe6f9")],"light":PINK,"n":12}


func start() -> void:
	_seed()
	if not Cards.valid(self,ticket,spec.subject=="chaos"):
		retire()
		return
	if spec.form=="bolt" and not ticket.tickets.is_empty():
		var id := int(ticket.tickets[0].viewer)
		if id>0 and is_instance_id_valid(id):
			var f := instance_from_id(id) as Fighter
			if is_instance_valid(f) and Garden.opponent(self,f) and DuelWard.covers(f,ev.aim_dir) and sees(ev.tip,f.torso.global_position):
				var delta := f.torso.global_position-ev.tip
				if delta.dot(ev.aim_dir)>0.0 and delta.cross(ev.aim_dir).length()<1.12 and warded(f,ev.aim_dir,SpellPhysics.pane(f,ev.tip).at,spec.subject):
					retire()
					return
	super.start()
	if retired or spec.subject=="chaos":
		return
	for card: Dictionary in ticket.tickets:
		var q := Trace.witness(self,card)
		if not q.is_empty():
			private_pages.append(q)


func _play(card: Dictionary,index: int,total: int) -> void:
	if card.viewer>0:
		if not is_instance_id_valid(card.viewer):
			return
		var f := instance_from_id(card.viewer) as Fighter
		if not is_instance_valid(f) or not Garden.opponent(self,f):
			return
	super(card,index,total)


func _event(rolled: SpellSpec,index: int,_total: int) -> CastEvent:
	var copy := Cards.event(ev,rolled)
	var card: Dictionary = ticket.tickets[index]
	if card.viewer>0:
		copy.set_meta(&"single_gust",card.viewer)
	return copy


func _actual(id: String) -> SpellSpec:
	var rolled := super(id)
	rolled.name = Grammar.name_from_parts(Grammar.name_parts(rolled.subject,rolled.payload,rolled.form,false,"",rolled.size_class))
	return rolled


func step(dt: float) -> void:
	super(dt)
	for q: Dictionary in private_pages.duplicate():
		if Trace.active(self,q):
			Trace.show(self,q)
		else:
			Trace.erase(q)
			private_pages.erase(q)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if not retired and school=="time" and not caster_first:
		for c: Node in _live_plays():
			if _hit_roll(c,at,r):
				locked = true
				note("locked",true)
		return
	super(school,at,r,energy,from)


func retire() -> void:
	for q: Dictionary in private_pages:
		Trace.erase(q)
	private_pages.clear()
	super()


# The open folio belongs to a living psychic pane. Its pages are
# blank, keeping the opponent's spell history private. The real pupil,
# eyelids, payload and both endpoints stay exactly where the child put them.
func _memory_frame(out: Array,at: Vector3,side: Vector3,span: float) -> void:
	var pearl := Color("ffefcc")
	var gold := Color("ffb660")
	var w := clampf(0.108*span,0.085,0.174)
	var depth := minf(span,1.28)
	var fold := at-UP*(depth*0.78)
	var base := fold-UP*(depth*0.38)
	var lift := 0.0 if quiet else sin(age*3.7)*0.057
	for sign_: float in [-1.0,1.0]:
		var across := side*(span*sign_)
		var tip := at+across*0.84-UP*(depth*(0.36+sign_*lift))
		var heel := tip-UP*depth*0.42
		Etch.line(out,base,heel,w,gold,0.83)
		Etch.line(out,heel,tip,w*0.76,pearl,0.69)
		Etch.line(out,fold,tip,w,pearl,0.93)
		var leaf := fold.lerp(tip,0.39)-UP*depth*0.17
		Etch.line(out,leaf,leaf+across*0.34+UP*depth*0.17,w*0.62,PINK,0.65)
	Etch.line(out,base,fold,w,gold,0.94)
	out.append(VoxelShape.cube(base,w*1.39,pearl,0.98))
	# A long peacock quill springs from the binding. A clear shaft
	# passes outside the pupil. The book never prints the recalled sign.
	var root := at-side*(span*0.82)-UP*depth*0.33
	var nib := at-side*(span*0.74)+UP*depth*0.56
	var plume := at-side*(span*(0.35+lift))+UP*depth*1.46
	Etch.line(out,root,nib,w*0.85,gold,0.68)
	Etch.line(out,nib,plume,w*0.87,pearl,0.92)
	for i: int in 5:
		var along := float(i)*0.14
		var a := nib.lerp(plume,along)
		var b := nib.lerp(plume,along+0.29)
		var arc := span*(0.14+sin((along+0.13)*PI)*0.13)
		Etch.line(out,a,b-side*arc,w*0.91,PINK,0.67)
		Etch.line(out,a,b+side*(arc*0.83),w*0.84,pearl if i%2==0 else gold,0.82)
	out.append(VoxelShape.cube(plume,w*1.17,pearl,0.99))


func _read_panes(out: Array) -> void:
	if retired or spec.form!="wall":
		return
	for child: Node in _live_plays():
		if not ("pane" in child) or not (child.pane is Dictionary):
			continue
		var window: Dictionary = child.pane
		if not (window.get("at") is Vector3 and window.get("side") is Vector3) or float(window.get("r",0.0))<=0.0:
			continue
		_memory_frame(out,window.at,window.side,float(window.r))


func _marks(out: Array) -> void:
	_read_panes(out)
	if retired or age>float(cfg.mark_s):
		return
	var t := 0.42 if quiet else clampf(age/float(cfg.mark_s),0.0,1.0)
	var side := ev.aim_dir.cross(UP).normalized()
	for i in 3:
		var tip := ev.tip+ev.aim_dir*(0.29+i*0.15+0.51*t)
		Etch.line(out,tip+side*0.24,tip+UP*0.14,0.047,PINK,0.61)
		Etch.line(out,tip-side*0.24,tip+UP*0.14,0.047,PINK,0.61)
