extends "res://scripts/duel/pairs/parade_image.gd"
## Preserve exact mesh, outfit and dye identity. Scale the bend origins in
## the copy's frame only. The visual has no physics, audio or real lamp.
var opacity := 0.46


func _pose() -> void:
	super()
	if not is_instance_valid(_caster) or not is_instance_valid(_caster.torso):
		return
	if _caster is Creature:
		var visual := (_caster as Creature).visual
		if is_instance_valid(visual):
			for part: Node in visual.find_children("*","GeometryInstance3D",true,false):
				_copy(part,_caster.torso.global_position)
	var eye := get_viewport().get_camera_3d()
	var alpha := opacity
	if eye!=null:
		alpha*=clampf(eye.global_position.distance_to(global_position)-0.94,0.0,1.0)
	for q: Dictionary in _pieces.values():
		if is_instance_valid(q.image):
			q.image.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.image.transparency=1.0-alpha
			if alpha<0.01:
				q.image.visible=false


func _skin(original: GeometryInstance3D, image: GeometryInstance3D, shift: Vector3) -> void:
	super(original,image,shift)
	var k := scale.x
	var centre := _caster.torso.global_position
	for key: StringName in PIVOTS:
		var pivot: Variant=original.get_instance_shader_parameter(key)
		if pivot is Vector4 and pivot.w!=0.0:
			var v := global_position+(Vector3(pivot.x,pivot.y,pivot.z)-centre)*k
			image.set_instance_shader_parameter(key,Vector4(v.x,v.y,v.z,pivot.w*k))
