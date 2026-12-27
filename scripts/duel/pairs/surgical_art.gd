extends RefCounted
## A ruled line of rose-gold light. The paired teeth close around a lit
## incision while the lens dwells. They spring apart on a change of aim.
const UP := Vector3.UP
const INK := Color("46244c")
const WHITE := Color("fffbe0")
const PINK := Color("ff6189")
const AMBER := Color("ffbc4e")


static func flash() -> Dictionary:
	return {"kind":"plaster","colors":[AMBER,PINK],"emit":0.9,"fill":0.071,"size":0.039,"climb_s":0.09,"burn_s":0.14,"linger_s":0.34}


static func _bar(out: Array,a: Vector3,b: Vector3,r: float,t: float) -> void:
	var n := clampi(ceili(a.distance_to(b)/r),1,88)
	for i in n:
		var v := float(i)/n
		var pulse := pow(clampf(cos(v*7.3-t*8.0),0.0,1.0),3.0)
		out.append(VoxelShape.cube(a.lerp(b,v),r*1.06,AMBER.lerp(WHITE,pulse),0.68+0.89*pulse))


static func _teeth(out: Array,at: Vector3,axis: Vector3,normal: Vector3,r: float,t: float) -> void:
	var across := axis.cross(normal).normalized()
	for side: float in [-1.0,1.0]:
		var h := at + axis*side*r
		_bar(out,h + across*r*0.41,h - across*r*0.41,r*0.19,t)
		for j in 5:
			var step := (j+1)/5.0
			var q := h - axis*side*r*0.27*step
			out.append(VoxelShape.cube(q,r*(0.22-step*0.063),PINK,1.13))
	out.append(VoxelShape.cube(at,r*0.17,WHITE,1.49))


static func paint(c: Node,out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for mark: Dictionary in c.scores:
		var item := mark.item as Node3D
		if not is_instance_valid(item) or not item.is_inside_tree():
			continue
		var n: Vector3 = item.global_basis * mark.n
		var at: Vector3 = item.to_global(mark.at) + n*0.028
		var line: Vector3 = item.global_basis * mark.edge
		var age := (t-float(mark.born))/float(c.cfg.seam_s)
		for i in range(-7,8):
			var p := at + line*i/14.0
			out.append(VoxelShape.cube(p,0.046 if mark.strong else 0.033,INK,0.0))
			out.append(VoxelShape.cube(p+n*0.027,0.032,(PINK if mark.strong else AMBER).lerp(WHITE,1.0-age),1.41*(1.0-age)))
	if not c.tracked.is_empty():
		var at: Vector3 = c.tracked.at
		var u := clampf((t - float(c.tracked.born)) / Tuning.f("combo.surgical.dwell_s"),0.0,1.0)
		_teeth(out,at - d*0.13,side,d,lerpf(0.41,0.14,u),t)
	if not c.posts.is_empty():
		for i in 5:
			var h := UP*(0.19+i*0.36)
			_bar(out,c.posts.front()+h,c.posts.back()+h,0.074,t+i)
		for foot: Vector3 in c.posts:
			for i in 4:
				var v := fposmod(t*0.57+i*0.25,1.0)
				out.append(VoxelShape.cube(foot+UP*1.79*v,0.093,PINK,0.92))
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at+UP*0.075
		for i in 3:
			var tangent := side.rotated(UP,i*PI/3.0)
			var line := tangent*float(c.trap.r)*0.88
			_bar(out,at-line,at+line,0.054,t+i)
			_teeth(out,at,tangent,UP,0.48+0.091*cos(t*4.0),t)
	if c.halo.is_finite():
		for i in 12:
			var n := d.rotated(UP,i*TAU/12.0)
			var at: Vector3 = c.halo-UP*0.69 + n*float(c.spec.radius_m)*t/float(c.cfg.ring_s)
			_teeth(out,at,n.cross(UP),UP,0.29,t)
	if c.lamp.is_finite():
		_teeth(out,c.lamp,side,d,0.28+0.06*sin(t*7.4),t)
		_teeth(out,c.lamp,UP,d,0.24+0.04*sin(t*8.9+PI),t)
	if c.coat > 0.0 and c._wand_prev.is_finite():
		_teeth(out,c._wand_prev,side,d,0.145,t)
