extends "res://scripts/duel/mirage_art.gd"
## The original summoner's worn geometry, materials and current pose.
## A false image never has a weapon collider, sound, lamp or shadow.


func _glow(_w: Wizard,_center: Vector3) -> void:
	pass


func _pose() -> void:
	super()
	for row: Dictionary in _pieces.values():
		if is_instance_valid(row.image):
			row.image.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
