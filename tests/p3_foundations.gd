extends Node3D
## Phase 3, task P3-1's probe (main.gd -- --probe p3_foundations), drawn (not headless). SCENE picks what it shows:
##   SCENE=topple  a column struck at 1.0 s and 1.6 s (cover.strong_hit_J): it goes over whole on its stump, lands and
##                 breaks into long pieces; the camera from the side of its fall. For --write-movie (quits at 6.5 s).
##   SCENE=cover   the same fall, then a wizard crouched behind the fallen column, seen as his foe would (still at 6.5 s).
##   SCENE=screen  the training courtyard: the wooden practice screen, and a short earth wall and ice wall of spell-wall
##                 segments either side of it (still at 2 s).
##   SCENE=fire    a fire spot on a wizard's robe, renewed each second as a fire beam would, burning through the robe into
##                 the flesh, Fire.tick run by Matter (still at 10.6 s, close, as the flames die down).
## SHOT_DIR=dir saves the still as <dir>/<SHOT_NAME or stage3_<scene>>.png. Prints the measured numbers. Deterministic.

var court: Courtyard
var cam: Camera3D
var t := 0.0
var scene := OS.get_environment("SCENE")
var shot_dir := OS.get_environment("SHOT_DIR")
var shot_name := OS.get_environment("SHOT_NAME")
var done := {}
var col: Breakable
var shaft: FallingShaft
var hider: Wizard
var log_t := 0.0

const FALL := Vector3(1, 0, 0)


func _ready() -> void:
	seed(7)
	court = Courtyard.new()
	court.training = scene == "screen"
	add_child(court)
	var t0 := Time.get_ticks_usec()
	court.build(DisplayServer.get_name() == "headless")
	print("BUILD ms=%.0f" % (float(Time.get_ticks_usec() - t0) / 1000.0))
	cam = court.cam
	col = court.columns[0]
	match scene:
		"topple", "cover":
			# (No duelists: they stand out of these shots, and each fine wizard is memory a loaded machine does not have.)
			if scene == "topple":
				# (Side on to the fall, from the north wall: nothing between the camera and the column, the fountain behind.)
				_pose(Vector3(-1.25, 2.05, -7.7), Vector3(-1.25, 1.75, -3.5), 60.0)
			else:
				_pose(Vector3(-2.4, 1.2, 1.6), Vector3(-1.6, 0.55, -4.4), 46.0)
		"screen":
			var sp: Array = Tuning.arr("court.training_screen_at")
			var at := Vector3(float(sp[0]), 0.0, float(sp[2]))
			# Three segments of an earth wall to its left and of an ice wall to its right (as a Wall spell lays them, 0.6 m each).
			for k in 3:
				Breakable.make(court, "sp_wall_stone", "stone", at + Vector3(-2.65 + 0.6 * k, 0, -0.3), 0.0, Courtyard._box(Vector3(0.6, 2.4, 0.45)), Vector3(0, 1.2, 0), [], {}, true)
				Breakable.make(court, "sp_wall_ice", "ice", at + Vector3(1.45 + 0.6 * k, 0, -0.3), 0.0, Courtyard._box(Vector3(0.6, 2.4, 0.4)), Vector3(0, 1.2, 0), [], {}, true)
			# A wizard for scale, in front of the earth wall.
			Wizard.spawn(court, at + Vector3(-1.75, 0, 1.25), Vector3(0.0, 0.0, -0.75), Color(0.29, 0.31, 0.39), 2, "earth", "Wizard C", "scholar")
			_pose(Vector3(0.0, 1.45, -0.75), Vector3(0.0, 1.05, -4.9), 68.0)
		"fire":
			var sa: Marker3D = court.spawns[0]
			court.wizards.append(Wizard.spawn(court, sa.position, (court.spawns[1] as Marker3D).position, Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "ice", "Wizard A", "adept"))
			# (Wizard A, the blue robe: the burn's black, red and bone read against it; B's red robe hid the flesh.)
			var a: Wizard = court.wizards[0]
			var ap := a.f.torso.global_position
			_pose(ap + Vector3(0.55, 0.3, 1.75), ap + Vector3(0.25, 0.05, 0.0), 42.0)   # (from his right side: the wand arm across the frame, not at the lens)


func _pose(at: Vector3, look: Vector3, fov: float) -> void:
	cam.position = at
	cam.look_at(look)
	cam.fov = fov


func _physics_process(dt: float) -> void:
	t += dt
	match scene:
		"topple", "cover":
			_topple_tick()
		"fire":
			_fire_tick()
	if t - log_t >= 1.0:
		log_t = t
		print("T %.1f matter_us=%d fire_ticks=%d pieces=%d" % [t, court.matter.last_us, court.matter.fire_ticks, Breakable.pieces.size()])
	var end := {"topple": 6.5, "cover": 7.0, "screen": 2.4, "fire": 11.0}
	if t >= float(end.get(scene, 3.0)):
		Physique.forced = ""
		get_tree().quit(0)


func _process(_dt: float) -> void:
	match scene:
		"cover":
			_still(6.5)
		"screen":
			_still(2.0)
		"fire":
			_still(10.6)


func _topple_tick() -> void:
	for k in 2:
		var at_t := 1.0 + 0.6 * k
		if t >= at_t and not done.has("strike%d" % k):
			done["strike%d" % k] = true
			if is_instance_valid(col) and not col.broken:
				var t0 := Time.get_ticks_usec()
				col.struck(col.global_position + Vector3(0, 1.5, 0) - FALL * 0.3, Tuning.f("cover.strong_hit_J"), FALL)
				print("STRIKE %d at %.2f s broken=%s hp=%.0f (%.1f ms)" % [k + 1, t, col.broken, col.hp, float(Time.get_ticks_usec() - t0) / 1000.0])
				if col.broken:
					for ch in court.get_children():
						if ch is FallingShaft:
							shaft = ch
							shaft.landed.connect(func(s: FallingShaft, bands: Array) -> void: print("LANDED at %.2f s after the blow (%.2f s), knock %.0f N s, %d pieces, max tilt %.1f" % [s.land_t, t, s.land_J, bands.size(), s.tilt_deg]))
	if scene == "cover" and t >= 4.6 and not done.has("hider"):
		done["hider"] = true
		# Behind the fallen column, as seen from the camera: crouched low.
		var at := Vector3(-1.7, 0.0, -4.55)
		hider = Wizard.spawn(court, at, Vector3(-2.4, 0.0, 1.6), Color(0.29, 0.31, 0.39), 2, "earth", "Wizard C", "scholar")
	if hider != null and is_instance_valid(hider) and not hider._stance.is_empty():
		hider._stance["crouch"] = 1.0


func _fire_tick() -> void:
	var b: Wizard = court.wizards[0]
	var f := b.f
	for s in 6:
		var at_t := 1.0 + float(s)
		if t >= at_t and not done.has("burn%d" % s):
			done["burn%d" % s] = true
			for part: VoxelPart in [f.torso, f.arm.R.upper]:
				var to_cam := cam.global_position - part.global_position
				to_cam.y = 0.0
				var at := part.global_position + to_cam.normalized() * (maxf(part.half_ext.x, part.half_ext.z) + 0.01) + Vector3(0, 0.08 if part == f.torso else 0.0, 0)
				var ev := HitEvent.new()
				ev.kind = "burn"
				ev.school = "fire"
				ev.heat = 1.0
				ev.point = at
				ev.velocity = -to_cam.normalized()
				SpellHits.apply(ev, f, part, 0.0, at)
				part.hp = 1000.0
			f.blood = maxf(f.blood, 60.0)


func _still(at_t: float) -> void:
	if done.has("shot") or t < at_t or shot_dir == "":
		return
	done["shot"] = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var nm := shot_name if shot_name != "" else "stage3_" + scene
	img.save_png(shot_dir.path_join(nm + ".png"))
	print("SAVED ", nm)
