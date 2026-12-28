extends "res://scripts/duel/pairs/wind_weight.gd"
## A moving front gives a pressure blow. The second stage accelerates
## sideways under a constant field, independent of the drawing's power.
## Only a real reported contact can spend the reserved crash momentum.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
var wind: Gale
var falling := {}
var loose := {}
var _moved := {}
var rubble := {}
var _read_at := 0.0


func start() -> void:
	wind = Gale.new(self, float(cfg.wind_mps))
	super()


func duration() -> float: return Tuning.f("combo.topple.s")


func bolt() -> void:
	wind.blow(ev.tip, ev.aim_dir, float(cfg.cone_deg), float(cfg.reach_m), float(cfg.front_s))
	cue("hand_out", ev.tip)


func burst() -> void:
	wind.blow(source.torso.global_position, flat_aim(), float(cfg.fan_deg), float(cfg.burst_m), float(cfg.front_s))
	_sweep_stone(feet_point() + UP * 0.46, float(cfg.burst_m), true)
	cue("rock_roll", ev.tip)


func nova() -> void:
	wind.blow(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m), float(cfg.front_s))
	cue("rock_roll", ev.tip)


func channel(ray: Dictionary) -> void:
	var far: float = minf(float(cfg.beam_m), ray.from.distance_to(ray.to) + 0.52)
	wind.blow(ray.from, ray.dir, float(cfg.lane_deg), far, float(cfg.front_s))


func site(at: Vector3, radius: float, kind: String) -> void:
	var delay := 0.0 if kind == "rune" else float(cfg.arm_s)
	gates.append({"at":at, "r":radius, "kind":kind, "due":age + delay, "until":age + delay + (float(cfg.gate_s) if kind == "wall" else 0.33)})
	cue("charge_hum_rise", at)


func _toward_wall(f: Fighter) -> Vector3:
	var at := f.torso.global_position
	var aim := flat_aim()
	var best := float(cfg.seek_m)
	for i in 16:
		var d := flat_aim().rotated(UP, i * TAU / 16.0)
		var ray := PhysicsRayQueryParameters3D.create(at, at + d * best, MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and absf(hit.normal.y) < 0.41:
			best = at.distance_to(hit.position)
			aim = d
	return aim


func _crossings() -> void:
	for q: Dictionary in gates.duplicate():
		if age >= float(q.until):
			gates.erase(q)
			continue
		if age < float(q.due):
			continue
		var point: Vector3 = q.at + UP * 0.94
		for item: Array in near(point, float(q.r)):
			var f: Fighter = item[0]
			if not ready_for(f) or struck.has(f.get_instance_id()):
				continue
			var d := flat_aim()
			if q.kind == "rune":
				d = _toward_wall(f)
			elif q.kind == "raise":
				d = (f.torso.global_position - point).slide(UP).normalized()
			if pressure(f, point, d, 1.0):
				note("crossed", f)


func _catch_front() -> void:
	for g: Dictionary in wind.gusts:
		for f: Fighter in others():
			if not ready_for(f) or struck.has(f.get_instance_id()):
				continue
			for at: Vector3 in meets_at(f, g.from, g.dir, float(g.far)):
				var sample := wind.at(g, at)
				if float(sample[0]) <= 0.0 or not sees(g.from, at):
					continue
				var d: Vector3 = sample[1] if g.ring else g.dir
				var k := lerpf(0.72, 1.0, clampf(float(sample[0]), 0.0, 1.0))
				if pressure(f, g.from, d.slide(UP), k):
					note("crossed", f)
				break


func begin(f: Fighter, axis: Vector3, span: float) -> void:
	var id := f.get_instance_id()
	var cap := minf(float(home.room.limits().dv_mps), Tuning.f("combo.max_push"))
	if cap < 0.1:
		return
	if not f is Creature:
		f.fall(span)
		if f.state != "down":
			return
	else:
		var a := f as Creature
		a.stagger = maxf(a.stagger, span * 0.61)
	var now := f.torso.global_position
	falling[id] = {"f":f, "at":now, "way":axis, "v":0.0, "end":age + span,
		"cap":cap, "peak":0.0, "gain":0.0, "born":age, "span":span}
	note("tipped", f)


func _contact(s: Dictionary) -> bool:
	var f: Fighter = s.f
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed or not part.is_inside_tree():
			continue
		var body := PhysicsServer3D.body_get_direct_state(part.get_rid())
		if body == null:
			continue
		for i in body.get_contact_count():
			var wall := body.get_contact_collider_object(i) as CollisionObject3D
			if not is_instance_valid(wall) or wall.is_queued_for_deletion() or not (wall.collision_layer & MASK):
				continue
			var normal := body.get_contact_local_normal(i).normalized()
			var head_on: float = -normal.dot(s.way)
			if head_on <= 0.48 or absf(normal.y) >= 0.51:
				continue
			var speed := minf(float(s.cap), float(s.peak)) * head_on
			if speed < float(cfg.safe_mps) or float(s.gain) < 0.29:
				note("braced", part)
				return true
			if body.linear_velocity.dot(normal) <= -0.45 * speed and body.get_contact_impulse(i).length() <= 0.01:
				continue
			var amount := clampf(speed / float(s.cap), 0.0, 1.0)
			var at := body.get_contact_collider_position(i)
			var h := blow(f, part, at, normal, budget * float(cfg.crash_k) * amount * amount, "gravity")
			if h != null:
				h.set_meta(&"school_trial", true)
				h.set_meta(&"bone_safe", true)
				eats(h, float(cfg.pit_m) * amount * 0.69)
				splash(at, normal, 13, 2.01, 0.073, StormArt.CHIPS, 0.56)
				cue("rock_knock", at)
				note("crash", {"at":at, "speed":speed, "part":part, "wall":wall})
			return true
	return false


func _fall_side(id: int, dt: float) -> void:
	var s: Dictionary = falling[id]
	var f: Fighter = s.f if is_instance_valid(s.f) else null
	if not ready_for(f) or age > float(s.end) or lifted.has(id) or (not f is Creature and f.state != "down") or is_instance_valid(f.grabbed_by):
		falling.erase(id)
		return
	if f is Creature and (f as Creature).reactor().guarded():
		falling.erase(id)
		return
	var axis: Vector3 = s.way
	var displacement := (f.torso.global_position - (s.at as Vector3)).slide(UP)
	var along := Knockback.com_velocity(f).dot(axis)
	s.peak = maxf(along, float(s.peak) - dt * 7.8)
	if displacement.length() >= Tuning.f("combo.max_push") or _contact(s):
		falling.erase(id)
		return
	# No positional override. Every free body receives the same change
	# in speed, with a small shoulder bias to turn the robe over.
	var room := maxf(0.0, float(s.cap) - maxf(0.0, along))
	var change := minf(room, float(cfg.gravity) * dt * minf(1.0, float(home.room.yields(f))))
	s.gain = float(s.gain) + change
	s.v = clampf(along + change, 0.0, float(s.cap))
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
			var tilt := clampf((p.global_position.y - f.torso.global_position.y) * 0.37, -0.18, 0.18)
			p.apply_central_impulse(axis * change * (1.0 + tilt) * p.mass)
	if change > 0.0 and age - float(s.born) >= 0.073 and not told.has("accelerated"):
		note("accelerated", s.v)


func _available(p: SolidPieces.Piece) -> bool:
	return p.state in [SolidPieces.REST, SolidPieces.LOOSE] and not p.energy and not p.ward_hit and p.fade_s <= 0.0 and p.cast != cast_id and not _moved.has(p.id)


func _take(p: SolidPieces.Piece, axis: Vector3) -> void:
	if _moved.size() >= int(cfg.rubble_n) or axis.is_zero_approx():
		return
	_moved[p.id] = true
	p.hits = 1
	p.bounces = 0
	p.ground = false
	p.rest_t = 0.0
	p.state = SolidPieces.LOOSE
	loose[p.id] = {"p":p, "way":axis.normalized(), "at":p.pos, "end":age + duration()}
	note("skating", p.id)


func _sweep_stone(at: Vector3, radius: float, outward: bool) -> void:
	# Loose physical scenery stays owned by Breakable. No changes to
	# freeze, ammo, collision layers or another spell's cargo lease.
	for node: Node in get_tree().get_nodes_in_group(&"ammo"):
		var b := node as Breakable.Piece
		if _moved.size() >= int(cfg.rubble_n):
			break
		if not loose_chunk(b) or _moved.has(b.get_instance_id()):
			continue
		var way := Vector3.ZERO
		var pos := b.global_position
		if outward and (coat <= 0.0 or b.linear_velocity.y < -0.17) and at.distance_to(pos) <= radius and open_line(at, pos, b):
			way = (pos - at).slide(UP)
		else:
			for g: Dictionary in wind.gusts:
				var w := wind.at(g, pos)
				if float(w[0]) > 0.0 and open_line(g.from, pos, b):
					way = (w[1] as Vector3).slide(UP)
					break
		if not way.is_zero_approx():
			var id := b.get_instance_id()
			_moved[id] = true
			rubble[id] = {"p":b, "way":way.normalized(), "at":pos, "end":age + duration()}
			note("rubble", id)
	for p: SolidPieces.Piece in court.solid.pieces:
		if not _available(p) or at.distance_to(p.pos) > radius or not sees(at, p.pos):
			continue
		if outward and not (coat > 0.0 and p.vel.y >= -0.17):
			_take(p, (p.pos - at).slide(UP))
	for p: SolidPieces.Piece in court.solid.pieces:
		if not _available(p):
			continue
		for g: Dictionary in wind.gusts:
			var w := wind.at(g, p.pos)
			if float(w[0]) > 0.0 and sees(g.from, p.pos):
				_take(p, (w[1] as Vector3).slide(UP))
				break


func _loose(dt: float) -> void:
	for id: int in rubble.keys():
		var r: Dictionary = rubble[id]
		var b: Breakable.Piece = r.p if is_instance_valid(r.p) else null
		if not loose_chunk(b) or age >= float(r.end) or b.global_position.distance_to(r.at) >= Tuning.f("combo.max_push"):
			rubble.erase(id)
			continue
		var space := maxf(0.0, Tuning.f("combo.max_push") - b.linear_velocity.dot(r.way))
		b.apply_central_impulse((r.way as Vector3) * minf(space, float(cfg.gravity) * dt) * b.mass)
	for id: int in loose.keys():
		var r: Dictionary = loose[id]
		var p: SolidPieces.Piece = r.p
		if age >= float(r.end) or p.state not in [SolidPieces.LOOSE, SolidPieces.REST] or p.pos.distance_to(r.at) > Tuning.f("combo.max_push"):
			loose.erase(id)
			continue
		var along := p.vel.dot(r.way)
		p.vel += (r.way as Vector3) * minf(maxf(0.0, Tuning.f("combo.max_push") - along), float(cfg.gravity) * dt)
		p.state = SolidPieces.LOOSE


func advance(dt: float) -> void:
	wind.step(dt)
	_catch_front()
	if age >= _read_at:
		_read_at = age + float(cfg.read_s)
		_crossings()
		if coat > 0.0 or not wind.gusts.is_empty():
			_sweep_stone(source.torso.global_position, float(cfg.coat_m), coat > 0.0)
	for id: int in falling.keys():
		_fall_side(id, dt)
	_loose(dt)


func interrupt(_at: Vector3, _r: float) -> void:
	for id: int in lifted:
		if not falling.has(id):
			continue
		var s: Dictionary = falling[id]
		var f: Fighter = s.f if is_instance_valid(s.f) else null
		if f != null and not f is Creature and f.state == "down" and absf(f.down_timer - (float(s.end) - age)) <= 0.03:
			f.down_timer = 0.0
		falling.erase(id)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school != "earth":
		return
	for g: Dictionary in wind.gusts.duplicate():
		if float(wind.at(g, at)[0]) > 0.0 and sees(g.from, at):
			wind.gusts.erase(g)
			note("stopped", at)
	for q: Dictionary in gates.duplicate():
		if at.distance_to(q.at + UP * 0.47) <= float(q.r) + r:
			gates.erase(q)
			note("stopped", at)


func active() -> bool:
	return not wind.gusts.is_empty() or not falling.is_empty() or not loose.is_empty() or not rubble.is_empty()


func retire() -> void:
	super()
	wind.gusts.clear()
	falling.clear()
	loose.clear()
	rubble.clear()
