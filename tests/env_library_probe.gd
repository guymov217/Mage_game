extends Node3D
## The Great Library's probe (main.gd --probe env_library_probe): the map (MAP=library, the default here; MAP=courtyard
## builds the courtyard instead, for the frame-time comparison), the two duellists on their spawns. Deterministic
## (seeded, fixed fps).
##   SHOT_DIR=dir   stills: lib_wide (the overview from the gallery corner), lib_duel (both wizards, from the south nave
##                  edge), lib_magA / lib_magB (each player's magister view at default pitch), lib_d_cistern, lib_d_case,
##                  lib_d_aisle, lib_d_gallery (the detail crops), then a bookcase struck once (lib_break1: it leans)
##                  and again (lib_break2: it falls)
##   VALUE=z        no other stills: the foe-value pair at grid position z (A at (-6, 0, -z), B at (6, 0, z)): for each
##                  direction the magister view (val_<z>_AB.png / _BA.png) and the same frame with only the foe drawn,
##                  white-lit on black (val_<z>_AB_mask.png ...), for tools/lib_value_check.py
##   MOVIE=1        no stills: the flythrough (from the west door along the meridian, rising past the chandeliers to the
##                  gallery, turning to look down on the duel), 13 s, for --write-movie
##   STILLS=a,b     only those of the stills above, and also: lib_low (the lane at a man's knee height, from behind A),
##                  lib_fire (A's magister view, B's fire trace drawn in the world), lib_ice (B's view, A's ice trace);
##                  lib_break1/lib_break2 are taken from the foe's (B's) side of the struck bookcase
##   SAME_ROBE=1    (with VALUE) both duellists in robe A's colour: the map's own fairness, robes aside
##   COLLIDERS=file headless: writes every collider's box, the spawns, the cover, the water and the hazards as JSON (for
##                  tools/lib_rules_sheet.py, the top-down rules sheet drawn from the real colliders)
##   RENDERPERF=1   drawn: 120 frames each from the overview, A's and B's magister views; prints RPERF wall-clock ms per
##                  frame and the viewport's measured render time (cpu, gpu), for the lavapipe comparison with MAP=courtyard
##   PERF=1         headless: 600 physics ticks with both wizards after 1 s of settling; prints PERF mean / p99 (ms)
## Prints HASH (the bodies' state) and COUNTS at the end: two runs must print the same.

var lib: Node3D
var cam: Camera3D
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var movie := OS.get_environment("MOVIE") == "1"
var perf := OS.get_environment("PERF") == "1"
var rperf := OS.get_environment("RENDERPERF") == "1"
var rp := {}
var value_z := OS.get_environment("VALUE")
var map := OS.get_environment("MAP") if OS.get_environment("MAP") != "" else "library"
var done := {}
var busy := false
var ticks: Array = []
var frames: Array = []
var last_us := 0

const MOVIE_END := 13.0


func _ready() -> void:
	seed(11)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var headless := DisplayServer.get_name() == "headless"
	if value_z != "":
		value_list = Array(value_z.split(","))
		if not _next_value():
			print("VALUE all done")
			get_tree().quit(0)
			return
	_make_lib(headless)
	cam = lib.get("cam")
	_counts()
	if OS.get_environment("COLLIDERS") != "" and map == "library":
		_dump_colliders(OS.get_environment("COLLIDERS"))
		_end()


## VALUE=-3,-1.5,0,1.5,3: the positions in turn, one process (the map rebuilt for each; a position whose four frames
## are already in SHOT_DIR is skipped, so a run that was stopped resumes where it was).
var value_list: Array = []

func _next_value() -> bool:
	while not value_list.is_empty():
		var z := String(value_list.pop_front()).strip_edges()
		var tag := z.replace(".", "p").replace("-", "m")
		if FileAccess.file_exists(shot_dir.path_join("val_%s_BA_mask.png" % tag)):
			continue
		value_z = z
		return true
	return false


func _make_lib(headless: bool) -> void:
	var t0 := Time.get_ticks_usec()
	if map == "courtyard":
		var c := Courtyard.new()
		add_child(c)
		c.build(headless)
		lib = c
	else:
		# (memory on a shared machine: no chunk models warmed unless a still breaks something)
		GreatLibrary.warm_chunks = movie or (value_z == "" and (stills_only == "" or "lib_break" in stills_only)) or perf
		var g := GreatLibrary.new()
		add_child(g)
		g.build(headless)
		lib = g
		if value_z != "":
			var z := float(value_z)
			(g.spawns[0] as Marker3D).position = Vector3(-6.0, 0.0, -z)
			(g.spawns[1] as Marker3D).position = Vector3(6.0, 0.0, z)
			if OS.get_environment("SAME_ROBE") == "1":
				var ra := Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff)
				g.robe_override = [ra, ra]
	print("BUILD %s %.1f ms" % [map, (Time.get_ticks_usec() - t0) / 1000.0])
	lib.call("spawn_duelists")


func _dump_colliders(path: String) -> void:
	var g := lib as GreatLibrary
	var out := {"bodies": [], "spawns": [], "lane": [9.0, 3.0], "cam_r": 3.9}
	for b in g.statics + g.props:
		for cs in (b as Node).get_children():
			if not (cs is CollisionShape3D):
				continue
			var s := (cs as CollisionShape3D).shape
			var local := AABB()
			if s is BoxShape3D:
				local = AABB(-(s as BoxShape3D).size * 0.5, (s as BoxShape3D).size)
			elif s is CylinderShape3D:
				var r := (s as CylinderShape3D).radius
				var h := (s as CylinderShape3D).height
				local = AABB(Vector3(-r, -h * 0.5, -r), Vector3(r * 2.0, h, r * 2.0))
			var ab := (cs as CollisionShape3D).global_transform * local
			var kind := "static"
			if b is Breakable:
				kind = "cover" if g.cover.has(b) else "breakable"
			out.bodies.append({"name": String((b as Node).name), "kind": kind, "structure": String(b.get_meta("structure", "")), "cyl": s is CylinderShape3D,
				"min": [ab.position.x, ab.position.y, ab.position.z], "max": [ab.end.x, ab.end.y, ab.end.z],
				"hazard": g.cases.has(b), "paper": String(b.get_meta("material", "")) == "paper"})
	for m in g.spawns:
		out.spawns.append([(m as Marker3D).position.x, (m as Marker3D).position.z])
	out["water"] = [g.water.global_position.x, g.water.global_position.z, Tuning.f("lib.water_r_m")]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("COLLIDERS ", path, " ", out.bodies.size())


func _counts() -> void:
	var omni := 0
	var shadowed := 0
	var shapes := 0
	var mats := {}
	for n in _all(lib):
		if n is Light3D:
			if n is OmniLight3D or n is SpotLight3D:
				omni += 1
			if (n as Light3D).shadow_enabled:
				shadowed += 1
		if n is CollisionShape3D and n.get_parent() is StaticBody3D:
			shapes += 1
	var brk := 0
	for b in Breakable.all:
		if is_instance_valid(b) and lib.is_ancestor_of(b):
			brk += 1
	var meshes := 0
	var tris := 0
	# (the triangle count copies every mesh's arrays: only when asked, or with RENDERPERF/COLLIDERS; it costs the
	# drawn value and still runs hundreds of MB on a loaded machine)
	var count_tris := OS.get_environment("TRIS") == "1" or rperf or OS.get_environment("COLLIDERS") != ""
	for n in _all(lib):
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			meshes += 1
			if not count_tris:
				continue
			var m: Mesh = (n as MeshInstance3D).mesh
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() / 3) if idx != null else ((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
	print("COUNTS map=%s lights=%d shadowed=%d static_shapes=%d breakables=%d meshes=%d triangles=%d" % [map, omni, shadowed, shapes, brk, meshes, tris])


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out


func _pose(at: Vector3, look: Vector3, fov: float) -> void:
	cam.make_current()
	cam.position = at
	cam.look_at(look)
	cam.fov = fov


func _physics_process(dt: float) -> void:
	t += dt
	if perf:
		_perf()
		return
	if rperf:
		return
	if movie:
		_fly(t)
		if t >= MOVIE_END:
			_end()
		return
	if busy:
		return
	if value_z != "":
		_value()
		return
	if shot_dir != "":
		_stills()


func _process(_dt: float) -> void:
	if rperf:
		_render_perf()


func _render_perf() -> void:
	var vp := get_viewport().get_viewport_rid()
	var now := Time.get_ticks_usec()
	if not rp.has("phase"):
		RenderingServer.viewport_set_measure_render_time(vp, true)
		rp = {"phase": 0, "n": 0, "t0": 0, "cpu": 0.0, "gpu": 0.0}
		if map == "library":
			_pose(GreatLibrary.OVERVIEW_EYE, GreatLibrary.OVERVIEW_LOOK, 64.0)
		else:
			_pose(Vector3(-9.0, 5.5, 9.5), Vector3(0.0, 0.6, -0.6), 64.0)
	if t < 1.0:
		return
	if rp.n == 0:
		rp.t0 = now
	rp.n += 1
	rp.cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	rp.gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	if rp.n > 120:
		var view: String = ["overview", "magisterA", "magisterB"][rp.phase]
		print("RPERF map=%s view=%s frames=120 wall=%.1f ms/frame render_cpu=%.2f ms render_gpu=%.2f ms" % [map, view, (now - rp.t0) / 1000.0 / 120.0, rp.cpu / 120.0, rp.gpu / 120.0])
		if rp.phase == 2:
			_end()
			return
		MagisterCam.attach(lib.get("wizards")[rp.phase], true)
		rp.phase += 1
		rp.n = 0
		rp.cpu = 0.0
		rp.gpu = 0.0


func _perf() -> void:
	var now := Time.get_ticks_usec()
	# (headless with --fixed-fps runs frames back to back: the time between two ticks is the whole frame, physics included)
	if t > 1.0 and last_us > 0 and ticks.size() < 600:
		ticks.append((now - last_us) / 1000.0)
	last_us = now
	if ticks.size() >= 600:
		var s := ticks.duplicate()
		s.sort()
		var mean := 0.0
		for v in s:
			mean += v
		mean /= s.size()
		print("PERF map=%s ticks=%d mean=%.3f ms p50=%.3f p99=%.3f max=%.3f" % [map, s.size(), mean, s[s.size() / 2], s[int(s.size() * 0.99)], s[-1]])
		_end()


## The duel view: from the south edge of the nave, a little toward B, high enough to see over the near table.
const DUEL_EYE := Vector3(0.6, 3.1, 6.2)
const DUEL_LOOK := Vector3(0.1, 0.9, -1.0)
const SHOTS := [
	["lib_wide", 1.5, GreatLibrary.OVERVIEW_EYE, GreatLibrary.OVERVIEW_LOOK, 64.0],
	["lib_low", 1.6, Vector3(-9.2, 0.75, 1.1), Vector3(6.0, 1.05, -0.4), 58.0],
	["lib_duel", 1.8, DUEL_EYE, DUEL_LOOK, 62.0],
	["lib_d_cistern", 2.9, Vector3(1.3, 0.95, 2.1), Vector3(0.0, 0.3, 0.0), 50.0],
	["lib_d_case", 3.1, Vector3(-2.1, 1.5, -2.2), Vector3(-4.3, 1.2, -4.1), 52.0],
	["lib_d_aisle", 3.3, Vector3(-2.0, 1.75, -7.25), Vector3(-6.5, 1.3, -8.3), 60.0],
	["lib_d_gallery", 3.5, Vector3(9.0, 5.1, 7.6), Vector3(0.0, 7.0, -3.0), 62.0],
]

## STILLS=lib_wide,lib_duel: only those stills, and the 3D drawing is switched off until 0.3 s before each (lavapipe
## renders the waiting frames for nothing otherwise).
var stills_only := OS.get_environment("STILLS")

func _want(nm: String) -> bool:
	return stills_only == "" or stills_only.split(",").has(nm)


## A trace in the world, seen from the foe's magister view: k = 0: B draws an M (fire's glyph) at A, seen by A;
## k = 1: A draws the triangle (ice's) at B, seen by B. Drawn and coloured as the recognizer's hook colours it
## (data/schools.json), shot while the line is held (before the release), 0.5 s after it is complete.
func _trace_shot(k: int, nm: String) -> void:
	var w: Array = lib.get("wizards")
	var caster: Wizard = w[1 - k]
	var viewer: Wizard = w[k]
	var mc := MagisterCam.attach(viewer, true)
	var st := Stroke.new()
	var c := Vector2(800, 450)
	var corners: Array = [Vector2(-95, 105), Vector2(-95, -105), Vector2(0, 25), Vector2(95, -105), Vector2(95, 105)] if k == 0 \
		else [Vector2(0, -115), Vector2(105, 85), Vector2(-105, 85), Vector2(0, -115)]
	for i in corners.size() - 1:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[i + 1]
		var n := int(a.distance_to(b) / 4.0)
		for j in n:
			st.points.append(c + a.lerp(b, float(j) / float(n)))
			st.times.append(0.004 * st.points.size())
	st.points.append(c + (corners[corners.size() - 1] as Vector2))
	st.times.append(0.004 * st.points.size())
	var lock := (viewer.f.torso.global_position if viewer.f != null and viewer.f.torso != null else viewer.global_position)
	var tr := WandTrace.start(caster, lock, st)
	var schools: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var col := "#ffffff"
	for s in (schools.get("schools", []) as Array):
		if String(s.get("id", "")) == ("fire" if k == 0 else "ice"):
			col = String(s.get("color", col))
	tr.set_trace_color(Color.html(col))
	for i in 15:
		await get_tree().process_frame
	await _save(nm)
	tr.queue_free()
	mc.queue_free()

func _stills() -> void:
	if stills_only != "":
		var nxt := 99.0
		for s in SHOTS:
			if not stills_only.split(",").has(s[0]):
				done[s[0]] = true
			elif not done.has(s[0]):
				nxt = minf(nxt, float(s[1]))
		var later := false
		if not done.has("magA") and (_want("lib_magA") or _want("lib_magB") or _want("lib_fire") or _want("lib_ice") or _want("lib_break1") or _want("lib_break2")):
			nxt = minf(nxt, 2.1)
			later = true
		if not done.has("lib_break2") and (_want("lib_break1") or _want("lib_break2")):
			nxt = minf(nxt, 3.5)
			later = true
		get_viewport().disable_3d = nxt - t > 0.3
		if nxt > 98.0 and not later:
			_end()
			return
	for s in SHOTS:
		if not done.has(s[0]) and t >= float(s[1]) - 0.1:
			if not done.has(s[0] + "_pose"):
				done[s[0] + "_pose"] = true
				_pose(s[2], s[3], s[4])
			if t >= float(s[1]):
				done[s[0]] = true
				await _save(s[0])
			return
	if not done.has("magA") and t >= 2.1:
		done["magA"] = true
		get_viewport().disable_3d = false
		for k in 2:
			var nm: String = ["lib_magA", "lib_magB"][k]
			if _want(nm):
				var mc := MagisterCam.attach(lib.get("wizards")[k], true)
				await _settle_cam(mc)
				await _save(nm)
				mc.queue_free()
		for k in 2:
			var nm2: String = ["lib_fire", "lib_ice"][k]
			if _want(nm2):
				await _trace_shot(k, nm2)
		if not (_want("lib_break1") or _want("lib_break2")):
			_end()
		return
	var case_: Breakable = (lib.get("cases") as Array)[0] if map == "library" else null
	if case_ == null:
		_end()
		return
	if not done.has("strike1") and t >= 3.8:
		done["strike1"] = true
		var dir := Vector3(0.25, 0, -1).normalized()
		case_.struck(case_.global_position + Vector3(0.3, 1.3, 0.3), Tuning.f("cover.strong_hit_J"), dir)
		print("STRIKE 1 hp=%.0f broken=%s lean=%s" % [case_.hp, case_.broken, str((lib.get("leaned") as Dictionary).get(case_, 0))])
		# (from the foe's side, B's half of the nave, at a standing man's eye: what the other player sees of the hazard)
		_pose(Vector3(1.8, 1.7, 0.4), Vector3(-4.5, 1.4, -4.4), 52.0)
	if not done.has("lib_break1") and t >= 4.8:
		done["lib_break1"] = true
		await _save("lib_break1")
	if not done.has("strike2") and t >= 5.0:
		done["strike2"] = true
		var dir2 := Vector3(0.25, 0, -1).normalized()
		if is_instance_valid(case_):
			case_.struck(case_.global_position + Vector3(0.3, 1.3, 0.3), Tuning.f("cover.strong_hit_J"), dir2)
			print("STRIKE 2 broken=%s" % case_.broken)
	if not done.has("lib_break2") and t >= 6.5:
		done["lib_break2"] = true
		await _save("lib_break2")
		_end()


func _settle_cam(m: MagisterCam) -> void:
	for i in 6:
		await get_tree().process_frame


func _save(nm: String) -> void:
	busy = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and shot_dir != "":
		img.save_png(shot_dir.path_join(nm + ".png"))
		print("SAVED ", nm)
	busy = false


## The value pair at one grid position, both directions.
func _value() -> void:
	get_viewport().disable_3d = t < 1.3 and not done.has("v")   # (the settling frames are not drawn)
	if done.has("v") or t < 1.6:
		return
	done["v"] = true
	busy = true
	var w: Array = lib.get("wizards")
	var tag := value_z.replace(".", "p").replace("-", "m")
	for k in 2:
		var me: Wizard = w[k]
		var foe: Wizard = w[1 - k]
		var mc := MagisterCam.attach(me, true)
		await _settle_cam(mc)
		var nm := "val_%s_%s" % [tag, "AB" if k == 0 else "BA"]
		await _save_keep(nm)
		var hidden := _mask_on(foe)
		await get_tree().process_frame
		await _save_keep(nm + "_mask")
		_mask_off(hidden)
		mc.queue_free()
	if _next_value():
		lib.queue_free()
		Physique.forced = ""
		for i in 3:
			await get_tree().process_frame
		_make_lib(false)
		cam = lib.get("cam")
		t = 0.0
		done.erase("v")
		busy = false
		return
	busy = false
	_end()


func _save_keep(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(nm + ".png"))
	print("SAVED %s video_mem=%d MB textures=%d MB buffers=%d MB static_mem=%d MB" % [nm, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) >> 20, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) >> 20, OS.get_static_memory_usage() >> 20])


var _env_saved: Environment

func _mask_on(foe: Wizard) -> Array:
	get_tree().paused = true
	var hidden := []
	for c in lib.get_children():
		if c is Node3D and c != foe and (c as Node3D).visible and not (c is Camera3D):
			(c as Node3D).visible = false
			hidden.append(c)
		if c is WorldEnvironment:
			_env_saved = (c as WorldEnvironment).environment
			var e := Environment.new()
			e.background_mode = Environment.BG_COLOR
			e.background_color = Color.BLACK
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color.WHITE
			e.ambient_light_energy = 3.0
			(c as WorldEnvironment).environment = e
	return hidden


func _mask_off(hidden: Array) -> void:
	for c in hidden:
		(c as Node3D).visible = true
	for c in lib.get_children():
		if c is WorldEnvironment:
			(c as WorldEnvironment).environment = _env_saved
	get_tree().paused = false


## The flythrough: from the west door at a man's height along the meridian, past wizard A, rising past the outer
## chandelier to the gallery level, turning to look down on the duel from above the north arcade.
func _fly(tt: float) -> void:
	var k := clampf(tt / MOVIE_END, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var p0 := Vector3(-10.3, 1.7, 0.6)
	var p1 := Vector3(-6.5, 2.4, 2.8)
	var p2 := Vector3(-2.5, 6.8, 4.2)
	var p3 := Vector3(3.5, 6.2, -5.4)
	var u := 1.0 - e
	var pos := p0 * u * u * u + p1 * 3.0 * u * u * e + p2 * 3.0 * u * e * e + p3 * e * e * e
	var l0 := Vector3(0.0, 1.6, 0.0)
	var l1 := Vector3(1.0, 1.2, 0.0)
	var look := l0.lerp(l1, e)
	_pose(pos, look, lerpf(55.0, 60.0, e))


func _end() -> void:
	var h := ""
	for w in lib.get("wizards"):
		h += Match.pack_parts((w as Wizard).f.parts).hex_encode()
	var p := ""
	for b in Breakable.all:
		if is_instance_valid(b):
			p += "%d:%.3f,%.3f,%.3f:%.1f;" % [(b as Breakable).pid, b.global_position.x, b.global_position.y, b.global_position.z, (b as Breakable).hp]
	print("HASH ", h.md5_text(), " PROPS ", p.md5_text())
	print("DONE t=%.2f pieces=%d" % [t, Breakable.pieces.size()])
	Physique.forced = ""
	get_tree().quit(0)
