extends Node3D
## The Duel Courtyard dressing's probe (main.gd --probe env_court_probe; docs/maps/courtyard_dressing.md "Shots"): the
## courtyard with its two duellists standing, dressed (or not: BEFORE=1), seen from fixed cameras. Deterministic (seeded,
## fixed fps).
##   SHOT_DIR=dir    stills (PNG), paused at t = SETTLE: the names in SHOTS (comma list; default: all of CAMS) and, when
##                   asked, "foe_A" / "foe_B" (each player's magister view: A sees B, B sees A). PREFIX names the files.
##   MOVIE=1         the flythrough (for --write-movie): a slow dolly along the north wall at a man's height (the gate, the
##                   windows, the founder), turning to look down the lane at the two wizards; quits after MOVIE_S.
##   VALUE=AB|BA     the value grid (environment_bar.md gate 4): the viewer on his spawn, the foe at z = -3, -1.5, 0, 1.5, 3
##                   on his spawn line; for each, the viewer's magister view (value_<dir>_<k>.png) and the foe's mask
##                   (value_<dir>_<k>_mask.png: the foe alone, white on black). tools/value_check.py reads them.
##                   VALUE_K=comma list of grid indices: only those (memory on a shared machine). VALUE_SAME=1 with BA: the
##                   foe wears B's look as in AB (value_BAs_<k>), so gate 5 compares the light alone, not the robes.
##   PERF=1          frame times: 60 frames in each of the overview, foe_A and foe_B views (CPU/GPU render time and wall
##                   clock), printed as PERF lines.
## Prints COUNTS (lights, shadowed, emitters, Breakables, static shapes, draw calls) and, headless or not, HASH at the end.

var court: Courtyard
var cam: Camera3D
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var movie := OS.get_environment("MOVIE") == "1"
var value_dir := OS.get_environment("VALUE")
var perf := OS.get_environment("PERF") == "1"
var before := OS.get_environment("BEFORE") == "1"
var prefix := OS.get_environment("PREFIX")
var value_k := OS.get_environment("VALUE_K")
var value_same := OS.get_environment("VALUE_SAME") == "1"
## MOVIE_FROM / MOVIE_TO (seconds): one segment of the flythrough (a long render on a shared machine is killed for memory
## before it ends). Before MOVIE_FROM the frames are black and cheap (nothing drawn but a black overlay) while the duel
## simulates on, so every segment continues the same deterministic world; tools join the non-black frames.
var movie_from := OS.get_environment("MOVIE_FROM").to_float()
var movie_to := OS.get_environment("MOVIE_TO").to_float() if OS.get_environment("MOVIE_TO") != "" else MOVIE_S
var preroll: ColorRect
var busy := false
var finished := false
var foes: Array = []
var viewer: Wizard

const SETTLE := 1.6
const MOVIE_S := 13.0
const GRID := [-3.0, -1.5, 0.0, 1.5, 3.0]
## name: [eye, look at, fov]
const CAMS := {
	"overview": [Vector3(-9.0, 5.5, 9.5), Vector3(0.0, 1.0, 0.0), 60.0],
	"duel": [Vector3(2.5, 1.9, 7.4), Vector3(0.7, 1.0, -0.4), 52.0],
	"wide": [Vector3(-9.3, 2.6, 7.2), Vector3(2.0, 2.2, -3.0), 68.0],
	"high": [Vector3(-11.0, 12.0, 10.0), Vector3(0.0, 0.0, 0.0), 55.0],
	"gate": [Vector3(1.6, 1.7, -4.4), Vector3(-0.5, 1.5, -8.0), 55.0],
	"founder": [Vector3(3.3, 1.65, -4.7), Vector3(5.0, 1.35, -7.7), 50.0],
	"notice": [Vector3(-5.2, 1.7, -4.6), Vector3(-7.9, 1.0, -7.9), 55.0],
	"sky": [Vector3(0.0, 1.7, -5.0), Vector3(0.0, 9.5, 8.0), 70.0],
	"fountain": [Vector3(2.3, 1.15, 2.1), Vector3(0.0, 0.75, 0.0), 55.0],
	"floor": [Vector3(-4.6, 1.5, 1.6), Vector3(-6.0, 0.0, 0.0), 50.0],
	"door": [Vector3(5.5, 1.7, 2.6), Vector3(10.0, 1.6, 0.0), 55.0],
}


func _ready() -> void:
	seed(11)
	process_mode = Node.PROCESS_MODE_ALWAYS
	CourtyardDressing.off = before
	court = Courtyard.new()
	court.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	if value_dir == "":
		court.spawn_duelists()
	else:
		_value_setup()
	cam = court.cam
	if movie:
		_fly(0.0)


func _counts() -> void:
	var lights := 0
	var shadowed := 0
	for l in court.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			if (l as Light3D).shadow_enabled:
				shadowed += 1
			continue
		lights += 1
		if (l as Light3D).shadow_enabled:
			shadowed += 1
	var emitters := court.find_children("*", "GPUParticles3D", true, false).size() + court.find_children("*", "CPUParticles3D", true, false).size()
	var shapes := 0
	var dressing := court.get_node_or_null("Dressing")
	var brk := 0
	if dressing != null:
		for b in dressing.find_children("*", "CollisionObject3D", true, false):
			shapes += (b as Node).find_children("*", "CollisionShape3D", false, false).size()
			if b is Breakable:
				brk += 1
	print("COUNTS omni+spot=%d (wand glows included) shadowed=%d emitters=%d dressing_breakables=%d dressing_shapes=%d breakables_all=%d" % [lights, shadowed, emitters, brk, shapes, Breakable.all.size()])


func _pose(at: Vector3, look: Vector3, fov: float) -> void:
	cam.current = true
	cam.position = at
	cam.look_at(look)
	cam.fov = fov


## The flythrough: along the north wall at a man's height past the gate, the windows and the founder, then turning out to
## look down the lane at the two wizards from the founder's corner.
func _fly(tt: float) -> void:
	var k := clampf(tt / MOVIE_S, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var p0 := Vector3(-6.2, 1.75, -5.2)
	var p1 := Vector3(1.0, 1.7, -5.0)
	var p2 := Vector3(6.8, 2.1, -4.6)
	var p3 := Vector3(8.2, 2.4, -2.6)
	var p := _bez(p0, p1, p2, p3, e)
	var l0 := Vector3(-6.5, 1.6, -8.0)
	var l1 := Vector3(0.0, 1.6, -8.0)
	var l2 := Vector3(4.0, 1.5, -7.6)
	var l3 := Vector3(-3.0, 1.2, 0.0)
	var l := _bez(l0, l1, l2, l3, clampf(e * 1.08, 0.0, 1.0))
	_pose(p, l, lerpf(60.0, 56.0, e))


static func _bez(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float) -> Vector3:
	var v := 1.0 - u
	return a * v * v * v + b * 3.0 * v * v * u + c * 3.0 * v * u * u + d * u * u * u


func _physics_process(dt: float) -> void:
	if busy or finished:
		return
	t += dt
	if movie:
		_fly(t)
		_preroll(t < movie_from)
		if t >= movie_to:
			_end()
		return
	if t >= SETTLE:
		busy = true
		_counts()
		if value_dir != "":
			await _value_grid()
		else:
			if shot_dir != "":
				await _stills()
			if perf:
				await _perf()
		_end()


func _preroll(on: bool) -> void:
	if on and preroll == null:
		var cl := CanvasLayer.new()
		cl.layer = 100
		add_child(cl)
		preroll = ColorRect.new()
		preroll.color = Color.BLACK
		preroll.set_anchors_preset(Control.PRESET_FULL_RECT)
		cl.add_child(preroll)
	if preroll != null and preroll.visible != on:
		preroll.visible = on
		cam.cull_mask = 0 if on else MagisterCam.ALL_LAYERS


func _end() -> void:
	finished = true
	var h := ""
	for w: Wizard in court.wizards:
		h += Match.pack_parts(w.f.parts).hex_encode()
	print("HASH ", h.md5_text())
	Physique.forced = ""
	get_tree().quit(0)


func _grab(nm: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("NO IMAGE ", nm)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	img.save_png(shot_dir.path_join(prefix + nm + ".png"))
	print("SHOT ", prefix + nm)


func _use(nm: String) -> void:
	if nm == "foe_A" or nm == "foe_B":
		var w: Wizard = court.wizards[0 if nm == "foe_A" else 1]
		var mc := MagisterCam.attach(w, true)
		mc.overlay.get_parent().visible = false
		mc.place(0.0)
		return
	var c: Array = CAMS[nm]
	_pose(c[0], c[1], c[2])


func _stills() -> void:
	get_tree().paused = true
	var want := OS.get_environment("SHOTS")
	var names: Array = want.split(",") if want != "" else CAMS.keys() + ["foe_A", "foe_B"]
	for nm: String in names:
		_use(nm)
		await _grab(nm)
	get_tree().paused = false


# ------------------------------------------------------------------------------------------------ the value grid

func _value_setup() -> void:
	var ab := value_dir == "AB"
	var vx := -6.0 if ab else 6.0
	var a_col := Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff)
	var b_col := Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff)
	viewer = Wizard.spawn(court, Vector3(vx, 0, 0), Vector3(-vx, 0, 0), a_col if ab else b_col, 0 if ab else 1, "ice" if ab else "fire", "Viewer", "adept" if ab else "master")
	court.wizards.append(viewer)
	for k in GRID.size():
		var g: float = GRID[k]
		if not _want_k(k):
			foes.append(null)
			continue
		# VALUE_SAME=1 (BA only): the foe wears B's look as in AB, so the two directions differ by the light alone (gate 5).
		var b_look := ab or value_same
		var w := Wizard.spawn(court, Vector3(-vx, 0, g), Vector3(vx, 0, 0), b_col if b_look else a_col, 1 if ab else 0, "fire" if b_look else "ice", "Foe%d" % k, "master" if b_look else "adept")
		foes.append(w)
		court.wizards.append(w)


## VALUE_K="0,2" renders only those grid places (one process holding six wizards can run out of memory on a shared box).
func _want_k(k: int) -> bool:
	return value_k == "" or str(k) in value_k.split(",")


func _value_grid() -> void:
	get_tree().paused = true
	var mc := MagisterCam.attach(viewer, true)
	mc.overlay.get_parent().visible = false
	var we: WorldEnvironment = null
	for ch in court.get_children():
		if ch is WorldEnvironment:
			we = ch
	for k in GRID.size():
		if not _want_k(k):
			continue
		for j in foes.size():
			if foes[j] != null:
				(foes[j] as Node3D).visible = j == k
		var foe: Wizard = foes[k]
		var d := foe.f.torso.global_position - viewer.f.torso.global_position
		mc.yaw = atan2(d.x, d.z)
		mc.pitch = deg_to_rad(Tuning.f("camera.pitch_default_deg"))
		mc.place(0.0)
		var nm := "value_%s_%d" % [value_dir + ("s" if value_same else ""), k]
		await _grab(nm)
		# The mask: the foe alone, unshaded white, everything else on no layer, over black.
		var saved := {}
		for gi in foe.find_children("*", "GeometryInstance3D", true, false):
			var g := gi as GeometryInstance3D
			if g.layers == 0 or not g.is_visible_in_tree():
				continue  # (what the frame does not draw: the hat's and the wand's hidden voxel twins)
			saved[g] = [g.layers, g.material_override]
			g.layers = 1 << 15
			var wm := StandardMaterial3D.new()
			wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			wm.albedo_color = Color.WHITE
			g.material_override = wm
		var e: Environment = we.environment
		var bg := e.background_mode
		var fog := e.fog_enabled
		var glow := e.glow_enabled
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color.BLACK
		e.fog_enabled = false
		e.glow_enabled = false
		var cm := mc.cull_mask
		mc.cull_mask = 1 << 15
		await _grab(nm + "_mask")
		mc.cull_mask = cm
		e.background_mode = bg
		e.fog_enabled = fog
		e.glow_enabled = glow
		for g in saved:
			(g as GeometryInstance3D).layers = saved[g][0]
			(g as GeometryInstance3D).material_override = saved[g][1]
	get_tree().paused = false


# ------------------------------------------------------------------------------------------------ frame time

func _perf() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for nm in ["overview", "foe_A", "foe_B"]:
		_use(nm)
		for i in 10:
			await RenderingServer.frame_post_draw
		var cpu := 0.0
		var gpu := 0.0
		var t0 := Time.get_ticks_usec()
		var n := 60
		for i in n:
			await RenderingServer.frame_post_draw
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		var wall := float(Time.get_ticks_usec() - t0) / 1000.0 / n
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prim := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("PERF %s %s cpu_ms=%.2f gpu_ms=%.2f wall_ms=%.1f draw_calls=%d primitives=%d" % ["before" if before else "after", nm, cpu / n, gpu / n, wall, dc, prim])
