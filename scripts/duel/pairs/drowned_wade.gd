extends "res://scripts/duel/pairs/pair_forms.gd"
## Both orders spend the same summon slot and step on the actual floor.
## The ghost and the heavy walker choose their own bodies, attacks and counters.
const Rain := preload("res://scripts/duel/pairs/drizzle_rain.gd")
const Art := preload("res://scripts/duel/pairs/drowned_art.gd")
const PalmSweep := preload("res://scripts/duel/pairs/elemental_hand.gd")
var hand: PalmSweep

class Walker extends Node3D:
	var pair: Node

	func retire() -> void:
		if has_meta(&"raised_by"):
			remove_meta(&"raised_by")
		queue_free()
		if is_instance_valid(pair) and not pair.is_queued_for_deletion():
			pair.evicted(self)


var body: Walker
var born := 0.0
var facing := Vector3.FORWARD
var hp := 0.0
var stride := 0.0
var reach := 0.0
var paused_to := 0.0
var frozen_to := 0.0
var attempts := 0
var renew := {}
var lines := []
var waves := []
var jet := {}
var _cast_now := false
var _shed := {}
var _raised := false
var _scan := 0.0
var _next := 0.0
var _wind := 0.0
var _pursue: Fighter
var _read := {}


func start() -> void:
	lasting = true
	court.solid.contacted.connect(_contacted)
	facing = flat_aim()
	super()


func _shot(look: Callable) -> void:
	var p := throw_body(spec.subject, budget, _land, look, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.g = 0.0
		p.hits = p.bounces + 1
		p.can_sever = false


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null and not _splash(hit.fighter, hit.part, hit.at, hit.dir):
		return
	var place := ground(hit.at + hit.normal * 0.13)
	if place.is_finite() and sees(hit.at + hit.normal * 0.13, place + UP * 0.15):
		at_impact(place, hit.get("fighter"))
	splash(hit.at, hit.normal, 11, 2.06, 0.073, Art.SEA)


func at_impact(_place: Vector3, _victim: Fighter) -> void: pass
func opening() -> void: pass
func crossing(_f: Fighter, _at: Vector3) -> void: pass
func cast_step(_dt: float) -> void: pass
func answers(_f: Fighter, _at: Vector3) -> void: pass
func meet(_f: Fighter, _at: Vector3, _touch: Dictionary) -> void: pass
func hit_by(_school: String, _kind: String, _impulse: float, _at: Vector3) -> void: pass
func planted(_at: Vector3) -> void: pass
func released(_why: String, _at: Vector3) -> void: pass
func stepping(_distance: float) -> void: pass
func active_effect() -> bool: return false
func attached() -> bool: return false
func weight() -> float: return 1.0
func wet_strike() -> bool: return true
func can_swing() -> bool: return attempts < Tuning.i("combo.summon_control_hits")


func _rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite() and sees(ev.tip, foot + UP * 0.24):
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func _coat(h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	_shed = coat_hit(h, p.global_position) if h != null else coat_grab(source.grabbed_by, p.global_position)
	note("shed")


func _curtain() -> void:
	_scan = float(cfg.arm_s)
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		if sees(ev.tip, foot + UP):
			lines.append(foot)


func _eligible(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and home.can_hit(f) and is_instance_valid(f.torso) \
			and not blocked.has(f.get_instance_id()) and not DuelDodge.passing(f) \
			and (f is Creature or (not f.untouchable and not friend(f)))


func _splash(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3) -> bool:
	if not _eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(part) or part.missing or part.severed:
		return false
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return false
	return _slap(f, part, at, way, float(cfg.initial_k), spec.subject)


func _slap(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, share_: float, school: String) -> bool:
	if not _eligible(f) or not is_instance_valid(p) or p.severed or p.missing:
		return false
	var k := clampf(sqrt(spec.power), 0.73, 1.0)
	var h := blow(f, p, at, dir, budget * share_, school)
	if h == null:
		return false
	h.wet = float(cfg.wet) if wet_strike() else 0.0
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.opening_m) * k * minf(1.0, share_ / float(cfg.initial_k)))
	var way := dir.slide(UP).normalized()
	var speed := float(cfg.recoil_mps) * k * minf(1.0, share_ / float(cfg.initial_k))
	pay_off(f, flat_aim() if way.is_zero_approx() else way, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.foam(), "water")
	note("soaked" if wet_strike() else "raked", f)
	return true


func _wash(at: Vector3, radius: float, fan := false, reply := {}) -> Fighter:
	if not at.is_finite():
		return null
	var closest: Fighter
	var gap := INF
	for q: Array in near(at, radius):
		var f: Fighter = q[0]
		if not reply.is_empty() and not coat_from(f, reply):
			continue
		var lip := skin_at(f, at)
		var dir := at.direction_to(lip)
		var limb: VoxelPart = q[2]
		# When the muzzle is already inside the target, normalizing a
		# sub-micron separation can make the fan point backwards. Confirm
		# the overlap against an actual shape and keep its surface point.
		if at.distance_squared_to(lip) < 0.000001:
			var tip := SphereShape3D.new()
			tip.radius = 0.025
			var nearby := preload("res://scripts/spells/spell_surface.gd").overlaps(get_world_3d().direct_space_state,tip,Transform3D(Basis.IDENTITY,at))
			var touch: Dictionary = nearby.get(f.get_instance_id(),{})
			if touch.is_empty():
				continue
			limb = touch.part
			lip = touch.at
			dir = flat_aim()
		elif fan and dir.slide(UP).angle_to(flat_aim()) > deg_to_rad(float(cfg.fan_deg)):
			continue
		if _splash(f, limb, lip, dir) and float(q[1]) < gap:
			closest = f
			gap = float(q[1])
	return closest


func _pool(at: Vector3) -> Dictionary:
	if not at.is_finite() or not is_instance_valid(home.water_floor):
		return {}
	var pool: Dictionary = home.water_floor.lay(at, float(cfg.pool_m), float(cfg.pool_s))
	if not pool.is_empty():
		note("pool", at)
	return pool


func _wave(at: Vector3, radius: float) -> void:
	if at.is_finite():
		waves.append({"at": at, "r": radius, "born": age})
		cue("bubble_in", at)


func _can_raise(at: Vector3) -> bool:
	if _raised or not at.is_finite() or preload("res://scripts/duel/pairs/bone_hands.gd").buried(self, at) or not sees(at + UP * 0.14, at + UP * 1.73):
		return false
	if duel == null:
		return home.room.d.projectiles.summon_space()
	var left := Tuning.i("duel.max_summons")
	for child: Node in court.get_children():
		if child.get_meta(&"raised_by", -1) == source.get_instance_id() and not child.is_queued_for_deletion():
			left -= 1
	return left > 0


func _rise(at: Vector3, durability: float) -> void:
	_raised = true
	body = Walker.new()
	body.pair = self
	body.set_meta(&"raised_by", source.get_instance_id())
	court.add_child(body)
	body.global_position = at
	hand = PalmSweep.new()
	body.add_child(hand)
	if duel == null:
		home.room.d.projectiles.register_summon(body)
	born = age
	hp = durability
	note("rose", at)
	planted(at)


func evicted(slot: Walker) -> void:
	if slot == body:
		_release("evicted")


func _release(why: String) -> void:
	if not is_instance_valid(body):
		return
	var at := body.global_position
	body.pair = null
	if not body.is_queued_for_deletion():
		body.retire()
	body = null
	_pursue = null
	_wind = 0.0
	reach = 0.0
	released(why, at)
	note(why, at)


func _claim(f: Fighter, duration: float) -> bool:
	if not _eligible(f) or Knockback.guarded(f) or home.room.yields(f) <= 0.0:
		return false
	if f is Creature:
		if (f as Creature).boss or (f as Creature).reactor().guarded():
			return false
	elif f.state != "stand" or f.in_air() or is_instance_valid(f.grabbed_by) or f.holding != null:
		return false
	return RuneTrap.claim_control(f, duration)


func _choose(at: Vector3) -> Fighter:
	var target: Fighter
	var gap := float(cfg.notice_m)
	for f: Fighter in others():
		if not _eligible(f):
			continue
		var d := flat_gap(f, at)
		if d < float(cfg.notice_m) and preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, source, target, d, gap) and sees(at + UP, skin_at(f, at + UP)):
			gap = d
			target = f
	return target


func _walk(dt: float) -> void:
	if age - born < float(cfg.rise_s) or attached() or age < maxf(paused_to, frozen_to) or not can_swing():
		return
	var base := body.global_position
	if _wind > 0.0:
		# Facing and the endpoint were committed at the warning. Do not
		# swivel after the rival steps sideways, even within the same radius.
		reach = clampf(1.0 - (_wind - age) / float(cfg.warn_s), 0.0, 1.0)
		if not _eligible(_pursue):
			_spent()
			note("miss")
			return
		var touch := hand.swing(reach,_pursue)
		if not touch.is_empty():
			var victim := _pursue
			_spent()
			if sees(base + UP,touch.at) and not warded(victim,touch.way,touch.at,spec.subject):
				note("hand_contact",touch.part)
				meet(victim,base,touch)
			else:
				note("miss")
		elif age >= _wind or hand.done:
			_spent()
			note("miss")
		return
	if not _eligible(_pursue) or age >= _next:
		_next = age + 0.19
		_pursue = _choose(base)
	if not _eligible(_pursue) or not sees(base + UP, skin_at(_pursue, base + UP)):
		_pursue = null
		return
	var aim := skin_at(_pursue, base + UP)
	var way := (aim - base).slide(UP).normalized()
	if not way.is_zero_approx():
		facing = way
	var gap := flat_gap(_pursue, base)
	if gap <= float(cfg.grasp_m):
		var arm := base + UP * 1.13 + facing.cross(UP) * 0.39 + facing * 0.19
		var delta := aim - base
		# The opening jet can leave a wizard reeling. Integrate the same
		# easing as Fighter.reel once, at the tell, so the palm travels
		# through the retreating chest rather than stopping at its old spot.
		# No sideways correction or extra reach after the warning.
		if spec.subject == "water" and not _pursue is Creature and struck.has(_pursue.get_instance_id()):
			var left := maxf(0.0, _pursue.reel_t)
			var span := minf(left, float(cfg.warn_s))
			var retreat := maxf(0.0, _pursue.reel_v.dot(facing))
			delta += facing * retreat * span * (left - 0.5 * span) / maxf(0.001, _pursue.reel_s)
		var end := base + delta.slide(UP).limit_length(float(cfg.reach_m)) + UP * clampf(delta.y,0.16,1.82)
		hand.draw_back(arm,end)
		_wind = age + float(cfg.warn_s)
		note("reaching", _pursue)
		cue("hand_out", base + UP)
		return
	var step := grounded_step(base, way, dt)
	if step.is_finite():
		body.global_position = step
		var d := base.distance_to(step)
		stride += d
		stepping(d)


func _spent() -> void:
	hand.cancel()
	_wind = 0.0
	attempts += 1
	_pursue = null
	reach = 0.0


func grounded_step(base: Vector3, way: Vector3, dt: float) -> Vector3:
	var next := base + way * float(cfg.wade_mps) * dt / sqrt(weight())
	var foot := ground(next, 0.37)
	if not foot.is_finite() or absf(foot.y - base.y) > 0.22:
		return Vector3.INF
	var right := way.cross(UP)
	for x: float in [-0.23, 0.0, 0.23]:
		var edge := right * x
		for y: float in [0.33, 1.32]:
			if not sees(base + edge + UP * y, foot + edge + UP * y + way * 0.14):
				return Vector3.INF
	return foot

# No static wall collider is attached to the summon. A passing cut
# remains in flight. Its swept line is tested against this body only.
func _contacted(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not is_instance_valid(body) or p.ward_hit or p in thrown or _read.has(p.id) or not hit.get("first", false):
		return
	var base := body.global_position
	var at: Vector3 = hit.at
	var point := Geometry3D.get_closest_point_to_segment(at, base + UP * 0.19, base + UP * 1.84)
	if at.distance_to(point) > 0.37 + p.radius or not sees(at, point):
		return
	_read[p.id] = true
	hit_by(p.school, p.kind, maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0))), at)


func _incoming() -> void:
	var base := body.global_position
	for p: SolidPieces.Piece in court.solid.pieces:
		if not is_instance_valid(body) or not p.in_flight() or p in thrown or _read.has(p.id) or p.ward_hit:
			continue
		var touch := Geometry3D.get_closest_points_between_segments(p.prev, p.pos, base + UP * 0.23, base + UP * 1.66)
		if touch[0].distance_to(touch[1]) > 0.34 + p.radius or not sees(touch[0], touch[1]):
			continue
		_read[p.id] = true
		hit_by(p.school, p.kind, p.mass_kg * p.vel.length(), touch[1])


func _line(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or jet.hit.is_empty():
		return
	var f: Fighter = jet.hit.get("fighter")
	if is_instance_valid(f) and not struck.has(f.get_instance_id()) and not _splash(f, jet.hit.part, jet.to, jet.dir):
		return
	if not _raised and not told.has("ray"):
		var at := ground(jet.to - jet.dir * 0.12)
		if at.is_finite() and sees(jet.from, at + UP * 0.14):
			note("ray")
			at_impact(at, f)


func _check_lines() -> void:
	for foot: Vector3 in lines:
		var f := _wash(foot + UP, float(cfg.wall_m))
		if is_instance_valid(f):
			crossing(f, foot)
			break
	if age >= float(cfg.wall_s) and not lines.is_empty():
		var middle: Vector3 = lines[floori(lines.size() * 0.5)]
		lines.clear()
		crossing(null, middle)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if _cast_now:
		_cast_now = false
		opening()
	if held >= 0.0:
		_line(dt)
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var foot: Vector3 = trap.at
			trap.clear()
			var target := _wash(foot + UP * 0.86, float(cfg.rune_m) + 0.33)
			at_impact(foot, target)
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_coat(null, source.torso)
	if not _shed.is_empty():
		# Undertide answers the attacker. Keelbone just sheds a local splash.
		var target := _wash(_shed.at, float(cfg.coat_m), false, _shed if spec.subject == "water" else {})
		if is_instance_valid(target):
			answers(target, _shed.at)
		_shed.clear()
	if age >= _scan:
		_scan = age + float(cfg.scan_s)
		if not lines.is_empty():
			_check_lines()
	if is_instance_valid(body):
		_incoming()
	if is_instance_valid(body):
		if age - born >= float(cfg.life_s):
			_release("expired")
		else:
			_walk(dt)
	cast_step(dt)
	waves = waves.filter(func(w): return age - float(w.born) < 0.49)


func busy() -> bool:
	return is_instance_valid(body) or _cast_now or not _shed.is_empty() or not lines.is_empty() or not waves.is_empty() or active_effect()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in lines:
		if near_flat(foot, at, float(cfg.wall_m)):
			return foot
	if is_instance_valid(body) and can_swing() and near_flat(body.global_position, at, float(cfg.reach_m)):
		return body.global_position
	return Vector3.INF


func retire() -> void:
	super()
	_release("retired")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	_cast_now = false
	_shed.clear()
	lines.clear()
	waves.clear()
	trap.clear()
	jet.clear()
	held = -1.0
	coat = 0.0


func _exit_tree() -> void:
	if is_instance_valid(body):
		body.pair = null
		if not body.is_queued_for_deletion():
			body.retire()
	super()
