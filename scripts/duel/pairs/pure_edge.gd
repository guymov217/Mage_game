extends "res://scripts/duel/pairs/arc_edge.gd"
## One rigid, horizontal bearing. Everything on its line is cut at one height and stands whole for a second, then slides off
## along the cut together (held_cut.gd). The man takes an ordinary shallow cut at once: size, momentum, sever permission and the
## raw depth stay Razor, the plane only removes intervening armour losses.
const Held := preload("res://scripts/duel/pairs/held_cut.gd")
var still: Node3D                     # (Held)
var sheet := {}                       # a plane that is there to be seen: {at, way, side, half, born, end, up}
var _was_trap := {}
var _halved := []


func start() -> void:
	still = Held.of(self)
	super()


func busy() -> bool:
	return super() or (is_instance_valid(still) and (still.busy() or not still.flying.is_empty()))


func _axis_of(way: Vector3) -> Vector3:
	return UP if spec.form == "raise" else _flat_edge(way)


func bearing(_f: Fighter, _part: VoxelPart, way: Vector3) -> Vector3:
	return _axis_of(way)


func bolt() -> void:
	_send(ev.tip, ev.aim_dir, 1.0)
	cue("snow_glint", ev.tip)


## Three planes at three heights, one over the other.
func burst() -> void:
	for i: int in [0, 1, -1]:
		var up := UP.slide(ev.aim_dir).normalized()
		_send(ev.tip + up * float(cfg.gap_m) * i * 0.4, (ev.aim_dir * float(cfg.burst_m) + up * float(cfg.gap_m) * i).normalized(), 1.0 / 3.0)
	cue("snow_glint", ev.tip)


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var had := thrown.size()
	super(at, way, k, turn, speed)
	if thrown.size() == had:
		return
	var p: SolidPieces.Piece = thrown.back()
	var d := way.normalized()
	var axis := _axis_of(d)
	p.set_meta(&"plane", {"from": at, "way": d, "axis": axis, "n": axis.cross(d).normalized(), "k": k, "list": [], "seen": -1.0})


## What the front of the plane has reached since the last step.
func _advance(p: SolidPieces.Piece) -> void:
	if spent_force or p.has_meta(&"unbound") or p.has_meta(&"blunted") or p.has_meta(&"swallowed") or not p.has_meta(&"plane"):
		return
	var q: Dictionary = p.get_meta(&"plane")
	var half := float(cfg.plane_m) * 0.5 * (1.0 if spec.form != "burst" else 0.6)
	if float(q.seen) < 0.0:
		q.list = still.along(q.from, q.way, q.n, half, float(cfg.burst_m) if spec.form == "burst" else float(cfg.beam_m))
	var far := (p.pos - (q.from as Vector3)).dot(q.way)
	q.seen = far
	while not q.list.is_empty() and float(q.list[0][0]) <= far:
		var b: Breakable = q.list.pop_front()[1]
		_through(b, p.pos, q.n, q.axis)
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()) or not _valid(f):
			continue
		var d: Vector3 = f.torso.global_position - (q.from as Vector3)
		if absf(d.dot(q.way) - far) > 0.3 or absf(d.dot(q.axis)) > half:
			continue
		var line: Vector3 = p.pos + (q.axis as Vector3) * d.dot(q.axis)
		var part := brushes(f, line, 0.3)
		if part != null and sees(p.pos - (q.way as Vector3) * 0.3, line):
			_slice(f, part, skin_at(f, line), q.way, float(q.k))


func _through(b: Breakable, at: Vector3, n: Vector3, axis: Vector3) -> bool:
	if still.count() >= int(cfg.most) or not is_instance_valid(b):
		return false
	var upright := absf(n.y) < 0.5
	return still.mark(b, at, n if n.y >= 0.0 or upright else -n, n if upright else axis, upright)


## A thing in its way does not stop it. It costs it something, that is all.
func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	var b: Breakable = SolidPieces.breakable_of(hit.collider) as Breakable if hit.get("first", false) and not hit.get("body", false) and hit.get("collider") != null else null
	if retired or b == null or p.ward_hit or p.has_meta(&"unbound") or p.has_meta(&"blunted") or p.has_meta(&"swallowed") or spent_force or not Held.can(b) or not p.has_meta(&"plane"):
		super(p, hit, k, turn)
		return
	var q: Dictionary = p.get_meta(&"plane")
	_through(b, p.pos, q.n, q.axis)
	p.state = SolidPieces.GONE
	var way: Vector3 = q.way
	var out := _beyond(b, hit.at, way)
	var bar := PhysicsRayQueryParameters3D.create(hit.at, out, VoxelPart.LAYER_WORLD, [b.get_rid()])
	if k > 0.3 * float(cfg.pass_k) and get_world_3d().direct_space_state.intersect_ray(bar).is_empty():
		_send(out, way, k * float(cfg.pass_k))
		var n: SolidPieces.Piece = thrown.back()
		if n != p and n.has_meta(&"plane"):
			var m: Dictionary = n.get_meta(&"plane")
			m.from = q.from
			m.list = q.list
			m.seen = q.seen
	# (the thing itself takes no blow of it, and the piece just sent has asked for its own: last)
	if is_instance_valid(SolidPieces.current):
		SolidPieces.current.set_cast_cap(cast_id, 0.01)


## Where a line that enters a thing at `at` is clear of all of it: an urn and a cabinet have more walls than one.
func _beyond(b: Breakable, at: Vector3, way: Vector3) -> Vector3:
	var inv := b.global_transform.affine_inverse()
	var a := inv * at
	var d := inv.basis * way
	var box := Held.box(b)
	var t := INF
	for i in 3:
		if absf(d[i]) > 0.0001:
			t = minf(t, ((box.end[i] if d[i] > 0.0 else box.position[i]) - a[i]) / d[i])
	return at + way * (clampf(t, 0.0, 4.0) + 0.14)


func _prop(b: Breakable, at: Vector3, way: Vector3, k: float, swept := false) -> void:
	if spent_force or not Held.can(b):
		super(b, at, way, k, swept)
		return
	if not _props.has(b):
		_props[b] = true
		_through(b, at, _axis_of(way).cross(way).normalized(), _axis_of(way))


func wall() -> void:
	lasting = true
	posts = row(int(cfg.wall_n), float(cfg.sheet_m) * 0.5)
	if not posts.is_empty():
		cue("snow_glint", posts[posts.size() >> 1])


func _curtain() -> void:
	if age > float(cfg.sheet_s):
		posts.clear()
		return
	super()
	if spent_force or posts.size() < 2:
		return
	var a: Vector3 = posts[0] + UP * float(cfg.chest_m)
	var b: Vector3 = posts[posts.size() - 1] + UP * float(cfg.chest_m)
	for body in Breakable.pieces:
		if not is_instance_valid(body) or not body is RigidBody3D or body.freeze or body.linear_velocity.length() < 1.5:
			continue
		var at: Vector3 = body.global_position
		var near_ := Geometry3D.get_closest_point_to_segment(at, a, b)
		if near_.distance_to(at) < 0.35 + body.linear_velocity.length() / 60.0:
			still.mark_flying(body, UP)


func nova() -> void:
	fan = source.torso.global_position - UP * 0.16
	cue("snow_glint", fan)
	for item: Array in still.along(fan, flat_aim(), UP, 99.0, 99.0) + still.along(fan, -flat_aim(), UP, 99.0, 99.0):
		var b: Breakable = item[1]
		if (b.global_position - fan).slide(UP).length() < float(cfg.nova_m) + b.reach() * 0.5 and sees(fan, b.global_position.lerp(fan, 0.2) * Vector3(1, 0, 1) + UP * fan.y):
			_through(b, fan, UP, (b.global_position - fan).cross(UP).normalized())


func _ring() -> void:
	var u := minf(1.0, age / float(cfg.ring_s))
	for found: Array in near(fan, float(cfg.nova_m) * u):
		var f: Fighter = found[0]
		if not struck.has(f.get_instance_id()):
			var p: VoxelPart = found[2]
			_slice(f, p, p.global_position, fan.direction_to(p.global_position), 1.0)
	if u >= 1.0:
		fan = Vector3.INF


## The upper half has come down on somebody: one blow, by its weight and speed, out of what this cast may still give him.
func crush(f: Fighter, part: VoxelPart, v: Vector3, kg: float) -> void:
	if warded(f, v.normalized(), part.global_position, "blades"):
		return
	var h := PlainStrike.new().hit(self, f, part, v, minf(kg * v.length() * 0.5, budget * float(cfg.crush_k)))
	if h != null:
		note("crushed", f)


## (not an edge: strike() of this pair makes only edges)
class PlainStrike extends RefCounted:
	func hit(c: Node, f: Fighter, part: VoxelPart, v: Vector3, J: float) -> HitEvent:
		J = minf(J, c.left_for(f))
		if J < 1.0 or not is_instance_valid(HitQueue.current):
			return null
		c._given[f.get_instance_id()] = float(c._given.get(f.get_instance_id(), 0.0)) + J
		var h := HitEvent.new()
		h.caster_id = c.source.slot if is_instance_valid(c.source) else -1
		h.school = "earth"
		h.kind = "blunt"
		h.point = part.global_position
		h.normal = UP
		h.velocity = v
		h.mass_kg = J / maxf(1.0, v.length())
		h.can_sever = false
		h.set_meta(&"pair", "blades+arcane:thing")
		h.set_meta(&"school_trial", true)
		if not c.home.room.strike(c, f, h, J):
			HitQueue.current.push(h, f, part, J, h.point, c.cast_id, v.normalized())
		return h


## The Imbue: what is thrown at him comes to him in two, and falls left and right of him.
func _halve() -> void:
	var middle := source.torso.global_position
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.state != SolidPieces.FLY or p.caster == source or p.cast == cast_id or p.has_meta(&"catcher_hold"):
			continue
		var to := middle - p.pos
		if to.length() > float(cfg.guard_m) + p.vel.length() / 60.0 or p.vel.dot(to) <= 0.0 or p.vel.normalized().dot(to.normalized()) < 0.5:
			continue
		p.state = SolidPieces.GONE
		coat = 0.0
		var side := p.vel.cross(UP).normalized()
		_halved.append({"at": p.pos, "v": p.vel * 0.3 + UP * 1.2, "side": side, "r": clampf(p.radius * 1.3, 0.09, 0.24), "born": age, "way": p.vel.normalized()})
		flash_line(p.pos, UP, 0.5)
		cue("snow_glint", p.pos)
		cue("impact_blades_body", p.pos)
		note("in_two", p.id)
		return


func work(dt: float) -> void:
	_was_trap = trap.duplicate()
	if held > float(cfg.saw_s):
		held = -1.0
	super(dt)
	if retired:
		return
	if not _was_trap.is_empty() and trap.is_empty():
		var tilt := (flat_aim() + UP * 0.75).normalized()
		var side := flat_aim().cross(UP).normalized()
		var n := side.cross(tilt).normalized()
		var at: Vector3 = _was_trap.at + UP * 0.35
		sheet = {"at": at, "way": tilt, "side": side, "half": 1.0, "born": age, "end": age + 0.6}
		for item: Array in still.along(at - flat_aim() * 1.5, flat_aim(), n, 1.0, 3.6):
			_through(item[1], at, n, -tilt)
	for p: SolidPieces.Piece in thrown.duplicate():
		if p.in_flight():
			_advance(p)
	if not saw.is_empty() and not spent_force:
		var d: Vector3 = saw.dir
		var axis := _flat_edge(d)
		if Engine.get_physics_frames() % 6 == 0:
			for item: Array in still.along(saw.from, d, axis.cross(d).normalized(), 0.35, float(cfg.beam_m)):
				_through(item[1], (saw.from as Vector3) + d * float(item[0]), axis.cross(d).normalized(), axis)
	if coat > 0.0:
		_halve()
	still.step(dt)
	still.step_flying()
	for e: Dictionary in _halved.duplicate():
		e.v += Vector3.DOWN * 9.8 * dt
		e.at += e.v * dt
		if age > float(e.born) + 1.6:
			_halved.erase(e)



func _prepare(h: HitEvent) -> void:
	super(h)
	if not _soft:
		h.set_meta(&"pure_edge", true)
		note("flat")
	else:
		note("ordinary")


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if retired:
		return
	if school == "earth":
		super(school, at, r, energy, from)
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.has_meta(&"blunted"):
				pairs_off(p)
	elif school == "space" and alter(at, r, false):
		note("unbound", at)


func _hunt() -> void:
	# Head-height launch, actual sweep. A shielding hand, solid cover or
	# the target moving away after launch still intercepts the blade.
	var a := hunt + UP * float(cfg.rise_m)
	var nearest := float(cfg.hunt_m)
	var aim := Vector3.INF
	for f: Fighter in others():
		if not _valid(f):
			continue
		var pos := skin_at(f, a)
		if not f is Creature and is_instance_valid(f.head) and not f.head.missing and not f.head.severed:
			pos = f.head.global_position + UP * f.head.half_ext.y * 0.34
		if a.distance_to(pos) < nearest and sees(a, pos):
			nearest = a.distance_to(pos)
			aim = pos
	if aim.is_finite():
		var d := a.direction_to(aim)
		_send(a, d if not d.is_zero_approx() else flat_aim(), 1.0, 0.0, float(cfg.hunt_mps))
		cue("stone_whistle", a)
		note("hunted", aim)
		hunt = Vector3.INF


func landed_edge(f: Fighter, p: VoxelPart, h: HitEvent, res: Dictionary) -> void:
	if not h.has_meta(&"pure_edge"):
		return
	var d := SpellHits.dir_of(h)
	var edge: Vector3 = h.get_meta(&"arc_axis")
	var half := by_size("half_m") * 1.41
	flash_line(h.point, edge, half * 1.6)
	if res.get("pure_through", false):
		note("through_plate", p.part_name)
		cue("brand_clang", h.point)
		_score(f, p, h.point, d, edge, half)
	if not ClothLayer.on():
		return
	var surf := ClothLayer.surface(p)
	if surf == null:
		return
	var inv := p.global_basis.orthonormalized().inverse()
	var op := ClothLayer.current._op(f, surf, "slit", {
		"c": ClothLayer._q3(p.to_local(h.point)), "ld": ClothLayer._q3(inv * d),
		"n": ClothLayer._q3(inv * edge.cross(d).normalized()), "a": ClothLayer._q3(inv * edge),
		"len": half * 2.0, "wd": float(cfg.cut_w), "d": float(cfg.plane_w) * 2.0})
	if int(op.get("_opened", 0)) > 0:
		note("straight_seam", p.part_name)


func _score(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, e: Vector3, half: float) -> void:
	# Trim only live cells in the same narrow plane on the incoming face.
	var normal := d.cross(e).normalized()
	var n := 0
	var bits_ := []
	f._tuck_hold += 1
	for ad: Dictionary in p.get_meta(&"armor", []):
		if String(ad.mat) in ["stone", "ice"] or (Fighter._cosmetic(ad.id) and not String(ad.id).begins_with("hat_wizard_")):
			continue
		for i in ad.on.size():
			if ad.on[i] == 0:
				continue
			var offset := p.to_global(ad.pts[i]) - at
			if absf(offset.dot(e)) > half or absf(offset.dot(normal)) > float(cfg.plane_w) * f.S:
				continue
			if offset.dot(d) < -0.21 * f.S or offset.dot(d) > 0.04 * f.S:
				continue
			f._knock_plate(p, ad, i, d, 0.0, true, bits_)
			n += 1
	f._tuck_end()
	if not bits_.is_empty():
		Chunk.spawn(p, bits_, d * 0.84 + UP * 0.53)
	if n > 0:
		f.armor_changed()
		note("scored_cells", n)


func paint(out: Array) -> void:
	super(out)
	CutArt.planes(out, self)
