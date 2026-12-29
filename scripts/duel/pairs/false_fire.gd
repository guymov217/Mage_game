extends "res://scripts/duel/pairs/mirage_coals.gd"
## False patches live in a presentation array only. Light strips all
## three even if the real field is elsewhere, leaving the heat alive.


func imbue() -> void:
	super()
	for i in 3:
		var clone := Echo.new()
		add_child(clone)
		clone.place(source,source.torso.global_position+_split(i)*float(cfg.split_m),coat)
		gear.append(clone)
	note("copies",gear.size())


func _images(_dt: float) -> void:
	if gear.is_empty():
		return
	if coat<=0.0:
		_clear_false()
		return
	var at := source.torso.global_position
	for i: int in gear.size():
		var clone: Node3D = gear[i]
		var pos := at+_split(i)*float(cfg.split_m)
		clone.visible = sees(at,pos) and ground(pos).is_finite()
		clone.global_position = pos
		clone.track(coat)


func _scene(out: Array) -> void:
	for clone: Node3D in gear:
		if is_instance_valid(clone) and clone.visible:
			_plume(out,clone.global_position-flat_aim().cross(UP)*0.31,0.61,false,1,0.0 if quiet else age)
