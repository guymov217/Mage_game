extends "res://tests/vfx_lab.gd"
## Controlled views of the live charge, release grades and ordered payload signs.
## -- --probe vfx_variants with SHOT_DIR. Hold the camera and shot age constant per row.

var cases := []
var current_fx: SpellFx
var index := 0
var stage := 0


func _ready() -> void:
	scene = "variants"
	super._ready()
	process_priority = 60
	var schools: Array = VfxData.arr("vfx.bolt_schools")
	for first: String in schools:
		for size in 3:
			cases.append(["size_%s_%d" % [first, size], first, size, 1.0, "", ""])
		for ch in [1.0, 1.5, 2.0, 2.5]:
			cases.append(["charge_%s_%d" % [first, roundi(ch * 10.0)], first, 1, ch, "", ""])
		for grade: String in ["", "perfect", "crumble", "backfire", "echo"]:
			cases.append(["grade_%s_%s" % [first, grade if grade != "" else "clean"], first, 1, 1.0, grade, ""])
		for second: String in schools:
			cases.append(["mix_%s_%s" % [first, second], first, 1, 1.0, "mix:" + second if second != first else "", second])
	var only := OS.get_environment("ONLY")
	if only != "":
		cases = cases.filter(func(row: Array): return String(row[0]).begins_with(only + "_"))


func _process(dt: float) -> void:
	t += dt
	_frames += 1
	if t < WARMUP_S or _capturing:
		return
	if index == cases.size():
		_finish()
		return
	var row: Array = cases[index]
	if stage == 0:
		director.clear()
		var options := {"hold_frames": 22, "draw_only": true, "view": ""}
		if row[5] != "":
			var spec := SpellSpec.new()
			spec.subject = row[1]
			spec.payload = row[5]
			spec.form = "bolt"
			options.mix_spec = spec
		current_fx = play(row[1], "bolt", row[2], row[3], row[4], "none", options)
		stage = 1
		return
	if not is_instance_valid(current_fx):
		push_error("Expired before capture " + str(row))
		get_tree().quit(1)
		return
	var firing := String(row[0]).begins_with("grade_")
	var when := current_fx.fire_f + 3 if firing else current_fx.fire_f - 6
	var aim := current_fx.aim
	var pos := current_fx.orb_pos()
	if firing:
		pos += aim * 0.77
	cam.position = pos + Vector3(2.7,0.56,-0.56) if firing else pos + Vector3(0.66,0.22,-1.62)
	cam.look_at(pos)
	cam.fov = 38.0 if firing else 24.0
	if current_fx.f < when:
		return
	print("VARIANT ", row[0], " frame=", current_fx.f, " orb_m=", current_fx.orb_m, " body_m=", current_fx.body_m)
	_capturing = true
	await RenderingServer.frame_post_draw
	if not headless and shot_dir != "":
		var img := get_viewport().get_texture().get_image()
		img.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		img.save_png(shot_dir.path_join(String(row[0]) + ".png"))
	_capturing = false
	index += 1
	stage = 0
