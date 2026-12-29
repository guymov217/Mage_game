extends "res://scripts/duel/pairs/shadow_bound.gd"
## Only a spent corpse or severed limb can leave a walking silhouette.
## The projection is a surface sample. There is no hittable mannequin.
var hunters := []
var raised := 0


func busy() -> bool:
	return super() or not hunters.is_empty()


func release_look() -> Dictionary:
	return {"chunks":[Night.INK[0],Night.INK[1],Fingers.BONE],"sparks":[],"light":Color.BLACK,"n":9}


func bolt() -> void:
	var p := throw_body("shadow",budget,_arrived.bind(1.0),_shade,ev.tip,ev.aim_dir,by_size("wisp_mps"))
	if p != null:
		Wisp.launch(self,p)


func _shade(t: float, speed: float) -> Array:
	var out := Night.wisp(t,speed,look,"necromancy",_quiet)
	Skull.draw(out,Vector3.FORWARD*0.11,Vector3.FORWARD,0.59,0.0,0.4,Night.INK[2])
	return out


func plume(q: Dictionary) -> void:
	if q.kind in ["floor","touch","nova","burst"]:
		q.end = age + 0.41
	if q.kind == "touch" and spec.form == "imbue":
		return
	if q.kind == "nova" and raised > 0:
		return
	var base: Vector3 = feet_point() if q.kind in ["nova","burst"] else q.foot
	if q.kind in ["wall","raise"]:
		q["wake"] = true
	else:
		_wake(base,q.kind)


func _upkeep(q: Dictionary) -> void:
	if q.get("wake",false) and age >= float(q.armed):
		q.wake = false
		_wake(q.foot,q.kind)


func _wake(at: Vector3, mode: String) -> void:
	var cap := Tuning.i("duel.max_summons") if mode in ["nova","burst","wall"] else 1
	if raised >= cap or not room_left():
		return
	for item: Dictionary in Plot.remains(court,at,float(cfg.stock_m)):
		var foot := ground(item.at)
		if not foot.is_finite() or Fingers.buried(self, foot) or Fingers.buried(self, item.at) or not Plot.unlit(self, foot) or not sees(at+UP*0.19,foot+UP*0.18):
			continue
		var slot := take_slot()
		if not is_instance_valid(slot):
			break
		if not Fingers.spend(item):
			release_slot(slot)
			continue
		var way := Vector3.ZERO
		if mode == "raise":
			way = _wall_ward(at,flat_aim())
		hunters.append({"at":foot,"n":UP,"slot":slot,"d":flat_aim(),"way":way,"born":age,"next":age,
			"anchor":at,"heel":mode=="coat","wall":mode=="raise","lane":mode=="wall",
			"end":age+float(cfg.shade_s),"trail":[foot],"target":null})
		raised += 1
		note("wraith",foot)
		cue("hand_out",foot)
		if raised >= cap:
			break
	if raised == 0:
		note("bare")


func _wall_ward(at: Vector3, forward: Vector3) -> Vector3:
	for s: Vector3 in [forward,forward.cross(UP),-forward.cross(UP),-forward]:
		var hit := _ray(at+UP*0.45, at+UP*0.45+s*1.52)
		if not hit.is_empty() and absf(float(hit.normal.y)) < 0.35:
			return s
	return Vector3.ZERO


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK))


func _select(g: Dictionary) -> Fighter:
	var chosen: Fighter = null
	var reach := float(cfg.ankle_m) if g.heel else float(cfg.seek_m)
	for f: Fighter in others():
		if not eligible(f) or attempted.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var at := sole(f)
		if not at.is_finite():
			continue
		var dist := (g.at as Vector3).distance_to(at)
		if dist <= reach and (not g.lane or near_flat(g.anchor,at,1.64)) and sees(g.at+g.n*0.11,at+UP*0.12):
			reach = dist
			chosen = f
	return chosen


func _walk(g: Dictionary, target: Vector3, dt: float) -> bool:
	var normal: Vector3 = g.n
	var pos: Vector3 = g.at
	var d := (target-pos).slide(normal)
	if d.length() < 0.051:
		return not _ray(pos+normal*0.14,pos-normal*0.21).is_empty()
	var stride := d.limit_length(float(cfg.crawl_mps) * dt)
	var start := pos+normal*0.076
	var head := start+stride
	var side := _ray(start,head+stride.normalized()*0.069)
	if not side.is_empty():
		if absf(float(side.normal.y)) > 0.62 and side.normal.y < 0.0:
			return false
		g.n = side.normal
		g.at = side.position
		g.d = normal
		return true
	var support := _ray(head+normal*0.019,head-normal*0.31)
	if support.is_empty():
		return false
	g.n = support.normal
	g.at = support.position
	g.d = stride.normalized()
	return true


func _lose(g: Dictionary, reason: String) -> void:
	if is_instance_valid(g.slot):
		release_slot(g.slot)
	hunters.erase(g)
	note("faded",reason)


func evicted(slot: Node) -> void:
	for g: Dictionary in hunters.duplicate():
		if g.slot == slot:
			_lose(g,"cap")
	super(slot)


func work(dt: float) -> void:
	super(dt)
	for g: Dictionary in hunters.duplicate():
		if age > float(g.end) or not is_instance_valid(g.slot) or not is_instance_valid(source) or not source.alive:
			_lose(g,"time")
			continue
		if age >= float(g.next):
			g.next = age + float(cfg.step_s)
			if not Plot.unlit(self,g.at+g.n*0.055):
				_lose(g,"light")
				continue
			g.target = _select(g)
			g.trail.append(g.at)
			if g.trail.size()>9:
				g.trail.pop_front()
		var aim: Vector3 = g.anchor
		if g.heel:
			aim = feet_point() - Vector3(sin(ev.caster.face_yaw),0,cos(ev.caster.face_yaw)) * 0.57
		if g.wall and not (g.way as Vector3).is_zero_approx() and age - float(g.born) < 0.89:
			aim = g.anchor + UP * float(cfg.climb_m) if absf(float(g.n.y)) < 0.46 else g.anchor + g.way * 1.56
			if not _walk(g,aim,dt):
				_lose(g,"edge")
			continue
		var f: Fighter = g.target if is_instance_valid(g.target) else null
		if f != null and eligible(f):
			var at := sole(f)
			if at.is_finite():
				aim = at
				if (g.at as Vector3).distance_to(at) < float(cfg.ankle_m) and age-float(g.born) >= 0.19 and Plot.unlit(self,at):
					if tether(f,at,float(cfg.jaw_s)*Tuning.f("combo.payload_share"),[Night.INK[0],Night.INK[1],Fingers.BONE],g.slot):
						hunters.erase(g)
						continue
		if not _walk(g,aim,dt):
			_lose(g,"edge")


func dispel(a: Vector3, b: Vector3, width: float) -> void:
	super(a,b,width)
	for g: Dictionary in hunters.duplicate():
		var p := Geometry3D.get_closest_point_to_segment(g.at,a,b)
		if p.distance_to(g.at) < width + 0.39 and sees(p,g.at+g.n*0.05):
			_lose(g,"cleared")


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	dispel(a,b,width)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school in ["light","life"]:
		dispel(at,at+UP*0.07,r)


func retire() -> void:
	hunters.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in mounts:
		var at: Vector3 = q.foot + UP*0.064
		var k := 1.0 if age >= float(q.armed) else 0.42
		for i in 13:
			var d := flat_aim().rotated(UP,-0.91+0.14*i)
			out.append(VoxelShape.cube(at+d*0.48,0.135,Night.INK[0],0.0))
			out.append(VoxelShape.cube(at+d*0.53+UP*0.076,0.053,Fingers.BONE,k*0.26))
	for g: Dictionary in hunters:
		var n: Vector3 = g.n
		var f: Vector3 = (g.d as Vector3).slide(n).normalized()
		if f.is_zero_approx():
			f = Vector3.RIGHT.slide(n).normalized() if absf(n.x)<0.7 else Vector3.FORWARD
		var s := n.cross(f)
		var at: Vector3 = g.at + n * 0.085
		for i: int in g.trail.size():
			out.append(VoxelShape.cube(g.trail[i] + n*0.05,0.063+0.017*i,Night.INK[0],0.0))
		var phase := 0.0 if _quiet else (age - float(g.born))*10.0
		for side: float in [-1.0,1.0]:
			var elbow := at - f * (0.25+0.16*sin(phase)*side) + s*side*0.42
			Night.LINE.line(out,at-f*0.17,elbow,0.13,Night.INK[0],0.0)
			var palm := elbow + f*(0.35+0.09*cos(phase)*side)
			Night.LINE.line(out,elbow,palm,0.118,Night.INK[1],0.0)
			for j in 4:
				Night.LINE.line(out,palm,palm+f*(0.189-0.014*j)+s*(j-1.5)*0.09,0.058,Fingers.JOINT,0.0)
			for i in 5:
				Night.LINE.line(out,at-f*(i*0.114+0.17),at-f*(i*0.14+0.18)+s*side*(0.22-0.022*i),0.112,Night.INK[1],0.0)
		for i in 14:
			var p := f*cos(TAU*i/14.0)+s*sin(TAU*i/14.0)
			out.append(VoxelShape.cube(at+p*0.137,0.131,Night.INK[0],0.0))
		for side: float in [-1.0,1.0]:
			out.append(VoxelShape.cube(at + n*0.071 + f*0.064 + s*side*0.083,0.061,Fingers.IVORY,0.19))
