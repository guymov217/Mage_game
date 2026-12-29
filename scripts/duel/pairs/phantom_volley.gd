extends "res://scripts/duel/pairs/hand_bluff.gd"
## Three visual hands and their loose samples never reserve cargo.
## The hidden real grip is the only sender of body events.


func imbue() -> void:
	super()
	for i in 3:
		var twin := Echo.new()
		add_child(twin)
		twin.place(source,source.torso.global_position+flat_aim().rotated(UP,i*TAU/3.0)*float(cfg.split_m),coat)
		images.append(twin)
	note("troupe",3)


func pictures() -> void:
	if images.is_empty():
		return
	if coat<=0.0:
		_clear_images()
		return
	var center := source.torso.global_position
	for i: int in images.size():
		var twin: Node3D = images[i]
		var at := center+flat_aim().rotated(UP,i*TAU/3.0)*float(cfg.split_m)
		twin.visible = ground(at).is_finite() and sees(center,at)
		twin.global_position = at
		twin.track(coat)


func detail(out: Array,t: float) -> void:
	for twin: Node3D in images:
		if not is_instance_valid(twin) or not twin.visible:
			continue
		for sign_: int in [-1,1]:
			var hand := twin.global_position+flat_aim().cross(UP)*sign_*0.36
			var at := hand+UP*(0.17+0.341*absf(sin(t*4.56+sign_)))
			_chunk(out,at,flat_aim(),false,true)
			Hand.palm(out,hand,flat_aim(),0.26,0.72)
