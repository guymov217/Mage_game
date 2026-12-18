extends Node3D
## Knockback film for Guy (docs/tech/knockback.md): every hit pushes, blasts throw. Not in the gate. The duel camera (over
## the caster's shoulder, CAM=0) or the side camera (CAM=1), one a run, labelled, put side by side with ffmpeg; HitEvents built by hand through the real
## path (HitQueue -> SpellHits.apply -> Knockback + Fighter.apply_hit; push_area for the Burst), with a plain glowing orb
## standing in for the spell (the spell executors and their VFX are P3-2).
##   CAM=0 VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --fixed-fps 30 \
##     --write-movie duel.avi -- --probe knockback_film          (then CAM=1 side.avi; ffmpeg hstack)
##   (The movie takes the project's viewport size: an override.cfg with display/window/size/viewport_width=960 and
##   viewport_height=540 renders the 960x540 panes.)
## SEG=n plays only segment n (0..5).

const PANE := Vector2i(960, 540)
const LINE_X := 6.0
const CASTER := Vector3(6.0, 0.0, -7.0)
const VICTIM_Z := -4.6

var court: Courtyard
var caster: Wizard
var cams: Array = []
var labels: Array = []
var only := OS.get_environment("SEG")
var which := int(OS.get_environment("CAM")) if OS.get_environment("CAM") != "" else 0
var victims: Array = []
var extra: Array = []


func _ready() -> void:
	seed(7)
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	caster = Wizard.spawn(court, CASTER, Vector3(LINE_X, 0, 10), Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "fire", "Caster", "adept")
	_panes()
	_run()


func _panes() -> void:
	# (One camera a run, CAM=0 the duel camera, CAM=1 the side camera: two panes in one run did not fit in memory beside the
	# other jobs. The two runs are the same physics step for step; ffmpeg puts them side by side.)
	var layer := CanvasLayer.new()
	add_child(layer)
	for i in 2:
		var cam := Camera3D.new()
		add_child(cam)
		cams.append(cam)
	(cams[which] as Camera3D).current = true
	var lab := Label.new()
	lab.position = Vector2(18, 12)
	lab.add_theme_font_size_override("font_size", 24)
	lab.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	lab.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lab.add_theme_constant_override("outline_size", 8)
	layer.add_child(lab)
	labels.append(lab)
	var tag := Label.new()
	tag.position = Vector2(PANE.x - 170, PANE.y - 36)
	tag.text = "duel camera" if which == 0 else "side camera"
	tag.add_theme_font_size_override("font_size", 18)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	tag.add_theme_constant_override("outline_size", 6)
	layer.add_child(tag)
	(cams[0] as Camera3D).fov = 34.0
	(cams[1] as Camera3D).fov = 46.0
	_aim(VICTIM_Z + 1.5)


## The duel camera over the caster's right shoulder down the line, the side camera square to the line, both on `z`.
func _aim(z: float) -> void:
	var c0: Camera3D = cams[0]
	c0.position = CASTER + Vector3(0.55, 1.95, -0.9)
	c0.look_at(Vector3(LINE_X, 0.9, z + 1.0))
	var c1: Camera3D = cams[1]
	c1.position = Vector3(9.4, 1.45, z)
	c1.look_at(Vector3(LINE_X, 0.95, z))


## Two wizards side by side on the line: the side camera goes up and wider so the near one does not hide the far one.
func _side_high(z: float) -> void:
	var c1: Camera3D = cams[1]
	c1.fov = 58.0
	c1.position = Vector3(9.6, 3.4, z)
	c1.look_at(Vector3(LINE_X - 0.4, 0.6, z))


func _say(text: String) -> void:
	print("FILM say %d %s" % [Engine.get_process_frames(), text.replace("\n", " ")])
	for l: Label in labels:
		l.text = text


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _steps(int(s * 120.0))


func _wiz(at: Vector3, school := "ice") -> Fighter:
	var w := Wizard.spawn(court, at, CASTER, Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, school, "Victim", "master")
	victims.append(w)
	return w.f


func _clear() -> void:
	Knockback.ward_check = Callable()
	for w in victims:
		if is_instance_valid(w):
			if Combat.current != null:
				Combat.current.fighters.erase((w as Wizard).f)
			(w as Node).queue_free()
	victims.clear()
	for e in extra:
		if is_instance_valid(e):
			(e as Node).queue_free()
	extra.clear()
	await _steps(2)


func _orb(school: String, r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	var col := Wizard.school_color(school)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 2.0
	l.omni_range = 2.5
	mi.add_child(l)
	return mi


## A bolt of `J` N s of `school` flies from the caster's wand to `f`'s `part` (0.25 s) and lands.
func _bolt(f: Fighter, part: VoxelPart, J: float, school: String, r := 0.1) -> void:
	var dir := Vector3(0, 0, 1)
	var from := caster.tip() if caster.f.alive else CASTER + Vector3(0, 1.3, 0.5)
	var orb := _orb(school, r)
	for i in 30:
		var to := part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
		orb.global_position = from.lerp(to, float(i + 1) / 30.0)
		await get_tree().physics_frame
	_land(f, part, J, school, dir)
	orb.queue_free()


func _land(f: Fighter, part: VoxelPart, J: float, school: String, dir: Vector3) -> void:
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = "blunt"
	ev.velocity = dir * 22.0
	ev.mass_kg = J / 22.0
	ev.point = part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
	court.hits.push(ev, f, part)
	print("FILM land %d" % Engine.get_process_frames())


func _run() -> void:
	await _steps(30)
	var segs := [_seg_small, _seg_medium, _seg_great, _seg_burst, _seg_jump, _seg_ward]
	for i in segs.size():
		if only != "" and int(only) != i:
			continue
		await (segs[i] as Callable).call()
		await _clear()
	get_tree().quit(0)


func _seg_small() -> void:
	var f := _wiz(Vector3(LINE_X, 0, VICTIM_Z))
	_aim(VICTIM_Z + 0.5)
	_say("Small fire bolt (13 N s):\nit rocks him")
	await _secs(0.8)
	await _bolt(f, f.torso, 12.6, "fire", 0.07)
	await _secs(1.8)


func _seg_medium() -> void:
	var f := _wiz(Vector3(LINE_X, 0, VICTIM_Z))
	_aim(VICTIM_Z + 0.7)
	_say("Medium fire bolt (31 N s):\nhe staggers a step back")
	await _secs(0.8)
	await _bolt(f, f.torso, 31.0, "fire", 0.1)
	await _secs(2.0)


func _seg_great() -> void:
	var f := _wiz(Vector3(LINE_X, 0, VICTIM_Z))
	var screen := court.add_wood_screen(Vector3(LINE_X, 0, VICTIM_Z + 2.4), 0.0)
	extra.append(screen)
	_aim(VICTIM_Z + 2.2)
	_say("Great charged bolt (138 N s): off his feet,\nthrown into the wooden screen, it breaks")
	await _secs(0.8)
	await _bolt(f, f.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire", 0.16)
	await _secs(3.6)


func _seg_burst() -> void:
	var a := _wiz(Vector3(LINE_X - 0.65, 0, VICTIM_Z + 1.0))
	var b := _wiz(Vector3(LINE_X + 0.65, 0, VICTIM_Z + 1.0))
	(cams[1] as Camera3D).position = Vector3(LINE_X, 2.6, VICTIM_Z + 1.0 + 5.0)
	(cams[1] as Camera3D).look_at(Vector3(LINE_X, 0.7, VICTIM_Z + 1.0))
	(cams[0] as Camera3D).position = CASTER + Vector3(0.9, 2.4, -1.6)
	(cams[0] as Camera3D).look_at(Vector3(LINE_X, 0.7, VICTIM_Z + 1.0))
	(cams[0] as Camera3D).fov = 60.0
	(cams[1] as Camera3D).fov = 62.0
	_say("A Burst between two wizards:\nboth thrown away from its centre")
	await _secs(0.8)
	var centre := Vector3(LINE_X, 0.9, VICTIM_Z + 1.0)
	var orb := _orb("fire", 0.2)
	orb.global_position = centre
	var ev := HitEvent.new()
	ev.school = "fire"
	ev.kind = "blunt"
	ev.point = centre
	ev.radius_m = 2.4
	ev.velocity = Vector3(0, 0, 12.0)
	ev.mass_kg = 40.0 / 12.0
	court.hits.push_area(ev, a)
	court.hits.push_area(ev, b)
	print("FILM land %d" % Engine.get_process_frames())
	for i in 30:
		var k := float(i + 1) / 30.0
		orb.scale = Vector3.ONE * (1.0 + 10.0 * k)
		((orb.material_override) as StandardMaterial3D).albedo_color.a = 1.0 - k
		((orb.material_override) as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		await get_tree().physics_frame
	orb.queue_free()
	await _secs(3.0)
	(cams[0] as Camera3D).fov = 34.0
	(cams[1] as Camera3D).fov = 46.0
	_aim(VICTIM_Z + 1.5)


func _seg_jump() -> void:
	# (The duel camera looks along +z: +x is on its left. The side camera looks along -x: +x is near.)
	var s := _wiz(Vector3(LINE_X + 0.9, 0, VICTIM_Z))
	var j := _wiz(Vector3(LINE_X - 0.9, 0, VICTIM_Z))
	_aim(VICTIM_Z + 0.9)
	_side_high(VICTIM_Z + 0.9)
	_say("The same medium bolt: standing (left / near)\nand in mid-air (right / far): flies further")
	await _secs(0.8)
	var wj: Wizard = j.get_parent()
	wj._stance["jump"] = true
	await _steps(2)
	wj._stance.erase("jump")
	await _steps(26)
	_bolt(s, s.torso, 31.0, "fire", 0.1)
	await _bolt(j, j.torso, 31.0, "fire", 0.1)
	await _secs(2.6)


func _seg_ward() -> void:
	var o := _wiz(Vector3(LINE_X + 0.9, 0, VICTIM_Z))
	var w := _wiz(Vector3(LINE_X - 0.9, 0, VICTIM_Z))
	# (The Ward is not on main: a pane of light before the right one stands in for it, and Knockback's hook says he holds it.)
	var pane := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.3)
	pane.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.85, 1.0, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.8, 1.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.material_override = mat
	add_child(pane)
	pane.global_position = Vector3(LINE_X - 0.9, 1.35, VICTIM_Z - 0.55)
	extra.append(pane)
	Knockback.ward_check = func(f: Fighter, _dir: Vector3) -> bool: return is_same(f, w)
	_aim(VICTIM_Z + 1.8)
	_side_high(VICTIM_Z + 1.8)
	_say("The same great bolt: no Ward (left / near) flies,\nthe Ward (right / far) lets half through")
	await _secs(0.8)
	_bolt(o, o.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire", 0.16)
	await _bolt(w, w.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire", 0.16)
	pane.visible = false
	await _secs(3.2)
