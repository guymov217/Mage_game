extends "res://scripts/duel/school_impact.gd"
## The existing briars and bell show where the Bolt landed. These accents
## appear only on a successful brake or a live wand silence. One surface
## per response, using the same unlit geometry as the other school hits.
const STEM := Color("187552")
const LEAF := Color("9fe948")
const BUD := Color("ffb125")
const CREAM := Color("fffbd9")
const JADE := Color("13d4c5")
const HULL := Color("135d73")
const CHERRY := Color("ff4c54")
const DARK := Color("381d41")
var reduced := false
var lean := 0.0


static func snag(court: Courtyard, body: Fighter, travel: Vector3) -> void:
	if DisplayServer.get_name()=="headless":
		return
	var point := body.torso.global_position
	point.y = body.ground_level
	var fx := new()
	court.add_child(fx)
	fx.place(point, travel.normalized(), false, Tuning.f("knockback.reel_s"),
		is_instance_valid(court.hud) and court.hud.reduce_motion)


static func mute(court: Courtyard, actor: Wizard, span: float):
	if DisplayServer.get_name()=="headless":
		return null
	var point := actor.tip()
	var fx := new()
	court.add_child(fx)
	fx.place(point, point-actor.f.torso.global_position, true, span,
		is_instance_valid(court.hud) and court.hud.reduce_motion)
	return fx


func place(point: Vector3, outward: Vector3, quiet: bool, seconds: float, calm: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	var yaw := cam.global_rotation.y if cam != null else 0.0
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D(Basis(U,yaw),point)
	reduced = calm
	lean = clampf(outward.dot(global_basis.x),-1.0,1.0)
	primary = "sound" if quiet else "nature"
	life = seconds
	# The boot bloom stays planted where the runner braked. Only the
	# support controller knows when a Ward has removed the wand cork.
	set_process(not quiet)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mesh = pen
	render(0.0)


func track(at: Vector3, remaining: float) -> void:
	global_position = at
	var elapsed := clampf(life-remaining,0.0,life)
	var tick := floori(30.0*elapsed)
	if reduced or tick==frame:
		return
	frame = tick
	render(elapsed/life)


func render(t: float) -> void:
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
	stroke_count = 0
	alpha = 1.0
	if primary=="sound":
		_horn(0.35 if reduced else t)
	else:
		alpha = 1.0-smoothstep(0.66,1.0,t)
		_bloom(0.42 if reduced else t)
	pen.surface_end()


# A pair of hooked stalks catches the stride from opposite sides. The
# flowers spring past the tips, nod back and shed a little pollen.
func _bloom(t: float) -> void:
	glow = Color("e9ffa9")
	var rise := 0.16+0.84*smoothstep(0.0,0.26,t)
	var open := 0.08+0.92*smoothstep(0.13,0.35,t)
	var nod := 0.0 if reduced else sin(19.0*t)*exp(-3.2*t)
	for s: float in [-1.0,1.0]:
		var prev := Vector3(s*0.64,0.050,0.08)
		for i in range(1,9):
			var u := i/8.0
			var x := 0.64-0.81*sin(PI*u)-0.24*u
			var y := 0.052+rise*(0.46+0.068*s)*u*u
			var z := 0.11+0.28*sin(PI*u)+s*0.045
			var tip := Vector3(s*x-lean*u*rise*0.10,y,z)
			tip += Vector3(s*0.17,0.19,0.0)*nod*rise*u*u
			var edge := U*(0.051-u*0.022)
			if i>=6:
				edge = X*0.034
			# Fold along a raised rib so the stems read from above too.
			var ridge := (U+Z)*0.044
			_quad(prev-edge,prev+ridge,tip-edge,tip+ridge,STEM)
			_quad(prev+ridge,prev+edge,tip+ridge,tip+edge,Color("54bc50"))
			_line(prev+ridge,tip+ridge,0.012,LEAF)
			if i in [2,4,6,7]:
				var blade := Vector3(s*(0.16 if i!=6 else -0.12),0.21,0.07)*rise
				_blade(tip,blade,Vector3(0.074,-s*0.038,0.029)*rise,LEAF)
			prev = tip
		var face := prev+Z*0.07
		for i in 8:
			var angle := i*TAU/8.0 + s*(nod*0.7+0.2)
			var d := _face(angle)
			var fold := _face(angle+PI*0.5)*0.053*open
			var base := face+d*0.03*open
			var middle := face+d*0.12*open+Z*0.016
			var end := face+d*0.165*open-Z*0.012
			_tri(base,middle-fold,end,CREAM)
			_tri(base,middle+fold,end,Color("ffe7a0"))
		_facet(face+Z*0.02,Vector3(0.092,0.093,0.085)*open,BUD)
		if open>0.72:
			for side: float in [-1.0,1.0]:
				_facet(face+Vector3(side*0.029,0.012,0.082),Vector3(0.009,0.022,0.009),DARK)
			_line(face+Vector3(-0.018,-0.025,0.094),face+Vector3(0.018,-0.025,0.094),0.012,DARK)
	if reduced:
		return
	for i in 8:
		var a := 2.4*i
		var u := clampf((t-0.025*(i%4))*1.25,0.0,1.0)
		var p := _rad(a)*(0.21+u*0.54)+U*(0.06+u*(1.9+0.52*sin(a))-u*u*2.3)
		if p.y>0.04:
			_facet(p,Vector3(0.026,0.042,0.026),BUD if i%2==0 else glow)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color) -> void:
	_tri(a,b,c,dye)
	_tri(c,b,d,dye)


# Flared brass and enamel instrument, closed by a bright red cork.
# The crossed note stays clear of the charged orb. No status text.
func _horn(t: float) -> void:
	var s := 1.0 if lean>=0.0 else -1.0
	var axis := Vector3(s,0.18,0.0).normalized()
	var up := Vector3(-s*axis.y,absf(axis.x),0.0)
	var snap := 1.0-smoothstep(0.0,0.085,t)
	var kick := 0.0 if reduced else sin(t*37.0)*exp(-7.0*t)
	var p := axis*(0.04+0.018*kick)
	_pipe(p,axis,up,0.0,0.08,0.024,0.041,BUD)
	_pipe(p,axis,up,0.08,0.17,0.041,0.060,HULL)
	_pipe(p,axis,up,0.17,0.26,0.060,0.136,JADE)
	_pipe(p,axis,up,0.26,0.29,0.136,0.144,Color("ffce5e"))
	var stopper := p+axis*(0.125*snap)
	_pipe(stopper,axis,up,0.24,0.34,0.077,0.134,CHERRY)
	_pipe(stopper,axis,up,0.34,0.37,0.134,0.0,Color("ba2243"))
	_facet(stopper+axis*0.38,Vector3(0.047,0.046,0.046),BUD)
	var note := p+axis*0.21+up*(0.22+kick*0.08)+Z*0.03
	for i in 2:
		var base := note+Vector3(-0.081+i*0.155,0.023*i,0.0)
		_facet(base,Vector3(0.061,0.039,0.034),Color("e3ffff"))
		_line(base+X*0.036,base+X*0.036+U*0.16,0.025,JADE)
	_line(note+Vector3(-0.057,0.154,0.0),note+Vector3(0.123,0.18,0.0),0.046,CREAM)
	var slash := Vector3(0.16,0.158,0.0)*(1.0-0.85*snap)
	var middle := note+Vector3(0.005,0.068,0.052)
	_line(middle-slash,middle+slash,0.057,DARK)
	_line(middle-slash+Z*0.01,middle+slash+Z*0.01,0.033,CHERRY)
	if not reduced and t>0.064 and t<0.394:
		var u := clampf((t-0.064)*3.0,0.0,1.0)
		for i in 5:
			var dir := _face((i-2)*0.58)
			dir.x *= s
			var pt := stopper+axis*0.33+dir*(0.12+0.14*u)
			_tri(pt,pt+dir*(1.0-u)*0.13,pt+dir.cross(Z)*0.033,CREAM)


func _pipe(p: Vector3, axis: Vector3, up: Vector3, x0: float, x1: float,
		r0: float, r1: float, dye: Color) -> void:
	var lo := p+axis*x0
	var hi := p+axis*x1
	var a := up
	for i in range(1,9):
		var angle := i*TAU/8.0
		var b := up*cos(angle)+Z*sin(angle)
		var stripe := dye.darkened(clampf(0.13-0.23*(a.y+b.y),0.0,0.48))
		if r1>0.0:
			_quad(lo+a*r0,lo+b*r0,hi+a*r1,hi+b*r1,stripe)
		else:
			_tri(lo+a*r0,lo+b*r0,hi,stripe)
		a = b
