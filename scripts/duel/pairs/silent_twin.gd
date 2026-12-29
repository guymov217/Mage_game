extends "res://scripts/duel/pairs/parade_image.gd"
## Copy only the current visible geometry. Same material, dye, scale,
## equipment and pose, even when the owner changes gear while it lives.
## There is no independent damage model, footfall, caster or light.
func _pose() -> void:
	super()
	if not is_visible_in_tree() or not is_instance_valid(_caster) or not is_instance_valid(_caster.torso):
		return
	if _caster is Creature:
		var skin := (_caster as Creature).visual
		if is_instance_valid(skin):
			for mesh: GeometryInstance3D in skin.find_children("*","GeometryInstance3D",true,false):
				_copy(mesh,_caster.torso.global_position)
				var item: Dictionary = _pieces.get(mesh.get_instance_id(),{})
				if not item.is_empty():
					item.image.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var eye := get_viewport().get_camera_3d()
	if eye!=null and eye.global_position.distance_to(global_position)<0.78:
		for row: Dictionary in _pieces.values():
			row.image.visible = false
