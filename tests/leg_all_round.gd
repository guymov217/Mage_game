extends "res://tests/film_passage.gd"
## Not a suite. The broken leg after a whole Freefall, from eight sides against a magenta wall: wherever magenta shows inside the outline of
## the leg he is hollow. OUT=dir of the pictures (a_: as the game draws it, b_: without the flesh behind the wound).
##   xvfb-run ... --resolution 480x640 -- --probe leg_all_round      HIGH=0.2 (the eye over the break, m)
func _run() -> void:
	await _duel()
	await _place(Vector3(-4.9, 0, -5.7), Vector3(0.0, 0, -5.7))
	await _charge("gravity+space", "bolt")
	_stand()
	await _fire(func(): return m.wizard(1).f.torso.global_position.slide(Vector3.UP) + Vector3.UP * 0.02, false, 24)
	await _told("landed", 600)
	await until(1400, func(): return watched.state == "stand" and watched.torso.global_basis.y.y > 0.9)
	await Kit.steps(self, 60)
	var legs := watched.parts.filter(func(p): return is_instance_valid(p) and not p.kink.is_empty())
	print("LEG ", watched.state, " bent ", legs.map(func(p): return [p.part_name, p.fracture, (p.fine.get("wound", {}) as Dictionary).size(), (p.fine.get("fill", {}) as Dictionary).size()]))
	if legs.is_empty():
		get_tree().quit(1)
		return
	var p: VoxelPart = legs[0]
	get_tree().paused = true
	get_viewport().disable_3d = false
	var wall := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5, 5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0, 1)
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = mat
	wall.mesh = q
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.court.add_child(wall)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 4.0
	lamp.light_energy = 1.2
	m.court.add_child(lamp)
	var at := p.global_position + Vector3.UP * 0.05
	eyes.fov = 34.0
	eyes.near = 0.02
	eyes.make_current()
	for i in 8:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		eyes.global_position = at + out * 1.25 + Vector3.UP * float(_env("HIGH", "0.2"))
		eyes.look_at(at)
		lamp.global_position = eyes.global_position + Vector3.UP * 0.3
		wall.global_position = at - out * 0.75
		wall.look_at(wall.global_position + out)
		for w in 2:
			for b: VoxelPart in watched.parts:
				if is_instance_valid(b) and is_instance_valid(b.fine.get("fmi")):
					b.fine.fmi.visible = w == 0
			for k in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [_env("OUT", "."), "ab"[w], i])
	get_tree().quit()
