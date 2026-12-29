extends "res://scripts/duel/pairs/silent_edge.gd"
## One landed edge fixes each cuff to its own part. Only an upward
## speed crossing can spend a scratch. The scratch can never plant.
const Leaf := preload("res://scripts/duel/pairs/grove_art.gd")
var cuffs := []
var issued := {}
var scratching := false


func release_look() -> Dictionary:
	return {"chunks":[Art.GOLD,Leaf.BARK[2]],"sparks":[Art.HOT,Leaf.LEAVES[2]],"light":PALE,"n":15}


func _drawing() -> Callable:
	return _crescent


func _crescent(t: float,speed: float,turn: float,half_m: float) -> Array:
	var out := Art.flying(t,speed,turn,half_m)
	var e := Art.edge(Vector3.FORWARD,turn)
	for i in range(-5,6):
		var u := i*0.2
		var p := e*half_m*u*1.43+Vector3.BACK*(0.089+0.108*u*u)
		out.append(VoxelShape.cube(p,0.047,Leaf.BARK[posmod(i,4)],0.29))
		if i%2==0:
			Ink.line(out,p,p+Vector3.BACK*0.083,0.032,Leaf.LEAVES[3])
	return out


func _snag(h: HitEvent,sleeve: VoxelPart) -> void:
	if not h.has_meta(&"cuff_nick"):
		super(h,sleeve)


func _prepare(h: HitEvent) -> void:
	if not scratching:
		super(h)
		return
	h.can_sever = false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"depth_k",float(cfg.depth[0])*0.47)
	h.set_meta(&"cuff_nick",true)


func _slice(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,turn := 0.0) -> void:
	if not _enemy(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	if spec.form in ["nova","rune"] and not f is Creature:
		var shins := RuneTrap.shins_of(f)
		for leg_: VoxelPart in shins:
			if is_instance_valid(leg_) and not leg_.severed and not leg_.missing and sees(at,leg_.global_position):
				super(f,leg_,leg_.global_position,way,0.31,turn)
		return
	if spec.form=="burst" and not f is Creature:
		var best := INF
		var chosen := p
		for limb: VoxelPart in f.parts:
			if limb.severed or limb.missing or issued.has(limb.get_instance_id()) or limb==f.head:
				continue
			var gap := limb.global_position.distance_to(at)
			if gap<best and gap<0.59 and sees(at,limb.global_position):
				best = gap
				chosen = limb
		p = chosen
		at = p.global_position
	if spec.form!="beam" and issued.has(p.get_instance_id()):
		return
	issued[p.get_instance_id()] = true
	super(f,p,at,way,minf(k*0.64,0.19 if spec.form=="wall" else 0.64),turn)


func _curtain() -> void:
	for f: Fighter in others():
		if not _enemy(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.severed or p.missing or issued.has(p.get_instance_id()):
				continue
			for foot: Vector3 in posts:
				var at := foot+UP*clampf(p.global_position.y-foot.y,0.11,float(cfg.wall_high_m))
				if at.distance_to(p.global_position)>float(cfg.wall_half_m)*0.54 or not sees(at,p.global_position):
					continue
				_slice(f,p,p.global_position,flat_aim(),0.29)
				break


func delivered(f: Fighter,p: VoxelPart,h: HitEvent) -> void:
	if scratching or not _enemy(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return
	for old: Dictionary in cuffs:
		if old.p==p:
			old.long = minf(1.0,float(old.long)+0.33)
			return
	var local := p.to_local(h.point).clamp(-p.half_ext,p.half_ext)
	var duration := Tuning.f("combo.thorn_cuff.duration_s")*clampf(home.room.dazes(f),0.0,1.0)
	if duration<=0.0:
		return
	var q := {"f":f,"p":p,"local":local,"born":age,"end":age+duration,"next":age+float(cfg.wait_s),
		"ready":false,"long":0.67 if spec.form=="beam" else 0.0,"hits":0,"flash":-1.0}
	cuffs.append(q)
	note("cuffed",p)
	cue("root_snap",h.point)


func _speed(q: Dictionary) -> Vector3:
	var p: VoxelPart = q.p
	return p.linear_velocity+p.angular_velocity.cross(p.global_basis*q.local)


func _nick(q: Dictionary,v: Vector3) -> void:
	var p: VoxelPart = q.p
	var a := p.to_global(q.local)
	scratching = true
	var h := blow(q.f,p,a,-v.normalized(),budget*float(cfg.scratch_k)*Tuning.f("combo.payload_share"),"blades","cut")
	scratching = false
	if h==null:
		return
	q.hits += 1
	q.flash = age
	note("rasp",p)
	note("nicks",q.hits)
	splash(a,-v.normalized(),6,1.17,0.045,[WINE,Color("ff7148")],0.54)
	cue("impact_blades_body",a)


func animate(_dt: float) -> void:
	for q: Dictionary in cuffs.duplicate():
		if age>=float(q.end) or not _enemy(q.f) or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.missing or q.p.severed:
			cuffs.erase(q)
			continue
		var v := _speed(q)
		var gate := Tuning.f("combo.thorn_cuff.speed_mps")
		if v.length()<=gate*float(cfg.reset_k):
			q.ready = true
		elif v.length()>gate:
			if q.ready and age>=float(q.next):
				q.next = age+float(cfg.limit_s)
				_nick(q,v)
			q.ready = false


func _drop(q: Dictionary,reason: String) -> void:
	cuffs.erase(q)
	var at: Vector3 = q.p.to_global(q.local)
	splash(at,UP,9,1.43,0.057,Leaf.FIRE if reason=="burnt" else Leaf.LEAVES)
	note(reason,q.p)


func flame(at: Vector3,r: float) -> void:
	for q: Dictionary in cuffs.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.local))<=r+float(cfg.rim_m):
			_drop(q,"burnt")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in cuffs.duplicate():
		if not is_instance_valid(q.p):
			continue
		var at: Vector3 = q.p.to_global(q.local)
		if Geometry3D.get_closest_point_to_segment(at,a,b).distance_to(at)<=r+float(cfg.rim_m):
			_drop(q,"cut_free")


func busy() -> bool:
	return super() or not cuffs.is_empty()


func dismiss() -> void:
	cuffs.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in cuffs:
		if not is_instance_valid(q.p):
			continue
		var p: VoxelPart = q.p
		var open := smoothstep(0.0,0.19,age-float(q.born))
		var n := 14+int(14.0*float(q.long))
		var last := Vector3.INF
		for i: int in n+1:
			var u := float(i)/n
			var a := TAU*i/14.0*open
			var y := clampf(q.local.y*0.45+(u-0.5)*(0.06+q.long*0.41),-p.half_ext.y,p.half_ext.y)
			var d := Vector3(sin(a),0.0,cos(a))
			var local := d*(p.half_ext+Vector3.ONE*0.031)+UP*y
			var site := p.to_global(local)
			if last.is_finite():
				Ink.line(out,last,site,0.046,WINE if age-float(q.flash)<0.16 else Leaf.BARK[i%4])
			if i%2==0:
				var thorn := site+p.global_basis*(d*0.085+UP*0.043)
				Ink.line(out,site,thorn,0.031,Leaf.LEAVES[2],0.52)
				out.append(VoxelShape.cube(thorn,0.034,Art.HOT,0.87))
			last = site
