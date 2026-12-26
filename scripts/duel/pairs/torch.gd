extends "res://scripts/duel/pairs/pair_forms.gd"
## Telekinesis then Fire. The hand prises a piece off the nearest dry prop.
## On landing it is still a torch. Whoever next throws it inherits its
## remaining fuel, including a rival. The same spell on bare stone has
## only a small ember to throw, and nothing to leave behind.
const Art := preload("res://scripts/duel/pairs/torch_art.gd")
var shots := []
var fallen := []
var rack := []
var burns := {}
var _taken := []
var _sweep := {}
var _mantle := {}
var _hidden := {}
var _next := 0.0


func release_look() -> Dictionary:
	return {"chunks": Art.WOOD, "sparks": Art.FIRE, "shape": "block", "light": Art.FIRE[2], "n": 14}


func busy() -> bool:
	return not shots.is_empty() or not fallen.is_empty() or not rack.is_empty() or not burns.is_empty()


func _fuel(kind: String, pid: int) -> Dictionary:
	match kind:
		"wood": return {"kind": kind, "pid": pid, "k": 1.0, "left": float(cfg.life_s)}
		"paper": return {"kind": kind, "pid": pid, "k": float(cfg.paper_k), "left": float(cfg.paper_s)}
		"cloth", "straw": return {"kind": kind, "pid": pid, "k": float(cfg.straw_k), "left": float(cfg.straw_s)}
	return {"kind": "ember", "pid": -1, "k": float(cfg.ember_k), "left": 0.0}


## Pick up a visible brand before splintering more furniture. Removing it
## from the previous cast is the transfer, even for simultaneous hands.
func _pick_up() -> Dictionary:
	var best := float(cfg.pluck_m)
	var stick := {}
	var previous: Node
	for c: Variant in home.casts:
		if not is_instance_valid(c) or c == self or c.retired or c.is_queued_for_deletion() or c.get_script() != get_script():
			continue
		for s: Dictionary in c.fallen:
			var d := ev.tip.distance_to(s.at)
			if d < best and float(s.left) > 0.0 and sees(ev.tip, s.at):
				best = d
				stick = s
				previous = c
	if not stick.is_empty():
		previous.fallen.erase(stick)
		previous.note("taken", stick.pid)
		note("reclaimed", stick.pid)
		cue("hand_close", stick.at)
		splash(stick.at, UP, 8, 1.6, 0.055, Art.FIRE, 1.0)
	return stick


func _pluck(reuse := false) -> Dictionary:
	if reuse:
		var burning := _pick_up()
		if not burning.is_empty():
			return burning
	var best := float(cfg.pluck_m)
	var prop: Breakable
	var at := ev.tip
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b in _taken or Growth.fuel_of(b) == null or not b.is_inside_tree() or b.get_world_3d() != get_world_3d():
			continue
		var centre := Growth.box_of(b).get_center()
		if ev.tip.distance_to(centre) > best:
			continue
		if is_instance_valid(Matter.current) and float(Matter.current.prop_state(b).wet) >= Tuning.f("matter.douse_wet"):
			continue
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ev.tip, centre, MASK))
		if not hit.is_empty() and Growth.fuel_of(hit.collider) != b:
			continue
		best = ev.tip.distance_to(centre)
		at = hit.get("position", centre)
		prop = b
	if prop == null:
		note("ember")
		return _fuel("ember", -1)
	_taken.append(prop)
	var stick := _fuel(prop.kind, prop.pid)
	var way := at.direction_to(ev.tip)
	prop.struck(at, float(cfg.chip_J), way)
	splash(at, way, 10, 2.4, 0.075, Art.WOOD)
	cue("wood_groan", at)
	note("plucked", stick.pid)
	return stick


func bolt() -> void:
	_hurl(_pluck(true), ev.tip, ev.aim_dir)


func burst() -> void:
	for i in range(-1, 2):
		_hurl(_pluck(true), ev.tip, ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.fan_deg))), 3)


func nova() -> void:
	var from := source.torso.global_position
	var seen := near(from, float(cfg.nova_m))
	seen.sort_custom(func(a, b): return a[1] < b[1])
	for entry: Array in seen.slice(0, 3):
		var way := from.direction_to(entry[2].global_position)
		_hurl(_pluck(true), from + way * 0.36, way, 3)


func beam() -> void:
	super()
	lasting = true
	_sweep = _pluck()
	_sweep.at = ev.tip
	_sweep.way = ev.aim_dir
	cue("hand_out", ev.tip)


func wall() -> void:
	lasting = true
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		_plant(foot)


func raise() -> void:
	lasting = true
	var foot := spot_ahead()
	if foot.is_finite():
		_plant(foot)


func _plant(foot: Vector3) -> void:
	if home.soaked(foot):
		return
	var stick := _pluck()
	stick.at = foot + UP * 0.95
	stick.r = float(cfg.post_m) if spec.form == "raise" else float(cfg.wall_m)
	rack.append(stick)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite() and not home.soaked(foot):
		set_trap(foot, spec.radius_m)
		_hidden = _pluck()


func imbue() -> void:
	lasting = true
	_mantle = _pluck()
	set_coat(func(h: HitEvent, _part: VoxelPart) -> void:
		if not is_instance_valid(source) or not is_instance_valid(source.torso):
			return
		var from := _shoulder()
		for entry: Array in near(from, float(cfg.coat_m)):
			var f: Fighter = entry[0]
			if f.slot != h.caster_id and not f is Creature:
				continue
			coat = 0.0
			note("burst_coat")
			_hurl(_mantle, from, from.direction_to(entry[2].global_position))
			break)


func _shoulder() -> Vector3:
	return source.torso.global_position + UP * 0.52 + flat_aim().cross(UP) * 0.48


## One throw budget even when three pieces manage to hit the same foe.
## The solid piece handles the blunt blow and Ward. The fire is separate.
func _hurl(s: Dictionary, from: Vector3, way: Vector3, count := 1) -> void:
	lasting = true
	var j := budget * float(cfg.throw_k) * float(s.k) / float(count)
	var p := throw_body("telekinesis", j, _contact, Art.flying.bind(s.kind), from, way)
	if p != null:
		shots.append({"piece": p, "stick": s})
		if shots.size() == 1:
			cue("hand_out", from)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	for shot: Dictionary in shots:
		if shot.piece != p:
			continue
		shots.erase(shot)
		p.state = SolidPieces.GONE
		if p.ward_hit:
			note("ward")
			return
		var s: Dictionary = shot.stick
		var f: Fighter = hit.get("fighter")
		var at: Vector3 = hit.at
		if is_instance_valid(f):
			_scorch(s, f, hit.part, at, hit.dir)
		else:
			_light(hit.get("collider"), at)
		var n: Vector3 = hit.get("normal", UP)
		splash(at, n, 12, 2.25, 0.065, Art.FIRE, 1.5)
		cue("log_land" if s.kind != "ember" else "fuse_spit", at)
		_drop(s, at + n * 0.09)
		return


func _light(col: Object, at: Vector3) -> void:
	var prop := Growth.fuel_of(col)
	if prop != null and is_instance_valid(Matter.current):
		Matter.current.contact_prop(prop, at, "fire", null, float(cfg.prop_heat))
	home.touch("fire", "burn", at, 0.0, Vector3.INF, self)


func _drop(s: Dictionary, at: Vector3) -> void:
	if retired or float(s.left) <= 0.0:
		return
	var foot := ground(at, maxf(5.0, home.room.drop_m()))
	if not foot.is_finite() or home.soaked(foot):
		return
	s.at = foot + UP * 0.09
	fallen.append(s)
	home.scar.mark(foot, 0.22, "char")
	note("landed", s.at)


func _scorch(s: Dictionary, f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3) -> void:
	if not is_instance_valid(f) or not is_instance_valid(part) or not home.can_hit(f) or struck.has(f.get_instance_id()):
		return
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f, way, at, "telekinesis"):
		return
	var k := float(s.k)
	var j := budget * k * (1.0 - float(cfg.throw_k))
	var wet := is_instance_valid(Matter.current) and float(Matter.current.read(part).wet) >= Tuning.f("matter.douse_wet")
	var h := blow(f, part, at, way, j, "fire", "burn", 0.0 if wet else float(cfg.heat) * k)
	if h == null:
		return
	eats(h, float(cfg.char_m) * sqrt(k))
	var shove := way.slide(UP).normalized()
	var look := {"climb_s": 0.22, "burn_s": float(cfg.burn_s) * k, "linger_s": 1.0, "top": k}
	var fx := pay_off(f, flat_aim() if shove.is_zero_approx() else shove, float(cfg.recoil_mps) * sqrt(k), look, "fire")
	if wet:
		if fx != null:
			fx.douse()
		cue("steam_hiss", at)
		return
	burns[f.get_instance_id()] = {"part": part, "fx": fx}
	cue("wildfire_catch", at)
	note("lit", f)


func _swing(dt: float) -> void:
	var ray := stream(dt)
	if ray.is_empty():
		_drop(_sweep, _sweep.at)
		_sweep = {}
		return
	_sweep.at = ray.to - ray.dir * 0.12
	_sweep.way = ray.dir
	if age < _next or ray.hit.is_empty():
		return
	var part := ray.hit.get("collider") as VoxelPart
	if part != null:
		_scorch(_sweep, part.fighter, part, ray.to, ray.dir)
	else:
		_light(ray.hit.get("collider"), ray.to)


func _brush(s: Dictionary, floor_: bool) -> void:
	var centre: Vector3 = s.at + (UP * 0.82 if floor_ else Vector3.ZERO)
	var r := float(cfg.floor_m) if floor_ else float(s.r)
	for entry: Array in near(centre, r):
		var f: Fighter = entry[0]
		var part: VoxelPart = leg(f) if floor_ else entry[2]
		if not is_instance_valid(part) or (floor_ and f.in_air()) or struck.has(f.get_instance_id()):
			continue
		_scorch(s, f, part, part.global_position, flat_aim())
		if not floor_ and struck.has(f.get_instance_id()):
			for i in 18:
				var u := i / 18.0
				fling(centre.lerp(part.global_position, u) + UP * 0.26 * sin(PI * u), UP * 1.1, 0.095, Art.FIRE[i % 4], 1.25, 0.4)


func work(dt: float) -> void:
	if retired:
		coat = 0.0
		_sweep = {}
		held = -1.0
	for id in burns.keys():
		var b: Dictionary = burns[id]
		if not is_instance_valid(b.fx) or not b.fx.alight() or not is_instance_valid(b.part):
			burns.erase(id)
	for shot: Dictionary in shots.duplicate():
		var p: SolidPieces.Piece = shot.piece
		if not p.in_flight() or p.ward_hit:
			shots.erase(shot)
			if p.ward_hit:
				note("ward")
			continue
		if shot.stick.kind != "ember":
			shot.stick.left -= dt
			if float(shot.stick.left) <= 0.0:
				p.state = SolidPieces.GONE
				shots.erase(shot)
	if not _sweep.is_empty():
		_swing(dt)
	if not trap.is_empty():
		var f := sprung()
		if f != null:
			var part := leg(f)
			if part != null and sees(trap.at + UP * 0.15, part.global_position):
				_scorch(_hidden, f, part, part.global_position, flat_aim())
				_drop(_hidden, trap.at)
				trap = {}
	if retired or age > spec.duration_s:
		rack.clear()
	if retired:
		fallen.clear()
	for s: Dictionary in fallen.duplicate():
		s.left -= dt
		if float(s.left) <= 0.0:
			fallen.erase(s)
	if age < _next:
		return
	_next = age + float(cfg.check_s)
	for s: Dictionary in fallen.duplicate():
		if home.soaked(s.at):
			fallen.erase(s)
		else:
			_brush(s, true)
	if age >= float(cfg.arm_s):
		for s: Dictionary in rack:
			_brush(s, false)


func hazard(at: Vector3) -> Vector3:
	for s: Dictionary in fallen:
		if near_flat(s.at, at, float(cfg.floor_m)):
			return s.at
	for s: Dictionary in rack:
		if near_flat(s.at, at, float(s.r)):
			return s.at
	return Vector3.INF


## Arcane breaks a moving hand, dropping the still-hot stick under it.
## Water extinguishes the actual fuel and the burn on the touched limb.
func arcane(at: Vector3, r: float) -> void:
	_break_grip(at, r, false)


func water(at: Vector3, r: float) -> void:
	_break_grip(at, r, true)
	for s: Dictionary in fallen.duplicate():
		if at.distance_to(s.at) <= r:
			fallen.erase(s)
			note("quenched")
	for id in burns.keys():
		var b: Dictionary = burns[id]
		if is_instance_valid(b.part) and b.part.global_position.distance_to(at) <= r:
			Matter.douse_part(b.part)
			if is_instance_valid(b.fx):
				b.fx.douse()
			burns.erase(id)
			note("quenched")


func _break_grip(at: Vector3, r: float, wet: bool) -> void:
	for shot: Dictionary in shots.duplicate():
		var p: SolidPieces.Piece = shot.piece
		if p.in_flight() and p.pos.distance_to(at) <= r:
			p.state = SolidPieces.GONE
			shots.erase(shot)
			_release(shot.stick, p.pos, wet)
	if not _sweep.is_empty() and at.distance_to(_sweep.at) <= r:
		_release(_sweep, _sweep.at, wet)
		_sweep = {}
		held = -1.0
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		_release(_hidden, trap.at, wet)
		trap = {}
	if coat > 0.0 and is_instance_valid(source) and is_instance_valid(source.torso) and at.distance_to(_shoulder()) <= r:
		_release(_mantle, _shoulder(), wet)
		coat = 0.0
	for s: Dictionary in rack.duplicate():
		if at.distance_to(s.at) <= r + 0.18:
			_release(s, s.at, wet)
			rack.erase(s)


func _release(s: Dictionary, at: Vector3, wet: bool) -> void:
	if not wet:
		_drop(s, at)
	note("quenched" if wet else "dispelled")
	cue("steam_hiss" if wet else "hand_open", at)


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
