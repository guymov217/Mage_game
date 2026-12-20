extends Node3D
## godot --fixed-fps 30 -- --probe vfx_imbue
## SHOT_DIR contains a close and 12 m view of the same live coat for each
## school and target. ONLY=fire,ice narrows the matrix. This is an art probe,
## test_duel_imbue draws a real hook through the gesture recognizer.
const Practice := preload("res://scripts/ordan/spell_practice.gd")
const AT := Vector3(6.0, 0.0, -7.5)
var out := OS.get_environment("SHOT_DIR")
var court: Courtyard
var actor: Wizard
var director: VfxDirector
var failures := 0


func _ready() -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		printerr("vfx_imbue requires a rendering display and SHOT_DIR")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	seed(19)
	court = Courtyard.new()
	add_child(court)
	court.build(false)
	actor = Wizard.spawn(court, AT, AT + Vector3.BACK, Color("65283b"), 1, "fire", "Adept", "adept")
	court.wizards.append(actor)
	court.cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	director = SpellPresenter.director(court)
	director.camera = court.cam
	await _wait(24)
	var only := OS.get_environment("ONLY")
	for mode in ["body", "wand", "item"]:
		if mode == "item":
			# A small off-hand mace of ordinary wood and iron voxels, never a
			# floating target. The wand remains in the same hand in all views.
			var rod := Weapon.new()
			court.add_child(rod)
			rod.setup(Practice.club_design())
			if not actor.f.pick_up("L", rod):
				failures += 1
			else:
				Practice.hold_club(actor, "L")
			await _wait(18)
		for sc: String in VfxData.arr("vfx.bolt_schools"):
			if not only.is_empty() and sc not in only.split(","):
				continue
			await _take(mode, sc)
	get_tree().quit(0 if failures == 0 else 1)


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _take(mode: String, school: String) -> void:
	var at := actor.tip()
	var o := SpellPresenter.opts_bare(school, at, at + Vector3.BACK, {"wizard": actor, "draw_only": true,
		"imbue_target": mode, "hold_s": Tuning.f("spell.duration_s.imbue")})
	var fx := SpellPresenter.play(director, "imbue", o)
	if not is_instance_valid(fx) or not fx.has_method("contact_origin"):
		failures += 1
		return
	await _wait(13)
	for view in ["near", "12m"]:
		var focus := actor.f.torso.global_position
		if view == "near":
			court.cam.fov = 39.0
			court.cam.global_position = focus + Vector3(1.65, 0.38, 3.15)
		else:
			court.cam.fov = Tuning.f("camera.fov_deg")
			court.cam.global_position = focus + Vector3.BACK * Tuning.f("duel.spawn_distance_m")
		court.cam.look_at(focus)
		await _wait(2)
		await RenderingServer.frame_post_draw
		var key := "imbue_%s_%s_%s" % [school, mode, view]
		var image := get_viewport().get_texture().get_image()
		if image.save_png(out.path_join(key + ".png")) != OK:
			failures += 1
		print("IMBUE ", key, " distance=", snappedf(court.cam.global_position.distance_to(focus), 0.01),
			" peak=", fx.get("peak_shape"), " carrier=", fx.get("carrier"))
	fx.finish_now()
	await _wait(3)
