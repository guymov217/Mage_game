extends Node3D
## The waiting rune's floor mark IN PLAY, one still per school from the same pose (main.gd -- --probe rune_look_stills): the
## seven runes carved side by side by the game's own path (VfxDirector's Rune effect attached to a RuneTrap, as a duel
## carves them), waited 2.5 s, then shot 3/4 from 4 m. The same file runs on an older build for the before/after sheet
## (tools/rune_sigils_edit.py): before the sigils it shows the flat ring and the glyph decal, now the carved sigil.
## SHOT_DIR (default user://look), ONLY=fire,ice. Prints LOOK <school> <path>. Not in the gate.

const SPACING := 14.0
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const WAIT_S := 2.5

var cam: Camera3D = null
var director: VfxDirector = null
var traps := {}
var shot_dir := ""


func _ready() -> void:
	shot_dir = OS.get_environment("SHOT_DIR")
	if shot_dir == "":
		shot_dir = "user://look"
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var only: Array = []
	if OS.get_environment("ONLY") != "":
		only = Array(OS.get_environment("ONLY").split(","))
	_stage()
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.current = true
	cam.position = Vector3(0, 3, 6)
	director = VfxDirector.attach(self, false)
	director.camera = cam
	director.floor_y = 0.0
	for k in SCHOOLS.size():
		var sc: String = SCHOOLS[k]
		if not only.is_empty() and not sc in only:
			continue
		var at := Vector3(float(k) * SPACING, 0.0, 0.0)
		var fx: SpellFx = null
		if sc in RuneFx.SCHOOLS:
			fx = director.play({"school": sc, "form": "rune", "size": 1, "charge": 1.0, "from": at + Vector3(0, 1.4, 5.0), "to": at,
				"surface": "stone", "hold_frames": 12, "id": 70 + k})
			fx.set_meta("rune_auto", false)
		var tr := RuneTrap.carve(self, sc, at, 1, 1.0, null, Vector3(0, 0, -1))
		tr.keep = true
		if fx != null:
			tr.attach_fx(fx)
		traps[sc] = tr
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
	# (the floor the traps' ledge rule finds under them)
	var fl := StaticBody3D.new()
	fl.collision_layer = VoxelPart.LAYER_WORLD
	fl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(SPACING * 8.0, 1.0, 40.0)
	cs.shape = bs
	fl.add_child(cs)
	add_child(fl)
	fl.position = Vector3(SPACING * 3.0, -0.5, 0.0)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.06, 0.08)
	pm.material = m
	mi.mesh = pm
	mi.position = Vector3(0, -0.12, 0)
	add_child(mi)


func _run() -> void:
	for f in int(WAIT_S * 30.0):
		await get_tree().process_frame
	for sc: String in traps:
		var o := (traps[sc] as Node3D).global_position
		var way := Vector3(0.35, 0.0, 1.0).normalized()
		cam.global_position = o + way * 3.6 + Vector3.UP * 1.9
		cam.look_at(o)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := shot_dir.path_join("look_%s.png" % sc)
		img.save_png(path)
		print("LOOK %s %s" % [sc, path])
	get_tree().quit()
