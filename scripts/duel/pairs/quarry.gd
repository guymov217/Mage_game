extends "res://scripts/duel/pairs/pair_forms.gd"
## Telekinesis then Earth. The violet fingers chip real cover or peel
## a flagstone from the bedrock. The spent block is ammunition for the
## next hand. A second throw should not make a second hole.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Hail := preload("res://scripts/duel/pairs/hailstone.gd")
const STONE := [Color("41404d"), Color("777282"), Color("b2a79c"), Color("ece1bb")]
var laid := []
var stones := []
var scarps := []
var guards := 0
var sled := Vector3.INF
var _last_chip := -INF
var _dug := []


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": STONE, "sparks": [Hand.MAIN, Hand.RIM], "light": Hand.MAIN, "shape": "block", "n": 13}


func busy() -> bool:
	return not laid.is_empty() or not stones.is_empty() or not scarps.is_empty()


func _reuse() -> bool:
	var previous: Node
	var best := float(cfg.reach_m)
	var found := {}
	for c: Variant in home.casts:
		if not is_instance_valid(c) or c == self or c.retired or c.is_queued_for_deletion():
			continue
		if c.get_script() != get_script() and not c is Hail and not c.has_method(&"take_cleaver_back"):
			continue
		for s: Dictionary in c.laid:
			var d := ev.tip.distance_to(s.at)
			if d < best and sees(ev.tip, s.at + UP * 0.16):
				best = d
				found = s
				previous = c
	if found.is_empty():
		return false
	if previous.has_method(&"take_cleaver_back"):
		if not previous.take_cleaver_back(found):
			return false
	else:
		previous.laid.erase(found)
	note("reused", found.at)
	_lift(found.at)
	return true


func _lift(at: Vector3) -> void:
	cue("chunk_rise", at)
	splash(at, UP, 10, 2.3, 0.075, STONE)
	scarps.append({"at": at, "born": age})


## A pillar or an actual low wall gives up a chunk through its own
## damage code, preserving the support and toppling rules. A floor
## tile is removed only above the courtyard's permanent bedrock.
func _mine() -> void:
	if _reuse():
		return
	var best := float(cfg.reach_m)
	var prop: Breakable
	var spot := ev.tip
	# A broken section may have left the tree. Validate before assigning
	# to a typed variable, as the assignment itself rejects freed nodes.
	for candidate: Variant in court.low_walls + court.columns:
		if not is_instance_valid(candidate):
			continue
		var b: Breakable = candidate
		if b.broken or b.kind not in ["stone", "marble"] or b.pid in _dug:
			continue
		var box := Growth.box_of(b)
		var mid := box.get_center()
		mid.y = clampf(ev.tip.y, box.position.y + 0.1, box.end.y - 0.1)
		var ray := PhysicsRayQueryParameters3D.create(ev.tip, mid, MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or SolidPieces.breakable_of(hit.collider) != b:
			continue
		var d := ev.tip.distance_to(hit.position)
		if d < best:
			best = d
			prop = b
			spot = hit.position
	if prop != null:
		_dug.append(prop.pid)
		note("chipped", prop.pid)
		prop.struck(spot, float(cfg.chip_J), spot.direction_to(ev.tip))
		_lift(spot)
		return
	var here := feet_point()
	for dir: Vector3 in [flat_aim().cross(UP), -flat_aim().cross(UP), flat_aim()]:
		var at := here + dir * 0.95
		if sees(ev.tip, at + UP * 0.14) and _tile(at):
			return
	note("gravel")


func _tile(at: Vector3) -> bool:
	if not at.is_finite() or not is_instance_valid(court.floor_body):
		return false
	var query := PhysicsRayQueryParameters3D.create(at + UP * 0.22, at - UP * 0.5, MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var b := SolidPieces.breakable_of(hit.collider)
	if b == null or b.broken or not b.masonry or b.kind not in ["slate", "stone", "marble"] or b.node not in court.ids("floor"):
		return false
	_dug.append(b.pid)
	note("pit", hit.position)
	b.away()
	_lift(hit.position)
	return true


func bolt() -> void:
	_throw(ev.tip, ev.aim_dir)


func burst() -> void:
	for i in range(-1, 2):
		_throw(ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * i), 3)


func nova() -> void:
	var from := source.torso.global_position
	var bodies := near(from, float(cfg.nova_m))
	bodies.sort_custom(func(a, b): return a[1] < b[1])
	for i in 3:
		var way := flat_aim().rotated(UP, i * TAU / 3.0)
		if i < bodies.size():
			way = from.direction_to(bodies[i][2].global_position)
		_throw(from + way * 0.32, way, 3)


func _throw(from: Vector3, way: Vector3, count := 1) -> void:
	lasting = true
	_mine()
	var p := throw_body("earth", budget * float(cfg.throw_k) / count, _hit, _flying, from, way)
	if p != null:
		p.kind = "blunt"
		p.can_sever = false
		p.g = 0.0
	cue("hand_out", from)


func _hit(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	if hit.get("body", false):
		_knock(hit.fighter, hit.part, hit.at, hit.dir)
	_lay(hit.at + hit.get("normal", UP) * 0.15)


func _lay(at: Vector3) -> void:
	var foot := ground(at)
	if foot.is_finite() and not retired:
		laid.append({"at": foot + UP * 0.16, "until": age + float(cfg.life_s)})
		note("landed", foot)
	cue("rock_knock", at)
	splash(at, UP, 9, 2.1, 0.1, STONE)


func _knock(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3) -> void:
	if not is_instance_valid(f) or not is_instance_valid(part) or not home.can_hit(f) or struck.has(f.get_instance_id()):
		return
	if warded(f, way, at, "earth"):
		return
	var j := budget * (1.0 - float(cfg.throw_k))
	var h := blow(f, part, at, way, j, "earth", "blunt")
	if h == null:
		return
	eats(h, float(cfg.crush_m))
	if not f is Creature and not Knockback.guarded(f) and not part.severed and not part.missing and part.fracture == 0:
		var limb := String(part.part_name)
		if limb.begins_with("shin") or limb.begins_with("forearm") or limb.begins_with("thigh") or limb.begins_with("upperArm"):
			h.set_meta(&"quarry_crack", cast_id)
	var push := way.slide(UP).normalized()
	pay_off(f, flat_aim() if push.is_zero_approx() else push, float(cfg.recoil_mps),
		{"kind": "plaster", "colors": STONE, "fill": 0.18, "size": 0.09, "climb_s": 0.08, "burn_s": 0.16, "linger_s": 0.55}, "earth")
	note("struck", f)
	cue("rock_knock", at)


## A cuff may take the whole blow and fall off before HitQueue signals it.
func _landed(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if int(h.get_meta(&"quarry_crack", -1)) != cast_id or res.is_empty() or res.get("clot", false):
		return
	if not f.alive or part.severed or part.missing:
		return
	if part.fracture == 0:
		f._fracture(part, part.to_local(h.point), h.momentum(), res, 1)
	if part.fracture > 0:
		note("cracked", String(part.part_name))


func beam() -> void:
	super()
	lasting = true
	_mine()
	sled = feet_point() + flat_aim() * 0.6
	cue("rock_roll", ev.tip)


func wall() -> void:
	lasting = true
	var row_ := row(int(cfg.wall_n), float(cfg.wall_half_m))
	for foot: Vector3 in row_:
		_mine()
		_build(foot, 1.56)


func raise() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		lasting = true
		if not _tile(foot + flat_aim().cross(UP) * 0.86):
			_mine()
		_build(foot, 2.42)


func _build(foot: Vector3, height: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.87, height, 0.38)
	cs.shape = box
	b.add_child(cs)
	add_child(b)
	b.global_transform = Hand.facing(foot + UP * (height * 0.5 + 0.09), flat_aim())
	stones.append({"body": b, "at": foot, "height": height, "hurt": 0.0})


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, spec.radius_m)


func imbue() -> void:
	for i in 2:
		_mine()
	guards = 2
	set_coat(func(h: HitEvent, _p: VoxelPart) -> void:
		if guards > 0:
			_shed(source.torso.global_position - h.velocity.normalized() * float(cfg.shields_m)))


func _shed(at: Vector3) -> void:
	guards -= 1
	note("shed", guards)
	_lay(at)
	if guards <= 0:
		coat = 0.0


func _shield(i: int) -> Vector3:
	return source.torso.global_position + flat_aim().rotated(UP, 2.7 * age + PI * i) * float(cfg.shields_m)


func _drag(dt: float) -> void:
	var ray := stream(dt)
	if ray.is_empty():
		_lay(sled + UP * 0.25)
		sled = Vector3.INF
		return
	var foot := ground(ray.to - ray.dir * 0.1)
	if not foot.is_finite() or not sees(sled + UP * 0.24, foot + UP * 0.24):
		return
	sled = sled.move_toward(foot, dt * float(cfg.strike_mps))
	if _dug.size() < 4 and age > _last_chip + float(cfg.furrow_s):
		_last_chip = age
		_tile(sled)
	for entry: Array in near(sled + UP * 0.8, 0.83):
		var part := leg(entry[0])
		if part != null:
			_knock(entry[0], part, part.global_position, ray.dir)


func work(dt: float) -> void:
	laid = laid.filter(func(s): return not retired and age < float(s.until))
	scarps = scarps.filter(func(s): return age < float(s.born) + 0.26)
	if sled.is_finite():
		_drag(dt)
	if not trap.is_empty():
		var f := sprung()
		if f != null:
			var spot: Vector3 = trap.at
			trap = {}
			_tile(spot)
			_knock(f, f.torso, f.torso.global_position, Vector3.DOWN)
			_lay(spot)
	if age >= float(cfg.arm_s):
		for s: Dictionary in stones.duplicate():
			if retired or age > spec.duration_s:
				_fall_block(s)
				continue
			for f: Fighter in others():
				if flat_gap(f, s.at) > float(cfg.raise_m if spec.form == "raise" else cfg.wall_m):
					continue
				var way := (f.torso.global_position - (s.at as Vector3)).slide(UP).normalized()
				if way.is_zero_approx():
					way = flat_aim()
				var from: Vector3 = s.at + way * 0.49 + UP * 0.92
				if sees(from, f.torso.global_position):
					_knock(f, f.torso, f.torso.global_position, way)
	if guards > 0 and coat > 0.0:
		for p: SolidPieces.Piece in court.solid.live():
			if p.caster == source or not p.in_flight():
				continue
			for i in guards:
				var shield := _shield(i)
				if Geometry3D.get_closest_point_to_segment(shield, p.prev, p.pos).distance_to(shield) < 0.28 + p.radius:
					p.state = SolidPieces.GONE
					_shed(shield)
					break


func _fall_block(s: Dictionary) -> void:
	s.body.queue_free()
	stones.erase(s)
	_lay(s.at + UP * 0.3)


func felt(_school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	for s: Dictionary in stones.duplicate():
		if (s.at - at as Vector3).slide(UP).length() <= r * 0.54:
			s.hurt += energy
			if float(s.hurt) >= float(cfg.wall_J):
				_fall_block(s)
			return


func arcane(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			p.state = SolidPieces.GONE
			_lay(p.pos)
			note("released")
	if sled.is_finite() and sled.distance_to(at) <= r:
		held = -1.0
	for s: Dictionary in stones.duplicate():
		if (s.at - at as Vector3).slide(UP).length() <= r:
			_fall_block(s)


func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			var side := 1.0 if (p.pos - at).dot(p.vel.cross(UP)) > 0.0 else -1.0
			p.vel = p.vel.rotated(UP, side * deg_to_rad(float(cfg.air_deg)))
			note("deflected")


func _block(out: Array, frame: Transform3D, size: float, palm := false) -> void:
	var unit := size / 4.0
	for i in 4:
		for j in 4:
			for k in 3:
				if i == 0 and j == 3 or i == 3 and j == 0 and k == 2:
					continue
				var p := Vector3(i - 1.5, j - 1.5, k - 1.0) * unit
				var col: Color = STONE[2 if i == 3 or j == 3 else (i + j + k) % 2]
				out.append(VoxelShape.cube(frame * p, unit * 1.02, col, 0.0))
	if palm:
		Hand.far_cubes(out, Hand.round_limb(frame.origin, frame.basis.x, frame.basis.y, size * 0.47, size * 1.35), size * 1.35, 0.76)


func _flying(t: float, _speed: float) -> Array:
	var out := []
	_block(out, Transform3D(Basis(Vector3.RIGHT, t * 7.6).rotated(UP, t * 2.5), Vector3.ZERO), float(cfg.block_m), true)
	return out


func paint(out: Array) -> void:
	for s: Dictionary in scarps:
		var u := smoothstep(0.0, 0.26, age - float(s.born))
		Hand.far_cubes(out, Hand.facing(s.at + UP * u * 0.44, UP), 0.68, u)
	for s: Dictionary in laid:
		_block(out, Hand.facing(s.at, flat_aim()), 0.35)
	if coat > 0.0:
		for i in guards:
			_block(out, Hand.facing(_shield(i), flat_aim()), 0.53, true)
	if not trap.is_empty():
		_block(out, Hand.facing(trap.at, UP), 0.29, true)
	if sled.is_finite():
		_block(out, Hand.facing(sled + UP * 0.27, flat_aim()), 0.66, true)
	for s: Dictionary in stones:
		var n := 3 if spec.form == "wall" else 5
		for i in n:
			var at: Vector3 = s.at + UP * (0.31 + (i + 0.06 * sin(age * 4.0 + i)) * 0.49)
			for j in [-1, 1]:
				_block(out, Hand.facing(at + flat_aim().cross(UP) * j * 0.22, flat_aim()), 0.46)
		Hand.far_cubes(out, Hand.facing(s.at + UP * 0.13, UP), 0.74, 0.27)
