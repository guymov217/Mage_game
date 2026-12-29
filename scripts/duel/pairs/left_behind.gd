extends "res://scripts/duel/pairs/twin_quarry.gd"
## Lock the wearing pose before the shove moves the skeleton. No
## homing system ever receives a new damageable or friendly fighter.


func _stand(f: Fighter) -> void:
	if exposed or not is_instance_valid(f) or not is_instance_valid(f.torso) or not f.alive:
		return
	var image := Echo.new()
	var span := float(cfg.copy_s)*Tuning.f("combo.payload_share")
	var at := f.torso.global_position
	if not Echo.offer(self,f,at,span,image,true):
		image.free()
		return
	note("abandoned",at)


func on_thump(f: Fighter) -> void:
	if spec.form!="burst":
		_stand(f)


func burst() -> void:
	_stand(source)
	super()
	if source.on_ground and source.state=="stand" and not is_instance_valid(source.grabbed_by):
		hop_end = age+float(cfg.step_s)


func features(dt: float) -> void:
	for q: Dictionary in echoes.values():
		if not Echo.live(self,q):
			Echo.strip(self,q)
			continue
		q.image.track(float(q.end)-age)
	if age>=hop_end:
		return
	var foot := feet_point()
	var back := -flat_aim()
	var next := ground(foot+back*0.44+UP*0.13)
	if not source.on_ground or source.state!="stand" or is_instance_valid(source.grabbed_by) or not next.is_finite() or absf(next.y-foot.y)>0.14 or not thing_ahead(source,back,0.44).is_empty():
		hop_end = 0.0
		note("stopped")
		return
	if carry(source,back*float(cfg.step_mps),29.8,dt):
		note("stepped")
	else:
		hop_end = 0.0


func traces(out: Array) -> void:
	var side := flat_aim().cross(UP)
	for q: Dictionary in echoes.values():
		if not Echo.live(self,q):
			continue
		var u := clampf((age-float(q.born))/0.38,0.0,1.0)
		for i: int in [-1,1]:
			for j in 7:
				var edge: Vector3 = q.at+UP*(j*0.121-0.43)+side*i*(0.24+sin(0.49*j)*0.19)
				out.append(VoxelShape.cube(edge,0.048,Glint if j%2 else Chalk,0.36))
		if u<1.0:
			for j in 9:
				var point: Vector3 = q.at+side*(j-4)*0.111+UP*(0.22*u+0.13*sin(j*1.27))
				out.append(VoxelShape.cube(point,0.117-0.086*u,Vein,0.076))
