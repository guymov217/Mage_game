extends "res://scripts/duel/pairs/amber_contact.gd"
## The arcane skin is a swept capsule, active in both directions.
## Walk through freely. A projectile can cross the whole diameter in
## one tick, so endpoint containment alone is insufficient.
const IRIS := Color("ac86fa")
const INK := Color("463a78")
var watch: SolidPieces


func start() -> void:
	watch = court.solid
	super()


func release_look() -> Dictionary:
	return {"chunks":[INK,IRIS],"light":HONEY,"sparks":[PEARL,IRIS],"n":14}


func _pocket(a: Vector3,b: Vector3) -> Dictionary:
	var q := super(a,b)
	if not q.is_empty():
		q.end = age+float(cfg.window_s)*Tuning.f("spell.arcane_payload_power")
		q["seal"] = age+(float(q.end)-age)*Tuning.f("combo.payload_share")
		if is_instance_valid(watch) and self not in watch.blade_walls:
			watch.blade_walls.append(self)
		note("skin",a)
	return q


func _inside(q: Dictionary,pt: Vector3) -> bool:
	return pt.distance_squared_to(closest(q,pt))<float(q.r)*float(q.r)


func _cross(q: Dictionary,a: Vector3,b: Vector3) -> float:
	if a.is_equal_approx(b):
		return INF
	var within := _inside(q,a)
	var hi := 1.0
	var lo := 0.0
	if within and _inside(q,b):
		return INF
	if not within and not _inside(q,b):
		var pt: Vector3
		if q.a==q.b:
			pt = Geometry3D.get_closest_point_to_segment(q.a,a,b)
		else:
			pt = Geometry3D.get_closest_points_between_segments(a,b,q.a,q.b)[0]
		if not _inside(q,pt):
			return INF
		hi = clampf(a.distance_to(pt)/a.distance_to(b),0.0,1.0)
	for i in 11:
		var mid := (hi+lo)*0.5
		if _inside(q,a.lerp(b,mid))==within:
			lo = mid
		else:
			hi = mid
	return hi


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	var cut := {}
	if retired or p.state!=SolidPieces.FLY or motion.is_zero_approx():
		return cut
	for q: Dictionary in pockets:
		if age>=float(q.seal):
			continue
		var t := _cross(q,p.pos,p.pos+motion)
		if t>=float(cut.get("fraction",2.0)):
			continue
		var at := p.pos+motion*t
		var mid := closest(q,at)
		if not sees(mid,at):
			continue
		var n := mid.direction_to(at)
		if n.dot(motion)>0.0:
			n = -n
		cut = {"curtain":self,"fraction":t,"at":at,"n":n,"zone":q}
	return cut


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or not is_instance_valid(watch) or p.state!=SolidPieces.FLY or not pockets.has(cut.zone) or age>=float(cut.zone.seal):
		return false
	if p.school=="space":
		cut.zone.seal = age
		note("unbound",cut.at)
		return false
	if p.school=="chaos":
		cancel(cut.at,0.16,"chaos")
		return false
	watch.cut_at_curtain(p,cut.at,cut.n)
	note("caught",cut.at)
	splash(cut.at,cut.n,8,1.82,0.056,[IRIS,HONEY,PEARL])
	return true


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="space":
		for q: Dictionary in pockets:
			var mid := closest(q,at)
			if age<float(q.seal) and mid.distance_to(at)<=float(q.r)+r and sees(mid,at):
				q.seal = age
				note("unbound",at)
	super(school,at,r,energy,from)


func advance(dt: float) -> void:
	super(dt)
	if is_instance_valid(watch) and not pockets.any(func(q):return age<float(q.seal)):
		watch.blade_walls.erase(self)


func clear_objects() -> void:
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	super()


func picture(out: Array,t: float) -> void:
	# A violet padlock marks the brief projectile seal, separate from the slow.
	if spec.form=="wall" and not retired:
		var across := flat_aim().cross(UP)
		for field: Dictionary in pockets:
			if age>=float(field.seal):
				continue
			var latch: Vector3 = field.a+UP*0.27
			for level in 4:
				var bar := latch+UP*(level-2)*0.136
				Ink.line(out,bar-across*0.336,bar+across*0.401,0.147,INK,0.31)
			for sign_: float in [-1.0,1.0]:
				var foot := latch+across*sign_*0.224
				var bend := foot+UP*0.534
				Ink.line(out,foot,bend,0.127,IRIS,0.84)
				Ink.line(out,bend,latch+UP*0.68,0.129,IRIS,0.91)
			out.append(VoxelShape.cube(latch-flat_aim()*0.122,0.167,HONEY,0.92))
	for q: Dictionary in pockets:
		if age>=float(q.seal):
			continue
		var c: Vector3 = q.a.lerp(q.b,0.5)
		var axis := flat_aim() if q.a==q.b else (q.a as Vector3).direction_to(q.b)
		var side := axis.cross(UP).normalized()
		if side.is_zero_approx():
			side = Vector3.RIGHT
		for i in 16:
			var d := side.rotated(axis,i*TAU/16.0+t*0.23)
			var mid: Vector3 = c+d*float(q.r)
			var top: Vector3 = q.b+d*float(q.r)*0.85+axis*float(q.r)*0.53
			var low: Vector3 = q.a+d*float(q.r)*0.85-axis*float(q.r)*0.53
			Ink.line(out,mid,top,0.046,IRIS,0.75)
			Ink.line(out,mid,low,0.046,IRIS,0.75)
			out.append(VoxelShape.cube(mid,0.109,PEARL if i%3==0 else INK,0.94))
