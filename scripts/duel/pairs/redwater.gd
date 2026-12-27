extends "res://scripts/duel/pairs/pair_forms.gd"
## Blood then Water. The grammar already prices the Blood body and gives it
## its extra power. Only the dart cuts. Everything it leaves underfoot is
## wet tracking dye, with neither a bleed multiplier nor a second wound.
const Art := preload("res://scripts/duel/pairs/redwater_art.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Pool := preload("res://scripts/duel/pairs/redwater_pool.gd")
const Prints := preload("res://scripts/duel/pairs/redwater_prints.gd")
var pool: Pool
var curtain: Array = []
var spring := Vector3.INF
var sprays: Array = []
var jet := {}
var _next := 0.0


func start() -> void:
	lasting = true
	pool = Pool.new(self, float(cfg.spread_mps))
	if DisplayServer.get_name() != "headless":
		add_child(Prints.new())
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.MIX, "sparks": [Art.FOAM, Art.WATER], "light": Art.FLECK, "n": 13}


func busy() -> bool:
	return not pool.empty() or not sprays.is_empty() or spring.is_finite() or not curtain.is_empty()


func bolt() -> void:
	var p := throw_body("blood", budget * float(cfg.hit_k), _meet, Art.dart, ev.tip, ev.aim_dir, by_size("speed_mps"))
	if p != null:
		p.hits = p.bounces + 1  # one wound, paid below
		p.kind = "cut"
		p.can_sever = false
	cue("rain_blown", ev.tip)


func _meet(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	var seed := at + (hit.get("normal", -hit.dir) as Vector3) * 0.09
	var f: Fighter = hit.get("fighter")
	if f != null:
		if not _touch(f, hit.part, at, hit.dir, true):
			return
		seed = f.torso.global_position if not f is Creature else at
	else:
		var b := SolidPieces.breakable_of(hit.get("collider"))
		if is_instance_valid(b) and is_instance_valid(Matter.current):
			Matter.current.contact_prop(b, at, "water")
	var foot := ground(seed)
	if foot.is_finite() and sees(seed, foot + UP * 0.035):
		pool.splash(foot, by_size("pool_m"))
	_fan(at, by_size("pool_m"))
	splash(at, -hit.dir + UP, 17, 3.15, 0.073, Art.MIX, 0.2, 1.0)


func burst() -> void:
	var half := deg_to_rad(float(cfg.burst_half_deg))
	var at := feet_point()
	var r := float(cfg.burst_m)
	for i in range(-4, 5):
		var edge := at + flat_aim().rotated(UP, half * i / 4.0) * r
		pool.draw_segment(at + UP * 0.22, edge + UP * 0.22)
	_fan(at, r, half)
	_sweep(at + UP * 0.65, r, half)


func nova() -> void:
	var at := feet_point()
	for p: Vector3 in ring(int(cfg.ring_n), maxf(1.2, spec.radius_m - 0.36)):
		if sees(at + UP * 0.15, p + UP * 0.15):
			pool.splash(p, float(cfg.ring_m))
	_fan(at, spec.radius_m)
	_sweep(at + UP * 0.76, spec.radius_m)


func wall() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		return
	for p: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		if sees(at + UP * 0.12, p + UP * 0.12):
			curtain.append({"at": p, "id": curtain.size()})
			pool.splash(p, float(cfg.curtain_m))
	cue("rain_fall", at)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


## Five jets arc out from the ground and leave a single pool.
func raise() -> void:
	spring = spot_ahead()
	if spring.is_finite():
		cue("bubble_out", spring)


func imbue() -> void:
	set_coat(_shed)
	_wash()
	cue("rain_fall", feet_point())


func _wash() -> void:
	for p: VoxelPart in source.parts:
		if not _live(p):
			continue
		Matter.douse_part(p)
		_wet(source, p)
	if not told.has("washed"):
		Contacts.wet(self, source, source.torso.global_position)
		note("washed", source)


## The coat pays once, by extinguishing the wearer, and falls off as
## water. Nothing here queues a new hit inside the landed signal.
func _shed(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or not _live(p):
		return
	coat = 0.0
	_wash()
	note("shed", p)
	splash(p.global_position, -h.velocity.normalized(), 10, 2.6, 0.062, Art.MIX, 0.25, 1.0)
	pool.splash(feet_point(), by_size("pool_m"))


func _fan(at: Vector3, r: float, half := PI) -> void:
	sprays.append({"at": at, "r": r, "axis": flat_aim(), "born": age, "half": half})
	cue("mud_splat", at)


func _sweep(at: Vector3, r: float, half := PI) -> void:
	for q: Array in near(at, r):
		var f: Fighter = q[0]
		var pos := skin_at(f, at)
		var way := (pos - at).slide(UP)
		if half < PI and way.angle_to(flat_aim()) > half:
			continue
		_touch(f, q[2], pos, way + UP * 0.18)


static func _live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing


func _wet(f: Fighter, p: VoxelPart) -> void:
	if not _live(p):
		return
	var water := float(cfg.soak)
	if is_instance_valid(Matter.current):
		var need := water - float(Matter.current.read(p).wet)
		if need > 0.0:
			Matter.current.wet_part(p, need)
	ClothLayer.soak(f, p, p.global_position, water)


func wet_boots(f: Fighter) -> void:
	if f is Creature:
		_wet(f, Growth.lowest(f))
	else:
		for shin: VoxelPart in RuneTrap.shins_of(f):
			_wet(f, shin)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, dart := false) -> bool:
	if not home.can_hit(f) or f == source or not _live(p) or DuelDodge.passing(f):
		return false
	if struck.has(f.get_instance_id()):
		return true
	var dir := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f, dir, at, "blood"):
		return false
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k), "blood" if dart else "water", "cut" if dart else "blunt")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	if dart:
		h.set_meta(&"depth_k", by_size("depth"))
		note("pierced", p)
	else:
		eats(h, float(cfg.groove_m) * clampf(sqrt(spec.power), 0.65, 1.0))
	_wet(f, p)
	wet_boots(f)
	Contacts.wet(self, f, h.point)
	note("soaked", f)
	var flat := dir.slide(UP).normalized()
	var speed := float(cfg.recoil_mps) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), speed, {"wash": "blood", "frame": Engine.get_physics_frames(), "kind": "plaster", "colors": Art.MIX,
		"fill": 0.19, "size": 0.055, "climb_s": 0.09, "burn_s": 0.16, "linger_s": 0.62, "top": 0.86}, "water")
	return true


func _across() -> void:
	if age > spec.duration_s:
		curtain.clear()
		return
	for f: Fighter in others():
		if f.in_air() or struck.has(f.get_instance_id()):
			continue
		for s: Dictionary in curtain:
			if flat_gap(f, s.at) > float(cfg.curtain_m):
				continue
			var a: Vector3 = s.at + UP * 0.4
			var p := brushes(f, a, 1.15) if f is Creature else leg(f)
			if _live(p) and sees(a, p.global_position):
				_touch(f, p, skin_at(f, a) if f is Creature else p.global_position, flat_aim())
				break


func work(dt: float) -> void:
	if retired:
		return
	if ev.open_cut > 0.0:
		ev.sync_cut(casting_arm())
	sprays = sprays.filter(func(s): return age - float(s.born) < 0.43)
	jet = stream(dt)
	if not jet.is_empty() and age >= _next:
		_next = age + float(cfg.beam_s)
		var f: Fighter = jet.hit.get("fighter")
		if f == null or _touch(f, jet.hit.part, jet.to, jet.dir):
			pool.draw_segment(jet.from, jet.to - jet.dir * 0.09)
	if coat > 0.0 and age >= _next:
		_next = age + float(cfg.coat_s)
		_wash()
	if not curtain.is_empty():
		_across()
	var stepper := sprung()
	if stepper != null:
		var at: Vector3 = trap.at
		trap.clear()
		var p := leg(stepper)
		if _live(p) and sees(at + UP * 0.08, p.global_position):
			var point := skin_at(stepper, at) if stepper is Creature else p.global_position
			if _touch(stepper, p, point, flat_aim() + UP * 0.25):
				pool.splash(at, by_size("pool_m"))
				_fan(at, by_size("pool_m"))
	if spring.is_finite():
		if age >= float(cfg.pipe_s) and not told.has("spout"):
			note("spout", spring)
			var r := float(cfg.pipe_m)
			pool.splash(spring, r)
			_fan(spring, r)
			_sweep(spring + UP * 0.63, r)
		if age >= float(cfg.pipe_s) + 0.75:
			spring = Vector3.INF
	pool.advance(dt)


func wet_at(at: Vector3) -> bool:
	return not retired and pool != null and pool.has(at)


func conduct(at: Vector3, r: float, seat: int) -> void:
	if not retired:
		pool.charge(at, r, seat)


func cold(at: Vector3, r: float) -> void:
	pool.freeze(at, r)


func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	pool.dry(at, r)
	for s: Dictionary in curtain.duplicate():
		var q := Geometry3D.get_closest_point_to_segment(at, s.at, s.at + UP * float(cfg.curtain_h))
		if q.distance_to(at) <= r and sees(at, q):
			curtain.erase(s)


## A Life contact at the casting arm stops only the wound this cast paid.
## It does not heal damage from other sources or erase the payment record.
func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life":
		close_price(at, r, "sealed")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if ice != null:
		var slip := ice.near(at, 0.51)
		if slip.is_finite():
			return slip
	return pool.near(at, 0.36)


func retire() -> void:
	super()
	pool.clear()
	if ice != null:
		ice.let_go()
	coat = 0.0
	held = -1.0
	jet.clear()
	trap.clear()
	curtain.clear()
	sprays.clear()
	spring = Vector3.INF
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Art.paint(self, out)
