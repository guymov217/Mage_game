extends "res://scripts/duel/pairs/fourfold.gd"
## Internal equal-school card. Three scripted, silent copies of the
## real caster. No additional actor, guard, projectile or power multiplier.
var masks := []
var off_at := 0.0


func start() -> void:
	super()
	if opened or retired:
		return
	off_at = age+float(cfg.mask_s)
	if not echoes.is_empty():
		return
	for delta: Vector3 in offsets:
		var from: Vector3 = source.torso.global_position
		var at := from+delta
		if not sees(from,at):
			continue
		var image := Copy.new()
		add_child(image)
		image.place(source,at,float(cfg.mask_s))
		masks.append({"at":at,"image":image})


func _remove_masks() -> void:
	for q: Dictionary in masks:
		if is_instance_valid(q.image):
			q.image.hide()
			q.image.queue_free()
	masks.clear()


func advance(dt: float) -> void:
	super(dt)
	if opened or age>=off_at or Reveal.marked(source):
		_remove_masks()


func _expose() -> void:
	super()
	_remove_masks()


func active() -> bool:
	return super() or not masks.is_empty()


func clear_objects() -> void:
	_remove_masks()
	super()


func picture(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in masks:
		var side := flat_aim().cross(UP)
		var base: Vector3 = q.at+flat_aim()*0.38+UP*0.36
		for i in 11:
			var u := t*3.8+i*0.17
			var p := base+side*cos(u)*0.187+UP*sin(u*2.0)*0.158
			out.append(VoxelShape.cube(p,0.028+0.004*i,Window if i%2 else Violetglass,0.74))
