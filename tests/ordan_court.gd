extends Node3D
## Build step 1's probe (main.gd --probe ordan_court): the courtyard, two wizards 12 m apart in different robes, a column
## struck at t = 2 s and again at 3 s (cover.strong_hit_J: it falls on the second). Deterministic (seeded, fixed fps).
##   SHOT_DIR=dir   saves PNGs: stage1_courtyard (1.5 s), stage1_wizard_closeup (1.7 s), stage1_column_down (5.2 s),
##                  stage1_cut_open (5.75 s, after a burst on the first wizard's chest and a cut into his left arm)
##   MOVIE=1        no stills: the camera drifts slowly along the duel view (for --write-movie), quits at 8.5 s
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

const COLUMN := 0          # court.columns[0]: the column at (-3, 0, -3.5), behind the line between the two wizards
const FALL_DIR := Vector3(0.3, 0.0, -1.0)   # struck from the fountain's side: it falls away from the camera, between them
## The duel from by the courtyard's near wall at a man's height, a little toward the second wizard: both whole and as
## large as the frame holds them 12 m apart, the first seen from the front (three-quarters), the second from the side
## facing him, each clear of the near columns and the low walls, the wands' glowing tips pointing at each other across
## the fountain, the struck column and the Academy behind them. (Inside the walls the near columns stand on the line
## of sight to a spawn from most places; from here they fall between.)
const DUEL_EYE := Vector3(2.5, 1.9, 7.4)
const DUEL_LOOK := Vector3(0.7, 1.0, -0.4)
const DUEL_FOV := 52.0
const STRIKES := [2.0, 3.0]

func _ready() -> void:
	seed(5)
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	court.spawn_duelists()
	cam = court.cam
	col = court.columns[COLUMN]
	_pose(DUEL_EYE, DUEL_LOOK, DUEL_FOV)
	if movie:
		_orbit(0.0)

func _pose(at: Vector3, look: Vector3, fov: float) -> void:
	cam.position = at
	cam.look_at(look)
	cam.fov = fov

## The movie's camera: the duel view (DUEL_EYE), drifting slowly toward the second wizard's side and down a little,
## both wizards in the frame the whole time and the struck column behind them.
func _orbit(tt: float) -> void:
	var k := clampf(tt / 8.5, 0.0, 1.0)
	_pose(DUEL_EYE + Vector3(lerpf(-0.15, 0.35, k), lerpf(0.5, -0.2, k), 0.0), DUEL_LOOK + Vector3(lerpf(-0.15, 0.35, k), 0.0, 0.0), lerpf(DUEL_FOV + 1.0, DUEL_FOV - 1.0, k))

func _physics_process(dt: float) -> void:
	t += dt
	for k in STRIKES.size():
		if t >= STRIKES[k] and not done.has("strike%d" % k):
			done["strike%d" % k] = true
			if is_instance_valid(col) and not col.broken:
				var dir := FALL_DIR.normalized()
				var hit := col.struck(col.global_position + Vector3(0.0, 1.1, 0.0) - dir * 0.3, Tuning.f("cover.strong_hit_J"), dir)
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
	_still("stage1_courtyard", 1.5, DUEL_EYE, DUEL_LOOK, DUEL_FOV)
	_still("stage1_wizard_closeup", 1.75, Vector3(-3.6, 1.7, 1.75), Vector3(-6.0, 1.05, -0.1), 50.0)
	_still("stage1_column_down", 5.2, DUEL_EYE + Vector3(0.0, 2.2, 0.3), DUEL_LOOK + Vector3(0.0, -0.5, -0.6), DUEL_FOV)
	if t >= 5.6 and not cut_done:
		cut_done = true
		_cut_open(court.wizards[0])
	if cut_done and not done.has("stage1_cut_open"):
		# The camera follows his chest: 1 m in front of it and a little to the side, whatever way he is falling.
		var tor: VoxelPart = (court.wizards[0] as Wizard).f.torso
		var gt := tor.global_transform
		var b := gt.basis.orthonormalized()
		var c := gt.origin + b.y * 0.1
		var eye := c + b.z * 0.95 + b.x * 0.25 + Vector3.UP * 0.12
		_pose(eye, c, 45.0)
		done["stage1_cut_open_pose"] = true
		if t >= 5.74 and not done.has("exposed"):
			done["exposed"] = true
			print("EXPOSED ", _exposed(tor), " ARM ", _exposed((court.wizards[0] as Wizard).f.by_name.upperArmL))
			_marks([tor, (court.wizards[0] as Wizard).f.by_name.upperArmL])
		_still("stage1_cut_open", 5.75, eye, c, 45.0)

## Where on the picture what the wounds bare lies (stage1_cut_open_marks.json beside the still, for its labelled copy):
## for each kind (flesh, bone, each organ by name, read off the body's organ and bone data) the bared voxel of it
## nearest the camera that the camera SEES (under a dead surface voxel, where skin and robe are gone, and no live voxel
## of any of his parts on the line to it), put through the camera onto the screen. Data, not a guess from colours.
func _marks(parts: Array) -> void:
	var f: Fighter = (court.wizards[0] as Wizard).f
	var cands := {}
	for p: VoxelPart in parts:
		for i in p.fx.size():
			if p.alive[i] == 0 or not _bared(p, i):
				continue
			var org := int(p.organ[i]) if p.organ.size() > i else 0
			var kind := Anatomy.organ_name(org) if org != 0 else ("bone" if p.bone.size() > i and p.bone[i] != 0 else "flesh")
			var at := p.world_of(i)
			if not cands.has(kind):
				cands[kind] = []
			(cands[kind] as Array).append([at.distance_to(cam.global_position), at, p, i])
	# Where the skin (and the robe drawn over it) is gone: his surface voxels that are dead, on the screen. A bared
	# voxel is in the open only under one of them (inside the crater the voxels can be gone deeper than at its
	# mouth, under robe that still stands).
	var mouths := PackedVector2Array()
	for p: VoxelPart in parts:
		for i in p.fx.size():
			if p.alive[i] == 0 and _surface(p, i):
				mouths.append(cam.unproject_position(p.world_of(i)))
	var out := {}
	for kind in cands:
		var arr: Array = cands[kind]
		arr.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		for c in arr.slice(0, 600):
			var vp: VoxelPart = c[2]
			var sp0 := cam.unproject_position(c[1])
			var r_px := sp0.distance_to(cam.unproject_position(c[1] + cam.global_transform.basis.x * vp.vf * vp.part_scale)) * 0.75
			var open := false
			for m in mouths:
				if m.distance_to(sp0) < r_px:
					open = true
					break
			if open and _seen(f, c[2], c[3], c[1]):
				var sp := cam.unproject_position(c[1])
				out[kind] = {"x": sp.x, "y": sp.y, "part": String((c[2] as VoxelPart).part_name)}
				break
	print("MARKS ", JSON.stringify(out))
	if shot_dir != "":
		var fh := FileAccess.open(shot_dir.path_join("stage1_cut_open_marks.json"), FileAccess.WRITE)
		fh.store_string(JSON.stringify(out))

## No live voxel of any of his parts (but voxel `i` of `own` itself) on the line from the camera to `at`.
func _seen(f: Fighter, own: VoxelPart, i: int, at: Vector3) -> bool:
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing:
			continue
		var inv := p.global_transform.affine_inverse()
		var a := inv * at
		var b := inv * cam.global_position
		var vox := p.vf * p.part_scale
		var n := int(a.distance_to(b) / (vox * 0.4))
		for k in range(2, n):
			var q := a.lerp(b, float(k) / float(n))
			var j := p._cell(roundi(q.x / vox + (p.grid.x - 1) * 0.5), roundi(q.y / vox + (p.grid.y - 1) * 0.5), roundi(q.z / vox + (p.grid.z - 1) * 0.5))
			if j >= 0 and p.alive[j] != 0 and not (p == own and j == i):
				return false
	return true

## A voxel on the part's outside (a side of it with no voxel of the part there at all): his skin.
func _surface(p: VoxelPart, i: int) -> bool:
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if p._cell(p.fx[i] + d.x, p.fy[i] + d.y, p.fz[i] + d.z) < 0:
			return true
	return false

func _bared(p: VoxelPart, i: int) -> bool:
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		var j := p._cell(p.fx[i] + d.x, p.fy[i] + d.y, p.fz[i] + d.z)
		if j >= 0 and p.alive[j] == 0:
			return true
	return false

## What a wound bares on part `p`: its live voxels with a voxel of it gone beside them, by what they are (flesh, bone,
## each organ by name), read off the body's own organ and bone data, never off a colour.
func _exposed(p: VoxelPart) -> String:
	var n := {"flesh": 0, "bone": 0}
	for i in p.fx.size():
		if p.alive[i] == 0:
			continue
		var open := false
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var j := p._cell(p.fx[i] + d.x, p.fy[i] + d.y, p.fz[i] + d.z)
			if j >= 0 and p.alive[j] == 0:
				open = true
				break
		if not open:
			continue
		var org := int(p.organ[i]) if p.organ.size() > i else 0
		if org != 0:
			var nm := Anatomy.organ_name(org)
			n[nm] = int(n.get(nm, 0)) + 1
		elif p.bone.size() > i and p.bone[i] != 0:
			n.bone += 1
		else:
			n.flesh += 1
	return JSON.stringify(n)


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
	if not court.headless:
		# (A plain white lamp before him for the picture, so what the wound bares reads in its own colours, not the
		# torches' orange or the wand's cyan.)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.97, 0.92)
		lamp.light_energy = 0.7
		lamp.omni_range = 3.0
		lamp.shadow_enabled = false
		add_child(lamp)
		lamp.global_position = gt.origin + fwd * 0.9 + bs.x * 0.5 + Vector3.UP * 0.6
		var tl: OmniLight3D = w.get("_tip_light")
		if tl != null:
			tl.light_energy = 0.0   # (the wand's cyan glow lay on his chest and turned the wound's pink a cold lilac)
	print("CUT ", cut_state)
