extends "res://scripts/duel/pairs/pair_forms.gd"
## Lightning then Earth. The first conductor takes the whole arc. The
## stone underneath it fuses into a crown, never a second chain link.
const Route := preload("res://scripts/duel/pairs/arc_path.gd")
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")
const Art := preload("res://scripts/duel/pairs/fulgurite_art.gd")
var crowns := []
var arcs := []
var _next := 0.0
var _beam_at := 0.0
var _beam_end := Vector3.INF
var _entered := {}
var _heels := {}  # stride and falling speed, shared across all overlapping crowns
var _tried := {}
var _pushed := {}
var _reply := {}


func start() -> void:
	lasting = spec.form != "imbue"
	if lasting:
		GroundArc.new().bind(self)
	super()


func busy() -> bool:
	return not crowns.is_empty() or not arcs.is_empty() or not _reply.is_empty()


func release_look() -> Dictionary:
	return {"chunks": Art.GLASS, "sparks": [Art.FOAM, Art.GOLD], "light": Art.FOAM, "n": 16}


func _flash(a: Vector3, b: Vector3) -> void:
	if arcs.size() < 9:
		arcs.append({"a": a, "b": b, "born": age})


func _enemy(f: Fighter) -> bool:
	return is_instance_valid(f) and f != source and home.can_hit(f) and (f is Creature or not friend(f)) and not DuelDodge.passing(f)


func _kick(f: Fighter, d: Vector3, school: String) -> void:
	var id := f.get_instance_id()
	if _pushed.has(id):
		return
	_pushed[id] = true
	var way := d.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	var speed := float(cfg.recoil_mps) * clampf(sqrt(spec.power), 0.64, 1.0)
	pay_off(f, (way + UP * 0.18).normalized(), speed / maxf(0.2, Tuning.f("knockback.gain_hit")), Art.print_of(), school)


func _burn(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3) -> bool:
	if not _enemy(f) or not is_instance_valid(part) or part.severed or part.missing:
		return false
	var id := f.get_instance_id()
	if _entered.has(id):
		return true
	var h := blow(f, part, at, way, budget * float(cfg.entry_k), "lightning", "burn", float(cfg.heat))
	if h == null:
		return false
	_entered[id] = true
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.entry_m) * minf(1.0, sqrt(spec.power)))
	_kick(f, way, "lightning")
	note("entry", h.point)
	return true


## Re-read the support on landing as well as when fusing. A crate or a
## wooden walkway above the stone is safe, even within a crown's radius.
func _floor_at(seed: Vector3) -> Vector3:
	if not seed.is_finite():
		return Vector3.INF
	var down := maxf(float(home.room.drop_m()), 3.0)
	var q := PhysicsRayQueryParameters3D.create(seed + UP * 0.18, seed - UP * down, MASK)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or (h.normal as Vector3).y < 0.73:
		return Vector3.INF
	var prop := SolidPieces.breakable_of(h.collider)
	var kind := str(h.collider.get_meta(&"material", h.collider.get_meta(&"kind", "")))
	if prop != null and (prop.broken or prop.kind in ["wood", "straw", "glass", "ice"]):
		return Vector3.INF
	if kind in ["wood", "timber", "paper", "straw", "glass", "ice"]:
		return Vector3.INF
	return h.position


func _grow(spot: Vector3, r: float, height: float) -> bool:
	if retired or not spot.is_finite() or crowns.size() >= int(cfg.cap):
		return false
	var at := _floor_at(spot)
	if not at.is_finite() or absf(at.y - spot.y) > 0.29 or not sees(at + UP * 0.085, at + UP * height):
		return false
	for e: Dictionary in crowns:
		if e.foot.distance_to(at) < minf(0.7, r * 0.69):
			return false
	var wide := float(cfg.ground_m) if spec.form == "raise" else 0.0
	var ribs := []
	var n := clampi(ceili(r * 7.6), 6, 15)
	for i in n:
		var d := Vector3.RIGHT.rotated(UP, TAU * i / n + crowns.size() * 1.37)
		var root := _floor_at(at + d * r * (0.76 + 0.17 * sin(8.358 * i)))
		if root.is_finite() and absf(root.y - at.y) < 0.26 and sees(at + UP * 0.102, root + UP * 0.102):
			ribs.append(root)
	if ribs.is_empty():
		return false
	crowns.append({"foot": at, "at": at + UP * height, "r": wide, "size": r, "h": height,
		"ribs": ribs, "body_m": 0.32, "born": age, "until": age + float(cfg.duration_s)})
	if not told.has("fused"):
		cue("ice_grow", at)
	note("fused", crowns.size())
	return true


func _shoot(origin: Vector3, dir: Vector3, r: float) -> void:
	var path := Route.shoot(self, origin, dir, float(cfg.beam_m if spec.form == "beam" else cfg.reach_m), false)
	if path.is_empty():
		return
	var hit: Dictionary = path.front()
	_flash(origin, hit.at)
	note("segments", path.size())
	var root := Vector3.INF
	if hit.f != null:
		var f: Fighter = hit.f
		if not _burn(f, hit.part, hit.at, origin.direction_to(hit.at)):
			return
		root = _floor_at(hit.at if f is Creature else f.torso.global_position)
	elif hit.kind in ["ground", "pool"]:
		root = _floor_at(hit.at)
	if not root.is_finite() or not sees(hit.at + (hit.normal as Vector3) * 0.065, root + UP * 0.11):
		_beam_end = Vector3.INF
		return
	_flash(hit.at, root + UP * 0.13)
	if spec.form == "beam":
		# Only join close samples across supported floor, never a jump
		# between two targets on opposite sides of a solid wall.
		if _beam_end.is_finite() and _beam_end.distance_to(root) < r * 3.7 and sees(_beam_end + UP * 0.12, root + UP * 0.12):
			_grow(_beam_end.lerp(root, 0.5), r, 0.43)
		_beam_end = root
	_grow(root, r, 0.51)


func bolt() -> void:
	_shoot(ev.tip, ev.aim_dir, float(cfg.radius_m))
	cue("prism_ray", ev.tip)


func burst() -> void:
	var mid := feet_point() + flat_aim() * 2.73
	var side := flat_aim().cross(UP)
	for k: int in [0, -1, 1]:
		var target: Vector3 = mid + side * (1.65 * k) - UP * 0.075
		_shoot(ev.tip, ev.tip.direction_to(target), 1.17)
	cue("prism_split", ev.tip)


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite() or not sees(ev.tip, mid + UP * 0.12):
		return
	_flash(ev.tip, mid + UP * 0.12)
	for p: Vector3 in row(7, minf(3.7, spec.radius_m)):
		if sees(mid + UP * 0.12, p + UP * 0.12):
			_grow(p, float(cfg.barb_m), 1.41 if crowns.size() % 2 == 0 else 1.05)


func nova() -> void:
	for p: Vector3 in ring(10, 2.56):
		if _grow(p, 1.21, 0.74):
			_flash(feet_point() + UP * 0.32, p + UP * 0.08)


func raise() -> void:
	var p := spot_ahead()
	if p.is_finite() and sees(ev.tip, p + UP * 0.26) and _grow(p, float(cfg.raise_m), float(cfg.spire_m)):
		_flash(ev.tip, p + UP * float(cfg.spire_m))


func rune() -> void:
	var at := _floor_at(spot_ahead())
	if at.is_finite() and sees(ev.tip, at + UP * 0.115):
		set_trap(at, minf(spec.radius_m, float(cfg.rune_m)))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed)
	cue("snow_glint", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	_reply = {"slot": h.caster_id}
	note("shed", p)


func _retaliate() -> void:
	# HitQueue.drain may still be emitting landed when the coat breaks.
	# Only spend the reprisal on a later physics tick, against the actual
	# grasping body. Distant missiles do not cut the shooter's legs.
	var id := int(_reply.slot)
	_reply.clear()
	if not home.can_hit(source):
		return
	var origin := feet_point() + UP * 0.19
	splash(origin, UP, 14, 2.31, 0.051, Art.GLASS)
	cue("ice_crack", origin)
	for f: Fighter in others():
		if f.slot == id and _enemy(f) and flat_gap(f, origin) < float(cfg.coat_m):
			var shin := leg(f)
			if is_instance_valid(shin) and sees(origin, shin.global_position):
				_cut(f, shin, origin, 0.78, false)
				return

func _cut(f: Fighter, p: VoxelPart, origin: Vector3, strength: float, fall: bool) -> void:
	var at := skin_at(f, origin) if f is Creature else p.global_position
	var away := (at - origin).slide(UP).normalized()
	if away.is_zero_approx():
		away = flat_aim()
	var way := (UP + away * 0.38).normalized()
	var k := float(cfg.cut_k) * strength * Tuning.f("combo.payload_share")
	var h := blow(f, p, at, way, budget * k, "earth", "stab")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.prick_m) * sqrt(strength) * minf(1.0, sqrt(spec.power)))
	var id := f.get_instance_id()
	if not _tried.has(id):
		_tried[id] = true
		var span := float(cfg.slow_s) * float(home.room.dazes(f))
		if not Knockback.guarded(f) and span > 0.0 and RuneTrap.claim_control(f, span):
			f.slow(span, float(cfg.slow_k))
			note("slowed", f)
	_kick(f, away, "earth")
	splash(h.point, UP, 7, 1.26, 0.04, Art.GLASS)
	cue("snow_glint", h.point)
	note("cuts", int(told.get("cuts", 0)) + 1)
	if fall:
		note("landed", p)


## A body's progress across the glass, not the number of patches touching
## it. A small wobble or pure turn is not a new stride. An actual landing
## samples the lowest limb, even when it is a shoulder rather than a boot.
func _step_on(f: Fighter) -> void:
	if not _enemy(f) or left_for(f) <= 0.05:
		return
	var id := f.get_instance_id()
	var pos := f.torso.global_position
	var v := f.torso.linear_velocity
	var heel: Dictionary = _heels.get(id, {"mark": Vector3.INF, "down": 0.0, "next": 0.0, "fallen": false})
	_heels[id] = heel
	if f.in_air():
		heel.down = maxf(float(heel.down), -v.y)
		return
	var fall := float(heel.down) > float(cfg.fall_mps) or (f.state != "stand" and not bool(heel.fallen))
	var speed := maxf(float(heel.down), v.slide(UP).length())
	heel.down = 0.0
	heel.fallen = f.state != "stand"
	if age < float(heel.next) or (not fall and (heel.mark as Vector3).is_finite() and (pos - (heel.mark as Vector3)).slide(UP).length() < float(cfg.stride_m)):
		return
	var best := {}
	var gap := INF
	for e: Dictionary in crowns:
		var m := flat_gap(f, e.foot)
		if m <= float(e.size) and m < gap:
			var floor_hit := _floor_at(skin_at(f, e.foot))
			if floor_hit.is_finite() and absf(floor_hit.y - e.foot.y) < 0.29 and sees(e.foot + UP * 0.14, floor_hit + UP * 0.14):
				gap = m
				best = e
	if best.is_empty():
		return
	var from: Vector3 = best.foot + UP * 0.16
	var p := brushes(f, from, float(best.size) + 0.84) if f is Creature else (Growth.lowest(f) if fall else leg(f))
	if not is_instance_valid(p) or not sees(from, p.global_position) or absf(skin_at(f, from).y - from.y) > 2.02:
		return
	heel.mark = pos
	heel.next = age + float(cfg.step_s)
	var k := lerpf(0.44, 1.0, clampf(speed / float(cfg.sprint_mps), 0.0, 1.0))
	_cut(f, p, from, maxf(0.93, k) if fall else k, fall)


func work(dt: float) -> void:
	if retired:
		return
	arcs = arcs.filter(func(s): return age - float(s.born) < float(cfg.flash_s))
	crowns = crowns.filter(func(e): return age < float(e.until))
	if not _reply.is_empty():
		_retaliate()
	var ray := stream(dt)
	if not ray.is_empty() and age >= _beam_at:
		_beam_at = age + float(cfg.beam_s)
		_shoot(ray.from, ray.dir, 0.82)
	if age < _next:
		return
	_next = age + float(cfg.sample_s)
	var stepper := sprung()
	if stepper != null and _enemy(stepper):
		var at: Vector3 = trap.at
		var where := _floor_at(skin_at(stepper, at))
		if where.is_finite() and absf(where.y - at.y) < 0.28 and sees(at + UP * 0.16, where + UP * 0.16):
			trap.clear()
			if _grow(where, float(cfg.radius_m), 0.71):
				_flash(at + UP * 0.12, where + UP * 0.55)
	if not crowns.is_empty():
		for f: Fighter in others():
			_step_on(f)


func electrodes() -> Array:
	return [] if retired else crowns


func ground_link(e: Dictionary, from: Vector3, at: Vector3) -> void:
	if retired or float(e.r) <= 0.0:
		return
	_flash(from, at)
	_flash(at, e.at)
	_flash(e.at, e.foot)
	note("sunk", at)


func strikes_stone(p: SolidPieces.Piece) -> bool:
	return p.school == "sound" or (p.kind == "blunt" and p.school != "air" and p.mass_kg * p.vel.length() >= float(cfg.shatter_J))


func struck_stone(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not crowns.has(cut.e):
		return false
	_break(cut.e)
	p.pos = cut.at
	p.state = SolidPieces.GONE
	return true


func _break(e: Dictionary) -> void:
	crowns.erase(e)
	for root: Vector3 in e.ribs:
		splash(root + UP * 0.11, (root - e.foot + UP).normalized(), 2, 3.42, 0.057, Art.GLASS)
	cue("ice_crack", e.foot)
	note("shattered", e.foot)


func shatter(at: Vector3, r: float) -> void:
	if retired:
		return
	var nearest := {}
	var dist := INF
	for e: Dictionary in crowns:
		var close := Geometry3D.get_closest_point_to_segment(at, e.foot + UP * 0.08, e.at)
		if close.distance_to(at) < r + 0.32 and close.distance_to(at) < dist and sees(at, close):
			nearest = e
			dist = close.distance_to(at)
		for root: Vector3 in e.ribs:
			var p := root + UP * 0.16
			if p.distance_to(at) < r + 0.23 and p.distance_to(at) < dist and sees(at, p):
				nearest = e
				dist = p.distance_to(at)
	if not nearest.is_empty():
		_break(nearest)


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school == "sound" or (school in ["earth", "metal", "telekinesis"] and energy >= float(cfg.shatter_J)):
		shatter(at, r)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for e: Dictionary in crowns:
		if near_flat(e.foot, at, float(e.size)) and sees(e.foot + UP * 0.14, at + UP * 0.14):
			return e.foot
	return Vector3.INF


func retire() -> void:
	super()
	held = -1.0
	coat = 0.0
	_reply.clear()
	trap.clear()
	arcs.clear()
	crowns.clear()


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not arcs.is_empty():
		return [{"at": arcs.back().b, "c": Art.FOAM, "r": 2.4, "e": 1.3}]
	if not crowns.is_empty() and spec.form == "raise":
		return [{"at": crowns.front().at, "c": Art.MINT, "r": 2.8, "e": 0.9}]
	return []
