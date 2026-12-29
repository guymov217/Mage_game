extends "res://scripts/duel/pairs/razor.gd"
## One live colour on a real edge. False blades are only presentation
## and receive no SolidPieces identity, whistle or hit callback.
const Echo := preload("res://scripts/duel/pairs/cast_echo.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const PALE := Color("fff096")
const IRIS := Color("c397ff")
const WINE := Color("c34158")
var quiet := false
var dull := false
var seen := {}
var receipts := []
var last_swing := Vector3.ZERO
var guide := Vector3.INF
var exposed := false


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[IRIS,PALE],"sparks":[PALE,Art.HOT],"light":PALE,"n":11}


func _enemy(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or not home.can_hit(f) or f==source:
		return false
	# Dash protects against aimed shots. The ring, plate and fence
	# are area hazards, just like their physical Razor counterparts.
	if spec.form in ["bolt","beam","raise","imbue"] and DuelDodge.passing(f):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _snag(h: HitEvent,sleeve: VoxelPart) -> void:
	if h.kind=="burn" or h.momentum()<=0.0:
		return
	super(h,sleeve)
	if not _razor_reply.is_empty():
		note("shed")


func _meets(p: SolidPieces.Piece,hit: Dictionary,k: float,turn: float) -> void:
	if retired:
		return
	dull = p.has_meta(&"blunted")
	super(p,hit,k,turn)
	dull = false


func _prepare(h: HitEvent) -> void:
	# Razor normally owns the first school. This also serves a payload.
	h.set_meta(&"pair",get_meta(&"rolled_receipt",spec.subject+"+"+spec.payload))
	if spec.subject=="illusion" or dull or spec.form in ["rune","wall","raise","imbue"]:
		h.can_sever = false
	if dull:
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"depth_k",by_size("depth")*float(cfg.blunt_k))
	else:
		h.set_meta(&"illusion_edge",get_instance_id())


func _slice(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,turn := 0.0) -> void:
	if not _enemy(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var id := f.get_instance_id()
	if f is Creature:
		seen[id] = f.visual.cell_count()
	super(f,p,at,way,k,turn)
	if struck.has(id):
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not _enemy(f) or f is Creature or h.get_meta(&"illusion_edge",0)!=get_instance_id():
		return
	if not is_instance_valid(p) or p.fighter!=f or p.missing or res.is_empty() or res.get("clot",false) or res.get("blocked",false) or res.get("cocoon",false):
		return
	delivered(f,p,h)


func _on_beast(p: VoxelPart,h: HitEvent) -> void:
	if is_instance_valid(p) and p.fighter is Creature and _enemy(p.fighter) and h.get_meta(&"illusion_edge",0)==get_instance_id() and h.get_meta(&"razor",-1)==cast_id:
		receipts.append({"p":p,"h":h,"f":p.fighter,"cells":seen.get(p.fighter.get_instance_id(),-1),"end":age+0.26})


func delivered(_f: Fighter,_p: VoxelPart,_h: HitEvent) -> void: pass
func animate(_dt: float) -> void: pass
func shine(_a: Vector3,_b: Vector3,_r: float,_skin: Fighter) -> void: pass
func dismiss() -> void: pass


func _hunt() -> void:
	var at := hunt+UP*float(cfg.rise_m)
	var launched := 0
	for f: Fighter in others():
		if not _enemy(f) or struck.has(f.get_instance_id()):
			continue
		var target := skin_at(f,at)
		if at.distance_to(target)>float(cfg.hunt_m) or not sees(at,target):
			continue
		_send(at,at.direction_to(target),1.0,0.0,float(cfg.hunt_mps))
		note("hunted",target)
		launched += 1
		if spec.subject=="illusion" or launched>=3:
			break
	if launched>0:
		cue("stone_whistle",at)
		hunt = Vector3.INF


func work(dt: float) -> void:
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Wizard or source.grabbed_by is Fighter):
		var g: Variant = source.grabbed_by
		var f := (g.f if g is Wizard else g) as Fighter
		if _enemy(f):
			_razor_reply = coat_grab(f,source.torso.global_position)
			coat = 0.0
			note("shed")
	super(dt)
	if not saw.is_empty():
		if guide.is_finite():
			var offset: Vector3 = saw.to-guide
			if offset.slide(UP).length()>0.026:
				last_swing = offset.slide(UP).normalized()
		guide = saw.to
	for q: Dictionary in receipts.duplicate():
		if not is_instance_valid(q.p) or not _enemy(q.f) or q.p.fighter!=q.f or age>=float(q.end):
			receipts.erase(q)
		elif trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<int(q.cells):
			delivered(q.f,q.p,q.h)
			receipts.erase(q)
	animate(dt)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if not retired:
		shine(a,b,width,skin)


func felt(school: String,at: Vector3,r: float,energy: float,away: Vector3) -> void:
	if school=="light":
		lit_segment(at,at+UP*0.01,r,null)
	else:
		super(school,at,r,energy,away)


func busy() -> bool:
	return super() or not receipts.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	dismiss()
	receipts.clear()
	posts.clear()
	_razor_reply.clear()
	stuck.clear()
	trap.clear()
	held = -1.0
	coat = 0.0
	hunt = Vector3.INF
	fan = Vector3.INF
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	retire()
	super()
