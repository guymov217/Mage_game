extends Node3D
## A noninteractive keepsake for the student's final result. The yielding
## Rector is a hinged relief on the medal. Both real fighters keep exactly
## the pose, equipment and injuries with which the exam ended.
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SHADE := Color("553023")
const METAL := Color("b27136")
const GOLD := Color("efb964")
const GOLD_LIGHT := Color("ffda93")
const CREAM := Color("fff3c3")
const BLACK := Color("13162d")
const SEA := Color("1d3f50")
const COUNT := 92
var medal: Node3D
var relief: Node3D
var lens: Camera3D
var symbols: Array = []
var _rows := []
var _clock := 0.0
var _reduced := false
var _sparks: MultiMeshInstance3D


static func celebrate(court: Courtyard) -> Node3D:
	if not is_instance_valid(court) or not court.is_inside_tree():
		return null
	var match_node := court.get_parent() as DuelMatch
	if match_node == null or match_node.networked or match_node.opts.get("rector",false)!=true \
			or not match_node.decided or match_node.winner!=0 or court.wizards.size()!=2:
		return null
	var existing := court.get_node_or_null('GraduationArt') as Node3D
	if existing != null:
		return existing
	var w := court.wizards[0] as Wizard
	if not is_instance_valid(w) or not is_instance_valid(w.f) or not is_instance_valid(w.f.torso):
		return null
	var art = load("res://scripts/ordan/hub/graduation_art.gd").new()
	art.name = 'GraduationArt'
	court.add_child(art)
	art._present(court,w)
	return art


func _present(court: Courtyard, w: Wizard) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_ALWAYS
	var prefs: Variant = Save.get_value("settings",{})
	_reduced = prefs is Dictionary and prefs.get("camera_motion","") in ["off","reduced"]
	_frame(court,w)
	medal = Node3D.new()
	medal.name = 'AcademySeal'
	add_child(medal)
	_medallion()
	_gilded_figure()
	if not _reduced:
		_scatter()
	_clock = 2.0 if _reduced else 0.0
	_pose()
	set_process(not _reduced)


func _blocked(start: Vector3, finish: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(start,finish,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE)
	return get_world_3d().direct_space_state.intersect_ray(q)


## Keep the seal in the upper half of the frame. A gallery over the winner
## calls for a miniature medal and a closer view. Select a clear angle in
## deterministic order, looking back into the hall from the nearest free lane.
func _frame(court: Courtyard, w: Wizard) -> void:
	var chest := w.f.torso.global_position
	var crown := chest+U*1.1
	if is_instance_valid(w.f.head) and not w.f.head.severed:
		crown.y = maxf(crown.y,w.f.head.global_position.y+0.62)
	var ceiling := _blocked(chest,chest+U*4.6)
	var k := 1.0
	if not ceiling.is_empty():
		var hit: Vector3 = ceiling.position
		k = clampf((hit.y-crown.y-0.06)/2.32,0.24,1.0)
	var centre := crown+U*1.2*k
	var framing := centre-U*1.46*k
	var direction := Vector3(sin(w.face_yaw),0,cos(w.face_yaw))
	var best := -INF
	var reach := 5.45*k
	global_transform = Transform3D(Basis.looking_at(-direction,U).scaled_local(Vector3.ONE*k),centre)
	for i in 16:
		var n := direction.rotated(U,TAU*i/16.0)
		var eye := framing+n*reach
		var edge := minf(minf(eye.x-court.ward.x0,court.ward.x1-eye.x),minf(eye.z-court.ward.z0,court.ward.z1-eye.z))
		if edge<0.32:
			continue
		var value := direction.dot(n)+clampf(edge,0.0,2.0)*0.15
		for sample: Vector3 in [framing,centre,chest,centre+U*k,centre+n.cross(U)*k,centre-n.cross(U)*k]:
			if not _blocked(sample,eye).is_empty():
				value -= 3.0
		if value>best:
			best = value
			global_transform = Transform3D(Basis.looking_at(-n,U).scaled_local(Vector3.ONE*k),centre)
	lens = Camera3D.new()
	lens.name = 'AwardCamera'
	lens.fov = 56.0
	lens.cull_mask = MagisterCam.view_mask(0)
	lens.near = 0.045
	add_child(lens)
	lens.position = Vector3(0,-1.46,5.45)
	lens.current = true


func _process(dt: float) -> void:
	_clock += minf(0.1,dt)
	_pose()
	if _clock>=4.0:
		set_process(false)


func _pose() -> void:
	var opening := smoothstep(0.0,0.78,_clock)
	var nod := smoothstep(0.5,1.32,_clock)
	medal.position.y = -0.57*(1.0-opening)
	medal.rotation.y = -0.98*(1.0-opening)
	medal.scale = Vector3.ONE*lerpf(0.36,1.0,opening)
	relief.rotation.z = 0.55*nod
	relief.position.y = -0.136-0.048*nod
	if _sparks != null:
		_rain()


## Batch cut gold, enamel, coloured traces and relief into a handful of
## draw calls. All strokes face the viewer in their real drawing orientation.
func _block(p: Vector3, size: Vector3, color: Color, axes := Basis.IDENTITY, shine := 1.0) -> void:
	var tint := color.srgb_to_linear()*shine
	tint.a = 1.0
	_rows.append([Transform3D(axes.scaled_local(size),p),tint])


func _line(a: Vector3, b: Vector3, radius: float, ink: Color, shine := 1.0) -> void:
	var t := a.direction_to(b)
	if t.is_zero_approx():
		return
	_block((a+b)*0.5,Vector3(a.distance_to(b)+radius*0.56,radius,radius),ink,Basis(t,Z.cross(t),Z),shine)


func _flush(parent: Node3D, label: String) -> MultiMeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var brick := BoxMesh.new()
	brick.material = mat
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.use_colors = true
	pieces.mesh = brick
	pieces.instance_count = _rows.size()
	for i in _rows.size():
		pieces.set_instance_transform(i,_rows[i][0])
		pieces.set_instance_color(i,_rows[i][1])
	_rows.clear()
	var view := MultiMeshInstance3D.new()
	view.name = label
	view.multimesh = pieces
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	return view


func _disc(r: float, depth: float, ink: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 81
	mesh.rings = 1
	mesh.top_radius = r-0.022
	mesh.bottom_radius = r
	mesh.height = 0.085
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = ink
	enamel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = enamel
	var pad := MeshInstance3D.new()
	pad.mesh = mesh
	pad.position.z = depth
	pad.rotation.x = PI*0.5
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	medal.add_child(pad)


func _ring(r: float, depth: float, width: float) -> void:
	for i in 108:
		var angle := TAU*i/108.0
		var axes := Basis(Z,-angle)
		var tint := METAL.lerp(CREAM,0.53+0.47*cos(angle*2.0+0.58))
		_block(axes.y*r+Z*depth,Vector3(r*0.059,width,width),tint,axes,1.17)


func _trace(symbol: String, at: Vector3, span: float) -> void:
	var path := GlyphShapes.build(symbol)
	var ink := GlyphBank.color_of(symbol).lerp(Color.WHITE,0.24)
	var bounds := Rect2(path[0],Vector2.ZERO)
	for p in path:
		bounds = bounds.expand(p)
	var scale_k := span/maxf(0.001,maxf(bounds.size.x,bounds.size.y))
	var last := Vector3.ZERO
	for i in path.size():
		var delta := (path[i]-bounds.get_center())*scale_k
		var p := at+Vector3(delta.x,-delta.y,0)
		if i>0:
			if p.distance_to(last)<span*0.046 and i+1<path.size():
				continue
			_line(last,p,span*0.087,ink,1.75)
		last = p


## The 27 coloured school marks surround Arcane's white infinity knot.
func _medallion() -> void:
	_disc(1.0,-0.054,SHADE)
	_disc(0.983,0.0,BLACK)
	_disc(0.7,0.037,SEA)
	_ring(0.985,0.025,0.036)
	_ring(0.947,0.057,0.012)
	_ring(0.713,0.06,0.022)
	_ring(0.646,0.098,0.014)
	symbols = GlyphShapes.all_symbols().duplicate()
	symbols.erase("infinity")
	for i in symbols.size():
		var angle := TAU*i/symbols.size()
		var axes := Basis(Z,-angle)
		var y := axes.y
		_trace(symbols[i],y*0.828+Z*0.084,0.132)
		var between := Basis(Z,-angle-PI/symbols.size())
		_block(between.y*0.831+Z*0.058,Vector3(0.011,0.193,0.021),METAL,between)
		_block(between.y*0.914+Z*0.083,Vector3.ONE*0.034,CREAM,between*Basis(Z,PI/4),1.37)
		_block(y*0.68+Z*0.087,Vector3(0.032,0.032,0.024),GOLD,axes*Basis(Z,PI/4))
		_block(y*1.007-Z*0.028,Vector3(0.076,0.076,0.081),GOLD,axes*Basis(Z,PI/4))
		_block(y*1.035-Z*0.064,Vector3(0.025,0.133 if i%3==0 else 0.054,0.048),CREAM,axes,1.2)
	_trace("infinity",Vector3(0,0.486,0.138),0.29)
	for side: float in [-1.0,1.0]:
		for i in 7:
			var a := side*(0.52+i*0.278)
			var b := side*(0.798+i*0.278)
			var point := Vector3(sin(a),-cos(a),0)*0.55+Z*0.106
			var next := Vector3(sin(b),-cos(b),0)*0.55+Z*0.106
			_line(point,next,0.017,GOLD)
			_line(point,next*0.83+Z*0.017,0.033,GOLD_LIGHT if i%2 else GOLD)
		# The oath book. The stitched binding and each leaf sit at
		# different depths, so their edges show on the opening turn.
		for i in 5:
			var a := Vector3(0,-0.505+i*0.024,0.115)
			var b := Vector3(0.268*side,-0.412+i*0.036,0.115)
			_line(a,b,0.026,METAL if i==0 else CREAM.lerp(GOLD,i*0.17))
	_block(Vector3(0,-0.496,0.139),Vector3.ONE*0.063,GOLD_LIGHT,Basis(Z,PI/4),1.45)
	_flush(medal,'Cloisonne')


## A low relief pivots at the waist to lay the wand on open hands. This
## is the Rector's salute even when she was knocked down or lost a limb.
func _gilded_figure() -> void:
	_block(Vector3(0.065,-0.232,0.154),Vector3(0.224,0.119,0.028),METAL)
	_line(Vector3(0,-0.235,0.173),Vector3(-0.139,-0.212,0.173),0.092,GOLD)
	_line(Vector3(-0.173,-0.212,0.179),Vector3(-0.2,-0.282,0.179),0.069,GOLD_LIGHT)
	_line(Vector3(0.098,-0.26,0.158),Vector3(0.244,-0.268,0.158),0.055,GOLD)
	_flush(medal,'Kneeling')
	relief = Node3D.new()
	relief.name = 'RectorSalute'
	relief.position = Vector3(0.08,-0.14,0.2)
	medal.add_child(relief)
	_block(U*0.083,Vector3(0.164,0.235,0.05),GOLD)
	_block(U*0.04+Z*0.03,Vector3(0.191,0.03,0.028),SHADE)
	_block(U*0.234-X*0.023,Vector3(0.123,0.125,0.072),GOLD_LIGHT)
	_block(U*0.238-X*0.09,Vector3(0.029,0.033,0.054),GOLD_LIGHT)
	_block(U*0.235+Z*0.041+X*0.022,Vector3(0.068,0.118,0.028),CREAM)
	_block(U*0.286+Z*0.053,Vector3(0.284,0.024,0.03),METAL)
	for i in 5:
		_block(Vector3(i*i*0.006,0.308+i*0.025,0.028),Vector3(0.176-i*0.031,0.026,0.058),GOLD)
	_block(U*0.313+Z*0.067,Vector3(0.184,0.019,0.019),CREAM)
	_line(Vector3(-0.014,0.151,0.054),Vector3(-0.079,0.042,0.054),0.071,METAL)
	_line(Vector3(-0.079,0.042,0.064),Vector3(-0.212,0.127,0.064),0.055,GOLD_LIGHT)
	_line(Vector3(-0.302,0.217,0.071),Vector3(-0.137,0.112,0.071),0.015,CREAM,1.46)
	_block(Vector3(-0.309,0.221,0.081),Vector3.ONE*0.034,CREAM,Basis(Z,PI/4),2.1)
	_flush(relief,'GildedRector')


func _scatter() -> void:
	for i in COUNT:
		_block(Vector3.ZERO,Vector3.ONE*0.02,CREAM if i%3 else GOLD, Basis.IDENTITY,1.85)
	_sparks = _flush(self,'FallingLight')
	_sparks.extra_cull_margin = 5.0


## A finite, repeatable shower of turning foil. No emitter keeps ticking
## behind the post-match panel.
func _rain() -> void:
	if _clock>=3.7:
		_sparks.visible = false
		return
	for i in COUNT:
		var t := _clock-0.23-fmod(float(i)*0.1412,0.82)
		var side := -1.0 if i%2 else 1.0
		var x := side*(0.21+t*(1.05+fmod(float(i)*0.436,1.47)))
		var y := -0.77+t*(2.1+fmod(float(i)*0.764,2.6))-2.64*t*t
		var p := Vector3(x,y,0.21+0.25*sin(i+t*4))
		var size := smoothstep(0,0.21,t)*(1.0-smoothstep(1.65,2.5,t))
		var axes := Basis(Z,i+t*5.07)*Basis(U,i*0.71+t*4.1)
		_sparks.multimesh.set_instance_transform(i,Transform3D(axes.scaled_local(Vector3(0.019,0.061,0.014)*size),p))
