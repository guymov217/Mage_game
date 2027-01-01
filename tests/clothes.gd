extends Node3D
## The clothes probe (main.gd -- --probe clothes), drawn (not headless): the robe as its own breakable layer
## (docs/tech/clothes.md), every blow a real one (SpellHits.apply, Fighter.apply_hit as a blade's contact lands it,
## ClothLayer.sweep as a spell passing him calls it). SCENE picks what it shows (a still at its time, close on the spot):
##   slit     a blade drawn along his chest: the robe slit, a flap hanging, no wound (still at 2.2 s)
##   sleeve   a blade's arc through his sleeve's bell: the bell falls as a piece, his forearm whole (still at 1.3 s)
##   hem      missiles through his hem, several: the hem in shreds (still at 2.4 s)
##   burning  fire on his robe: the char edge glowing, embers, the hole growing (still at 2.6 s)
##   burnt    the same fire later: the robe burnt through, the flesh under it burning (still at 7.0 s)
##   ice      cold on his robe, then an earth blow: the frozen cloth shatters into ice (still at 1.75 s)
##   wet      water on his robe: soaked dark and heavy (still at 2.0 s)
##   hat      his hat: the tip cut off, a hole burnt in the brim, a point through the crown (still at 3.0 s)
##   deep     a deep cut for contrast: through the robe into flesh (still at 1.6 s)
##   movie    12 s from a 3/4 view: a blade slits his robe, fire burns away a sleeve, ice then a blunt blow shatters the
##            frozen cloth, a blade cuts the other sleeve off and it falls and settles. For --write-movie (quits at 12 s).
## SHOT_DIR=dir saves the still as <dir>/clothes_<scene>.png. Prints the measured numbers. Deterministic.

const Kit := preload("res://tests/cloth_kit.gd")

var court: Courtyard
var cam: Camera3D
var t := 0.0
var scene := OS.get_environment("SCENE")
var shot_dir := OS.get_environment("SHOT_DIR")
var done := {}
var w: Wizard
var f: Fighter
var src := Vector3.ZERO
var front := Vector3.FORWARD
var side := Vector3.RIGHT
var cam_at := Vector3.ZERO
var cam_look := Vector3.ZERO
var log_t := 0.0
var key: OmniLight3D

const STILL := {"slit": 2.2, "sleeve": 1.3, "hem": 2.4, "burning": 2.6, "burnt": 7.0, "ice": 1.75, "wet": 2.0, "hat": 3.0, "deep": 1.6}


func _ready() -> void:
	seed(7)
	court = Courtyard.new()
	add_child(court)
	_stage(DisplayServer.get_name() == "headless")
	court.spawn_duelists()
	cam = court.cam
	w = court.wizards[1]
	f = w.f
	src = (court.wizards[0] as Wizard).f.torso.global_position
	front = src - f.torso.global_position
	front.y = 0.0
	front = front.normalized()
	side = front.cross(Vector3.UP).normalized()


## The courtyard's stage without its dressing (walls, fountain, columns, backdrop: a still close on a wizard does not show
## them, and a drawn courtyard is more than a shared machine's memory holds beside the others): its light, its floor, the
## spawns, the systems a blow goes through (Combat, Matter, HitQueue, ClothLayer), its camera.
func _stage(headless_: bool) -> void:
	court.headless = headless_
	court.name = "Courtyard"
	Breakable.quiet = headless_
	Wizard.stage(court, headless_)
	court.matter = Matter.attach(court)
	court.hits = HitQueue.attach(court)
	court.rules = RoundRules.attach(court)
	court.cloth = ClothLayer.attach(court)
	court._light()
	court._floor()
	court._spawns()
	court.cam = Camera3D.new()
	court.cam.name = "Overview"
	court.add_child(court.cam)
	court.cam.current = true
	# (A warm key light beside the camera: the night courtyard's fountain lamp is behind the stills.)
	key = OmniLight3D.new()
	key.light_color = Color(1.0, 0.86, 0.7)
	key.light_energy = 1.6
	key.omni_range = 6.0
	key.shadow_enabled = true
	court.add_child(key)


## The camera `d` m from `at` (world), from his front turned `turn` of the way to his side, `up` m above it.
func _frame(at: Vector3, d: float, turn: float, up: float, fov := 40.0) -> void:
	var way := (front * (1.0 - turn) + side * turn).normalized()
	cam_at = at + way * d + Vector3(0, up, 0)
	cam_look = at
	cam.global_position = cam_at
	cam.look_at(cam_look)
	cam.fov = fov
	key.global_position = cam_at + side * 0.8 + Vector3(0, 0.9, 0)


func _once(key: String, at_t: float) -> bool:
	if t >= at_t and not done.has(key):
		done[key] = true
		return true
	return false


func _keep_alive() -> void:
	for p: VoxelPart in f.parts:
		p.hp = maxf(p.hp, 1000.0)
	f.blood = maxf(f.blood, 60.0)


## A blade drawn along him at `part`, `up` m above its middle (a blade's contact as Combat lands it: it slides).
func _glancing(part: VoxelPart, up: float, J: float) -> Dictionary:
	var at := Kit.face(part, src, up)
	var dir := (part.global_position + Vector3(0, up, 0) - at).normalized()
	var along := dir.cross(Vector3.UP).normalized()
	return f.apply_hit(part, {"type": "edge", "impulse": J, "point": at, "dir": dir, "axis": dir, "edge": along, "hardness": 0.9, "sharpness": 0.8, "weapon": true})


func _fire(part: VoxelPart, at: Vector3) -> void:
	var ev := Kit.ev("burn", "fire", at, (part.global_position - at).normalized(), 0.0)
	SpellHits.apply(ev, f, part, 0.0, at)


func _bell_cut(fo: VoxelPart, region: int) -> int:
	return Kit.blade_through(f, fo, Kit.loose_mid(fo, region), Vector3.RIGHT, Vector3.BACK, 0.4, 0.3)


func _physics_process(dt: float) -> void:
	t += dt
	_keep_alive()
	var tor := f.torso
	var foL: VoxelPart = f.arm.L.fore
	var foR: VoxelPart = f.arm.R.fore
	match scene:
		"slit":
			if _once("frame", 0.0):
				_frame(tor.global_position + Vector3(0, 0.1, 0), 0.9, 0.35, 0.1)
			if _once("blade", 1.0):
				var r := _glancing(tor, 0.1, 1.2)
				print("SLIT cloth=%s removed=%d slid=%s" % [r.get("cloth"), Kit.removed_n(r), r.get("slid", false)])
		"sleeve":
			if _once("frame", 0.0):
				_frame(foL.global_position + Vector3(0, -0.25, 0), 1.3, 0.55, 0.05)
			if _once("cut", 1.0):
				print("SLEEVE cut=%d alive=%d/%d" % [_bell_cut(foL, ClothLayout.R_BELL_L), foL.alive_count, foL.fx.size()])
		"hem":
			var shin := Kit.part_named(f, "shinR")
			if _once("frame", 0.0):
				_frame(shin.global_position + Vector3(0, -0.1, 0) + side * 0.15, 1.1, 0.3, 0.15)
			for k in 7:
				if _once("shot%d" % k, 1.0 + 0.15 * k):
					var L := ClothLayout.of_part(shin)
					var lo := INF
					for s in L.n:
						if L.is_loose(s):
							lo = minf(lo, L.pos[s].y)
					var mid := Kit.loose_mid(shin)
					var at := shin.global_transform * Vector3(mid.x + (float(k) - 3.0) * 0.035, lo + 0.04 + 0.03 * float(k % 3), mid.z)
					var way := (front + side * (0.3 * float(k - 3))).normalized()
					var n := ClothLayer.sweep(f, at + way * 0.4, at - way * 0.4, 0.012, "stab" if k % 2 == 0 else "cut")
					print("HEM shot %d: %d cells" % [k, n])
		"burning", "burnt":
			if _once("frame", 0.0):
				if scene == "burning":
					_frame(tor.global_position + Vector3(0, 0.05, 0), 0.8, 0.3, 0.05)
				else:
					_frame(tor.global_position + Vector3(0, 0.05, 0), 0.9, 0.3, 0.05)
			if _once("fire0", 1.0):
				_fire(tor, Kit.face(tor, src, 0.08))
			if _once("fire1", 1.5):
				_fire(tor, Kit.face(tor, src, -0.06) + side * 0.06)
		"ice":
			if _once("frame", 0.0):
				_frame(tor.global_position, 1.0, 0.35, 0.05)
			if _once("cold", 1.0):
				SpellHits.apply(Kit.ev("blunt", "ice", Kit.face(tor, src, 0.0), -front, 0.0), f, tor, 0.0, Kit.face(tor, src, 0.0))
			if _once("blow", 1.6):
				var r := Kit.strike(f, tor, src, "blunt", "earth", 20.0, 0.0)
				print("ICE cloth=%s" % [r.get("cloth")])
		"wet":
			if _once("frame", 0.0):
				_frame(tor.global_position + Vector3(0, -0.15, 0), 1.2, 0.35, 0.05)
			for k in 3:
				if _once("water%d" % k, 1.0 + 0.2 * k):
					var p: VoxelPart = [tor, Kit.part_named(f, "thighL"), Kit.part_named(f, "thighR")][k]
					SpellHits.apply(Kit.ev("blunt", "water", Kit.face(p, src, 0.0), -front, 0.0), f, p, 0.0, Kit.face(p, src, 0.0))
		"hat":
			var h := ClothLayer.hat_surface(f)
			if _once("frame", 0.0):
				_frame(f.head.global_position + Vector3(0, 0.22, 0), 1.0, 0.35, 0.0)
			if _once("tip", 1.0):
				var tip := _hat_point(h, ClothLayout.R_HAT_TIP, false)
				print("HAT tip cut: %d" % ClothLayer.sweep(f, tip - front * 0.3, tip + front * 0.3, 0.01, "cut", 0.0, side * 0.3))
			if _once("brim", 1.1):
				_fire(f.head, _hat_point(h, ClothLayout.R_HAT_BRIM, true))
			if _once("crown", 1.2):
				var crown := _hat_point(h, ClothLayout.R_HAT_CROWN, false)
				var r := Kit.strike(f, f.head, src, "stab", "ice", 2.0, crown.y - f.head.global_position.y)
				print("HAT crown: %s" % [r.get("cloth")])
		"deep":
			if _once("frame", 0.0):
				_frame(tor.global_position + Vector3(0, 0.08, 0), 0.8, 0.3, 0.05)
			if _once("cut", 1.0):
				var r := Kit.strike(f, tor, src, "cut", "ice", 14.0, 0.08)
				print("DEEP removed=%d cloth=%s" % [Kit.removed_n(r), r.get("cloth")])
		"movie":
			_movie()
	if t - log_t >= 1.0:
		log_t = t
		var cl := ClothLayer.current
		print("T %.1f pieces=%d flaps=%d burning=%s tick_us=%d frame_us=%d" % [t, cl.pieces.size(), _flap_n(), ClothLayer.burning(f), cl.tick_us, cl.frame_us])
	var end := 12.2 if scene == "movie" else float(STILL.get(scene, 2.0)) + 0.4
	if t >= end:
		var cl := ClothLayer.current
		print("END hit_us=%s sweep_us=%s op_us=%s" % [cl.hit_us, cl.sweep_us, cl.op_us])
		get_tree().quit(0)


func _movie() -> void:
	var tor := f.torso
	var foL: VoxelPart = f.arm.L.fore
	var foR: VoxelPart = f.arm.R.fore
	# The camera: a slow turn round his front, 3/4, framing him whole.
	var turn := 0.25 + 0.25 * clampf(t / 12.0, 0.0, 1.0)
	_frame(tor.global_position + Vector3(0, -0.2, 0), 2.6, turn, 0.35, 38.0)
	if _once("slit", 1.0):
		print("MOVIE slit: %s" % [_glancing(tor, 0.12, 1.2).get("cloth")])
	if _once("slit2", 1.6):
		_glancing(tor, -0.05, 1.2)
	if _once("fire", 2.5):
		_fire(foR, foR.global_transform * Kit.loose_mid(foR, ClothLayout.R_BELL_R))
	if _once("cold", 5.5):
		SpellHits.apply(Kit.ev("blunt", "ice", Kit.face(Kit.part_named(f, "thighL"), src, 0.0), -front, 0.0), f, Kit.part_named(f, "thighL"))
	if _once("shatter", 6.8):
		print("MOVIE shatter: %s" % [Kit.strike(f, Kit.part_named(f, "thighL"), src, "blunt", "earth", 20.0, 0.0).get("cloth")])
	if _once("sleeve", 8.5):
		print("MOVIE sleeve cut: %d" % _bell_cut(foL, ClothLayout.R_BELL_L))


func _flap_n() -> int:
	var k := 0
	for s: ClothSurface in ClothLayer.surfaces_of(f):
		k += s.flaps.size()
	return k


## A point of the hat's region `r` in the world: its middle, or (`edge`) its cell farthest toward the caster.
func _hat_point(h: ClothSurface, r: int, edge: bool) -> Vector3:
	var mid := Vector3.ZERO
	var k := 0
	var best := -INF
	var at := Vector3.ZERO
	for s in h.lay.n:
		if ClothLayout.region(h.lay.cl[s]) != r:
			continue
		var wp: Vector3 = h.mi.global_transform * h.lay.pos[s]
		mid += wp
		k += 1
		var d := (wp - f.head.global_position).dot(front)
		if d > best:
			best = d
			at = wp
	return at if edge else mid / float(maxi(1, k))


func _process(_dt: float) -> void:
	if scene == "movie" or shot_dir == "" or done.has("shot") or t < float(STILL.get(scene, 99.0)):
		return
	done["shot"] = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join("clothes_" + scene + ".png"))
	print("SAVED clothes_", scene)
