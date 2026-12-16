extends Node3D
## Build step 1's probe (main.gd --probe ordan_court): the courtyard, two wizards 12 m apart in different robes, a column
## struck at t = 2 s and again at 3 s (cover.strong_hit_J: it falls on the second). Deterministic (seeded, fixed fps).
##   SHOT_DIR=dir   saves PNGs: stage1_courtyard (1.5 s), stage1_wizard_closeup (1.7 s), stage1_column_down (5.2 s),
##                  stage1_cut_open (5.75 s, after a burst on the first wizard's chest and a cut into his left arm)
##   MOVIE=1        no stills: the camera orbits slowly round the struck column (for --write-movie), quits at 8.5 s
## Prints HASH (the bodies' state) at the end: two runs must print the same.

var court: Courtyard
var cam: Camera3D
var col: Breakable
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var movie := OS.get_environment("MOVIE") == "1"
var done := {}
var log_t := 0.0
var cut_done := false
var cut_state := ""

const COLUMN := 1          # court.columns[1]: the column at (-3, 0, 3.5), near the first wizard
const STRIKES := [2.0, 3.0]

func _ready() -> void:
	seed(5)
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	court.spawn_duelists()
	cam = court.cam
	col = court.columns[COLUMN]
	_pose(Vector3(-9.6, 2.7, 3.4), Vector3(-1.0, 1.25, -0.4), 62.0)
	if movie:
		_orbit(0.0)

func _pose(at: Vector3, look: Vector3, fov: float) -> void:
	cam.position = at
	cam.look_at(look)
	cam.fov = fov

## The movie's camera: a slow arc round the struck column and the first wizard, from behind the column round to his
## side, kept inside the courtyard's walls (an ellipse 5.8 m by 4.3 m about a point between them).
func _orbit(tt: float) -> void:
	var c := Vector3(-3.5, 0.0, 3.0)
	var a := deg_to_rad(120.0 + tt * 9.5)
	_pose(c + Vector3(cos(a) * 5.8, 2.3 + tt * 0.05, sin(a) * 4.3), Vector3(-3.8, 1.1, 1.6), 62.0)

func _physics_process(dt: float) -> void:
	t += dt
	for k in STRIKES.size():
		if t >= STRIKES[k] and not done.has("strike%d" % k):
			done["strike%d" % k] = true
			if is_instance_valid(col) and not col.broken:
				var at := col.global_position + Vector3(0.0, 1.1, -0.3)
				var dir := Vector3(0.5, 0.0, 1.0).normalized()
				var hit := col.struck(at, Tuning.f("cover.strong_hit_J"), dir)
				print("STRIKE %d at %.2f s struck=%s broken=%s hp=%.0f" % [k + 1, t, hit, col.broken, col.hp])
			else:
				print("STRIKE %d at %.2f s: the column is already down" % [k + 1, t])
	if movie:
		_orbit(t)
	elif shot_dir != "":
		_stills()
	if t - log_t >= 1.0:
		log_t = t
		var a: Wizard = court.wizards[0]
		var b: Wizard = court.wizards[1]
		print("T %.1f A torso_y=%.3f %s  B torso_y=%.3f %s  pieces=%d column=%s" % [t, a.f.torso.global_position.y, a.f.state, b.f.torso.global_position.y, b.f.state, Breakable.pieces.size(), "standing" if is_instance_valid(col) and not col.broken else "down"])
	if t >= (8.5 if movie else 7.0):
		var h := ""
		for w: Wizard in court.wizards:
			h += Match.pack_parts(w.f.parts).hex_encode()
		print("HASH ", h.md5_text())
		print("DONE column=%s pieces=%d cut=%s" % ["standing" if is_instance_valid(col) and not col.broken else "down", Breakable.pieces.size(), cut_state])
		Physique.forced = ""
		get_tree().quit(0)

func _stills() -> void:
	_still("stage1_courtyard", 1.5, Vector3(-9.6, 2.7, 3.4), Vector3(-1.0, 1.25, -0.4), 62.0)
	_still("stage1_wizard_closeup", 1.75, Vector3(-4.1, 1.75, 1.35), Vector3(-6.0, 1.3, -0.1), 50.0)
	_still("stage1_column_down", 5.2, Vector3(-8.8, 3.2, 7.2), Vector3(-2.6, 0.6, 2.4), 58.0)
	if t >= 5.6 and not cut_done:
		cut_done = true
		_cut_open(court.wizards[0])
	if cut_done and not done.has("stage1_cut_open"):
		# The camera follows his chest: 1 m in front of it and a little to the side, whatever way he is falling.
		var tor: VoxelPart = (court.wizards[0] as Wizard).f.torso
		var gt := tor.global_transform
		var b := gt.basis.orthonormalized()
		var c := gt.origin + b.y * 0.05
		var eye := c + b.z * 0.95 + b.x * 0.3 + Vector3.UP * 0.25
		_pose(eye, c, 45.0)
		done["stage1_cut_open_pose"] = true
		_still("stage1_cut_open", 5.75, eye, c, 45.0)

## One still: the camera is put in place a few frames ahead (so the interpolated picture has settled), then the frame saved.
func _still(nm: String, at_t: float, at: Vector3, look: Vector3, fov: float) -> void:
	if done.has(nm):
		return
	if t >= at_t - 0.1 and not done.has(nm + "_pose"):
		done[nm + "_pose"] = true
		_pose(at, look, fov)
	if t >= at_t:
		done[nm] = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img == null:
			print("NO IMAGE ", nm)
			return
		img.save_png(shot_dir.path_join(nm + ".png"))
		print("SAVED ", nm)

## The proof that a wizard is never hollow: a burst against his chest (as a blast spell will do later) blows a crater through the
## robe into his ribs, lungs and heart, and a heavy blade cuts deep into his left upper arm, to the bone.
func _cut_open(w: Wizard) -> void:
	var f := w.f
	var tor := f.torso
	var gt := tor.global_transform
	var bs := gt.basis.orthonormalized()
	var fwd := bs * Vector3(0, 0, 1)
	tor.hp = 1000.0
	var p := gt * Vector3(0.05, 0.08, tor.half_ext.z)
	var res: Dictionary = f.apply_hit(tor, {"impulse": 30.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": -fwd, "blast": p + fwd * 0.05, "blast_r": 0.17, "blast_power": 30.0, "blast_radius": 2.0})
	var got: Array = res.get("organs", [])
	var arm: VoxelPart = f.by_name.upperArmL
	var ga := arm.global_transform
	var ba := ga.basis.orthonormalized()
	for k in 2:
		arm.hp = 1000.0
		f.apply_hit(arm, {"impulse": 40.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": ga * Vector3(0.0, -0.02 * k, arm.half_ext.z), "dir": -ba.z, "axis": ba.x, "edge": -ba.z, "weapon": true})
	cut_state = "trunk %d/%d voxels left, organs hit %s, arm %d/%d" % [tor.alive_count, tor.fx.size(), got, arm.alive_count, arm.fx.size()]
	print("CUT ", cut_state)
