extends "res://scripts/duel/pairs/razor.gd"
## The line is a floor projection of a real sweep. Its only force is
## perpendicular. No phantom follow-up cut and no spare damage pool.
const Gold := preload("res://scripts/duel/pairs/weight_edge.gd")
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
var lines := []
var pulled := {}
var drawing_in := {}
var stones := {}
var _amassed := {}
var _foot := Vector3.INF
var _ray_tip := Vector3.INF
var _scan := 0.0
var _next_march := 0.0


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return Gold.look()


func _drawing() -> Callable:
	return Gold.flying


func _impact_colors() -> Array:
	return Gold.PALE


func _flash() -> Dictionary:
	return Gold.print_of()


func _enemy(f: Fighter) -> bool:
	if retired or not home.can_hit(f) or f == source or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		return not _allied_summon(f)
	return not friend(f)


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if not retired and coat > 0.0 and is_instance_valid(sleeve):
		note("shed")
	super(h, sleeve)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not _enemy(f) or not is_instance_valid(p) or p.missing or p.severed or SpellHits.turned_by_ice(p, "cut", "blades"):
		return
	var before := left_for(f)
	super(f, p, at, way, k, turn)
	if left_for(f) < before:
		note("pressure", f.get_instance_id())
		if spec.form == "imbue":
			note("returned", f.get_instance_id())
			_line(feet_point(), at)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if retired or not hit.get("first", false):
		return
	if not p.ward_hit and not hit.get("curtain", false) and not p.has_meta(&"blunted"):
		_line(p.get_meta(&"range_from"), hit.at - hit.dir * 0.034)
	super(p, hit, k, turn)


func _line(from: Vector3, to: Vector3) -> void:
	if lines.size() >= int(cfg.seam_cap) or not from.is_finite() or not to.is_finite():
		return
	var a := ground(from)
	var b := ground(to)
	if not a.is_finite() or not b.is_finite() or a.distance_to(b) < 0.09 or absf(a.y - b.y) > 0.34:
		return
	# A flight over a waist-high obstacle cannot pull legs through it.
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + UP * 0.15, b + UP * 0.15, MASK))
	if not hit.is_empty():
		b = ground(hit.position + hit.normal * 0.08)
		if not b.is_finite() or a.distance_to(b) < 0.09:
			return
	var axis := (b - a).slide(UP).normalized()
	if axis.is_zero_approx():
		return
	var q := {"a":a, "b":b, "side":axis.cross(UP), "until":age + Tuning.f("combo.crease.duration_s")}
	lines.append(q)
	if not told.has("ridge"):
		cue("charge_hum_rise", a.lerp(b, 0.5))
	note("ridge", a)


func _nearest(at: Vector3) -> Dictionary:
	var width := Tuning.f("combo.crease.width_m") * 0.5
	var best := INF
	var pick := {}
	for q: Dictionary in lines:
		var centre := Geometry3D.get_closest_point_to_segment(at, q.a, q.b)
		var offset := (centre - at).slide(UP)
		var distance := offset.length()
		if distance > width or distance >= best or absf(centre.y - at.y) > 0.94:
			continue
		var side: Vector3 = q.side
		# The endcaps cannot haul a body along the cut.
		var normal := side * offset.dot(side)
		if normal.length() > 0.024:
			best = distance
			pick = {"line":q, "toward":normal, "at":centre}
	return pick


func _unhook(id: int) -> void:
	if drawing_in.has(id):
		drawing_in.erase(id)
		note("released", id)


func _seek() -> void:
	if spec.form == "imbue":
		return
	for f: Fighter in others():
		var id := f.get_instance_id()
		if pulled.has(id) or not _enemy(f) or f.in_air() or Knockback.guarded(f) or is_instance_valid(f.grabbed_by):
			continue
		if f is Creature and ((f as Creature).boss or (f as Creature).reactor().guarded()):
			continue
		var at := ground(f.torso.global_position, 2.4)
		if not at.is_finite():
			continue
		var p := _nearest(at)
		if p.is_empty() or not sees(at + UP * 0.24, p.at + UP * 0.24):
			continue
		var side: Vector3 = p.line.side
		if absf(f.last_move.dot(side)) >= 0.71 or absf(f.torso.linear_velocity.dot(side)) >= float(cfg.escape_mps):
			continue
		var span := minf(float(cfg.pull_s), float(p.line.until) - age) * clampf(float(home.room.dazes(f)), 0.0, 1.0)
		pulled[id] = true
		if span >= 0.06 and Tuning.i("combo.zone_control_hits") > 0 and RuneTrap.claim_control(f, span):
			drawing_in[id] = {"f":f, "q":p.line, "end":age + span}
			note("caught", id)


func _haul(id: int, dt: float) -> void:
	var hold_: Dictionary = drawing_in[id]
	var q: Dictionary = hold_.q
	if age >= float(hold_.end) or not is_instance_valid(hold_.f):
		_unhook(id)
		return
	var f: Fighter = hold_.f
	if not _enemy(f) or Knockback.guarded(f) or f.in_air() or is_instance_valid(f.grabbed_by):
		_unhook(id)
		return
	var side: Vector3 = q.side
	var at := f.torso.global_position
	var centre := Geometry3D.get_closest_point_to_segment(at, q.a, q.b)
	var delta := (centre - at).slide(UP)
	if delta.length() > Tuning.f("combo.crease.width_m") * 0.5 or absf(f.last_move.dot(side)) > 0.71 or not sees(at, centre + UP * 0.21):
		_unhook(id)
		return
	var v := f.torso.linear_velocity.slide(UP)
	var cap := float(cfg.draw_mps) * clampf(spec.power * Tuning.f("combo.payload_share"), 0.24, 1.0)
	var target := side * clampf(delta.dot(side) * 4.17, -cap, cap)
	# Tangential motion is only resisted, never generated.
	target += v.slide(side) * Tuning.f("combo.min_move_mult")
	if not carry(f, target, float(cfg.accel), dt):
		_unhook(id)


func _find_stones() -> void:
	for item: Node in get_tree().get_nodes_in_group(&"ammo"):
		if _amassed.size() >= mini(int(cfg.stone_n), Tuning.i("duel.loose_pieces_cap")):
			break
		var id := item.get_instance_id()
		if _amassed.has(id) or not Cargo.available(self, item):
			continue
		var b := item as Breakable.Piece
		var q := _nearest(b.global_position)
		if q.is_empty() or not Cargo.clear(self, b.global_position, q.at + UP * 0.09, b):
			continue
		b.set_meta(Cargo.TAG, get_instance_id())
		b.remove_from_group(&"ammo")
		b.freeze = false
		b.sleeping = false
		b.age = 0.0
		b.still = 0.0
		b.set_physics_process(true)
		_amassed[id] = true
		stones[id] = {"b":b, "q":q.line}
		note("stone", b)


func _settle(id: int) -> void:
	var b: Variant = stones[id].b
	stones.erase(id)
	if not is_instance_valid(b) or b.get_meta(Cargo.TAG, 0) != get_instance_id():
		return
	b.remove_meta(Cargo.TAG)
	b.linear_velocity = Vector3.DOWN * maxf(0.0, -b.linear_velocity.y)
	b.angular_velocity = Vector3.ZERO
	if not b.is_in_group(&"ammo"):
		b.add_to_group(&"ammo")
	note("settled", b)


func _ridge(id: int, dt: float) -> void:
	var e: Dictionary = stones[id]
	if not is_instance_valid(e.b) or e.b.get_meta(Cargo.TAG, 0) != get_instance_id() or age >= float(e.q.until):
		_settle(id)
		return
	var b: Breakable.Piece = e.b
	var side: Vector3 = e.q.side
	var at := b.global_position
	var to := Geometry3D.get_closest_point_to_segment(at, e.q.a, e.q.b)
	var gap := side.dot(to - at)
	if absf(gap) < 0.056 or not Cargo.clear(self, at, to + UP * 0.12, b) or b.freeze:
		_settle(id)
		return
	var speed := float(cfg.ridge_mps)
	var v := clampf(gap * 7.1, -speed, speed)
	var dv := (side * v - b.linear_velocity.slide(UP)).limit_length(dt * 23.0)
	b.apply_central_impulse(dv * b.mass)


func _curtain() -> void:
	if age >= float(cfg.arm_s):
		super()


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if coat > 0.0:
		var feet := feet_point()
		if not _foot.is_finite():
			_foot = feet
		if feet.distance_to(_foot) >= float(cfg.step_m) and age >= _next_march:
			_line(_foot, feet)
			_foot = feet
			_next_march = age + 0.17
		if is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
			_razor_reply = coat_grab(source.grabbed_by, source.torso.global_position)
			coat = 0.0
			note("shed")
	var spot: Vector3 = trap.get("at", Vector3.INF)
	var ring_centre := fan
	var tracing := held >= 0.0 and age >= _next
	if not posts.is_empty() and age >= float(cfg.arm_s) and age <= spec.duration_s and not told.has("ridge"):
		_line(posts.front(), posts.back())
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.has_meta(&"range_from") and not p.ward_hit and not p.has_meta(&"blunted"):
			var a: Vector3 = p.get_meta(&"range_from")
			if a.distance_to(p.pos) >= float(cfg.burst_m if spec.form == "burst" else cfg.air_m):
				_line(a, p.pos)
				p.state = SolidPieces.GONE
	super(dt)
	if tracing and not saw.is_empty() and not saw.hit.get("ward", false):
		if not _ray_tip.is_finite() or _ray_tip.distance_to(saw.to) >= float(cfg.step_m):
			_line(saw.from, saw.to)
			_ray_tip = saw.to
	if spot.is_finite() and trap.is_empty() and told.has("sprung"):
		var side := flat_aim().cross(UP) * 1.33
		_line(spot - side, spot + side)
	if ring_centre.is_finite() and not fan.is_finite():
		var around := ring(12, spec.radius_m, ring_centre)
		for i in around.size():
			_line(around[i], around[(i + 1) % around.size()])
	lines = lines.filter(func(q): return age < float(q.until))
	if age >= _scan and not lines.is_empty():
		_scan = age + float(cfg.next_s)
		_seek()
		_find_stones()
	for id: int in drawing_in.keys():
		_haul(id, dt)
	for id: int in stones.keys():
		_ridge(id, dt)


func felt(school: String, at: Vector3, r: float, energy: float, away: Vector3) -> void:
	if retired:
		return
	super(school, at, r, energy, away)
	if school == "levitation":
		for f: Fighter in others():
			if brushes(f, at, r) != null:
				pulled[f.get_instance_id()] = true
				_unhook(f.get_instance_id())


func hazard(at: Vector3) -> Vector3:
	var close := _nearest(at)
	return super(at) if close.is_empty() or spec.form == "imbue" else close.at


func busy() -> bool:
	return super() or not stones.is_empty() or not lines.is_empty() or not drawing_in.is_empty()


func retire() -> void:
	super()
	for id: int in stones.keys():
		_settle(id)
	lines.clear()
	drawing_in.clear()
	_razor_reply.clear()
	posts.clear()
	stuck.clear()
	saw.clear()
	hunt = Vector3.INF
	fan = Vector3.INF
	held = -1.0
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	for id: int in stones.keys():
		_settle(id)
	super()


func paint(out: Array) -> void:
	Art.paint(self, out, false)
	for q: Dictionary in lines:
		Gold.line(out, q, age)
	var rise := clampf(age / float(cfg.arm_s), 0.0, 1.0)
	for a: Vector3 in posts:
		for i in 3:
			var p := a + UP * (0.21 + 0.56 * i * rise)
			var axis := flat_aim().cross(UP).rotated(UP, age * 2.1 + i)
			Gold.edge(out, p, UP, axis, 0.283, age)
			for j in 6:
				out.append(VoxelShape.cube(p - UP * 0.087 * j, 0.093, Gold.ORCHID, 0.78))
