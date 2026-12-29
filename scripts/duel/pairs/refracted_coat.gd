extends "res://scripts/duel/pairs/silent_twin.gd"
## Replace a draw only while this viewport is actually looking through
## the band. Keep the physics pose, weapon aim and live trace untouched.
var originals := {}


func _copy(source: GeometryInstance3D,center: Vector3) -> void:
	super(source,center)
	if DisplayServer.get_name()=="headless":
		return
	var key := source.get_instance_id()
	if not _pieces.has(key) or int(_pieces[key].seen)!=_stamp:
		return
	originals[key] = source
	RenderingServer.instance_set_visible(source.get_instance(),false)
	if not RenderingServer.frame_post_draw.is_connected(restore):
		RenderingServer.frame_post_draw.connect(restore,CONNECT_ONE_SHOT)


func restore() -> void:
	for mesh: Variant in originals.values():
		if is_instance_valid(mesh):
			RenderingServer.instance_set_visible(mesh.get_instance(),mesh.is_visible_in_tree())
	originals.clear()


func _exit_tree() -> void:
	restore()
	super()
