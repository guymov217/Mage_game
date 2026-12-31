extends Node3D
## A translated image of the summoner. Share only the visible draw resources.
## Never instantiate a Wizard, damage model, spell, controller or sound.
## The owner drives the lifetime and chooses each anchor (fixed or moving).
var _light: OmniLight3D
var _caster: Fighter
var _pieces := {}
var _stamp := 0


func place(caster: Fighter, point: Vector3, seconds: float) -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D(Basis.IDENTITY,point)
	_caster = caster
	track(seconds)
	# The wizard's hands, wand and smoothed voxels finish posing after physics.
	if DisplayServer.get_name()!="headless" and not RenderingServer.frame_pre_draw.is_connected(_pose):
		RenderingServer.frame_pre_draw.connect(_pose)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_pose):
		RenderingServer.frame_pre_draw.disconnect(_pose)


func track(remaining: float) -> void:
	if remaining<=0.0 or not is_instance_valid(_caster) or not is_instance_valid(_caster.torso):
		hide()
	elif _stamp==0 or DisplayServer.get_name()=="headless":
		_pose()


func _pose() -> void:
	if not is_visible_in_tree() or is_queued_for_deletion():
		return
	if not is_instance_valid(_caster) or not is_instance_valid(_caster.torso) or not _caster.is_inside_tree():
		hide()
		return
	_stamp += 1
	# Only the fighter's worn pieces. Spell previews and detached equipment
	# cannot appear on a decoy, even if they still live under the wizard.
	var center := _caster.torso.global_position
	for part: VoxelPart in _caster.parts:
		if not is_instance_valid(part) or part.severed:
			continue
		for child in part.get_children():
			if child is GeometryInstance3D:
				_copy(child,center)
	var wizard := _caster.get_parent() as Wizard
	if wizard and is_instance_valid(wizard._wand_draw) and wizard.held_wand()!=null:
		for piece in wizard._wand_draw.get_children():
			if piece is MeshInstance3D:
				_copy(piece,center)
		if is_instance_valid(wizard._tip_orb):
			_copy(wizard._tip_orb,center)
	_glow(wizard,center)
	for row: Dictionary in _pieces.values():
		if row.seen!=_stamp:
			row.image.visible = false


func _copy(source: GeometryInstance3D, center: Vector3) -> void:
	if not source.is_visible_in_tree() or (source.layers & 1)==0 or source.is_queued_for_deletion():
		return
	if source is MultiMeshInstance3D:
		if source.multimesh==null or source.multimesh.visible_instance_count==0:
			return
	elif not source is MeshInstance3D or source.mesh==null:
		return
	var id := source.get_instance_id()
	var row: Dictionary = _pieces.get(id,{})
	if row.is_empty():
		var item: GeometryInstance3D
		if source is MultiMeshInstance3D:
			item = MultiMeshInstance3D.new()
		else:
			item = MeshInstance3D.new()
		item.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(item)
		row = {"image":item,"seen":0}
		_pieces[id] = row
	var image: GeometryInstance3D = row.image
	if source is MultiMeshInstance3D:
		if image.multimesh!=source.multimesh:
			image.multimesh = source.multimesh
	elif image.mesh!=source.mesh:
		image.mesh = source.mesh
		for i in source.get_surface_override_material_count():
			image.set_surface_override_material(i,source.get_surface_override_material(i))
	if image.material_override!=source.material_override:
		image.material_override = source.material_override
	if image.material_overlay!=source.material_overlay:
		image.material_overlay = source.material_overlay
	if image.cast_shadow!=source.cast_shadow:
		image.cast_shadow = source.cast_shadow
	if image.custom_aabb!=source.custom_aabb:
		image.custom_aabb = source.custom_aabb
	var pose := source.global_transform
	pose.origin -= center
	image.transform = pose
	image.visible = true
	# (Set just before the frame is drawn, a place only reaches the picture with the next frame's; the joints' own numbers go
	# at once. On a body falling fast the image hung a frame behind its elbows and came apart at them.)
	image.force_update_transform()
	row.seen = _stamp
	if source.material_override is ShaderMaterial:
		_skin(source,image,global_position-center)


# The body shader bends knees and levels boots about world-space points.
# Translate those pivots just like the meshes, preserving radii and turns.
# In particular, propagate a zero when the leg straightens again.
const PIVOTS := [&"bend_at",&"foot_at",&"joint_at",&"limb_a0",&"limb_a1",&"limb_b0",&"limb_b1"]
const LOCAL := [&"bend_turn",&"foot_turn",&"joint_turn",&"joint_dir",&"inner_flesh",&"bare_glow",&"sweat"]


func _skin(source: GeometryInstance3D, image: GeometryInstance3D, shift: Vector3) -> void:
	for key: StringName in PIVOTS:
		var pivot: Variant = source.get_instance_shader_parameter(key)
		if pivot is Vector4:
			var at: Vector4 = pivot
			if at.w!=0.0:
				at += Vector4(shift.x,shift.y,shift.z,0.0)
			image.set_instance_shader_parameter(key,at)
	for key: StringName in LOCAL:
		var value: Variant = source.get_instance_shader_parameter(key)
		if value!=null:
			# (In a wizard's flight, AirBody.draw, joint_dir is a place in the world: his belt, his eyes.)
			if key==&"joint_dir" and value is Vector4 and _in_wind(source):
				value += Vector4(shift.x,shift.y,shift.z,0.0)
			image.set_instance_shader_parameter(key,value)


static func _in_wind(g: GeometryInstance3D) -> bool:
	var at: Variant = g.get_instance_shader_parameter(&"joint_at")
	var turn: Variant = g.get_instance_shader_parameter(&"joint_turn")
	return at is Vector4 and turn is Vector4 and at.w==0.0 and turn.w>0.0


# The wand's glow is part of its appearance. No shadow pass, spell emitter,
# input or combat light field. Respect a depleted tip or a missing wand.
func _glow(w: Wizard, center: Vector3) -> void:
	if not w or not is_instance_valid(w._tip_light) or not w._tip_light.is_visible_in_tree() or w.held_wand()==null:
		if _light:
			_light.hide()
		return
	if not _light:
		_light = OmniLight3D.new()
		_light.shadow_enabled = false
		add_child(_light)
	var src := w._tip_light
	_light.position = src.global_position-center
	_light.force_update_transform()
	_light.light_energy = src.light_energy
	_light.light_color = src.light_color
	_light.omni_range = src.omni_range
	_light.show()
