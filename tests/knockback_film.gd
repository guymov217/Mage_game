extends Node3D
## Knockback film for Guy (docs/tech/knockback.md 8.6): every hit pushes, blasts throw. Not in the gate. One camera a run:
##   CAM=0 the duel camera (over the caster's shoulder), CAM=1 the side camera (square to the push), CAM=2 the victim's own
##   camera (over his shoulder, toward the caster: it follows his head with smoothing, never rolls), CAM=3 overhead (the
##   travel on the floor). ffmpeg puts the four in a 2x2 grid; the runs are the same physics step for step.
##   CAM=0 VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --fixed-fps 30 \
##     --write-movie duel.avi -- --probe knockback_film
##   (The movie takes the project's viewport size: an override.cfg with display/window/size/viewport_width=960 and
##   viewport_height=540 renders the 960x540 panes.)
## SEG=n plays only segment n. HitEvents built by hand through the real path (HitQueue -> SpellHits.apply -> Knockback +
## Fighter.apply_hit; push_area for the Burst), a plain glowing orb standing in for the spell (the executors and their VFX are
## P3-2). Sound: Knockback's body blows and landings, the Breakables' own, a whoosh at each release (Sfx).
## Hitstop and the camera kick (bible 6.1, 6.2): when scripts/ordan/vfx/feel_service.gd is in the build (the VFX branch),
## FeelService runs OFFLINE: the stop's class from the hit's momentum, started on Knockback.pushed (the impulses are already
## on the parts: the stop releases them at full speed); the caster's release kick on the duel camera, the victim's kick away
## from the hit by tier (0.5 deg rock and stagger, 1.0 knockdown, 1.5 throw, at most 2 in all) and trauma on his own camera.
## Without it the film runs the same, with no stop and no kick (as online: the push alone sells the hit).

const LINE_X := 6.0
const CASTER := Vector3(6.0, 0.0, -7.0)
const VICTIM_Z := -4.6
const KICK_DEG := [0.5, 0.5, 1.0, 1.5]   # the victim camera's kick by tier (deg; FeelService clamps the total at 2)
const FEEL_PATH := "res://scripts/ordan/vfx/feel_service.gd"
const DUEL_KICK_DEG := 1.2      # the duel camera's kick on a throw (deg; FeelService clamps the total at 2)
const CAM_CLEAR_M := 0.25       # the victim camera keeps this far from the world (a sphere cast from his head; debris ignored)

var court: Courtyard
var caster: Wizard
var cams: Array = []
var labels: Array = []
var only := OS.get_environment("SEG")
var which := int(OS.get_environment("CAM")) if OS.get_environment("CAM") != "" else 0
var victims: Array = []
var extra: Array = []
var feel: Node = null
var focus: Fighter = null       # the victim his own camera follows
var focus_from := Vector3.ZERO  # where his foe stands (the camera looks that way, a fixed way per segment: it never spins with him)
var _cam_arm := Vector3.ZERO
var _cam_set := false
var last_J := 0.0


func _ready() -> void:
	seed(7)
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	if Fx.current == null:
		var fx := Fx.new(DisplayServer.get_name() == "headless")
		add_child(fx)
	caster = Wizard.spawn(court, CASTER, Vector3(LINE_X, 0, 10), Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "fire", "Caster", "adept")
	_panes()
	if not court.headless:
		var score := OrdanScore.attach(court, "courtyard", [caster], court.columns + court.low_walls)
		court.knock.pushed.connect(score.exchange.unbind(2), CONNECT_ONE_SHOT)
		score.begin()
	_feel()
	court.knock.pushed.connect(_on_pushed)
	court.knock.impact.connect(func(f: Fighter, what: Object, J: float) -> void:
		print("FILM impact %d %s %s J %.1f" % [Engine.get_process_frames(), f.name, "floor" if what == null else String((what as Node).name), J]))
	_run()


func _feel() -> void:
	if not ResourceLoader.exists(FEEL_PATH):
		print("FILM feel: none in this build (no hitstop, no kick)")
		return
	feel = (load(FEEL_PATH) as GDScript).new()
	add_child(feel)
	feel.set("fps", 30.0)
	if which == 0 or which == 2:
		feel.call("attach_camera", cams[which])
	print("FILM feel: FeelService offline")


func _process(_dt: float) -> void:
	_rig()
	if feel != null:
		feel.call("tick", 1.0 / 30.0)


## The victim's own camera: over his shoulder (behind and above his head, a little to the right), looking toward his foe;
## its place follows his head with smoothing, its way is fixed per segment (no spin, no roll while he tumbles).
func _rig() -> void:
	if which != 2:
		return
	var c: Camera3D = cams[2]
	if focus == null or not is_instance_valid(focus) or focus.head == null or not is_instance_valid(focus.head):
		return
	var h := focus.head.global_position
	var way := focus_from - h
	way.y = 0.0
	way = way.normalized() if way.length() > 0.01 else Vector3(0, 0, -1)
	var right := way.cross(Vector3.UP).normalized()
	var want := h - way * 2.3 + Vector3.UP * 0.55 + right * 0.45
	want.y = maxf(want.y, 0.6)
	var pivot := h + Vector3.UP * 0.1
	var space := get_viewport().world_3d.direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = CAM_CLEAR_M
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.collision_mask = VoxelPart.LAYER_WORLD
	q.transform = Transform3D(Basis.IDENTITY, pivot)
	# Ease the boom relative to the head. A fast throw cannot overtake
	# the camera and a landing cannot leave its aim at the old height.
	var k := 1.0 - exp(-8.0 / 30.0)
	var offset := want - pivot
	var previous := _cam_arm if _cam_set else offset
	var boom := previous.lerp(offset, k)
	var eye := _clear_boom(space, q, pivot, boom)
	# Roll up and over low cover. Prefer a clear position near the last
	# one so the camera stays on the same side as loose rubble passes.
	if eye.distance_to(pivot) < 1.8:
		var best := INF
		for pitch: float in [0.0, 0.32, 0.62, 0.9, 1.18, 1.4]:
			var raised := offset.rotated(right, -pitch)
			if raised.y < offset.y:
				continue
			var candidate := _clear_boom(space, q, pivot, raised)
			var arm := candidate - pivot
			var cost := arm.distance_to(previous) + 0.3 * arm.distance_to(offset)
			cost += 4.0 * maxf(0.0, 1.8 - arm.length())
			if cost < best:
				best = cost
				eye = candidate
	# A small object crossing the pivot can block every sweep for a
	# frame or two. Keep the last usable arm in that case. Collapsing
	# the boom puts the lens inside the tumbling wizard.
	if eye.distance_to(pivot) < 1.1:
		eye = pivot + previous
	_cam_set = true
	_cam_arm = eye - pivot
	c.position = eye
	# Keep the subject visible even against the fountain. A distant
	# look target loses him as soon as the camera rises over the wall.
	var aim := h + (way * 0.32 + Vector3.DOWN * 0.14) * minf(1.0, _cam_arm.length() / 2.0)
	if (aim - eye).cross(Vector3.UP).length_squared() > 0.00001:
		c.look_at(aim, Vector3.UP)


func _clear_boom(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, pivot: Vector3, arm: Vector3) -> Vector3:
	q.motion = arm
	var hit := space.cast_motion(q)
	return pivot + arm * (hit[0] if hit.size() == 2 else 1.0)


func _follow(f: Fighter, from: Vector3) -> void:
	focus = f
	focus_from = from
	_cam_set = false


func _on_pushed(f: Fighter, info: Dictionary) -> void:
	print("FILM push %d %s tier %d dv %.2f" % [Engine.get_process_frames(), f.name, int(info.tier), float(info.dv)])
	if feel == null:
		return
	if which == 0 and int(info.tier) >= Knockback.DOWN:
		# The duel camera feels a throw (fix round 2: the release kick alone was too small to see): 1.2 deg up, over 2
		# frames, back in 0.12 s.
		(feel.get("kicks") as Array).append({"deg": Vector3(DUEL_KICK_DEG, 0.0, 0.0), "push": Vector3.ZERO, "t": 0.0, "attack": 2.0 / 30.0, "recover": 0.12})
	if which == 2 and is_same(f, focus):
		var cam: Camera3D = cams[2]
		var d: Vector3 = cam.global_transform.basis.inverse() * (info.dir as Vector3)
		var deg: float = KICK_DEG[int(info.tier)]
		var vd: GDScript = load("res://scripts/ordan/vfx/vfx_data.gd")
		# away from the hit: the view pitches up and turns with the push (FeelService's own kick list, its attack and recover).
		(feel.get("kicks") as Array).append({"deg": Vector3(deg * clampf(-d.z, 0.3, 1.0), -deg * d.x, 0.0), "push": Vector3.ZERO, "t": 0.0,
			"attack": float(vd.call("f", "vfx.cam.victim_kick_frames")) / 30.0, "recover": float(vd.call("f", "vfx.cam.victim_recover_ms")) / 1000.0})
		feel.call("add_trauma", 0.15 * float(int(info.tier) + 1))


func _panes() -> void:
	# (One camera a run: four panes in one run do not fit in memory beside the other jobs.)
	var layer := CanvasLayer.new()
	add_child(layer)
	for i in 4:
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
	if which != 0:
		lab.visible = false   # (the caption once, on the duel pane)
	var tag := Label.new()
	tag.position = get_viewport().get_visible_rect().size - Vector2(230, 36)
	tag.text = ["duel camera (caster)", "side camera", "victim's own camera", "overhead"][which]
	tag.add_theme_font_size_override("font_size", 18)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	tag.add_theme_constant_override("outline_size", 6)
	layer.add_child(tag)
	(cams[0] as Camera3D).fov = 34.0
	(cams[1] as Camera3D).fov = 46.0
	(cams[2] as Camera3D).fov = 60.0
	(cams[3] as Camera3D).fov = 50.0
	_aim(VICTIM_Z + 1.5)


## The duel camera over the caster's right shoulder down the line, the side camera square to the line, the overhead camera
## above, all on `z`.
func _aim(z: float) -> void:
	var c0: Camera3D = cams[0]
	c0.fov = 34.0
	c0.position = CASTER + Vector3(0.55, 1.95, -0.9)
	c0.look_at(Vector3(LINE_X, 0.7, z + 1.0))
	var c1: Camera3D = cams[1]
	c1.fov = 46.0
	c1.position = Vector3(9.4, 1.45, z)
	c1.look_at(Vector3(LINE_X, 0.95, z))
	_top(Vector3(LINE_X, 0, z))


func _top(at: Vector3, h := 7.5) -> void:
	var c3: Camera3D = cams[3]
	c3.position = at + Vector3(0.0, h, -0.01)
	c3.look_at(at, Vector3(0, 0, 1))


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


func _wiz(at: Vector3, face := CASTER, school := "ice") -> Fighter:
	var w := Wizard.spawn(court, at, face, Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, school, "Victim", "master")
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
	focus = null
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


## The impact (fix round 2): a flash in the school's colour at the struck point, swelling and gone in 0.2 s, with a light,
## and sparks: the frame the stop holds shows the hit.
func _flash(at: Vector3, school: String, J: float) -> void:
	var col := Wizard.school_color(school)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 6.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	add_child(mi)
	mi.global_position = at
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 6.0
	l.omni_range = 3.0
	mi.add_child(l)
	var big := clampf(0.12 + J / 900.0, 0.14, 0.4)
	if Fx.current != null:
		Fx.current.burst("sparks", at, int(clampf(J / 6.0, 8.0, 40.0)), Vector3.UP, 1.0, col)
	var n := 24
	for i in n:
		if not is_instance_valid(mi):
			return
		var u := float(i) / float(n - 1)
		mi.scale = Vector3.ONE * big * (0.6 + 1.4 * u)
		mat.albedo_color.a = 0.85 * (1.0 - u)
		l.light_energy = 6.0 * (1.0 - u)
		await get_tree().physics_frame
	mi.queue_free()


## A bolt of `J` N s of `school` flies to `f`'s `part` (0.25 s) along `dir` and lands. From the caster's wand, or from `from`.
func _bolt(f: Fighter, part: VoxelPart, J: float, school: String, r := 0.1, dir := Vector3(0, 0, 1), from: Variant = null) -> void:
	var start: Vector3 = from if from != null else (caster.tip() if caster.f.alive else CASTER + Vector3(0, 1.3, 0.5))
	var orb := _orb(school, r)
	Sfx.play("whoosh", start, 0.25)   # (fix round 2: 6 dB under the body sounds, which carry the hit)
	if feel != null and which == 0 and from == null:
		feel.call("release_kick", 2 if J > 100.0 else (1 if J > 20.0 else 0), 2.5 if J > 100.0 else 1.0)
	for i in 30:
		var to := part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
		orb.global_position = start.lerp(to, float(i + 1) / 30.0)
		await get_tree().physics_frame
	_land(f, part, J, school, dir)
	_flash(part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01), school, J)
	if feel != null:
		# (fix round 2: the stop starts on the frame the orb touches him, with the flash on it, not a frame later on an
		# empty one: the push lands as it ends)
		feel.call("hit", J, {"charge": 2.5 if J > 100.0 else 1.0})
	await _steps(4)
	orb.queue_free()


func _land(f: Fighter, part: VoxelPart, J: float, school: String, dir: Vector3) -> void:
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = "blunt"
	ev.velocity = dir * 22.0
	ev.mass_kg = J / 22.0
	ev.point = part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01)
	last_J = J
	court.hits.push(ev, f, part)
	print("FILM land %d" % Engine.get_process_frames())


## A chalk line on the floor at `at`, `w` wide across x (the start of a travel), and ticks every 0.5 m along +z for `n`.
func _chalk(at: Vector3, w := 1.2, n := 0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.9, 0.82)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in n + 1:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w if i == 0 else w * 0.35, 0.006, 0.035 if i == 0 else 0.02)
		mi.mesh = bm
		mi.material_override = mat
		add_child(mi)
		mi.global_position = at + Vector3(0, 0.004, 0.5 * float(i))
		extra.append(mi)


func _run() -> void:
	await _steps(30)
	var segs := [_seg_small, _seg_medium, _seg_great, _seg_burst, _seg_jump, _seg_ward, _seg_air_tk, _seg_shoulder, _seg_wall, _seg_wizard]
	for i in segs.size():
		if only != "" and int(only) != i:
			continue
		await (segs[i] as Callable).call()
		await _clear()
	set_process(false)
	court.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0)


func _seg_small() -> void:
	var f := _wiz(Vector3(LINE_X, 0, VICTIM_Z))
	_follow(f, CASTER)
	_aim(VICTIM_Z + 0.5)
	_say("1. Small fire bolt (13 N s): a rock.\nHis upper body flinches back and rights itself, feet planted")
	await _secs(0.8)
	await _bolt(f, f.torso, 12.6, "fire", 0.07)
	await _secs(1.8)


func _seg_medium() -> void:
	var f := _wiz(Vector3(LINE_X, 0, VICTIM_Z))
	_follow(f, CASTER)
	_aim(VICTIM_Z + 0.7)
	_say("2. Medium fire bolt (31 N s): a stagger.\nTrunk back, head snaps, arms trail, a step back in dust")
	await _secs(0.8)
	await _bolt(f, f.torso, 31.0, "fire", 0.1)
	await _secs(2.0)


func _seg_great() -> void:
	var f := _wiz(Vector3(LINE_X, 0, VICTIM_Z))
	_follow(f, CASTER)
	var screen := court.add_wood_screen(Vector3(LINE_X, 0, VICTIM_Z + 2.4), 0.0)
	extra.append(screen)
	_aim(VICTIM_Z + 2.2)
	_say("3. Great charged bolt (138 N s): a throw. He folds at the hit,\nflies into the wooden screen and it breaks")
	await _secs(0.8)
	await _bolt(f, f.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire", 0.16)
	await _secs(3.0)


func _seg_burst() -> void:
	var a := _wiz(Vector3(LINE_X - 0.65, 0, VICTIM_Z + 1.0))
	var b := _wiz(Vector3(LINE_X + 0.65, 0, VICTIM_Z + 1.0))
	_follow(a, CASTER)
	(cams[1] as Camera3D).position = Vector3(LINE_X, 2.6, VICTIM_Z + 1.0 + 5.0)
	(cams[1] as Camera3D).look_at(Vector3(LINE_X, 0.7, VICTIM_Z + 1.0))
	(cams[0] as Camera3D).position = CASTER + Vector3(0.9, 2.4, -1.6)
	(cams[0] as Camera3D).look_at(Vector3(LINE_X, 0.7, VICTIM_Z + 1.0))
	(cams[0] as Camera3D).fov = 60.0
	(cams[1] as Camera3D).fov = 62.0
	_top(Vector3(LINE_X, 0, VICTIM_Z + 1.0))
	_say("4. A Burst between two wizards:\nboth thrown away from its centre")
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
	last_J = 40.0
	Sfx.play("boom", centre, 0.8)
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
	await _secs(2.6)


func _seg_jump() -> void:
	# (Side by side across the side camera, square to the push: the standing one nearer the caster, the jumping one 2.5 m on;
	# a chalk line at each start, ticks every half metre: the travel reads on the floor.)
	var za := VICTIM_Z - 0.3
	var zb := VICTIM_Z + 2.2
	var s := _wiz(Vector3(LINE_X - 0.5, 0, za))
	var j := _wiz(Vector3(LINE_X + 0.5, 0, zb))
	_follow(j, CASTER)
	_chalk(Vector3(LINE_X - 0.5, 0, za), 1.2, 4)
	_chalk(Vector3(LINE_X + 0.5, 0, zb), 1.2, 4)
	var c0: Camera3D = cams[0]
	# Both the jump apex and the chalk at the grounded wizard's feet.
	c0.fov = 57.0
	c0.position = CASTER + Vector3(1.6, 2.6, -1.0)
	c0.look_at(Vector3(LINE_X, 1.65, (za + zb) * 0.5))
	var c1: Camera3D = cams[1]
	c1.fov = 60.0
	c1.position = Vector3(LINE_X + 4.0, 1.5, (za + zb) * 0.5 + 0.6)
	c1.look_at(Vector3(LINE_X, 1.2, (za + zb) * 0.5 + 0.6))
	_top(Vector3(LINE_X, 0, (za + zb) * 0.5 + 0.6), 8.0)
	_say("5. The same medium bolt: standing (left on the side camera)\nand in mid-air (right): in the air he flies further")
	await _secs(0.8)
	var wj: Wizard = j.get_parent()
	wj._stance["jump"] = true
	await _steps(2)
	wj._stance.erase("jump")
	await _steps(26)
	_bolt(s, s.torso, 31.0, "fire", 0.1)
	await _bolt(j, j.torso, 31.0, "fire", 0.1)
	await _secs(2.2)
	_say("5. End positions: standing %.2f m, in mid-air %.2f m\n(chalk at each start, ticks every 0.5 m)" % [s.torso.global_position.z - za, j.torso.global_position.z - zb])
	await _secs(0.9)


func _seg_ward() -> void:
	var o := _wiz(Vector3(LINE_X + 0.9, 0, VICTIM_Z))
	var w := _wiz(Vector3(LINE_X - 0.9, 0, VICTIM_Z))
	_follow(o, CASTER)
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
	_say("6. The same great bolt: no Ward (left / near) is thrown,\nthe Ward (right / far) lets half through")
	await _secs(0.8)
	_bolt(o, o.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire", 0.16)
	await _bolt(w, w.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire", 0.16)
	# (fix round 2: the pane was gone on the impact frame) it takes the blow: a flare, held to impact + 0.15 s, then gone
	for i in 18:
		var u := float(i) / 17.0
		mat.emission_energy_multiplier = lerpf(6.0, 1.0, u)
		mat.albedo_color.a = lerpf(0.8, 0.35, u)
		pane.scale = Vector3.ONE * (1.0 + 0.12 * (1.0 - u))
		await get_tree().physics_frame
	pane.visible = false
	await _secs(2.85)


func _seg_air_tk() -> void:
	# (The same momentum, 110 N s: air shoves at once, his limbs splay; telekinesis grips, lifts and holds him still, then
	# throws the whole of him as one piece.)
	var a := _wiz(Vector3(LINE_X + 0.9, 0, VICTIM_Z))
	var k := _wiz(Vector3(LINE_X - 0.9, 0, VICTIM_Z))
	_follow(k, CASTER)
	_aim(VICTIM_Z + 1.6)
	_side_high(VICTIM_Z + 1.6)
	_say("7. The same momentum (110 N s). Air (left / near): an instant shove, limbs splay.\nTelekinesis (right / far): grips, lifts, holds, then throws him whole")
	await _secs(0.8)
	_bolt(a, a.torso, 110.4, "air", 0.12)
	await _bolt(k, k.torso, 110.4, "telekinesis", 0.12)
	await _secs(3.0)


func _seg_shoulder() -> void:
	var c := _wiz(Vector3(LINE_X + 0.9, 0, VICTIM_Z))
	var s := _wiz(Vector3(LINE_X - 0.9, 0, VICTIM_Z))
	_follow(s, CASTER)
	_aim(VICTIM_Z + 0.8)
	_side_high(VICTIM_Z + 0.8)
	_say("8. The same medium bolt: on the chest (left) he steps straight back,\non the right shoulder (right) it turns him")
	await _secs(0.8)
	_bolt(c, c.torso, 31.0, "fire", 0.1)
	await _bolt(s, s.arm.R.upper, 31.0, "fire", 0.1)
	await _secs(2.2)


func _seg_wall() -> void:
	# (Thrown across the yard into the low stone wall at x = 3.5: from the east, along -x.)
	var at := Vector3(5.9, 0, 0.6)
	var f := _wiz(at, at + Vector3(4, 0, 0))
	var from := at + Vector3(4.0, 1.3, 0.0)
	_follow(f, at + Vector3(6, 0, 0))
	var c0: Camera3D = cams[0]
	c0.fov = 50.0
	c0.position = at + Vector3(4.6, 2.3, -0.8)
	c0.look_at(Vector3(3.8, 0.8, 0.3))
	var c1: Camera3D = cams[1]
	c1.fov = 55.0
	c1.position = Vector3(4.6, 1.8, 5.4)
	c1.look_at(Vector3(4.6, 0.7, 0.3))
	_top(Vector3(4.6, 0, 0.3), 7.0)
	_say("9. Great earth bolt: thrown into the low stone wall.\nHe strikes it, the landing is a blow on him")
	await _secs(0.8)
	await _bolt(f, f.torso, 160.0, "earth", 0.15, Vector3(-1, 0, 0), from)
	await _secs(3.0)


func _seg_wizard() -> void:
	var a := _wiz(Vector3(LINE_X, 0, VICTIM_Z))
	var b := _wiz(Vector3(LINE_X, 0, VICTIM_Z + 1.6))
	_follow(a, CASTER)
	_aim(VICTIM_Z + 1.4)
	_say("10. Great charged bolt: thrown into another wizard.\nThe bodies meet, he is struck and knocked over")
	await _secs(0.8)
	await _bolt(a, a.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire", 0.16)
	await _secs(3.0)
