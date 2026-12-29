extends "res://scripts/duel/pairs/force_order.gd"
## The existing force order owns the Ward, room cap, shove and wound.
## Each silhouette below is presentation. Only a real pane triggers a hit.
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const Snowglass := Color("fffef9")
const Violetglass := Color("c49aff")
const PrismWindow := Color("7552ce")
var reply := {}
var quiet := false
var circle_at := Vector3.INF


func start() -> void:
	quiet = is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Violetglass,PrismWindow],"light":Snowglass,"sparks":[Snowglass,Violetglass],"n":11}


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return spec.subject=="arcane" or not friend(f)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not super(f,p,at,d,k):
		return false
	if f is Creature or not friend(f):
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
	return true


func _send(d: Vector3,k: float) -> void:
	# The same physical carrier in either order. No separate authored
	# collision, roll, shadow, light or sound on any of its images.
	var p := throw_body("arcane",budget*k,_contact.bind(k),_empty,ev.tip,d,float(cfg.bolt_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.g = 0.0
	p.drag = 0.0
	p.kind = "blunt"
	p.can_sever = false
	p.set_meta(&"violet_share",k)
	travelling(p)


static func _empty(_time: float,_speed: float) -> Array:
	return []


func travelling(_p: SolidPieces.Piece) -> void: pass


func _watch() -> void:
	# A force pane strikes the near body, never the telekinetic
	# disarm routine's preference for the wand hand.
	var reach := float(cfg.rise_m) if spec.form=="raise" else float(cfg.pane_m)
	for site: Dictionary in sites.duplicate():
		if age>=spec.duration_s:
			sites.erase(site)
			continue
		if age<float(site.ready):
			continue
		var origin: Vector3 = site.at+UP*0.89
		for f: Fighter in others():
			if not _allowed(f) or _touched.has(f.get_instance_id()) or flat_gap(f,site.at)>reach:
				continue
			var p := brushes(f,origin,reach+0.56) if f is Creature else f.torso
			if not _live(p):
				continue
			var pt := skin_at(f,origin) if f is Creature else p.global_position
			if absf(pt.y-origin.y)>1.16 or not sees(origin,pt):
				continue
			var dir := (pt-origin).slide(UP)
			_touch(f,p,pt,dir if dir.length()>0.23 else flat_aim(),1.0)


func answer(h: HitEvent,p: VoxelPart) -> void:
	if reply.is_empty() and coat>0.0:
		reply = coat_hit(h,p.global_position)
		coat = 0.0


func _reply() -> void:
	if reply.is_empty():
		return
	var hit := reply
	reply = {}
	for f: Fighter in others():
		if not coat_from(f,hit) or not _allowed(f) or (not f is Creature and friend(f)):
			continue
		var point := skin_at(f,hit.at)
		if not sees(hit.at,point) or point.distance_to(hit.at)>float(cfg.coat_m):
			return
		var p := brushes(f,point,0.61) if f is Creature else f.torso
		if _live(p):
			_touch(f,p,point,point-hit.at,0.91)
		return


func advance(_dt: float) -> void:
	_reply()
	if age>0.59:
		circle_at = Vector3.INF


func stations(at: Vector3) -> void:
	circle_at = at


func active() -> bool:
	return not reply.is_empty() or circle_at.is_finite()


func clear_objects() -> void:
	reply.clear()
	circle_at = Vector3.INF


func _orb(out: Array,a: Vector3,d: Vector3,scale_: float) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var top := side.cross(d).normalized()
	out.append(VoxelShape.cube(a,0.231*scale_,Snowglass,1.38))
	for j in 10:
		var axis := side.rotated(d,TAU*j/10.0)
		out.append(VoxelShape.cube(a+axis*0.149*scale_,0.096*scale_,Violetglass if j%2 else Snowglass,1.18))
		if j%2:
			var tip := a-axis*0.063*scale_-d*0.51*scale_
			Etch.line(out,a+axis*0.19*scale_,tip,0.032*scale_,PrismWindow,0.74)
	for n: float in [-1.0,1.0]:
		var v: Vector3 = (side+top).normalized()*n
		Etch.line(out,a+v*0.19*scale_,a+v*0.291*scale_,0.044*scale_,Snowglass,1.52)


func _glyph(out: Array,a: Vector3,r: float,t: float) -> void:
	# Inlaid four-sided lens with a white keel over a folded star.
	var axis := flat_aim()
	for i in 4:
		var d := axis.rotated(UP,PI*0.5*i)
		var s := d.cross(UP)
		var tip := a+d*r*0.83+UP*(0.08+0.027*sin(t*4.17))
		for sign_: float in [-1.0,1.0]:
			var b := a+(d*0.29+s*sign_*0.31)*r+UP*0.078
			Etch.line(out,tip,b,0.073,Violetglass,1.08)
			Etch.line(out,b,a+d*r*0.13+UP*0.123,0.051,Snowglass,1.19)
			Etch.line(out,a+(d*0.58+s*sign_*0.31)*r+UP*0.048,tip+UP*0.125,0.047,PrismWindow,0.63)
	_orb(out,a+UP*0.278,UP,0.42)


func _panel(out: Array,a: Vector3,high: bool,t: float) -> void:
	var side := flat_aim().cross(UP)
	var h := 1.92 if high else 1.63
	var w := 0.46 if high else 0.36
	var center := a+UP*h*0.62
	for sign_: float in [-1.0,1.0]:
		var x := side*w*sign_
		var tip := a+x+UP*h
		Etch.line(out,a+x,tip,0.065,PrismWindow,0.71)
		Etch.line(out,tip,a+UP*(h+0.19),0.071,Violetglass,1.07)
		Etch.line(out,center+x,a+UP*0.34,0.048,Violetglass,0.85)
		Etch.line(out,center+x,a+UP*h,0.048,Snowglass,1.04)
		for i in 5:
			var u := fposmod(t*0.294+i*0.2,1.0)
			out.append(VoxelShape.cube(a+x*0.61+UP*(0.16+u*h*0.81),0.048,Snowglass,0.8))
	_orb(out,center,flat_aim(),0.61)


func stage(out: Array,delta: Vector3,t: float) -> void:
	if not ray.is_empty():
		var b: Vector3 = ray.to+delta
		var seam: Vector3 = ray.from
		for link: int in 9:
			Etch.line(out,seam.lerp(b,link/9.0),seam.lerp(b,(link+1)/9.0),0.079,Violetglass,1.17)
		Etch.line(out,ray.from+UP*0.023,b+UP*0.023,0.046,Snowglass,1.35)
		_orb(out,b,ray.dir,0.68)
	if not trap.is_empty():
		_glyph(out,trap.at+delta,float(trap.r),t)
	for site: Dictionary in sites:
		_panel(out,site.at+delta,spec.form=="raise",t)
	if circle_at.is_finite():
		var u := clampf(age/0.59,0.0,1.0)
		for j in 12:
			var d := flat_aim().rotated(UP,j*PI/6.0)
			var a := circle_at+delta+d*float(cfg.nova_m)*u
			var s := d.cross(UP)*0.21
			Etch.line(out,a-s,a+d*0.16,0.092*(1.0-u)+0.021,Snowglass,1.27)
			Etch.line(out,a+d*0.16,a+s,0.092*(1.0-u)+0.021,Violetglass,1.14)
	if coat>0.0 and is_instance_valid(source.torso):
		var around := source.torso.global_position+delta
		for j in 3:
			var d := flat_aim().rotated(UP,t*1.7+j*TAU/3.0)
			_orb(out,around+d*0.54+UP*0.17,d,0.45)


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.vel.is_zero_approx():
			_orb(out,p.pos,p.vel.normalized(),1.0)
	stage(out,Vector3.ZERO,t)
	for hit: Dictionary in prints:
		var u := clampf((age-float(hit.t))/0.36,0.0,1.0)
		for i in 9:
			var n := flat_aim().cross(UP).rotated(flat_aim(),TAU*i/9.0)
			var a: Vector3 = hit.at+n*(0.11+u*0.39)
			Etch.line(out,a,a+n*0.115,0.074*(1.0-u)+0.018,Snowglass if i%2 else Violetglass,1.32)
	picture(out,t)
