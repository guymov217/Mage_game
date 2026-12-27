extends "res://scripts/duel/pairs/shade_body.gd"
## Ice + Shadow. A stationary, knee-high ceiling hides the ground,
## including the patch of slippery ice underneath it. Each cell has
## two independent lives. Light clears fog and fire melts solid ice.
const Art := preload("res://scripts/duel/pairs/murk_art.gd")
const Sheet := preload("res://scripts/duel/pairs/murk_sheet.gd")
const Bank := preload("res://scripts/duel/pairs/icicle_bank.gd")
const Trail := preload("res://scripts/duel/pairs/wet_trace.gd")
var bank := Bank.new()
var fog: Trail
var tips := []
var height := 0.0
var radius := 0.0
var centre := Vector3.INF
var _iced := {}
var _last := Vector3.INF
var _beam_end := Vector3.INF


func start() -> void:
	height = Tuning.f("combo.murk.height_m")
	radius = Tuning.f("combo.murk.radius_m") * clampf(sqrt(spec.power), 0.76, 1.05)
	fog = Trail.new(self, float(cfg.run_mps))
	fog.width = 0.94
	ice = Sheet.new(self)
	ice.life = float(cfg.ice_s)
	ice.grip = float(cfg.grip)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.NIGHT, Art.ICE], "sparks":[Art.GLINT, Art.WHITE], "light":Art.GLINT, "n":16}


func busy() -> bool:
	return super() or not bank.panels.is_empty() or not fog.cells.is_empty() or fog.running() or not tips.is_empty()


func bolt() -> void:
	launch(ev.tip, ev.aim_dir, float(cfg.ball_k), Art.flight)
	cue("shard_out", ev.tip)


func burst() -> void:
	var a := feet_point()
	var from := a + UP * height
	var reach := float(cfg.fan_m)
	var spread := deg_to_rad(float(cfg.fan_deg))
	for i in range(-3, 4):
		var d := flat_aim().rotated(UP, float(i) * spread / 3.0)
		var b := a + d * reach
		fog.draw_segment(a, b)
		_tip(a, b + UP * 0.23)
	for hit: Array in near(from, reach):
		var f: Fighter = hit[0]
		var p: VoxelPart = hit[2] if f is Creature else leg(f)
		if p == null or f.in_air() or not sees(from, p.global_position):
			continue
		var dir := from.direction_to(p.global_position)
		if flat_aim().angle_to(dir.slide(UP)) <= spread:
			touch_body(f, p, p.global_position, dir, float(cfg.ball_k))
	cue("ice_grow", a)


func stream_path(line: Dictionary) -> void:
	var hit: Dictionary = line.hit
	if hit.get("fighter") != null:
		touch_body(hit.fighter, hit.part, hit.at, line.dir, float(cfg.ball_k) * 0.67)
		if blocked.has(hit.fighter.get_instance_id()):
			return
	var b := ground(line.to)
	if b.is_finite() and (not _beam_end.is_finite() or _beam_end.distance_to(b) >= Trail.CELL):
		fog.draw_segment(ground(line.from), b)
		_beam_end = b
		note("fog_line", b)


func wall() -> void:
	bank.line(self)
	for panel: Dictionary in bank.panels:
		# Seed on both sides before the ice finishes rising.
		for side in [-1.0, 1.0]:
			var a: Vector3 = panel.base + flat_aim() * float(side) * 0.29
			_breathe(a, float(cfg.wall_m))


func scale_at(distance_m: float) -> float:
	return lerpf(0.65, 2.0, clampf(distance_m / float(cfg.grow_range_m), 0.0, 1.0))


func raise() -> void:
	bank.spire(self)
	if bank.panels.is_empty():
		return
	var a: Vector3 = bank.panels[0].base
	for i in 4:
		_breathe(a + flat_aim().rotated(UP, i * TAU / 4.0) * 0.37, radius)


func nova() -> void:
	var a := feet_point()
	var r := float(cfg.nova_m)
	_breathe(a, r)
	for hit: Array in near(a + UP * height, r):
		var f: Fighter = hit[0]
		var p: VoxelPart = hit[2] if f is Creature else leg(f)
		if p != null and not f.in_air() and sees(a + UP * height, p.global_position):
			touch_body(f, p, p.global_position, a.direction_to(p.global_position), float(cfg.ball_k))
	for i in 15:
		var d := flat_aim().rotated(UP, i * TAU / 15.0)
		fling(a + d * 0.47 + UP * height, d * 4.93 + UP * 0.88, 0.114, Art.GLINT, 0.91, 0.48)
	cue("ice_grow", a)


func stepped(f: Fighter, at: Vector3) -> void:
	var p := leg(f)
	if p != null:
		_tip(at, p.global_position + UP * height)
		touch_body(f, p, p.global_position, at.direction_to(p.global_position), float(cfg.ball_k))
	_breathe(at, radius)


func answer(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var foot := leg(f)
	if foot != null and sees(at, foot.global_position):
		p = foot
	_tip(at, p.global_position)
	touch_body(f, p, p.global_position, at.direction_to(p.global_position), float(cfg.ball_k))


func _tip(a: Vector3, b: Vector3) -> void:
	tips.append({"a":a, "b":b, "born":age, "size":1.0})


func _stab(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, _size: float, k: float, _foot := false) -> void:
	touch_body(f, p, at, way, float(cfg.ball_k) * k)


func touch_body(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k: float) -> void:
	if not targetable(f) or not is_instance_valid(part) or part.missing or part.severed:
		return
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, way, at, "ice"):
		return
	var h := blow(f, part, at, way, budget * k, "ice", "stab", -0.21)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"wsz", 0.54)
	eats(h, float(cfg.pit_m))
	var d := way.slide(UP).normalized()
	var speed := float(cfg.recoil_mps) * clampf(sqrt(spec.power), 0.78, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if d.is_zero_approx() else d, speed, Art.rime(), "ice")
	note("stab", part)
	shards(h.point)
	if spec.form in ["bolt", "beam", "imbue"]:
		_breathe(at, radius)


func on_ground(at: Vector3, _k: float) -> void:
	shards(at)
	_breathe(at, radius)


func shards(at: Vector3) -> void:
	splash(at, UP, 14, 2.91, 0.065, [Art.ICE, Art.GLINT, Art.WHITE], 0.87)
	cue("ice_grow", at)


func _breathe(at: Vector3, r: float) -> void:
	var p := ground(at)
	if not p.is_finite() or not sees(at + UP * 0.11, p + UP * 0.11):
		return
	if not centre.is_finite():
		centre = p
	fog.pour(p, r)
	note("murk", p)


func work(dt: float) -> void:
	if retired:
		return
	super(dt)
	bank.step(self, dt)
	tips = tips.filter(func(q): return age - float(q.born) < float(cfg.glitter_s))
	if coat > 0.0 and not source.in_air():
		var a := feet_point()
		if not _last.is_finite() or a.distance_to(_last) > float(cfg.stride_m):
			_last = a
			_breathe(a, float(cfg.hem_m))
	fog.grow(dt)
	for k: Vector2i in fog.cells.keys():
		var cell: Dictionary = fog.cells[k]
		if not _iced.has(k):
			_iced[k] = true
			ice.cells[k] = cell.duplicate()
		if float(cell.t) > float(cfg.fog_s):
			fog.cells.erase(k)


func hides_floor(at: Vector3, observer: Fighter = null) -> bool:
	if retired or not at.is_finite():
		return false
	var k := Trail.key_of(at)
	if not fog.cells.has(k):
		return false
	var base := float(fog.cells[k].y)
	if at.y < base - Trail.CELL or at.y > base + height:
		return false
	if is_instance_valid(observer) and (observer.in_air() or observer.ground_level > base + height):
		return false
	return true


func obscures(_eye: Vector3, point: Vector3) -> bool:
	# BotEyes passes the actual eye. Ground soldiers cannot see a
	# submerged object, while the same ray above the bank stays clear.
	var observer: Fighter = null
	var gap := INF
	for w: Wizard in court.wizards:
		if not is_instance_valid(w) or not is_instance_valid(w.f.head):
			continue
		var d := _eye.distance_squared_to(w.f.head.global_position)
		if d < gap:
			gap = d
			observer = w.f
	return hides_floor(point, observer)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			splash(p.pos, UP, 7, 1.4, 0.057, [Art.WHITE, Art.ICE])
			note("melted_flight")
	if ice.melt(at, r):
		note("bare_stone", at)
	bank.melt(self, at, r)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "light":
		return
	for k: Vector2i in fog.around(at, r):
		fog.cells.erase(k)
		note("cleared", k)


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter) -> void:
	for k: Vector2i in fog.cells.keys():
		var p := fog.place(k)
		var near_ := Geometry3D.get_closest_point_to_segment(p + UP * height * 0.5, a, b)
		var axis := p + UP * clampf(near_.y - p.y, 0.0, height)
		if axis.distance_to(near_) <= width + Trail.CELL:
			fog.cells.erase(k)
			note("cleared", k)


func hazard(at: Vector3) -> Vector3:
	return ice.near(at, 0.42)


func retire() -> void:
	super()
	tips.clear()
	bank.clear()
	fog.cells.clear()
	fog.pours.clear()


func paint(out: Array) -> void:
	Art.paint(self, out)
