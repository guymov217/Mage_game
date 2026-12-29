extends "res://scripts/duel/pairs/loom_wisp.gd"
## The return path from HitQueue is important. A turned or absorbed blow
## cannot write a band onto a hand or face hidden behind a plate.
const DARK := [Color("100c1a"),Color("261932"),Color("4a3869"),Color("7569a1")]
const WHITE := Color("eeeaff")
const SEAM := Color("ae86e1")
const PROOF := &"night_blow"
var knots := {}
var _remembered := {}
var _settled := {}


func start() -> void:
	court.hits.landed.connect(_accepted)
	super()


func busy() -> bool:
	return super() or not knots.is_empty()


func tell(_f: Fighter, _p: VoxelPart) -> void: pass
func unwind(_q: Dictionary) -> void: pass
func caught(_h: HitEvent,_f: Fighter,_p: VoxelPart) -> void: pass
func keep(_q: Dictionary) -> bool: return true


func _accepted(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or res.is_empty() or res.get("blocked",false) or res.get("cocoon",false) or res.get("clot",false):
		return
	if h.get_meta(PROOF,-1) != get_instance_id():
		caught(h,f,p)
		return
	# A cloth scuff can move the robe but cannot bind an eye or wand.
	if res.get("cloth_only",false):
		h.set_meta(&"night_cloth",true)


func touch_body(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float) -> void:
	if retired or not targetable(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or p.freeze or p.stone:
		return
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,spec.subject):
		return
	var scale_k := Tuning.f("combo.payload_share") * Tuning.f("spell.arcane_payload_power") if spec.subject=="shadow" else 1.0
	var h := blow(f,p,at,d,budget*k*float(cfg.impact)*scale_k,"arcane" if spec.subject=="arcane" else "shadow")
	if h==null:
		return
	h.set_meta(PROOF,get_instance_id())
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power*scale_k),0.62,1.0))
	var id := f.get_instance_id()
	_remembered[id] = {"at":at,"looks":Brow.sees(self,f,Brow.point(source))}
	_watch_wisp(h,f,p,{"at":h.point,"dir":d,"k":k})


func _deliver_wisp(f: Fighter,p: VoxelPart,h: HitEvent,at: Vector3,d: Vector3,k: float) -> void:
	var id := f.get_instance_id()
	if _settled.has(id) or h.get_meta(PROOF,-1)!=get_instance_id():
		return
	_settled[id]=true
	if not h.get_meta(&"night_cloth",false):
		if f is Creature:
			note("night_skin",id)
		tell(f,p)
	var dv := maxf(Tuning.f("shadow.impact_floor"),float(cfg.shove_mps)*clampf(sqrt(k*spec.power),0.6,1.0))
	var axis := d.slide(UP).normalized()
	note("pressure",id)
	pay_off_at(f,flat_aim() if axis.is_zero_approx() else axis,dv/maxf(0.1,Tuning.f("knockback.gain_hit")),Night.powder(spec.payload),spec.subject,p,at)
	if spec.form=="imbue":
		note("returned",id)
	splash(at,-d,9,1.48,0.049,[DARK[0],DARK[1],SEAM],0.04)


func plume(q: Dictionary) -> void:
	if q.kind in ["floor","burst","nova","touch"]:
		q.end = age+float(cfg.body_s)


func _drop(q: Dictionary) -> void:
	unwind(q)
	knots.erase(q.id)
	note("free",q.id)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in knots.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.severed or q.p.missing or not WispBody.hostile(self,q.f) or not keep(q):
			_drop(q)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if spec.subject=="shadow":
		super(school,at,r,energy,from)
	if school!="space":
		return
	for h: HitEvent in _wisp_hits.waiting.keys():
		var pending: Dictionary=_wisp_hits.waiting[h]
		if is_instance_valid(pending.f) and brushes(pending.f,at,r)!=null:
			_wisp_hits.waiting.erase(h)
	for q: Dictionary in knots.values():
		if is_instance_valid(q.f) and brushes(q.f,at,r)!=null:
			_drop(q)
	if spec.subject=="arcane":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.pos.distance_to(at)<r+p.radius and sees(at,p.pos):
				p.state = SolidPieces.GONE
				note("swallowed",p.pos)
	for q: Dictionary in mounts:
		if (q.at as Vector3).distance_to(at)<=r+float(q.r) and sees(at,q.at):
			q.alive = false
			posts.erase(q.foot)
			if q.kind=="raise":
				rise = Vector3.INF
			elif q.kind=="coat":
				coat = 0.0
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at)<=r+float(trap.r):
		trap.clear()


func retire() -> void:
	_settled.clear()
	_remembered.clear()
	for q: Dictionary in knots.values():
		_drop(q)
	super()


func _exit_tree() -> void:
	_settled.clear()
	_remembered.clear()
	for q: Dictionary in knots.values():
		unwind(q)
	knots.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	var right := flat_aim().cross(UP)
	for q: Dictionary in mounts:
		var at: Vector3 = q.at
		if q.kind=="burst":
			at += flat_aim()*float(cfg.fan_m)*clampf((age-float(q.start))/float(cfg.body_s),0.0,1.0)
		var height := 1.08 if q.kind in ["wall","raise"] else 0.39
		var radius := clampf(float(q.r)*0.5,0.27,1.04)
		var phase := 0.0 if _quiet else age*4.15
		var k := smoothstep(0.0,0.16,float(q.end)-age)
		var ribbon: bool = q.kind=="wall" and spec.subject=="arcane" and spec.payload=="shadow"
		for s: float in [-1.0,1.0]:
			for i in 16:
				var p: Vector3
				if ribbon:
					# A blindfold at eye level, tied in the middle with two trailing ends.
					var span := maxf(0.0,1.0-i/4.0)
					var tail := maxf(0.0,(i-4)/11.0)
					var curl := sin(phase-4.0*tail)
					var across := radius*s*span + tail*(s*0.22+0.12*curl)
					p = at + right*across + UP*(0.62-1.54*tail+0.13*s*span*span)
					p += flat_aim()*0.12*s*(span+tail)*curl
				else:
					var u := i/15.0
					var d := right*cos(phase+u*4.0)+flat_aim()*sin(phase+u*4.0)
					p = at+UP*(2.0*u-1.0)*height + d*radius*s*(0.3+0.7*sin(PI*u))
				out.append(VoxelShape.cube(p,0.182*k,DARK[i%3],0.0))
				out.append(VoxelShape.cube(p+UP*0.097,0.055*k,WHITE,0.64 if age>=float(q.armed) else 0.1))
