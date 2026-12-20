extends "res://tests/vfx_lab.gd"
## HISTORICAL (the audit's "before"): the trial executor's placeholder art (_sigil, _missile_art) was removed when the VFX
## toolkit was wired into play (SpellPresenter); this probe no longer runs. The audit's shots are its record.
## SPELL LOOK AUDIT, the in-play art staged (main.gd -- --probe spell_look_staged; docs/style/spell_look_audit.md). Not in
## the gate; drawing only. What a player sees today is not the VFX lab's look: the trials draw spells with their own
## executor's art (scripts/creatures/creature_spells.gd: _sigil for rune / nova / imbue, _missile_art for bolts) and a
## waiting duel rune wears RuneTrap's lit glyph (scripts/spells/rune_trap.gd _make_placeholder: a ring and crossed bars).
## The trial room itself is too heavy to render on a shared machine (tests/spell_look_trial.gd does it there), so this
## probe stands that same art, built by the same functions, on the VFX lab's night-stone stage between its two wizards,
## one school at a time, and takes stills from behind the caster and from the foe 12 m away:
##   staged_<school>_<sigil|runetrap>_<caster|foe>.png   the in-play floor mark (medium size: its real radius)
##   staged_<school>_missile.png                          the trial bolt's art, side view at 4 m
## SHOT_DIR: where the stills go (TILE_W wide). ONLY: comma list of schools.

const SPELLS := "res://scripts/creatures/creature_spells.gd"
const SEVEN := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const TILE_W := 960
const HOLD_F := 6                            # rendered frames a setup stands before its picture (the lit glyph pulses)
const MARK_Z := 1.0                          # the floor mark, 5 m in front of the caster (the rune lab's spot)
const MISSILE := Vector3(0.0, 1.3, 2.0)      # the trial bolt, 4 m out, chest high

var spells: Node3D = null
var jobs: Array = []                          # [school, setup, [cams]]
var ji := -1
var held := 0
var node: Node3D = null
var cams_left: Array = []
var job_school := ""
var job_setup := ""


func _ready() -> void:
	scene = "staged"
	super._ready()
	for n: Node3D in [stone, wood, ward]:
		if is_instance_valid(n):
			n.visible = false
			if n is CollisionObject3D:
				(n as CollisionObject3D).collision_layer = 0
	quiet_wand(caster)
	spells = (load(SPELLS) as GDScript).new()
	spells.director = {"yard": {"headless": false}}   # (the art functions read only director.yard.headless)
	add_child(spells)
	var only := OS.get_environment("ONLY")
	for sc: String in SEVEN:
		if only != "" and not only.split(",").has(sc):
			continue
		jobs.append([sc, "sigil", ["caster", "foe"]])
		jobs.append([sc, "runetrap", ["caster", "foe"]])
		jobs.append([sc, "missile", ["side"]])
	print("SPELL_LOOK_STAGED jobs=%d" % jobs.size())


func _process(dt: float) -> void:
	t += dt
	_frames += 1
	if t < WARMUP_S:
		return
	if node == null or not is_instance_valid(node):
		ji += 1
		if ji >= jobs.size():
			print("SPELL_LOOK_STAGED done")
			get_tree().quit()
			return
		var j: Array = jobs[ji]
		job_school = String(j[0])
		job_setup = String(j[1])
		cams_left = (j[2] as Array).duplicate()
		node = _build(job_school, job_setup)
		held = 0
		_pose(String(cams_left[0]))
		return
	held += 1
	if held < HOLD_F:
		return
	set_process(false)
	await _snap("staged_%s_%s%s" % [job_school, job_setup, "" if job_setup == "missile" else "_" + String(cams_left[0])])
	cams_left.pop_front()
	if cams_left.is_empty():
		node.queue_free()
		node = null
	else:
		_pose(String(cams_left[0]))
		held = 0
	set_process(true)


func _build(sc: String, setup: String) -> Node3D:
	var col := Caster.school_color(sc)
	match setup:
		"sigil":
			# The trial executor's field mark (rune, nova, imbue...): _sigil(root, spec.radius_m, spec.color, school), the
			# rune's medium radius from the grammar's own formula (spell.radius_m.rune x spell.size_radius[1]).
			var root := Node3D.new()
			add_child(root)
			root.position = Vector3(0, 0, MARK_Z)
			var r := Tuning.f("spell.radius_m.rune") * float(Tuning.arr("spell.size_radius")[1])
			spells.call("_sigil", root, r, col, sc)
			return root
		"runetrap":
			# The duel rune's lit glyph: RuneTrap draws it in _ready (not headless); its physics stays off (no fighters here).
			var rt := RuneTrap.new()
			rt.school = sc
			rt.size = 1
			rt.R = RuneTrap.radius_of(sc, 1)
			rt.set_physics_process(false)
			add_child(rt)
			rt.set_physics_process(false)
			rt.position = Vector3(0, 0, MARK_Z)
			return rt
		_:
			var root2 := Node3D.new()
			add_child(root2)
			root2.position = MISSILE
			var r2 := Tuning.f("spell.radius_m.bolt") * float(Tuning.arr("spell.size_radius")[1]) * float(spells.get("_cfg").get("bolt_core", 1.0))
			spells.call("_missile_art", root2, r2, sc, col, false)
			root2.look_at(MISSILE + Vector3(0, 0, -1), Vector3.UP)
			return root2


func _pose(which: String) -> void:
	match which:
		"caster":
			cam.position = Vector3(0.7, 2.5, 8.6)
			cam.look_at(Vector3(0, 0.2, MARK_Z - 0.5), Vector3.UP)
			cam.fov = 60.0
		"foe":
			cam.position = Vector3(-0.9, 1.75, -6.8)
			cam.look_at(Vector3(0, 0.3, MARK_Z), Vector3.UP)
			cam.fov = 60.0
		_:
			cam.position = MISSILE + Vector3(3.2, 0.4, 0.6)
			cam.look_at(MISSILE, Vector3.UP)
			cam.fov = 50.0


func _snap(tile: String) -> void:
	await RenderingServer.frame_post_draw
	if shot_dir == "":
		return
	var img := get_viewport().get_texture().get_image()
	img.resize(TILE_W, int(round(float(TILE_W) * float(img.get_height()) / float(img.get_width()))), Image.INTERPOLATE_LANCZOS)
	img.save_png(shot_dir.path_join(tile + ".png"))
	print("SAVED ", tile)
