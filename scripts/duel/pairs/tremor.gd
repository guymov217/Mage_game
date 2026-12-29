extends "res://scripts/duel/pairs/twin_quarry.gd"
## A real earth blow first. Its pressure then travels across the
## support once. A surviving piece of furniture can fall, masonry cannot.
const Line := preload("res://scripts/duel/pairs/fault_line.gd")
var waves := []
var passed := {}
var debris := {}
var tipped := {}
var rung := false
var wall_due := Vector3.INF
var next_prop := 0.0


func start() -> void:
	exposed = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Line.CLAY,Line.OCHRE],"sparks":[Line.MINT,Line.SKY],"light":Line.MINT,"n":13}


func _ball(t: float,_speed: float) -> Array:
	var out := []
	var side := Vector3.RIGHT.rotated(Vector3.FORWARD,0.44 if quiet else t*4.2)
	for j in 7:
		var edge := side.rotated(Vector3.FORWARD,TAU*j/7.0)
		out.append(VoxelShape.cube(edge*0.096,0.171,Line.CLAY if j%2 else Line.OCHRE,0.07))
		out.append(VoxelShape.cube(edge*0.114+Vector3.FORWARD*0.114,0.076,Line.MINT,0.97))
	out.append(VoxelShape.cube(Vector3.ZERO,0.236,Line.DARK,0.0))
	return out


func _quake(spot: Vector3,r: float,only := 0) -> void:
	if retired or waves.size()>=3:
		return
	var base := Line.foot(self,spot)
	if not base.is_finite():
		note("isolated")
		return
	waves.append({"a":base,"d":flat_aim(),"now":0.0,"r":r,"only":only})
	cue("splinter_burst",base)
	note("quake",base)


func meet(hit: Dictionary,dir: Vector3,k: float) -> void:
	var at: Vector3 = hit.at
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if not knock(f,hit.part,at,dir,k):
			return
		at = f.torso.global_position
	elif hit.has("normal"):
		at += hit.normal*0.153
	_quake(at,Tuning.f("combo.tremor.radius_m"),f.get_instance_id() if spec.form=="imbue" and f!=null else 0)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if h.kind!="burn" and h.momentum()>0.0:
		super(h,p)


func burst() -> void:
	_quake(feet_point(),float(cfg.burst_m))


func nova() -> void:
	_quake(feet_point(),float(cfg.ring_m))


func _build(at: Vector3) -> void:
	super(at)
	if is_instance_valid(slab) and spec.form=="wall" and not slab.hit.is_connected(_wall_hit):
		slab.hit.connect(_wall_hit)


func _wall_hit(prop: Breakable,at: Vector3,j: float,_dir: Vector3) -> void:
	if retired or rung or j<=0.0 or prop!=slab:
		return
	wall_due = at
	note("struck_wall",j)


func _sound_wall() -> void:
	if rung or not face_at.is_finite():
		return
	rung = true
	var side := flat_aim().cross(UP)
	for sign_: int in [-1,0,1]:
		_quake(face_at+side*dims.x*0.37*sign_+flat_aim()*0.265,float(cfg.gate_m)*1.33)


func crossing(f: Fighter,foot_: Vector3,rune_: bool) -> void:
	if not Line.standing(self,f).is_finite():
		return
	if rune_:
		_quake(foot_,Tuning.f("combo.tremor.radius_m"))
	elif spec.form=="wall":
		_sound_wall()


func _watch_floor() -> void:
	if wall_due.is_finite():
		_sound_wall()
		wall_due = Vector3.INF
	if warning.is_finite() and age>=float(cfg.windup_s):
		var at := warning
		warning = Vector3.INF
		_quake(at,float(cfg.raise_m))
		_build(at)
	super()


func _trip(f: Fighter,k: float) -> void:
	if Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or f.keep_feet_t>0.0:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := minf(Tuning.f("rune.control_max_s"),float(cfg.down_s)*k*clampf(home.room.dazes(f),0.0,1.0))
	if span<0.08 or not RuneTrap.claim_control(f,span):
		return
	if f is Creature:
		f.stagger = maxf(f.stagger,span)
	else:
		f.fall(span)
	note("stumbled",f.get_instance_id())


func _catch(q: Dictionary,old: float) -> void:
	for f: Fighter in others():
		if not eligible(f):
			continue
		var id := f.get_instance_id()
		if passed.has(id) or (int(q.only)!=0 and id!=q.only):
			continue
		var at := Line.standing(self,f)
		if not at.is_finite():
			continue
		var gap := flat_gap(f,q.a)
		if gap<old-0.18 or gap>float(q.now)+0.19:
			continue
		var front: Vector3 = q.a
		# A wall can conduct through its own sill. Adjacent stone
		# walls and pillars remain hard cover for this order.
		if is_instance_valid(slab) and spec.form in ["wall","raise"]:
			var sign_ := 1.0 if (at-face_at).dot(flat_aim())>=0.0 else -1.0
			front += flat_aim()*(sign_*(dims.z*0.5+0.09)-(q.a-face_at).dot(flat_aim()))
		if not Line.linked(self,front,at,0,0.0):
			continue
		passed[id] = true
		var scale := clampf(1.06-0.39*gap/float(q.r),0.59,1.0)
		if not struck.has(id):
			var p := ankle(f,q.a)
			if not is_instance_valid(p):
				continue
			var d := (at-front).slide(UP).normalized()
			if not knock(f,p,p.global_position,d,scale*Tuning.f("combo.payload_share")):
				continue
		_trip(f,scale)


func _topple(q: Dictionary,old: float) -> void:
	if tipped.size()>=int(cfg.props_n):
		return
	for prop: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(prop) or prop.broken or prop.masonry or is_instance_valid(prop.structure) or not court.is_ancestor_of(prop):
			continue
		if not prop.topples and "shelf" not in String(prop.model).to_lower():
			continue
		var box := Growth.box_of(prop)
		var foot_ := box.get_center()
		foot_.y = box.position.y
		var gap: float = (foot_-q.a).slide(UP).length()
		if gap<old-1.51 or gap>float(q.now)+0.21 or absf(foot_.y-q.a.y)>0.42:
			continue
		var kg := maxf(prop.litres_total*0.41,box.get_volume()*41.0)
		if kg<Tuning.f("combo.tremor.topple_mass_kg"):
			continue
		var d: Vector3 = q.a.direction_to(foot_).slide(UP).normalized()
		var sight := PhysicsRayQueryParameters3D.create(q.a+UP*0.21,foot_+UP*0.21,MASK,[prop.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			continue
		tipped[prop.get_instance_id()] = true
		prop.topples = true
		prop.collapse(foot_+UP*0.37,d if not d.is_zero_approx() else flat_aim(),budget*0.43)
		note("toppled",prop.pid)
		if tipped.size()>=int(cfg.props_n):
			return


func features(dt: float) -> void:
	var read := age>=next_prop
	if read:
		next_prop = age+0.068
	for q: Dictionary in waves.duplicate():
		var old := float(q.now)
		q.now = minf(float(q.r),old+dt*float(cfg.floor_mps))
		_catch(q,old)
		if read or q.now>=q.r:
			_topple(q,old)
			Line.loose(self,q.a,maxf(0.0,old-0.98),q.now,Vector3.ZERO,0.0,debris)
		if q.now>=q.r:
			waves.erase(q)


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	super(at,r)
	for q: Dictionary in waves.duplicate():
		var d: Vector3 = (at-q.a).slide(UP).normalized()
		if d.is_zero_approx():
			d = q.d
		var here: Vector3 = q.a+d*float(q.now)+UP*0.12
		if here.distance_to(at)<=r+0.36 and sees(here,at):
			waves.erase(q)
			note("scattered",at)


func lit_segment(_a: Vector3,_b: Vector3,_width: float,_skin: Fighter) -> void: pass


func busy() -> bool:
	return super() or not waves.is_empty()


func retire() -> void:
	waves.clear()
	super()


func traces(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in waves:
		Line.track(out,q,t,true)
	if warning.is_finite():
		var u := clampf(age/float(cfg.windup_s),0.0,1.0)
		for j in 5:
			var pos := warning+UP*(1.72*(1.0-u*u)+0.31*j+0.19)
			out.append(VoxelShape.cube(pos,0.397,Line.CLAY if j%2 else Line.OCHRE,0.0))
			out.append(VoxelShape.cube(pos-flat_aim()*0.21,0.079,Line.SKY,1.09))
	if face_at.is_finite() and not rung and spec.form=="wall":
		var d := flat_aim()
		for i in 7:
			var at := face_at+d.cross(UP)*(i-3)*0.46-d*0.215+UP*0.81
			Line.Ink.line(out,at,at+UP*(0.28+sin(t*5.2+i*0.76)*0.124),0.075,Line.MINT,1.05)
