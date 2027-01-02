extends RefCounted
## What hangs in stopped water: spells, broken pieces, furniture in flight, a man who is off the floor. Each keeps the speed it came with
## and gets the very same back, all in one tick. Nothing here aims anything anew, and nobody who stands on the floor is held.
const TAG := &"hour_debris"
const SHOT := &"catcher_hold"
var c: Node                           # the cast
var held: Array = []                  # {kind, body, zone, until, ...}
var _shape := PhysicsShapeQueryParameters3D.new()
var _box := BoxShape3D.new()


func _init(cast: Node) -> void:
	c = cast
	_shape.shape = _box
	_shape.collision_mask = Breakable.LAYER_RUBBLE | VoxelPart.LAYER_DEBRIS
	_shape.collide_with_areas = false


func count(zone := -1) -> int:
	return held.filter(func(e): return zone < 0 or e.zone == zone).size()


## `q` is a pocket of the cast: {id, a, b, r, end, tall}. `man_s`: how long a man may hang in it. `but`: whom the water itself is throwing up.
func take(q: Dictionary, man_s: float, but: Dictionary = {}) -> void:
	var most := int(c.cfg.hold_n)
	for p: SolidPieces.Piece in c.court.solid.pieces:
		if held.size() >= most:
			return
		if p.state == SolidPieces.FLY and p.cast != c.cast_id and not p.has_meta(SHOT) and p.vel.length() > 0.5 \
				and (c.inside(q, p.pos, p.radius) or c.inside(q, p.pos + p.vel / 120.0, p.radius)):
			_shot(p, q)
	if Engine.get_physics_frames() % 2 == 0:
		_loose(q, most)
	for f: Fighter in c.Growth.bodies():
		if held.size() < most and not but.has(f.get_instance_id()) and _flies(f) and (c.inside(q, f.torso.global_position, 0.15) or c.inside(q, f.torso.global_position - Vector3.UP * 0.6 * f.S, 0.15)):
			man(f, q, man_s)


func shot_before(p: SolidPieces.Piece, zone: int, until: float) -> void:
	_shot(p, {"id": zone, "end": until})


func _shot(p: SolidPieces.Piece, q: Dictionary) -> void:
	p.set_meta(SHOT, c)
	held.append({"kind": "shot", "body": p, "zone": q.id, "until": q.end, "v": p.vel, "g": p.g, "clash": p.clash, "at": p.pos, "age": p.age, "basis": p.basis})
	p.vel = Vector3.ZERO
	p.g = 0.0
	p.clash = false
	p.prev = p.pos
	c.note("hangs_shot", p.id)


func _loose(q: Dictionary, most: int) -> void:
	var a: Vector3 = q.a
	var b: Vector3 = q.b
	var along := (b - a).slide(Vector3.UP)
	_box.size = Vector3(2.0 * float(q.r), float(q.tall) + 0.3, 2.0 * float(q.r) + along.length())
	var turn := Basis.looking_at(along.normalized()) if along.length() > 0.05 else Basis.IDENTITY
	_shape.transform = Transform3D(turn, Vector3((a.x + b.x) * 0.5, float(q.low) + float(q.tall) * 0.5, (a.z + b.z) * 0.5))
	for hit: Dictionary in c.get_world_3d().direct_space_state.intersect_shape(_shape, 48):
		var body := hit.collider as RigidBody3D
		if held.size() >= most:
			return
		if body == null or body.freeze or body.has_meta(TAG) or body.has_meta(SHOT) or body.linear_velocity.length() < 0.9 or body.is_queued_for_deletion():
			continue
		if body is VoxelPart and not (body as VoxelPart).severed:
			continue
		body.set_meta(TAG, c.get_instance_id())
		held.append({"kind": "loose", "body": body, "zone": q.id, "until": q.end, "v": body.linear_velocity, "w": body.angular_velocity, "steps": body.is_physics_processing()})
		body.freeze = true
		body.set_physics_process(false)
		c.note("hangs_piece", body.get_instance_id())


static func _flies(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.on_ground or is_instance_valid(f.grabbed_by):
		return false
	return f.in_air() or (Knockback.current != null and Knockback.current.flights.has(f.get_instance_id()))


static func _bodies(f: Fighter) -> Array:
	var out: Array = f.parts.filter(func(p): return is_instance_valid(p) and not p.severed and not p.missing and not p.freeze)
	for side in f.weapons:
		if is_instance_valid(f.weapons[side]):
			out.append(f.weapons[side])
	return out


## One control, once, never longer than the water stands. Returns whether he hangs.
func man(f: Fighter, q: Dictionary, secs: float) -> bool:
	if f == c.source or not c._allowed(f) or c.friend(f) or held.any(func(e): return e.kind == "man" and e.body == f):
		return false
	var span := minf(secs, float(q.end) - float(c.age)) * clampf(float(c.home.room.dazes(f)), 0.0, 1.0)
	if span < 0.1 or not RuneTrap.claim_control(f, span):
		return false
	var speeds := []
	for b: RigidBody3D in _bodies(f):
		speeds.append([b, b.linear_velocity, b.angular_velocity])
	var e := {"kind": "man", "body": f, "zone": q.id, "until": float(c.age) + span, "speeds": speeds}
	var fl: Dictionary = Knockback.current.flights.get(f.get_instance_id(), {}) if Knockback.current != null else {}
	if not fl.is_empty():
		e["flight"] = fl
		e["peak"] = fl.peak
		e["v"] = fl.v
	held.append(e)
	c.note("hangs_man", f)
	return true


func step(dt: float) -> void:
	for e: Dictionary in held.duplicate():
		if not _live(e):
			held.erase(e)
			continue
		if float(c.age) >= float(e.until):
			release(e)
			continue
		match e.kind:
			"shot":
				e.body.pos = e.at
				e.body.prev = e.at
				e.body.vel = Vector3.ZERO
				e.body.age = e.age
			"man":
				var f: Fighter = e.body
				if DuelDodge.passing(f) or is_instance_valid(f.grabbed_by):
					release(e)
					continue
				for s: Array in e.speeds:
					if is_instance_valid(s[0]):
						s[0].linear_velocity = Vector3.UP * f.gravity * dt
						s[0].angular_velocity = Vector3.ZERO
				if f.state == "down":
					f.down_timer += dt
				if e.has("flight"):
					e.flight.t = float(e.flight.t) + dt
					e.flight.age = float(e.flight.get("age", 0.0)) - dt
					e.flight.peak = 0.0


func _live(e: Dictionary) -> bool:
	if e.kind == "shot":
		return e.body != null and e.body.state == SolidPieces.FLY and e.body.has_meta(SHOT) and e.body.get_meta(SHOT) == c
	if not is_instance_valid(e.body):
		return false
	if e.kind == "man":
		return e.body.alive and e.body.is_inside_tree()
	return e.body.is_inside_tree() and e.body.get_meta(TAG, 0) == c.get_instance_id()


## `turn`: chaos sends each on its way at the same speed in another direction. `share`: what is left of the speed (broken ice: nothing).
func release(e: Dictionary, turn := Basis.IDENTITY, share := 1.0) -> void:
	held.erase(e)
	if not _live(e):
		if e.kind == "shot" and e.body != null and e.body.has_meta(SHOT) and e.body.get_meta(SHOT) == c:
			e.body.remove_meta(SHOT)
		return
	match e.kind:
		"shot":
			var p: SolidPieces.Piece = e.body
			p.remove_meta(SHOT)
			p.vel = turn * (e.v as Vector3) * share
			p.g = e.g if share > 0.0 else 9.8
			p.clash = e.clash
			if not p.vel.is_zero_approx():
				p.basis = turn * (e.basis as Basis)
				p.prev_basis = p.basis
		"loose":
			var b: RigidBody3D = e.body
			b.remove_meta(TAG)
			b.freeze = false
			b.sleeping = false
			b.linear_velocity = turn * (e.v as Vector3) * share
			b.angular_velocity = (e.w as Vector3) * share
			b.set_physics_process(e.steps)
		"man":
			for s: Array in e.speeds:
				if is_instance_valid(s[0]) and not s[0].freeze:
					s[0].linear_velocity = turn * (s[1] as Vector3) * share
					s[0].angular_velocity = (s[2] as Vector3) * share
			if e.has("flight"):
				e.flight.peak = float(e.peak) * share
				e.flight.v = turn * (e.v as Vector3) * share
	c.note("goes_on", e.kind)


func let_go(zone: int) -> int:
	var n := 0
	for e: Dictionary in held.duplicate():
		if e.zone == zone:
			release(e)
			n += 1
	return n


func scatter(zone: int, rng: RandomNumberGenerator) -> void:
	for e: Dictionary in held.duplicate():
		if e.zone == zone:
			release(e, Basis(Vector3.UP, rng.randf_range(0.5, TAU - 0.5)))


func drop(zone: int) -> void:
	for e: Dictionary in held.duplicate():
		if e.zone == zone:
			release(e, Basis.IDENTITY, 0.0)


func clear() -> void:
	for e: Dictionary in held.duplicate():
		release(e)
