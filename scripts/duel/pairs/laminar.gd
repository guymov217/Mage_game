extends "res://scripts/duel/pairs/sluice.gd"
## Bound water costs one bolt per body. Its tail keeps the incident direction
## and only the first body is transparent to it. Solid cover is never excluded.
const Rod := preload("res://scripts/duel/pairs/laminar_art.gd")
var tails := []
var bars := []
var spring := Vector3.INF
var ring_at := Vector3.INF
var ray := {}
var _next := 0.0
var _disabled := false


func release_look() -> Dictionary:
	return {"chunks": Rod.GLASS, "sparks": Rod.PEARL, "light": Rod.PEARL[1], "n": 8}


func bolt() -> void:
	_launch(ev.tip, ev.aim_dir, 1.0, float(cfg.rod_m))


func burst() -> void:
	for i in range(-1, 2):
		var dir := ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * i)
		_launch(ev.tip, dir, 1.0 / 3.0, float(cfg.burst_m))


func _launch(at: Vector3, d: Vector3, k: float, far: float) -> void:
	var shell := {"frozen": false, "start": at, "range": far, "dir": d}
	var p := throw_body("water", budget * k, _arrive.bind(shell, k), Rod.flying.bind(shell, float(cfg.reach_rod_m)), at, d, float(cfg.rod_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.g = 0.0
	p.drag = Tuning.f("combo.water_arcane.range_falloff")
	p.set_meta(&"water_rod", shell)
	p.can_sever = false
	cue("stone_whistle", at)


func _drop_line(at: Vector3) -> void:
	for i in 12:
		var offset := Vector3.RIGHT.rotated(UP, i * TAU / 12.0) * (0.09 + 0.09 * rnd(i, 4))
		fling(at + offset, Vector3.DOWN * (0.26 + rnd(i, 7)), 0.046, Rod.GLASS[i % 3], 0.42, 0.48, 0.88)


func _arrive(p: SolidPieces.Piece, hit: Dictionary, shell: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	if shell.frozen:
		splash(at, UP, 11, 2.34, 0.084, Rod.PEARL, 0.46)
		note("shattered")
		cue("ice_crack", at)
		return
	_drop_line(at)
	if not hit.body or shell.start.distance_to(at) > float(shell.range):
		return
	var f: Fighter = hit.fighter
	var way: Vector3 = shell.dir
	if not hit_water(f, hit.part, at, way, k, float(cfg.recoil_mps) * sqrt(k)):
		return
	note("front", f.get_instance_id())
	var left := float(shell.range) - at.distance_to(shell.start)
	if left > 0.0:
		tails.append({"pos": at, "dir": way, "left": left, "skip": f, "k": k})
		note("through", at)


func _behind(a: Vector3, b: Vector3, first: Fighter) -> Dictionary:
	var ex: Array[RID] = []
	for f: Fighter in [source, first]:
		if is_instance_valid(f):
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and not p.severed and not p.missing:
					ex.append(p.get_rid())
	var q := PhysicsRayQueryParameters3D.create(a, b, SolidPieces.mask(), ex)
	q.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(q)


func _pierce(first: Fighter, a: Vector3, b: Vector3, d: Vector3, k: float) -> Vector3:
	var h := _behind(a, b, first)
	if h.is_empty():
		return Vector3.INF
	var p := h.collider as VoxelPart
	if is_instance_valid(p) and p.fighter is Fighter:
		var f := p.fighter as Fighter
		if f != first and viable(f):
			var share_ := Tuning.f("combo.payload_share")
			if hit_water(f, p, h.position, d, k * share_, float(cfg.recoil_mps) * share_):
				note("second", f.get_instance_id())
	return h.position


func _follow_tail(q: Dictionary, dt: float) -> void:
	var a: Vector3 = q.pos
	var step := minf(float(q.left), dt * float(cfg.rod_mps))
	var b: Vector3 = a + q.dir * step
	var first: Fighter = q.skip if is_instance_valid(q.skip) else null
	var hit := _pierce(first, a, b, q.dir, q.k)
	q.left -= step
	q.pos = b
	if hit.is_finite() or float(q.left) <= 0.0:
		_drop_line(hit if hit.is_finite() else b)
		tails.erase(q)


func beam() -> void:
	super()
	cue("steam_hiss", ev.tip)


func _jet(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty() or ray.hit.is_empty():
		return
	var f: Fighter = ray.hit.get("fighter")
	if not viable(f) or warded(f, ray.dir, ray.to, "water"):
		return
	var a: Vector3 = ray.to
	var b: Vector3 = ray.from + ray.dir * float(cfg.beam_m)
	if a.distance_squared_to(b) < 0.0001:
		return
	var ready := age >= _next
	if ready:
		_next = age + float(cfg.beat_s)
		hit_water(f, ray.hit.part, a, ray.dir, float(cfg.stream_k), float(cfg.recoil_mps))
		_drop_line(a)
	var end := _pierce(f, a, b, ray.dir, float(cfg.stream_k) if ready else 0.0)
	ray.to = end if end.is_finite() else b


func wall() -> void:
	lasting = true
	posts = row(int(cfg.post_n), spec.radius_m * float(cfg.slab_k))
	cue("orb_seat", ev.lock_point)


func _pane() -> void:
	for f: Fighter in others():
		if not viable(f) or struck.has(f.get_instance_id()):
			continue
		for a: Vector3 in posts:
			if flat_gap(f, a) > float(cfg.post_m):
				continue
			var mid := a + UP * float(cfg.post_h) * 0.53
			var p := brushes(f, mid, float(cfg.post_m)) if f is Creature else f.torso
			if not is_instance_valid(p) or not sees(mid, p.global_position) or absf(mid.y - p.global_position.y) > float(cfg.post_h) * 0.6:
				continue
			var d := flat_aim()
			if d.dot(p.global_position - a) < 0.0:
				d = -d
			if hit_water(f, p, p.global_position, d, 1.0, float(cfg.recoil_mps)):
				_bar(mid, mid + d * 1.14)
			break


func nova() -> void:
	ring_at = source.torso.global_position - UP * 0.19
	cue("rain_blown", ring_at)


func _ring() -> void:
	var k := minf(1.0, age / float(cfg.ring_s))
	for found: Array in near(ring_at, spec.radius_m * k):
		var p: VoxelPart = found[2]
		var d := (p.global_position - ring_at).slide(UP).normalized()
		hit_water(found[0], p, p.global_position, d, 1.0, float(cfg.recoil_mps))
	if k >= 1.0:
		ring_at = Vector3.INF


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, spec.radius_m)
		cue("orb_seat", foot)


func raise() -> void:
	spring = spot_ahead()
	lasting = spring.is_finite()
	if lasting:
		cue("steam_hiss", spring)


func _rise() -> void:
	var from := spring + UP * 0.74
	var best := float(cfg.hunt_m)
	var target := Vector3.INF
	for f: Fighter in others():
		if not viable(f):
			continue
		var mark := skin_at(f, from)
		if from.distance_to(mark) < best and sees(from, mark):
			target = mark
			best = from.distance_to(mark)
	if target.is_finite():
		_bar(spring, from)
		_launch(from, from.direction_to(target), 1.0, float(cfg.rod_m))
		note("risen", spring)
		spring = Vector3.INF


func _bar(a: Vector3, b: Vector3) -> void:
	bars.append({"a": a, "b": b, "until": age + float(cfg.pulse_s)})


func sleeve(f: Fighter, p: VoxelPart, from: Vector3) -> void:
	var d := from.direction_to(p.global_position)
	if hit_water(f, p, p.global_position, d, 1.0, float(cfg.recoil_mps)):
		_bar(from, p.global_position + d * 0.36)
		note("returned", f.get_instance_id())


func advance(dt: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or not _owns_flight(p):
			continue
		var shell: Dictionary = p.get_meta(&"water_rod")
		if p.pos.distance_to(shell.start) > float(shell.range):
			p.state = SolidPieces.GONE
			if shell.frozen:
				_collapse(p.pos, true)
			else:
				_drop_line(p.pos)
	for q: Dictionary in tails.duplicate():
		_follow_tail(q, dt)
	bars = bars.filter(func(x): return age < x.until)
	if _disabled:
		return
	_jet(dt)
	if not posts.is_empty():
		_pane()
	if ring_at.is_finite():
		_ring()
	if spring.is_finite():
		if age > spec.duration_s:
			spring = Vector3.INF
		elif age >= float(cfg.windup_s):
			_rise()
	var f := sprung()
	if f != null:
		var a: Vector3 = trap.at
		var p := leg(f)
		if is_instance_valid(p) and sees(a + UP * 0.14, p.global_position):
			var q := p.global_position
			var d := (flat_aim() * 0.82 + UP).normalized()
			_bar(Vector3(q.x, a.y, q.z), Vector3(q.x, a.y + 1.94, q.z))
			hit_water(f, p, q, d, 1.0, float(cfg.recoil_mps))
		trap.clear()


func running() -> bool:
	return spring.is_finite() or ring_at.is_finite() or not ray.is_empty() or not tails.is_empty() or not bars.is_empty()


func _collapse(at: Vector3, frozen: bool) -> void:
	if frozen:
		splash(at, UP, 12, 2.14, 0.086, Rod.GLASS, 0.41)
		cue("ice_crack", at)
		note("shattered")
	else:
		var foot := ground(at, 7.0)
		deposit(foot, float(cfg.pool_m), float(cfg.pool_s))
		cue("mud_splat", at)
		note("unbound")


func _break(at: Vector3, r: float, frozen: bool) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or not _owns_flight(p) or p.pos.distance_to(at) > r or not sees(at, p.pos):
			continue
		var shell: Dictionary = p.get_meta(&"water_rod")
		if frozen and not shell.frozen:
			shell.frozen = true
			shell.range = p.pos.distance_to(shell.start) + 1.67
			p.vel = p.vel.normalized().rotated(UP, float(cfg.shard_angle)) * float(cfg.shard_mps)
			note("ice_lance")
			cue("ice_crack", at)
		elif not frozen:
			p.state = SolidPieces.GONE
			_collapse(p.pos, false)
	for q: Dictionary in tails.duplicate():
		if at.distance_to(q.pos) <= r and sees(at, q.pos):
			tails.erase(q)
			_collapse(q.pos, frozen)
	for p: Vector3 in posts.duplicate():
		var nearest := Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.post_h))
		if nearest.distance_to(at) <= r:
			posts.erase(p)
			_collapse(nearest, frozen)
	if _disabled:
		return
	var points := [spring, ring_at, trap.get("at", Vector3.INF)]
	if coat > 0.0:
		points.append(source.torso.global_position)
	if not ray.is_empty():
		points.append(Geometry3D.get_closest_point_to_segment(at, ray.from, ray.to))
	for q: Vector3 in points:
		if q.is_finite() and at.distance_to(q) <= r and sees(at, q):
			_collapse(q, frozen)
			_disabled = true
			trap.clear()
			coat = 0.0
			held = -1.0
			ray.clear()
			spring = Vector3.INF
			ring_at = Vector3.INF
			break


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "space":
		_break(at, r, false)


func cold(at: Vector3, r: float) -> void:
	_break(at, r, true)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	for a: Vector3 in posts:
		if near_flat(a, at, float(cfg.post_m)):
			return a
	return Vector3.INF


func clean_up() -> void:
	tails.clear()
	bars.clear()
	ray.clear()
	spring = Vector3.INF
	ring_at = Vector3.INF


func paint(out: Array) -> void: Rod.paint(out, self)
func glows() -> Array: return Rod.glow(self)
