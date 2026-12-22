extends MultiMeshInstance3D
## Conduction follows the six actual shafts, including a lifted tip.
## One fixed batch. Flickering forks settle into still white fruit in
## reduced motion, while the sockets keep their real height.
const FLASH := Color("fff04a")
const WHITE := Color("fffccb")
const CAP := 6*14
const U := Vector3.UP
var tree: Creature
var still := false
var _next := 0.0


func place(actor: Creature) -> void:
	tree = actor
	if multimesh==null:
		name = "SapLightning"
		top_level = true
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		var box := BoxMesh.new()
		box.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = box
		mm.instance_count = CAP
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-7,-0.3,-7),Vector3(14,3.2,14))
		multimesh = mm
		add_to_group(&"ordan_motion_preferences")
		var prefs: Variant = Save.get_value("settings",{})
		set_motion_preference(str(prefs.get("camera_motion","normal")) if prefs is Dictionary else "normal")
	global_transform = Transform3D(Basis.IDENTITY,tree.memory.crown)
	_next = tree.age
	visible = true
	set_process(true)
	_process(0.0)


func set_motion_preference(mode: String) -> void:
	still = mode in ["reduced","off"]


func _process(_dt: float) -> void:
	if not is_instance_valid(tree) or not tree.alive or tree.age>=float(tree.memory.spark_until):
		visible = false
		set_process(false)
		return
	if tree.age<_next:
		return
	_next = tree.age+1.0/24.0
	var cells := branches(tree,still)
	for i in cells.size():
		multimesh.set_instance_transform(i,cells[i][0])
		multimesh.set_instance_color(i,cells[i][1])
	multimesh.visible_instance_count = cells.size()


static func _bar(out: Array, p: Vector3, q: Vector3, w: float, tint: Color) -> void:
	var axis := p.direction_to(q)
	var side := axis.cross(U if absf(axis.y)<0.95 else Vector3.RIGHT).normalized()
	var xform := Basis(side,axis,side.cross(axis)).scaled_local(Vector3(w,p.distance_to(q)+w*0.32,w))
	out.append([Transform3D(xform,(p+q)*0.5),tint])


static func branches(a: Creature, calm: bool) -> Array:
	var m := a.memory
	var t := 0.0 if calm else a.age-float(m.spark_at)
	var out := []
	for root: Area3D in m.anchors:
		var shaft: CollisionShape3D = root.get_meta("shaft")
		var reach := (shaft.shape as BoxShape3D).size.z*0.5
		var bend: Vector3 = shaft.to_global(Vector3.FORWARD*reach)-m.crown
		var tip: Vector3 = shaft.to_global(Vector3.BACK*reach)-m.crown
		var last := U*0.58
		for j in range(1,10):
			var center := bend.lerp(tip,(j-6)/3.0) if j>6 else bend*float(j)/6.0
			var wave := 0.0 if calm else sin(9.0*t-0.82*j)
			var p := center+U*(0.46+wave*0.055)+root.basis.x*(0.14 if j%2 else -0.14)
			_bar(out,last,p,0.066+wave*0.014,WHITE if wave>0.62 else FLASH)
			last = p
		# Two upturned forks make the ends read from across the room.
		for side: float in [-1.0,1.0]:
			var knee := last+root.basis.x*side*0.22+U*0.18
			var end := knee+U*(0.23+0.06*sin(11*t))+root.basis.z*0.14
			_bar(out,last,knee,0.076,FLASH)
			_bar(out,knee,end,0.063,WHITE)
		out.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.18),last),WHITE])
	return out
