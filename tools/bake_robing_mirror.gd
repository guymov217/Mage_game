extends SceneTree
## Bake the empty robing room from the centre of the native reflection probe.
## From the project root after changing the room geometry or lighting, run
## godot --path . --fixed-fps 30 --script res://tools/bake_robing_mirror.gd
## with Godot 4.7.2 Forward+ and a display. Commit art/shaders/robing_room.res.
## AcademyHub._mirror_glass binds the cube to art/shaders/robing_mirror.gdshader
## on affected renderers. Recheck the glass head-on and from the door side
## and run --verbose --fixed-fps 30 -- --probe music_tour to verify teardown.
## The six faces are rendered offline. There is no extra camera in game.

const SIDE := 128
const OUT := "res://art/shaders/robing_room.res"


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Baking the robing mirror requires a display.")
		quit(2)
		return
	seed(19)
	# Deferred loading lets the project's autoloads initialize first.
	var model := load("res://scripts/ordan/maps/academy_hub.gd") as GDScript
	# Keep the last bake and the native atlas out of the source image.
	model.probe_skip.append("mirror")
	var hub: Node = model.open(root, false, "court", false)
	model.probe_skip.erase("mirror")
	# Native ReflectionProbe shadows are disabled for this room.
	for lamp in hub.find_children("*", "Light3D", true, false):
		lamp.shadow_enabled = false
	var capture := SubViewport.new()
	capture.size = Vector2i(SIDE, SIDE)
	capture.use_hdr_2d = true
	capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(capture)
	var cam := Camera3D.new()
	capture.add_child(cam)
	cam.current = true
	cam.fov = 90.0
	cam.position = Vector3((model.ROBING_X.x + model.ROBING_X.y) * 0.5, 2.5,
		-(model.ROBING_Y.x + model.ROBING_Y.y) * 0.5)
	# A probe has no sky or screen-space effects. Match its interior view.
	var env := root.world_3d.environment.duplicate() as Environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.glow_enabled = false
	env.tonemap_exposure = 1.0
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env
	var faces: Array[Image] = []
	for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		cam.look_at(cam.position + axis, Vector3.UP if axis.y == 0.0 else Vector3.FORWARD * axis.y)
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := capture.get_texture().get_image()
		# Godot's 3D view points down -Z. A cubemap face runs the other way.
		img.flip_x()
		img.generate_mipmaps()
		img.convert(Image.FORMAT_RGBE9995)
		faces.append(img)
	var cube := Cubemap.new()
	var error := cube.create_from_images(faces)
	if error == OK:
		error = ResourceSaver.save(cube, OUT, ResourceSaver.FLAG_COMPRESS)
	print("Robing reflection ", error_string(error), " ", OUT)
	capture.queue_free()
	hub.queue_free()
	await process_frame
	await process_frame
	quit(0 if error == OK else 1)
