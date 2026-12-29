extends SceneTree

# A real GPU process pass. Check pixels after the particles have moved.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility":
		push_error("Run this probe with a Compatibility display")
		quit(2)
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position.z = 3.0
	var e := VoxelEmitter.make({"amount":32,"life":2.0,"sizes":Vector3(0.12,0.14,0.16),
		"colors":[Color(1,0,0)],"gravity":Vector3.ZERO,"spread":160.0},71)
	var full := load(VoxelEmitter.SHADER_PROCESS) as Shader
	for mode in [1,2]:
		var spec := VoxelEmitter.defaults()
		spec.sub_mode = mode
		if VoxelEmitter._process_material(spec).shader!=full:
			push_error("Sub-emission needs the full shader")
			quit(1)
			return
	root.add_child(e)
	e.fire()
	for i in 10:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var pixels := 0
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x,y)
			if p.r>0.6 and p.g<0.35 and p.b<0.35:
				pixels += 1
	print("VOXEL_PIXELS ",pixels)
	quit(0 if pixels>50 else 1)
