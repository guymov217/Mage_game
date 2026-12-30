extends Node3D
## Reuse the actual living face, including missing cells and jaw pose.
## A private layer is only one check. A spectator can inherit a wide
## mask, so camera ownership is checked just before rendering as well.
var cast: Node
var viewer: Fighter
var rival: Fighter
var layers_from := []
var mask := 0


func place(c: Node,f: Fighter,target: Fighter) -> void:
	cast = c
	viewer = f
	rival = target
	mask = MagisterCam.caster_layer(f.slot)
	c.add_child(self)
	hide()
	var head := preload("res://scripts/duel/pairs/psychic_sight.gd").brow(target)
	if not is_instance_valid(head):
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0,0.85,0.94,0.81)
	mat.render_priority = 6
	for part: Variant in [head.mmi,head.skin,head.jaw_mesh]:
		if not is_instance_valid(part):
			continue
		var ghost: GeometryInstance3D = MeshInstance3D.new() if part is MeshInstance3D else MultiMeshInstance3D.new()
		ghost.material_override = mat
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.layers = mask
		ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ghost.top_level = true
		add_child(ghost)
		layers_from.append([part,ghost])
	RenderingServer.frame_pre_draw.connect(_pose)


func _pose() -> void:
	hide()
	if not is_instance_valid(cast) or cast.retired or not is_instance_valid(viewer) or not viewer.alive or not is_instance_valid(rival) or not rival.alive:
		return
	var seat: CasterInput = cast.court.caster
	if not is_instance_valid(seat) or not is_instance_valid(seat.wizard) or seat.wizard.f!=viewer or not is_instance_valid(seat.cam):
		return
	if not seat.cam.current or seat.cam.wizard!=seat.wizard or get_viewport().get_camera_3d()!=seat.cam or viewer.has_meta(&"ord_swapped_eyes"):
		return
	for row: Array in layers_from:
		var part: Variant = row[0]
		var ghost: Variant = row[1]
		ghost.visible = is_instance_valid(part) and part.is_visible_in_tree()
		if not ghost.visible:
			continue
		if part is MeshInstance3D:
			ghost.mesh = part.mesh
		else:
			ghost.multimesh = part.multimesh
		ghost.global_transform = part.global_transform
	show()


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_pose):
		RenderingServer.frame_pre_draw.disconnect(_pose)
