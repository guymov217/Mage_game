extends Node3D
## The rune SIGIL lookdev stage (main.gd -- --probe rune_sigil_lab; docs/style/rune_sigils.md 7 "Lab"): the seven sigils on
## the VFX lab's night floor and light (vfx.lab.light), no wizards. Stills, one per school and view, into SHOT_DIR:
##   sig_<school>_<view>.png   views: close (3/4 from 4 m), foe12 / foe25 (the foe's eye line at 12 and 25 m: 4.0), top
## STAGE=carve|wait|warn|burst|scar (default wait: each sigil is shown at that beat; carve at its half), SIZE=0|1|2,
## ONLY=fire,ice, SCHOOLS=space,gravity (others than the seven), VIEWS=top. Prints SIGIL <school> <view> <path>. Not in the gate.

const SPACING := 14.0
var SCHOOLS: Array = ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"] if OS.get_environment("SCHOOLS") == "" \
	else Array(OS.get_environment("SCHOOLS").split(","))   # (any others of the 28)

var sigils := {}
var cam: Camera3D = null
var shot_dir := ""
var stage_kind := "wait"
var sz := 0
var only: Array = []


func _ready() -> void:
	shot_dir = OS.get_environment("SHOT_DIR")
	if shot_dir == "":
		shot_dir = "user://sigils"
	DirAccess.make_dir_recursive_absolute(shot_dir)
	stage_kind = OS.get_environment("STAGE") if OS.get_environment("STAGE") != "" else "wait"
	sz = int(OS.get_environment("SIZE")) if OS.get_environment("SIZE") != "" else 0
	if OS.get_environment("ONLY") != "":
		only = Array(OS.get_environment("ONLY").split(","))
	_stage()
	cam = Camera3D.new()
	cam.fov = Tuning.f("camera.fov_deg")
	add_child(cam)
	cam.current = true
	for k in SCHOOLS.size():
		var sc: String = SCHOOLS[k]
		if not only.is_empty() and not sc in only:
			continue
		var s := RuneSigil.new()
		add_child(s)
		s.position = Vector3(float(k) * SPACING, 0.0, 0.0)
		s.setup(sc, sz, 7 + k)
		sigils[sc] = s
	_run()


func _stage() -> void:
	var lt := VfxData.dict("vfx.lab.light")
	var env_node := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.012, 0.016, 0.03)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.36, 0.58)
	e.ambient_light_energy = float(lt.ambient)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = float(lt.exposure)
	e.glow_enabled = true
	e.glow_intensity = float(lt.glow)
	e.glow_hdr_threshold = float(lt.glow_threshold)
	env_node.environment = e
	add_child(env_node)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = float(lt.moon)
	moon.shadow_enabled = true
	moon.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-35.0), 0.0)
	add_child(moon)
	for k in SCHOOLS.size():
		var v := VoxelArt.make("ac_floor")
		if v != null:
			add_child(v)
			v.position = Vector3(float(k) * SPACING, 0.0, 0.0)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.06, 0.08)
	pm.material = m
	mi.mesh = pm
	mi.position = Vector3(0, -0.12, 0)
	add_child(mi)


func _views() -> Array:
	return ["close", "foe12", "foe25", "top"] if OS.get_environment("VIEWS") == "" else Array(OS.get_environment("VIEWS").split(","))


func _pose(sc: String, view: String) -> void:
	var o: Vector3 = (sigils[sc] as Node3D).position
	var R := RuneSigil.radius(sc, sz)
	match view:
		"close":
			cam.fov = 50.0
			cam.position = o + Vector3(0.8, 1.5, 2.3) * maxf(R, 1.0)
			cam.look_at(o + Vector3(0, 0.1, 0))
		"top":
			cam.fov = 40.0
			cam.position = o + Vector3(0.0, R * 3.1, 0.6)
			cam.look_at(o)
		"foe12", "foe25":
			# (the foe stands on the caster's aim side: -Z; his eye ~2.1 m over the floor reads the sigil 5.7:1 at 12 m, 4.0)
			var dist := 12.0 if view == "foe12" else 25.0
			cam.fov = Tuning.f("camera.fov_deg")
			cam.position = o + Vector3(0.0, 2.1, -dist)
			cam.look_at(o + Vector3(0, 0.3, 0))


func _run() -> void:
	await get_tree().process_frame
	for sc: String in sigils:
		var s: RuneSigil = sigils[sc]
		match stage_kind:
			"carve":
				s.start_carve()
			"warn", "burst", "scar", "wait":
				s.start_wait()
	# (advance every sigil to its beat on the effect clock)
	var dt := 1.0 / 60.0
	var pre := {"carve": 7, "wait": 150, "warn": 150, "burst": 150, "scar": 150}.get(stage_kind, 150)
	for f in pre:
		for sc: String in sigils:
			(sigils[sc] as RuneSigil).tick(dt, (sigils[sc] as Node3D).position + Vector3(0, 2, -4))
	if stage_kind in ["warn", "burst", "scar"]:
		for sc: String in sigils:
			(sigils[sc] as RuneSigil).trip(Vector3(0.3, 0, -0.4))
		for f in 4:
			for sc: String in sigils:
				(sigils[sc] as RuneSigil).tick(dt, Vector3(0, 2, -4))
	if stage_kind in ["burst", "scar"]:
		for sc: String in sigils:
			(sigils[sc] as RuneSigil).burst()
		var n := 4 if stage_kind == "burst" else 120
		for f in n:
			for sc: String in sigils:
				(sigils[sc] as RuneSigil).tick(dt, Vector3(0, 2, -4))
	for sc: String in sigils:
		for view: String in _views():
			_pose(sc, view)
			for sc2: String in sigils:
				(sigils[sc2] as RuneSigil).tick(0.0, cam.global_position)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := shot_dir.path_join("sig_%s_%s.png" % [sc, view])
			img.save_png(path)
			print("SIGIL %s %s %s" % [sc, view, path])
	get_tree().quit()
