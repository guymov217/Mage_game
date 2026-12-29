extends MultiMeshInstance3D
## This private layer contains only sampled live bone voxels and fracture
## margins. The real body's geometry and material remain untouched.
const LIVE := Color("58ff99")
const CRACK := Color("ffda61")
const BROKEN := Color("ff7d50")
const OPEN := Color("fff8dc")
var owner_f: Fighter
var target: Fighter
var samples := {}
var next_sync := 0.0
var stage := {}
var count := 0
var legend: CanvasLayer
var caption: Label


func place(c: Node,f: Fighter) -> void:
	target = f
	owner_f = c.source
	layers = MagisterCam.caster_layer(owner_f.slot)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	c.add_child(self)
	global_transform = Transform3D.IDENTITY
	if DisplayServer.get_name()!="headless":
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.no_depth_test = true
		mat.vertex_color_use_as_albedo = true
		mat.render_priority = 6
		box.material = mat
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = box
		multimesh.instance_count = 128
		multimesh.visible_instance_count = 0
		if f==owner_f and c.home.room.mine(f):
			legend = CanvasLayer.new()
			legend.layer = 6
			add_child(legend)
			caption = Label.new()
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			legend.add_child(caption)
			caption.add_theme_font_size_override("font_size",17)
			caption.add_theme_color_override("font_outline_color",Color("161521"))
			caption.add_theme_constant_override("outline_size",5)
			caption.position = Vector2(24,168)
	_refresh()
	_track()


static func severity(p: VoxelPart) -> int:
	return maxi(p.fracture,2 if p.fractured or p.hanging else 0)


func _refresh() -> void:
	stage.clear()
	samples.clear()
	if target is Creature:
		return
	for p: VoxelPart in target.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var ids := PackedInt32Array()
		for i: int in mini(p.alive.size(),p.bone.size()):
			if p.alive[i] and p.bone[i]:
				ids.append(i)
		if ids.is_empty():
			continue
		var pick := PackedInt32Array()
		var stride := maxi(1,ceili(ids.size()/58.0))
		for j in range(0,ids.size(),stride):
			pick.append(ids[j])
		samples[p] = pick
		stage[p] = severity(p)


func _add(cubes: Array,point: Vector3,width: float,color: Color) -> void:
	cubes.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*width),point),Color(color,0.83)])


func _creature(cubes: Array,beast: Creature) -> void:
	if not is_instance_valid(beast.visual) or not is_instance_valid(beast.torso):
		return
	var bones: CreatureBones = beast.visual.bones
	if bones!=null:
		for j: int in mini(bones.now.size(),bones.at.size()):
			if bones.ids[j] in CreatureBones.SPILT:
				continue
			var a := bones.now[j]*bones.at[j]
			var b := bones.now[j]*(bones.at[j]+bones.frame[j].z*bones.length[j])
			var steps := clampi(ceili(a.distance_to(b)/0.083),1,31)
			for i: int in steps+1:
				_add(cubes,beast.torso.to_global(a.lerp(b,float(i)/steps)),0.078,LIVE)
		return
	for p: VoxelPart in beast.parts:
		if is_instance_valid(p) and not p.missing and not p.severed:
			_add(cubes,p.global_position,0.161,LIVE)



func _track() -> void:
	var cubes := []
	var labels := PackedStringArray()
	if target is Creature:
		_creature(cubes,target)
	else:
		for p: VoxelPart in samples:
			if not is_instance_valid(p) or p.missing or p.severed:
				continue
			var grade := clampi(severity(p),0,3)
			stage[p] = grade
			var shade: Color = [LIVE,CRACK,BROKEN,OPEN][grade]
			var width := maxf(0.034,p.vf*p.part_scale*1.19)
			for i: int in samples[p]:
				if i<p.alive.size() and p.alive[i]:
					_add(cubes,p.world_of(i),width,shade)
			if grade==0:
				continue
			labels.append((p.label if p.label!="" else p.part_name)+"  "+["","CRACK","BREAK","OPEN"][grade])
			for side: float in [-1.0,1.0]:
				for corner: float in [-1.0,1.0]:
					var tip := Vector3(side*p.half_ext.x,corner*p.half_ext.y,0.0)
					_add(cubes,p.to_global(tip),width*1.24,shade)
					_add(cubes,p.to_global(tip*0.76),width,shade)
	if is_instance_valid(legend):
		var cam := get_viewport().get_camera_3d() as MagisterCam
		legend.visible = cam!=null and is_instance_valid(cam.wizard) and cam.wizard.f==owner_f
		caption.text = "BONES   Clear" if labels.is_empty() else "BONES\n"+"\n".join(labels)
		caption.modulate = LIVE if labels.is_empty() else CRACK
	count = cubes.size()
	if multimesh==null:
		return
	if count>multimesh.instance_count:
		multimesh.instance_count = count+32
	multimesh.visible_instance_count = count
	for j: int in count:
		multimesh.set_instance_transform(j,cubes[j][0])
		multimesh.set_instance_color(j,cubes[j][1])


func _process(dt: float) -> void:
	if not is_instance_valid(target) or not target.alive or not is_instance_valid(owner_f) or not owner_f.alive:
		close()
		return
	next_sync -= dt
	if next_sync<=0.0:
		next_sync = 0.17
		_refresh()
	elif multimesh==null:
		return
	_track()


func close() -> void:
	hide()
	if is_instance_valid(legend):
		legend.hide()
	queue_free()
