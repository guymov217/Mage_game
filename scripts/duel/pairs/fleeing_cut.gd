extends "res://scripts/duel/pairs/silent_edge.gd"
## A pursuit target leaves the confirmed cut. Blood from the image is
## drawn only in the air. No new wound, decal or detached limb exists.
var echoes := {}
var runners := []
var counts := {}


func _direction(f: Fighter,h: HitEvent,index: int) -> Vector3:
	var d := SpellHits.edge_line(h,-h.normal).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim().cross(UP)
	match spec.form:
		"nova":
			d = (f.torso.global_position-feet_point()).slide(UP).normalized()
		"rune":
			d = -f.torso.linear_velocity.slide(UP).normalized()
		"beam":
			if not last_swing.is_zero_approx():
				d = last_swing
		"burst":
			d = d.rotated(UP,index*TAU/3.0)
	return d if not d.is_zero_approx() else -flat_aim()


func delivered(f: Fighter,p: VoxelPart,h: HitEvent) -> void:
	if Reveal.marked(f) or not is_instance_valid(f.torso):
		return
	var id := f.get_instance_id()
	var n := int(counts.get(id,0))
	if n>=int(3 if spec.form=="burst" else 1):
		return
	var image := Echo.new()
	var span := Tuning.f("combo.illusion.swap_s")
	var at := f.torso.global_position
	var base := ground(at)
	if not base.is_finite():
		image.free()
		return
	var q := {}
	if n==0:
		if not Echo.offer(self,f,at,span,image):
			image.free()
			return
		q = echoes[id]
	else:
		if not echoes.has(id):
			image.free()
			return
		add_child(image)
		image.place(f,at,span)
		q = {"id":id,"f":f,"image":image,"at":at,"born":age,"end":age+span}
	q.primary = n==0
	q.height = at.y-base.y
	q.d = _direction(f,h,n)
	q.local = h.point-at
	q.start = at
	q.travel = 0.0
	q.limb = p
	runners.append(q)
	counts[id] = n+1
	note("sweep",q.d)
	note("runner",id)


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return Echo.draw_aim(self,f,origin)


func _drop(q: Dictionary) -> void:
	runners.erase(q)
	if q.primary:
		Echo.strip(self,q)
	elif is_instance_valid(q.image):
		q.image.hide()
		q.image.queue_free()


func _run(q: Dictionary,dt: float) -> void:
	if not Echo.live(self,q) or not echoes.has(q.id):
		_drop(q)
		return
	var at: Vector3 = q.at
	var pace := float(cfg.pace_mps)*clampf(spec.power*Tuning.f("combo.payload_share"),0.68,1.0)
	if spec.form=="imbue":
		pace *= 0.44
	var step := minf(float(cfg.run_m)-float(q.travel),pace*dt)
	if step<=0.0:
		return
	var next: Vector3 = at+q.d*step
	var foot := ground(next)
	if not foot.is_finite() or absf(foot.y+float(q.height)-at.y)>0.27:
		_drop(q)
		return
	next.y = foot.y+float(q.height)
	if not sees(at,next) or not sees(at-UP*0.46,next-UP*0.46):
		_drop(q)
		return
	q.at = next
	q.travel += step
	q.image.global_position = next
	q.image.track(float(q.end)-age)


func animate(dt: float) -> void:
	for q: Dictionary in runners.duplicate():
		_run(q,dt)


func shine(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	for q: Dictionary in runners.duplicate():
		var point := Geometry3D.get_closest_point_to_segment(q.at,a,b) if not a.is_equal_approx(b) else a
		if q.f==skin or (point.distance_to(q.at)<=r+0.69 and sees(point,q.at)):
			_drop(q)


func dismiss() -> void:
	for q: Dictionary in runners.duplicate():
		_drop(q)


func busy() -> bool:
	return super() or not runners.is_empty()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in runners:
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.at+q.local
		var floor_y := float(q.at.y)-float(q.height)
		for j in 9:
			var u := fposmod(j*0.41+t*1.93,1.0)
			var drop: Vector3 = a-q.d*(u*0.42)+UP*(0.21*u-1.47*u*u)
			if drop.y>floor_y+0.104:
				out.append(VoxelShape.cube(drop,0.058*(1.0-u),WINE,0.43))
		if q.primary:
			for i in 12:
				var phi := t*2.89+float(i)*2.4
				var d := flat_aim().rotated(UP,phi)
				var mote: Vector3 = q.f.torso.global_position+d*0.368+UP*(sin(1.4*phi)*0.69)
				Ink.line(out,mote,mote+UP*0.133,0.037,IRIS)
		if spec.form=="imbue":
			for j in 4:
				var finger: Vector3 = a+UP*(j-1.5)*0.057
				Ink.line(out,finger,finger+q.d*(0.126+0.065*sin(13.0*t+j)),0.043,PALE)
