extends "res://scripts/duel/pairs/twin_quarry.gd"
## The armor sits on the wearer's own silhouette. The three views
## cannot parry a blow, spend a wall slot or report a hit.


func imbue() -> void:
	super()
	for i in 3:
		var image := Echo.new()
		add_child(image)
		image.place(source,source.torso.global_position+_side(i)*float(cfg.split_m),coat)
		gear.append(image)
	note("armor",gear.size())


func features(_dt: float) -> void:
	if gear.is_empty():
		return
	if coat<=0.0:
		_disclose()
		return
	var body := source.torso.global_position
	for i: int in gear.size():
		var image: Node3D = gear[i]
		var at := body+_side(i)*float(cfg.split_m)
		image.visible = ground(at).is_finite() and sees(body,at)
		image.global_position = at
		image.track(coat)
