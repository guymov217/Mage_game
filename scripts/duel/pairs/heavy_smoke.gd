extends "res://scripts/duel/pairs/sky_cast.gd"
## Gravity spends its blow on the marked column. A finite volume of smoke
## splits from that point, then samples the real floor under each branch.
## No repeated hits or blindness from the flowing part.
const INK := [Color("1a142b"),Color("302341"),Color("59345d"),Color("916594")]
const EDGE := Color("edac75")
var banks := []
var falls := []
var _flood := 0.0
var calm := false


func start() -> void:
	calm = is_instance_valid(court.hud) and court.hud.reduce_motion
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks":INK,"sparks":[EDGE],"light":INK[1],"n":11}


func contact(q: Dictionary,f: Fighter,late: bool) -> void:
	if late:
		return
	var centre: Vector3 = q.at+UP*1.94
	var p := brushes(f,centre,float(q.r)+1.39) if f is Creature else f.head
	if not is_instance_valid(p) or p.severed or p.missing:
		p = f.torso
	if not is_instance_valid(p) or not _clear(q,p.global_position):
		return
	var lp := p.to_local(centre).clamp(-p.half_ext,p.half_ext)
	lp.y = p.half_ext.y
	var pos := p.to_global(lp)
	if sees(pos,pos+UP*maxf(0.01,float(cfg.drop_m)-(pos.y-q.at.y))):
		_impact(f,p,pos,Vector3.DOWN,q.k,false)


func _open(q: Dictionary) -> void:
	if get_meta(&"rolled_receipt","")=="chaos+shadow" and get_parent().caught(q,false):
		return
	super(q)
	if not q.has("end"):
		return
	q.end = age+float(cfg.span_s)
	var n := 4 if spec.form in ["wall","nova","burst","beam"] else 8
	var dir := q.axis as Vector3
	_pour(q.at,dir,1.0,0,q.end)
	for i: int in n:
		var side := dir.rotated(UP,(i-1.5)*0.46 if spec.form=="wall" else i*TAU/float(n))
		var next := _step_to(q.at,side)
		if next.is_finite():
			_pour(next,side,0.88,2 if n==4 else 3,q.end)
	note("poured",q.at)


func refresh(_q: Dictionary,_dt: float,_read: bool) -> void:
	# Droplets can hide a late arrival but cannot hit that person again.
	pass


func _step_to(from: Vector3,d: Vector3) -> Vector3:
	var nose := from+d*float(cfg.step_m)
	var down := ground(nose,float(cfg.drain_m))
	if not down.is_finite() or down.y>from.y+0.046 or from.y-down.y>float(cfg.drain_m):
		return Vector3.INF
	# An open tread and then a vertical fall. Never smear the cloud
	# through a wall to a lower floor discovered behind that wall.
	var rim := nose+UP*0.148
	if not sees(from+UP*0.148,rim) or not sees(rim,down+UP*0.074):
		return Vector3.INF
	return down


func _pour(at: Vector3,dir: Vector3,depth: float,run: int,expires: float) -> void:
	for q: Dictionary in banks:
		if at.distance_squared_to(q.at)<0.089:
			q.depth = minf(1.0,float(q.depth)+depth*0.41)
			return
	if banks.size()>=int(cfg.max_cells):
		return
	banks.append({"at":at,"dir":dir,"depth":depth,"run":run,"end":expires,"born":age,"pale":-1.0})


func _flow(q: Dictionary) -> void:
	var density := Tuning.f("combo.heavy_smoke.density")
	var from: Vector3 = q.at
	var support := ground(from,float(cfg.drain_m))
	if not support.is_finite() or support.y>from.y+0.06:
		banks.erase(q)
		return
	if support.y<from.y-0.085:
		q.at = support
		falls.append({"a":from,"b":support,"born":age})
		return
	var best := Vector3.INF
	var d := Vector3.ZERO
	var score := -INF
	for i: int in [0,-1,1,-2,2]:
		var heading: Vector3 = q.dir.rotated(UP,0.741*i)
		var next := _step_to(from,heading)
		if not next.is_finite():
			continue
		var slope := (from.y-next.y)*density
		if int(q.run)<=0 and slope<0.04:
			continue
		var want := slope-0.018*absf(i)
		if want>score:
			best = next
			d = heading
			score = want
	if not best.is_finite():
		q.run = -1
		return
	var drop := from.y-best.y
	var frac := clampf(0.51+drop*density*0.65,0.43,0.93)
	var share := float(q.depth)*frac
	var hops := maxi(0,int(q.run)-1)
	q.depth = maxf(0.0,float(q.depth)-share)
	q.run = -1
	if drop>0.112:
		falls.append({"a":from,"b":best,"born":age})
		note("downhill",best)
	_pour(best,d,share,hops,q.end)


func after(_dt: float) -> void:
	while not falls.is_empty() and age-float(falls[0].born)>0.32:
		falls.pop_front()
	if age<_flood:
		return
	_flood = age+float(cfg.flood_s)*Tuning.f("combo.heavy_smoke.density")
	for q: Dictionary in banks.duplicate():
		if age>=float(q.end) or float(q.depth)<0.066:
			banks.erase(q)
		elif int(q.run)>=0:
			_flow(q)
		elif not ground(q.at,0.19).is_finite():
			q.run = 0


func _height(q: Dictionary) -> float:
	return float(cfg.waist_m)*sqrt(clampf(float(q.depth),0.0,1.0))


func obscures(a: Vector3,b: Vector3) -> bool:
	for q: Dictionary in banks:
		if age<float(q.pale) or age>=float(q.end):
			continue
		var base: Vector3 = q.at
		# Clip to this bank's actual depth first. The closest point in
		# plan view alone can lie above or below a bank the ray crosses.
		var lo := 0.0
		var hi := 1.0
		var dy := b.y-a.y
		if absf(dy)<0.00001:
			if a.y<base.y-0.052 or a.y>base.y+_height(q):
				continue
		else:
			var t0 := (base.y-0.052-a.y)/dy
			var t1 := (base.y+_height(q)-a.y)/dy
			lo = maxf(0.0,minf(t0,t1))
			hi = minf(1.0,maxf(t0,t1))
			if lo>hi:
				continue
		var first := a.lerp(b,lo).slide(UP)
		var last := a.lerp(b,hi).slide(UP)
		var foot := base.slide(UP)
		var nearest := first if first.is_equal_approx(last) else Geometry3D.get_closest_point_to_segment(foot,first,last)
		if nearest.distance_to(foot)<float(cfg.step_m)*0.84:
			return true
	return false


func hides_trace(viewer: Wizard,owner: Wizard) -> bool:
	return is_instance_valid(viewer) and is_instance_valid(owner) and viewer!=owner and obscures(viewer.tip(),owner.tip())


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	for q: Dictionary in banks:
		var centre: Vector3 = q.at+UP*_height(q)*0.5
		var pt := Geometry3D.get_closest_point_to_segment(centre,a,b)
		if pt.distance_to(centre)<width+0.56 and sees(pt,centre):
			q.pale = age+0.56
			note("lit",q.at)


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in banks.duplicate():
		var spot: Vector3 = q.at+UP*0.28
		if at.distance_to(spot)<r+0.58 and sees(at,spot):
			banks.erase(q)
			note("scattered",spot)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at+UP*0.8,r,null)
	if school in ["levitation","air"]:
		gust(at,r)
	super(school,at,r,energy,from)


func busy() -> bool:
	return super() or not banks.is_empty() or not falls.is_empty()


func retire() -> void:
	banks.clear()
	falls.clear()
	super()


func glows() -> Array:
	return []


func details(out: Array) -> void:
	var t := 0.0 if calm else age
	for q: Dictionary in marks:
		var u := clampf((age-float(q.born))/maxf(0.01,float(q.due)-float(q.born)),0.0,1.0)
		var top: Vector3 = q.at+UP*(float(cfg.drop_m)*(1.0-u*u*u)+0.18)
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/12.0)
			for n in 5:
				var a: Vector3 = q.at+UP*0.041+d*float(q.r)*(1.0-0.14*n)
				out.append(VoxelShape.cube(a,0.103,EDGE if n==0 else INK[n%2],0.18))
				out.append(VoxelShape.cube(top+d*(0.12*n)+UP*0.064*n,0.166,INK[(i+n)%3],0.0))
	for q: Dictionary in banks:
		if age<float(q.pale):
			continue
		var h := _height(q)
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP,i*2.41)
			for j in 3:
				var pos: Vector3 = q.at+d*(0.2+0.031*cos(t+i))+UP*h*(j+0.5)/3.0
				out.append(VoxelShape.cube(pos,minf(0.33,h*0.64),INK[(i+j)%3],0.0))
			var lip: Vector3 = q.at+d*0.26+UP*(h+0.035*cos(2.6*t+i))
			out.append(VoxelShape.cube(lip,0.107,INK[3],0.0))
	for q: Dictionary in falls:
		var rim: Vector3 = Vector3(q.b.x,q.a.y,q.b.z)
		for i in 11:
			out.append(VoxelShape.cube(rim.lerp(q.b,i/10.0)+UP*0.09,0.19,INK[i%3],0.0))
