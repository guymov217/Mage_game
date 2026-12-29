extends "res://scripts/duel/pairs/bound_ice.gd"
## One physical ice transport and receipt. The reverse order changes
## the optical trick, never the number of paid collisions.
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const Twin := preload("res://scripts/duel/pairs/cast_echo.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const LILAC := Color("c89bff")
const CYAN := Color("6aecfa")
const BLUE := Color("3679bf")
const PEARL := Color("ebfffd")
var quiet := false
var reply := {}
var patches := []


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()
	spikes = true


func _allowed(f: Fighter) -> bool:
	return is_instance_valid(f) and super(f) and (int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f))


func _launch(dir: Vector3,k: float) -> void:
	spikes = true
	super(dir,k)


func _sheet(at: Vector3,r: float) -> void:
	if not at.is_finite() or patches.size()>=12:
		return
	var a := ground(at)
	if not a.is_finite():
		return
	if ice==null:
		make_ice(float(cfg.patch_s),6.75)
	var index := ice.pours.size()
	ice.pour(a,r)
	var stream_: Dictionary = ice.pours[index] if index<ice.pours.size() else {}
	patches.append({"stream":stream_,"at":a,"r":r,"end":age+float(cfg.patch_s),"clear":false})
	note("sheet",a)


func _impact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	super(p,hit,k)
	if retired or p.ward_hit or hit.get("ward",false) or hit.get("curtain",false) or not hit.get("first",false):
		return
	if not is_instance_valid(hit.get("fighter")):
		_sheet(hit.at+hit.normal*0.13,float(cfg.patch_m))


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,post := {}) -> bool:
	if not _allowed(f) or struck.has(f.get_instance_id()):
		return false
	spikes = true
	if not super(f,p,at,d,k,post):
		return false
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if spec.subject=="illusion" or spec.form in ["bolt","burst","rune"]:
		_sheet(at,float(cfg.patch_m))
	return true


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or h.kind=="burn" or h.momentum()<=0.0:
		return
	reply = coat_hit(h,p.global_position if is_instance_valid(p) else source.torso.global_position)
	coat = 0.0
	note("shed")


func tend(dt: float) -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Wizard or source.grabbed_by is Fighter):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if not reply.is_empty():
		for f: Fighter in others():
			if not _allowed(f) or not coat_from(f,reply):
				continue
			var p := brushes(f,reply.at,float(cfg.coat_m))
			if _live(p) and sees(reply.at,p.global_position):
				_touch(f,p,p.global_position,p.global_position-reply.at,1.0)
			break
		reply.clear()
	patches = patches.filter(func(q):return age<float(q.end))
	maintain(dt)


func maintain(_dt: float) -> void: pass


func waiting() -> bool:
	return not reply.is_empty() or not patches.is_empty()


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	melt(at,r)
	for q: Dictionary in patches.duplicate():
		if at.distance_to(q.at)<=float(q.r)+r:
			# Stop just this source. A neighbouring sheet may otherwise
			# refill melted cells from the removed patch's pending queue.
			if ice!=null and q.has("stream"):
				ice.pours = ice.pours.filter(func(p):return not is_same(p,q.stream))
			patches.erase(q)
	if coat>0.0 and is_instance_valid(source) and brushes(source,at,r)!=null:
		coat = 0.0


func retire() -> void:
	super()
	reply.clear()
	patches.clear()
	if ice!=null:
		ice.pours.clear()
		ice.let_go()


func _crystal(out: Array,a: Vector3,d: Vector3,k: float,tint: Color) -> void:
	var side := d.cross(UP).normalized()
	for s: float in [-1.0,1.0]:
		var edge := a+side*s*0.093*k
		Line.line(out,edge,a+d*0.312*k,0.062*k,tint)
		Line.line(out,edge,a-d*0.152*k,0.053*k,PEARL)
	out.append(VoxelShape.cube(a,k*0.114,BLUE,0.53))


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in patches:
		for i in 7:
			var d := flat_aim().rotated(UP,i*TAU/7.0)
			var a: Vector3 = q.at+UP*0.079+d*float(q.r)*0.67
			_crystal(out,a,(d+UP*(0.55+rnd(i,3))).normalized(),0.61+rnd(i,5)*0.35,CYAN)
