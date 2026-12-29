extends "res://scripts/duel/pairs/shadow_bound.gd"
## Pale leaves occupy actual connected floor. A hot or lit step kills a
## runner at the boundary. A soft grip never teleports a boot to a root.
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
const STEM := Color("397765")
const BUD := Color("d9ffd8")
const LEAF := Color("7fe0ab")
var vines := []
var tended := false
var next_care := 0.0


func busy() -> bool:
	return super() or not vines.is_empty()


func bolt() -> void:
	var p := throw_body("shadow",budget,_arrived.bind(1.0),_shoot,ev.tip,ev.aim_dir,by_size("wisp_mps"))
	if p != null:
		Wisp.launch(self,p)


func _shoot(t: float,speed: float) -> Array:
	var out := []
	for i in 19:
		var u := i/18.0
		var a := TAU*u + (0.0 if _quiet else t*3.9)
		var branch := Vector3(cos(a),sin(a),0)
		var p := Vector3.BACK * (u*minf(speed*t+0.16,1.33)-0.18) + branch*0.089
		out.append(VoxelShape.cube(p,0.162-u*0.106,Night.INK[i%3],0.0))
		if i%3==0:
			var l := p + branch*0.14 + Vector3.BACK*0.092
			Night.LINE.line(out,p,l,0.072,LEAF if look.bright else STEM,0.0)
			out.append(VoxelShape.cube(l,0.061,BUD,0.0))
		if look.haze and i%2==0:
			out.append(VoxelShape.cube(p+branch*0.079,0.059,Night.INK[3],0.0))
	return out


func _tend(f: Fighter, at: Vector3) -> bool:
	if tended or not Stitch.friendly(self,f):
		return false
	var base := sole(f)
	if not base.is_finite() or not Plot.unlit(self,base):
		return false
	for p: VoxelPart in Stitch.wounds(f,at):
		if Stitch.close(p):
			tended = true
			note("stitch",f.get_instance_id())
			splash(p.global_position,UP,11,1.33,0.041,[LEAF,BUD],0.26)
			return true
	return false


func touch_body(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float) -> void:
	if Stitch.friendly(self,f):
		_tend(f,at)
		return
	super(f,p,at,way,k)


func plume(q: Dictionary) -> void:
	if q.kind == "coat":
		_tend(source,q.at)
		return
	if q.kind == "touch" and spec.form in ["imbue","wall","raise","nova","burst"]:
		return
	if q.kind in ["floor","touch","nova","burst"]:
		q.end = age + 0.37
	if q.kind in ["wall","raise"]:
		q["seed"] = true
		return
	if q.kind == "burst":
		for i: int in [-1,0,1]:
			var spot := ground(q.foot+flat_aim().rotated(UP,float(i)*0.69)*0.46)
			_plant(spot)
	else:
		_plant(q.foot)


func _upkeep(q: Dictionary) -> void:
	if q.get("seed",false) and age >= float(q.armed):
		q.seed = false
		_plant(q.foot)


func _plant(spot: Vector3) -> void:
	if not spot.is_finite() or vines.size()>=8:
		return
	if not Plot.unlit(self,spot):
		note("scorched",spot)
		return
	vines.append({"tip":spot,"path":[spot],"start":age,"end":age+float(cfg.grow_s),
		"next":age,"reach":0.0,"left":0.0,"target":null})
	note("sprout",spot)


func _foe_for(spot: Vector3) -> Fighter:
	var best: Fighter = null
	var dist := float(cfg.seek_m)
	for f: Fighter in others():
		if not eligible(f) or attempted.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var at := sole(f)
		if not at.is_finite() or spot.distance_to(at) > dist or not sees(spot+UP*0.095,at+UP*0.095):
			continue
		dist = spot.distance_to(at)
		best = f
	return best


func _grow(v: Dictionary,dt: float) -> void:
	if age >= float(v.end) or float(v.reach) >= float(cfg.seek_m):
		vines.erase(v)
		return
	if age>=float(v.next):
		v.next = age + float(cfg.step_s)
		if not Plot.unlit(self,v.tip) or not Plot.unlit(self,v.path[0]):
			_cut(v)
			return
		v.target = _foe_for(v.tip)
	if not is_instance_valid(v.target) or not eligible(v.target):
		return
	var at := sole(v.target)
	if not at.is_finite():
		return
	var delta: Vector3 = at - v.tip
	if delta.length() < float(cfg.ankle_m) * 0.63:
		if not attempted.has(v.target.get_instance_id()) and Plot.unlit(self,at) and Plot.unlit(self,at.lerp(v.tip,0.5)):
			if tether(v.target,at,float(cfg.tend_s),[STEM,LEAF,BUD]):
				v.end = age+0.21
				v.target = null
		return
	v.left += Tuning.f("combo.night_vine.grow_mps") * dt
	if v.left < 0.124:
		return
	var a: Vector3 = v.tip
	var d := delta.slide(UP).limit_length(minf(0.2,float(v.left)))
	var to := ground(a+d+UP*0.17)
	v.left = 0.0
	if not to.is_finite() or absf(to.y-a.y)>0.17 or not sees(a+UP*0.092,to+UP*0.092) or not Plot.unlit(self,to):
		_cut(v)
		return
	v.tip = to
	v.path.append(to)
	v.reach += to.distance_to(a)
	if v.path.size()>48:
		v.path.pop_front()


func _cut(v: Dictionary) -> void:
	vines.erase(v)
	note("wither",v.tip)
	splash(v.tip,UP,7,0.92,0.043,[Night.INK[1],STEM])


func work(dt: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			var hit := meet_friend(p)
			if not hit.is_empty() and sees(p.pos,hit.at):
				_tend(hit.fighter,hit.at)
	super(dt)
	for v: Dictionary in vines.duplicate():
		_grow(v,dt)
	if not tended and age>=next_care:
		next_care = age+0.096
		if coat>0.0:
			_tend(source,source.torso.global_position)
		elif rise.is_finite() and age>=float(cfg.arm_s):
			for f: Fighter in Growth.bodies():
				if Stitch.friendly(self,f) and near_flat(rise,f.torso.global_position,float(cfg.care_m)) and sees(rise+UP*0.13,f.torso.global_position):
					if _tend(f,rise):
						break


func dispel(a: Vector3,b: Vector3,width: float) -> void:
	super(a,b,width)
	for v: Dictionary in vines.duplicate():
		for p: Vector3 in v.path:
			var pt := Geometry3D.get_closest_point_to_segment(p,a,b)
			if pt.distance_to(p)<=width+0.17 and sees(pt,p+UP*0.05):
				_cut(v)
				break
	for q: Dictionary in mounts:
		var close := Geometry3D.get_closest_point_to_segment(q.foot,a,b)
		if close.distance_to(q.foot) <= width+0.22:
			q.alive = false
			if q.kind == "raise":
				rise = Vector3.INF
			elif q.kind == "coat":
				coat = 0.0
	if not trap.is_empty() and Geometry3D.get_closest_point_to_segment(trap.at,a,b).distance_to(trap.at)<width+0.29:
		trap.clear()


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	super(a,b,r,skin)
	dispel(a,b,r)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school in ["fire","light"] and not retired:
		dispel(at,at+UP*0.093,r)


func retire() -> void:
	vines.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in mounts:
		var at: Vector3 = q.foot+UP*0.094
		var h := 1.74 if q.kind=="raise" else (1.04 if q.kind=="wall" else 0.28)
		var k := 0.31 if age < float(q.armed) else 1.0
		var axis := flat_aim().cross(UP)
		for i in 13:
			var u := i/12.0
			var p := at+UP*(h*k*u)+axis*0.13*sin(TAU*u)
			out.append(VoxelShape.cube(p,0.13,Night.INK[i%3],0.0))
			if i%3==0:
				var a := p+axis*(0.22 if i%2==0 else -0.22)+UP*0.15
				Night.LINE.line(out,p,a,0.083,STEM,0.0)
				out.append(VoxelShape.cube(a,0.083,BUD,0.35))
	for v: Dictionary in vines:
		var path: Array = v.path
		for j in range(1,path.size()):
			var p: Vector3 = path[j]+UP*0.065
			var d: Vector3 = (path[j]-path[j-1]).normalized()
			var l := d.cross(UP) * (1.0 if j%2==0 else -1.0)
			Night.LINE.line(out,path[j-1]+UP*0.065,p,0.084,STEM,0.05)
			if j%2==0:
				var sway := 0.0 if _quiet else 0.047*sin(age*3.7+j)
				var end_pt := p+l*(0.18 if j%4==0 else -0.18)+UP*(0.15+sway)-d*0.082
				Night.LINE.line(out,p,end_pt,0.064,LEAF,0.27)
				out.append(VoxelShape.cube(end_pt,0.052,BUD,0.47))
		for i in 5:
			var tip: Vector3 = v.tip+UP*0.094+Vector3.RIGHT.rotated(UP,TAU*i/5.0)*0.087
			out.append(VoxelShape.cube(tip,0.093,BUD,0.68))
