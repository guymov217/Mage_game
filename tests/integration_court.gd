extends Node3D
## INTEGRATION COURT (CLAUDE.md "INTEGRATE OFTEN"; main.gd -- --probe integration_court): the merged features meeting in the
## game's own courtyard (maps/alive: its masonry, its flagstones, its ward, its night light), not on the VFX lab's stage.
## Not in the gate. Two wizards 12 m apart (duel.spawn_distance_m) in a lane between the columns and the long wall; the
## VFX director in the courtyard plays the caster's spells as the lab does, with the courtyard's own SolidPieces, HitQueue,
## Knockback, Matter and ClothLayer: every blow goes the game's real path (SolidPieces -> HitQueue -> SpellHits.apply ->
## Knockback + Fighter.apply_hit + HitChips), nothing is staged on the body. The spells are played by the VFX director, not
## drawn through the recognizer: the duel's own spell executors are P3-2 (as in the lab and tests/test_solid_matter.gd).
##   1. a great charged stone Bolt seen from the duel camera over the caster's shoulder;
##   2. an ice Bolt from the side;
##   3. a stone Bolt from the side, close;
##   4. the aftermath, close: what is still stuck in him, the voxels knocked off.
## Prints MEASURE_COURT <beat> {json} and CUT in/out <frame>.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" $G --path . --resolution 1600x900 \
##     --fixed-fps 30 --write-movie court.avi -- --probe integration_court

const SHOW := preload("res://tests/integration_show.gd")   # (grammar_momentum: the cast's momentum as the grammar gives it)
const NAMES := preload("res://tests/vfx_rune.gd")         # (spell_name)
const C := Vector3(-7.0, 0.0, -6.4)     # the caster (the gore showcase's lane: no low wall or fountain in the way)
const V := Vector3(5.0, 0.0, -6.4)      # the foe, 12 m from him
const SETTLE_S := 1.6
const LINGER_S := 2.6
const AFTER_S := 3.4

var court: Courtyard
var d: VfxDirector
var cam: Camera3D
var key: OmniLight3D
var caster: Wizard
var foe: Wizard
var top: Label
var caption: Label
var sub: Label
var headless := DisplayServer.get_name() == "headless"
var view := "duel"
var rows := {}
var _vox0 := 0
var _vmax := 0.0
var _v0 := Vector3.ZERO
var _c0 := Vector3.ZERO


func _ready() -> void:
	seed(19)
	court = Courtyard.new()
	add_child(court)
	court.build(headless)
	if Fx.current == null:
		add_child(Fx.new(headless))
	d = VfxDirector.attach(court, headless)
	d.floor_y = 0.0
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	key = OmniLight3D.new()   # (a soft key on the foe for the close shots: the courtyard's night light is the rest)
	key.light_color = Color(1.0, 0.95, 0.88)
	key.light_energy = 0.0
	key.omni_range = 5.0
	add_child(key)
	caster = Wizard.spawn(court, C, V, Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "earth", "Caster", "adept")
	_spawn_foe()
	if not headless:
		OrdanScore.attach(court, "courtyard", [caster, foe], court.columns + court.low_walls).begin()
	d.feel.attach_camera(cam)
	var cl := CanvasLayer.new()
	add_child(cl)
	top = _label(cl, 22, Vector2(56, 900 - 60))
	top.text = "ORDAN    /    Duelling Courtyard      ·      Knockback      ·      Voxel loss      ·      Solid matter"
	caption = _label(cl, 38, Vector2(56, 36))
	sub = _label(cl, 26, Vector2(56, 92))
	_run()


func _label(cl: CanvasLayer, size: int, at: Vector2) -> Label:
	var l := Label.new()
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_color_override("font_color", Color("#efe6d2"))
	cl.add_child(l)
	return l


func _process(_dt: float) -> void:
	_camera()
	if foe != null and is_instance_valid(foe) and foe.f != null:
		var v := _vcom(foe.f) - _v0
		_vmax = maxf(_vmax, Vector2(v.x, v.z).length())


func _camera() -> void:
	var f := foe.f if foe != null and is_instance_valid(foe) else null
	var tor := f.torso.global_position if f != null and is_instance_valid(f.torso) else V + Vector3.UP
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 50.0
	match view:
		"duel":   # (over the caster's shoulder, as the player sees the duel)
			eye = C + Vector3(-2.3, 1.75, 0.75)
			look = Vector3(V.x, 1.0, V.z)
			fov = 45.0
			key.light_energy = 0.0
		"side":
			eye = Vector3(tor.x - 0.6, 1.45, tor.z + 4.6)
			look = Vector3(tor.x + 0.4, 0.95, tor.z)
			fov = 50.0
			key.light_energy = 0.6
		"after":
			eye = tor + Vector3(-1.2, 0.9, 2.2)
			look = tor + Vector3(0, -0.2, 0)
			fov = 46.0
			key.light_energy = 0.7
	key.global_position = tor + Vector3(-1.0, 1.2, 1.6)
	cam.transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	cam.fov = fov
	d.feel._apply_camera()


func _wait(s: float) -> void:
	var n := int(s * float(Engine.physics_ticks_per_second))
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	view = "duel"
	caption.text = "Two wizards, 12 m apart"
	sub.text = "Watch how stone and ice strike the robe and move the wizard."
	await _wait(SETTLE_S + 1.0)
	await _bolt("duel", "duel", "earth", 2, "Full charge   ·   Caster view")
	await _next_trial()
	await _bolt("ice", "side", "ice", 1, "Ice shard   ·   Side view")
	await _next_trial()
	await _bolt("side", "side", "earth", 1, "Stone fragments   ·   Side view")
	view = "after"
	var f := foe.f
	caption.text = "After the stone strike"
	sub.text = "Fragments still lodged   %d      ·      Voxels lost   %d" % [court.solid.lodged_on(f).size(), _vox0 - _alive(f)]
	print("CUT in frame %d (after)" % Engine.get_process_frames())
	await _wait(AFTER_S)
	print("CUT out frame %d (after)" % Engine.get_process_frames())
	print("MEASURE_COURT all %s" % JSON.stringify(rows))
	print("DONE integration_court")
	# Release the room after the last cut. MovieWriter needs a mixer tick
	# after the courtyard's sound players leave the tree.
	set_process(false)
	court.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()


func _spawn_foe() -> void:
	foe = Wizard.spawn(court, V, C, Color(0.42, 0.22, 0.22), 1, "ice", "Foe", "adept")


## A lethal first shot used to leave a corpse as the target of both subsequent measurements.
## Start each comparison at the same distance, with an intact robe and a fresh stance.
func _next_trial() -> void:
	Combat.current.fighters.erase(foe.f)
	foe.queue_free()
	_spawn_foe()
	view = "side"
	caption.text = "Next trial"
	sub.text = "Fresh opponent   ·   12 m"
	await _wait(SETTLE_S)


func _begin(name_: String, view_: String, title: String, what: String) -> void:
	view = view_
	caption.text = title
	sub.text = what
	_vox0 = _alive(foe.f)
	_v0 = _vcom(foe.f)
	_c0 = _com(foe.f)
	_vmax = 0.0
	print("CUT in frame %d (%s)" % [Engine.get_process_frames(), name_])


func _play(school: String, form: String, size: int, charge: float, extra := {}) -> SpellFx:
	var to := foe.f.torso.global_position
	caster.aim_point = to
	var opts := {"school": school, "form": form, "size": size, "charge": charge, "from": caster.tip(), "to": to,
		"surface": "body", "tip": caster.tip, "view": "caster", "caster_fighter": caster.f,
		"J": SHOW.grammar_momentum(school, size, charge)}
	opts.merge(extra, true)
	return d.play(opts)


func _bolt(name_: String, view_: String, school: String, size: int, what: String) -> void:
	var ch := float(VfxData.arr("vfx.charge.range")[1])
	_begin(name_, view_, NAMES.spell_name(school, "bolt", size), what)
	var s0 := court.solid.stats.duplicate()
	var fx := _play(school, "bolt", size, ch, {"hold_frames": 18})
	var n := 0
	while is_instance_valid(fx) and not fx.done and not fx.beats.has("impact") and n < 6 * 120:
		await get_tree().physics_frame
		n += 1
	await _wait(1.0)
	for i in int((LINGER_S - 1.0) * Engine.physics_ticks_per_second):
		if i % Engine.physics_ticks_per_second == 0:
			sub.text = _numbers()
		await get_tree().physics_frame
	_measure(name_, s0)


func _numbers() -> String:
	var f := foe.f
	var c1 := _com(f)
	return "Peak speed   %.1f m/s    ·    Travel   %.1f m    ·    Voxels lost   %d    ·    Fragments lodged   %d" % [
		_vmax, Vector2(c1.x - _c0.x, c1.z - _c0.z).length(), _vox0 - _alive(f), court.solid.lodged_on(f).size()]


func _measure(name_: String, s0: Dictionary) -> void:
	var f := foe.f
	var c1 := _com(f)
	var sd := {}
	for k in court.solid.stats:
		if int(court.solid.stats[k]) != int(s0.get(k, 0)):
			sd[k] = int(court.solid.stats[k]) - int(s0.get(k, 0))
	var row := {"voxels_lost": _vox0 - _alive(f), "push_peak_mps": snappedf(_vmax, 0.01),
		"travel_m": snappedf(Vector2(c1.x - _c0.x, c1.z - _c0.z).length(), 0.01), "state": f.state,
		"lodged_on_him": court.solid.lodged_on(f).size(),
		"severed": _severed(f), "solid_stats": sd}
	rows[name_] = row
	print("MEASURE_COURT %s %s" % [name_, JSON.stringify(row)])
	print("CUT out frame %d (%s)" % [Engine.get_process_frames(), name_])


func _alive(f: Fighter) -> int:
	var n := 0
	for q in f.parts:
		if is_instance_valid(q):
			n += (q as VoxelPart).alive_count
	return n


func _severed(f: Fighter) -> Array:
	var out := []
	for q in f.parts:
		if is_instance_valid(q) and (q as VoxelPart).severed:
			out.append(String((q as VoxelPart).name))
	return out


func _com(f: Fighter) -> Vector3:
	var s := Vector3.ZERO
	var m := 0.0
	for q in f.parts:
		if is_instance_valid(q) and not (q as VoxelPart).severed:
			s += (q as VoxelPart).global_position * (q as VoxelPart).mass
			m += (q as VoxelPart).mass
	return s / maxf(m, 1e-6)


func _vcom(f: Fighter) -> Vector3:
	var s := Vector3.ZERO
	var m := 0.0
	for q in f.parts:
		if is_instance_valid(q) and not (q as VoxelPart).severed:
			s += (q as VoxelPart).linear_velocity * (q as VoxelPart).mass
			m += (q as VoxelPart).mass
	return s / maxf(m, 1e-6)
