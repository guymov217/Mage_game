extends RefCounted
## The original mage supplies the pose, wand, equipment and animation.
## The image has no fighter, collision or separate spell event.
const Double := preload("res://scripts/duel/mirage_art.gd")
const Echo := preload("res://scripts/duel/pairs/shadow_twin.gd")
const UP := Vector3.UP
var images := []


func begin(c: Node3D) -> void:
	for i in 3:
		var skin := Double.new()
		c.add_child(skin)
		skin.place(c.source,c.source.torso.global_position,c.coat)
		images.append(skin)
	if not c.source.has_meta(Echo.KEY) or not is_instance_valid(c.source.get_meta(Echo.KEY)):
		c.source.set_meta(Echo.KEY,c)
	track(c)


func track(c: Node3D) -> void:
	if images.is_empty():
		return
	if c.coat<=0.0 or not is_instance_valid(c.source) or not c.source.alive:
		stop(c)
		return
	var foot: Vector3 = c.feet_point()
	var height := clampf(c.source.torso.global_position.y-foot.y,0.83,1.51)
	for i: int in images.size():
		var d: Vector3 = c.flat_aim().rotated(UP,TAU*i/3.0+0.48)
		var a: Vector3 = c.ground(foot+d*1.31+UP*0.31)
		var skin: Double = images[i]
		skin.visible = a.is_finite() and c.sees(foot+UP*0.26,a+UP*0.26) and c.sees(a+UP*0.144,a+UP*1.82)
		if skin.visible:
			skin.global_position = a+UP*height
			skin.track(c.coat)


func stop(c: Node3D) -> void:
	if is_instance_valid(c.source) and c.source.has_meta(Echo.KEY) and c.source.get_meta(Echo.KEY)==c:
		c.source.remove_meta(Echo.KEY)
	for skin: Double in images:
		if is_instance_valid(skin):
			skin.hide()
			skin.queue_free()
	images.clear()


func view(c: Node3D,f: Fighter,eye: Vector3) -> Vector3:
	if f==c.source and not c.retired and c.coat>0.0:
		for skin: Double in images:
			if is_instance_valid(skin) and skin.visible and c.sees(eye,skin.global_position):
				return skin.global_position
	return Vector3.INF
