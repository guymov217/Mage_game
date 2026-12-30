extends "res://scripts/duel/pairs/pair_forms.gd"
## Telekinesis then Ice. The palm turns a live wand arm first. The
## frost sets second. He still walks, turns, casts over the shoulder
## and can swap the wand out of the caught hand.
const Trace := preload("res://scripts/creatures/creature_trace.gd")
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const KEY := &"cold_twist"
const RIME := [Color("8ef6ff"), Color("eaffff"), Color("7eaef6")]
var poses := []
var palms := []
var _ray := {}
var _fan := false
var _reply := {}


func release_look() -> Dictionary:
	return {"chunks": [Hand.MAIN, Hand.DEEP, RIME[2]], "sparks": RIME, "light": RIME[0], "shape": "block", "n": 15}


func busy() -> bool:
	return not _reply.is_empty() or not poses.is_empty() or not palms.is_empty() or (_fan and age < 0.32)


func bolt() -> void:
	var p := throw_body("telekinesis", budget * float(cfg.throw_k), _contact, _flying)
	if p != null:
		p.can_sever = false
	cue("hand_out", ev.tip)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
	elif hit.get("body", false):
		_catch(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		splash(hit.at, hit.normal, 9, 2.5, 0.065, RIME, 0.4)


func beam() -> void:
	super()
	cue("hand_out", ev.tip)


func burst() -> void:
	_fan = true
	var far := float(cfg.burst_m)
	var half := deg_to_rad(float(cfg.fan_deg))
	var axis := flat_aim()
	for f: Fighter in others():
		if f is Creature:
			if brushes(f, ev.tip, far) != null:
				_beast_fan(f, axis, half, far)
			continue
		var at := f.torso.global_position
		var way := ev.tip.direction_to(at)
		if ev.tip.distance_to(at) <= far + 0.25 and way.slide(UP).angle_to(axis) <= half and sees(ev.tip, at):
			_catch(f, f.torso, at, way)


## A toad can put its nearest foot outside the fan with its whole
## chest still inside. Probe the aim, the closest bearing in the fan
## and the three visible fingers. Only a live, exposed voxel can catch.
func _beast_fan(f: Creature, axis: Vector3, half: float, far: float) -> void:
	var center := ev.tip.direction_to(f.torso.global_position)
	var flat := center.slide(UP)
	var bearing := clampf(axis.signed_angle_to(flat.normalized(), UP), -half, half) if not flat.is_zero_approx() else 0.0
	var rays := [ev.aim_dir.normalized()]
	for angle: float in [bearing, 0.0, -half, half]:
		var ray := axis.rotated(UP, angle) * flat.length() + UP * center.y
		if not ray.is_zero_approx() and not rays.has(ray):
			rays.append(ray)
	for ray: Vector3 in rays:
		if ray.is_zero_approx() or ray.slide(UP).angle_to(axis) > half + 0.00001:
			continue
		var hit := Trace.actor(f, ev.tip, ray * far, 0.0)
		if hit.is_empty() or not sees(ev.tip, hit.position):
			continue
		var part := hit.collider as VoxelPart
		if part != null and not part.missing and not part.severed:
			_catch(f, part, hit.position, ray)
			return


func nova() -> void:
	for found: Array in near(source.torso.global_position, float(cfg.nova_m)):
		var f: Fighter = found[0]
		var part := brushes(f, source.torso.global_position, float(cfg.nova_m) + 1.0)
		if part != null:
			var at := part.global_position
			_catch(f, part, at, source.torso.global_position.direction_to(at))


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)


func raise() -> void:
	lasting = true
	var at := spot_ahead()
	if at.is_finite():
		palms.append({"at": at, "r": float(cfg.reach_m)})


func wall() -> void:
	lasting = true
	for at: Vector3 in row(5, 1.95):
		palms.append({"at": at, "r": float(cfg.wall_m)})


func imbue() -> void:
	set_coat(func(h: HitEvent, p: VoxelPart) -> void:
		coat = 0.0
		_reply = coat_hit(h, source.torso.global_position)
		note("shed", p)
		note("burst_coat"))


func _answer_coat() -> void:
	# Resolve after the queue drains. A creature's slot need not be unique.
	var reply := _reply
	_reply = {}
	var from := source.torso.global_position
	splash(from, UP, 15, 2.4, 0.064, RIME, 0.45)
	for found: Array in near(from, float(cfg.coat_m)):
		var f: Fighter = found[0]
		if coat_from(f, reply):
			_catch(f, found[2], found[2].global_position, from.direction_to(found[2].global_position))
			break


func _wizard(f: Fighter) -> Wizard:
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f == f:
			return w
	return null


func _catch(f: Fighter, part: VoxelPart, at: Vector3, dir: Vector3) -> void:
	if not is_instance_valid(f) or not is_instance_valid(part) or not home.can_hit(f) or struck.has(f.get_instance_id()):
		return
	if f == source or _allied_summon(f) or (not f is Creature and friend(f)):
		return
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f, way, at, "telekinesis"):
		return
	var w := _wizard(f)
	var side := w.wand_side() if w != null else ""
	var arm: bool = spec.form not in ["nova", "rune"] and w != null and CastBody.hand_there(w, side)
	var reverse: bool = arm and spec.form in ["bolt", "beam", "raise"]
	var limbs := [part]
	if arm:
		part = f.arm[side].fore
		limbs = [part, f.arm[side].upper]
		if spec.form == "burst":
			var other := CastBody.other(side)
			limbs = [part, f.arm[other].fore, leg(f)]
	var pose_s := float(cfg.pose_s)
	if arm and (f.hand_world(side) - f.torso.global_position).slide(UP).length() < 0.42:
		pose_s += float(cfg.tuck_s)
	var secs := float(cfg.lock_s if reverse else cfg.short_s)
	var can_hold: bool = not f.has_meta(KEY) and not Knockback.guarded(f) and RuneTrap.claim_control(f, pose_s + secs)
	var contact := at if f is Creature and spec.form == "burst" else part.global_position
	eats(blow(f, part, contact, way, budget * float(cfg.blow_k), "telekinesis", "blunt"), float(cfg.bruise_m))
	var shove := way.slide(UP).normalized()
	pay_off(f, flat_aim() if shove.is_zero_approx() else shove, float(cfg.recoil_mps),
		{"kind": "plaster", "colors": RIME, "fill": 0.17, "size": 0.068, "climb_s": 0.09, "burn_s": 0.21, "linger_s": 0.32}, "ice")
	if not can_hold:
		note("resisted")
		return
	var pose := {"f": f, "limbs": limbs, "side": side, "reverse": reverse, "born": age, "pose_s": pose_s,
		"secs": secs, "settled": false, "turn": 0.0, "lower": 0.52 if spec.form == "beam" else 0.0,
		"offset": Vector3(0.14 if side == "L" else -0.14, -0.38 if spec.form == "beam" else -0.10, -0.39)}
	poses.append(pose)
	if reverse:
		f.set_meta(KEY, pose)
	note("turning", part)
	cue("hand_close", part.global_position)


func _free_pose(s: Dictionary) -> void:
	if s.reverse and is_instance_valid(s.f) and s.f.has_meta(KEY) and is_same(s.f.get_meta(KEY), s):
		s.f.remove_meta(KEY)
	poses.erase(s)


func _wind(s: Dictionary) -> void:
	if not is_instance_valid(s.f) or not home.can_hit(s.f) or not is_instance_valid(s.limbs[0]) or s.limbs[0].severed:
		_free_pose(s)
		return
	if s.settled:
		return
	s.turn = smoothstep(0.0, float(s.pose_s), age - float(s.born))
	if float(s.turn) < 1.0:
		return
	var f: Fighter = s.f
	var at: Vector3 = s.limbs[0].global_position
	s.settled = true
	freeze(f, s.limbs, s.secs, at, 1.12)
	cue("ice_grow", at)
	if s.reverse:
		note("reversed", s.side)
	if spec.form == "rune":
		f.slow(float(s.secs), 0.42)
	var foot := ground(f.torso.global_position)
	if foot.is_finite():
		if ice == null:
			make_ice(float(cfg.ice_s))
		ice.pour(foot, float(cfg.ice_m))


func thawed(m: Rime) -> void:
	for s: Dictionary in poses.duplicate():
		if s.f == m.f:
			_free_pose(s)


func flame(at: Vector3, r: float) -> void:
	melt(at, r)


func arcane(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			p.state = SolidPieces.GONE
			note("dispelled")
	for s: Dictionary in poses.duplicate():
		if not s.settled and is_instance_valid(s.limbs[0]) and s.limbs[0].global_position.distance_to(at) <= r + 0.35:
			_free_pose(s)
			note("dispelled")
	for palm: Dictionary in palms.duplicate():
		if near_flat(at, palm.at, r):
			palms.erase(palm)
	if not trap.is_empty() and near_flat(at, trap.at, r):
		trap = {}


func work(dt: float) -> void:
	if not _reply.is_empty():
		_answer_coat()
	_ray = stream(dt)
	if not _ray.is_empty():
		var part := _ray.hit.get("collider") as VoxelPart
		if part != null:
			_catch(part.fighter, part, _ray.to, _ray.dir)
	if not trap.is_empty():
		var f := sprung()
		if f != null:
			var shin := leg(f)
			if shin != null and sees(trap.at + UP * 0.13, shin.global_position):
				_catch(f, shin, shin.global_position, flat_aim().cross(UP))
				trap = {}
	if retired or age > spec.duration_s:
		palms.clear()
	if age >= float(cfg.arm_s):
		for palm: Dictionary in palms.duplicate():
			for item: Array in near(palm.at + UP * 0.95, palm.r):
				var f: Fighter = item[0]
				if not struck.has(f.get_instance_id()):
					_catch(f, item[2], item[2].global_position, flat_aim())
					palms.erase(palm)
					break
	for s: Dictionary in poses.duplicate():
		_wind(s)


func hazard(at: Vector3) -> Vector3:
	if ice != null:
		return ice.near(at, 0.45)
	return Vector3.INF


func _frost_hand(out: Array, frame: Transform3D, size: float, curl: float) -> void:
	Hand.far_cubes(out, frame, size, curl)
	for k in 3:
		for i in 19:
			var u := i / 18.0
			var a := u * 3.9 + TAU * k / 3.0
			var p := Vector3(0.56 * cos(a), 0.56 * sin(a), 0.52 - 1.17 * u)
			out.append(VoxelShape.cube(frame * (p * size), size * (0.125 + u * 0.047), RIME[(i + k) % 3], 0.6, 1.0, 1.0))


func _flying(t: float, _speed: float) -> Array:
	var out := []
	_frost_hand(out, Transform3D(Basis(Vector3.FORWARD, t * 6.2), Vector3.ZERO), 0.59, 0.18)
	return out


func paint(out: Array) -> void:
	var aim := flat_aim()
	if not _ray.is_empty():
		var n := clampi(ceili(_ray.from.distance_to(_ray.to) * 9.0), 2, 150)
		for i in n:
			var p: Vector3 = _ray.from.lerp(_ray.to, float(i) / n)
			out.append(VoxelShape.cube(p, 0.105, RIME[i % 3] if i % 4 else Hand.MAIN, 0.9))
		_frost_hand(out, Hand.facing(_ray.to, _ray.dir), 0.48, 0.78)
	if _fan and age < 0.32:
		for i in range(-1, 2):
			var way := aim.rotated(UP, i * deg_to_rad(float(cfg.fan_deg)))
			_frost_hand(out, Hand.facing(ev.tip + way * float(cfg.burst_m) * smoothstep(0.0, 0.32, age), way), 0.48, 0.43)
	for palm: Dictionary in palms:
		var tall := 1.35 if spec.form == "raise" else 0.94
		var at: Vector3 = palm.at + UP * tall * smoothstep(0.0, float(cfg.arm_s), age)
		_frost_hand(out, Hand.facing(at, aim), 0.71, 0.17)
		for i in 12:
			out.append(VoxelShape.cube(palm.at.lerp(at, i / 12.0), 0.16, RIME[i % 3], 0.4))
	if not trap.is_empty():
		_frost_hand(out, Hand.facing(trap.at + UP * 0.09, UP), 0.45, 0.78)
	if coat > 0.0:
		for side: String in ["L", "R"]:
			_frost_hand(out, Hand.facing(source.hand_world(side), aim), 0.35, 0.85)
	for s: Dictionary in poses:
		for limb: VoxelPart in s.limbs:
			if is_instance_valid(limb) and not limb.severed:
				var rot := aim.rotated(UP, float(s.turn) * PI)
				_frost_hand(out, Hand.round_limb(limb.global_position, limb.global_basis.y, rot, 0.075, 0.4), 0.4, float(s.turn))


func _exit_tree() -> void:
	for s: Dictionary in poses.duplicate():
		_free_pose(s)
	super()
