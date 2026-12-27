extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared contact geometry only. Ice leads with a stab, Blood with a wet
## cut. Neither order freezes a limb or gains permission to sever one.
const Art := preload("res://scripts/duel/pairs/red_rime_art.gd")
var shards := []
var etches := []
var posts := []
var jet := {}
var crest := {}
var spire := Vector3.INF
var chill := false
var _next_probe := 0.0
var _pending := 0.0
var _done := {}


func start() -> void:
	chill = spec.subject == "ice"
	lasting = true
	court.hits.landed.connect(_landed)
	court.solid.contacted.connect(_surface)
	super()


func release_look() -> Dictionary:
	var bright := spec.subject == "ice"
	return {"chunks": Art.RIME if bright else Art.RUBY, "sparks": [Art.WHITE, Art.VEIN],
		"light": Art.COLD if bright else Art.ROSE, "shape": "shard", "n": 15}


func bolt() -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body(spec.subject, budget, _met, Art.flying.bind(chill, calm), ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		# The sweep still owns clash, dodge, Ward and props. Spend the
		# one body contact in _touch rather than on both paths.
		p.hits = p.bounces + 1
		p.kind = "stab" if chill else "cut"
		p.can_sever = false
	cue("shard_out" if chill else "mud_out", ev.tip)


func _met(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
	elif hit.get("fighter") != null:
		_touch(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		var foot := ground(hit.at + hit.normal * 0.14, 4.3)
		if foot.is_finite():
			surface_at(foot)
		splash(hit.at, hit.normal, 14, 2.5, 0.063, Art.RIME if chill else Art.RUBY, 0.76)
		cue("ice_crack", hit.at)
		note("splintered", hit.at)


func beam() -> void:
	super()
	cue("shard_out" if chill else "mud_out", ev.tip)
	_lance(0.0)


func _lance(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var f: Fighter = jet.hit.get("fighter")
	if is_instance_valid(f):
		_touch(f, jet.hit.part, jet.hit.at, jet.dir)
	if f == null or not blocked.has(f.get_instance_id()):
		held_over(f, jet.from, jet.to)


func burst() -> void:
	crest = {"a": source.torso.global_position, "r": float(cfg.burst_m), "fan": true, "front": 0.0}
	cue("shard_out", ev.tip)


func nova() -> void:
	crest = {"a": source.torso.global_position, "r": float(cfg.nova_m), "fan": false, "front": 0.0}
	cue("ice_grow", source.torso.global_position)


func _advance(dt: float) -> void:
	var a: Vector3 = crest.a
	var far := minf(float(crest.r), float(crest.front) + dt * float(cfg.wave_mps))
	for q: Array in near(a, far):
		var f: Fighter = q[0]
		if _done.has(f.get_instance_id()):
			continue
		var at := skin_at(f, a)
		var d := a.direction_to(at)
		if a.distance_to(at) < float(crest.front) - 0.35 or not sees(a, at):
			continue
		if crest.fan and d.slide(UP).angle_to(flat_aim()) > deg_to_rad(float(cfg.fan_deg)):
			continue
		_touch(f, q[2], at, d)
	crest.front = far
	if far >= float(crest.r):
		crest.clear()


func wall() -> void:
	for p: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		if sees(ev.tip, p + UP * 0.81):
			posts.append({"at": p, "body": null, "tried": false})
	if not posts.is_empty():
		cue("ice_grow", posts[posts.size() >> 1].at)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, spec.radius_m)
		cue("ice_grow", foot)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.36):
		spire = at
		cue("ground_crack", at)


func _place(post: Dictionary) -> void:
	post.tried = true
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.76, float(cfg.wall_h), 0.26)
	var tr := Transform3D(Basis.looking_at(flat_aim(), UP), post.at + UP * (shape.size.y * 0.5 + 0.035))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = tr
	q.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		_open(post)
		return
	var block := StaticBody3D.new()
	block.collision_layer = VoxelPart.LAYER_WORLD
	block.collision_mask = 0
	var frame := CollisionShape3D.new()
	frame.shape = shape
	block.add_child(frame)
	court.add_child(block)
	block.global_transform = tr
	post.body = block
	surface_at(post.at)


func _open(post: Dictionary) -> void:
	if is_instance_valid(post.body):
		post.body.collision_layer = 0
		post.body.queue_free()
	posts.erase(post)


func _surface(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or p.ward_hit:
		return
	for post: Dictionary in posts.duplicate():
		if is_instance_valid(post.body) and post.body == hit.get("collider") and (p.school == "fire" or float(hit.get("J", 0.0)) > 12.0):
			splash(hit.at, UP, 9, 2.5, 0.058, Art.RIME if chill else Art.RUBY)
			_open(post)
			break


func _probe(at: Vector3, radius: float, solid: bool) -> void:
	var centre := at + UP * 0.82
	for f: Fighter in others():
		if _done.has(f.get_instance_id()) or flat_gap(f, at) > radius:
			continue
		var p := brushes(f, centre, radius) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		var aim := skin_at(f, centre)
		if absf(aim.y - centre.y) > 1.02:
			continue
		var way := flat_aim()
		if way.dot(aim - centre) < 0.0:
			way = -way
		var face := centre + way * (0.16 if solid else 0.0)
		if sees(face, aim) and (not solid or (aim - centre).dot(way) >= 0.12):
			if _touch(f, p, aim, way):
				shards.append({"a": face, "b": aim, "born": age})


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> bool:
	if retired or not home.can_hit(f) or f == source or DuelDodge.passing(f) or (not f is Creature and friend(f)) \
			or not is_instance_valid(p) or p.missing or p.severed or p.fighter != f:
		return false
	var id := f.get_instance_id()
	if _done.has(id):
		return false
	_done[id] = true
	var dir := flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f, dir, at, spec.subject):
		return false
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k), spec.subject, "stab" if chill else "cut")
	if h == null:
		return false
	h.set_meta(&"rime_prick", get_instance_id())
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"depth_k", float(cfg.depth_k))
	eats(h, float(cfg.groove_m) * clampf(sqrt(spec.power), 0.62, 1.0))
	if not chill:
		# The Blood price and power are already present in the paid spec.
		h.wet = float(Grammar.element("blood").wet)
		SpellHits.set_edge(h, dir.cross(UP).normalized() * 0.14)
	before_hit(f, h)
	_pending = age + 0.16
	var flat := dir.slide(UP).normalized()
	var dv := float(cfg.push_mps) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if flat.is_zero_approx() else flat, dv, Art.flash(chill), spec.subject)
	if f is Creature:
		_contact(f, p, h)
	splash(at, UP * 0.28 - dir, 9, 2.1, 0.054, Art.RIME if chill else Art.RUBY, 0.39)
	cue("ice_crack", at)
	note("pierced", p)
	return true


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or f is Creature or h.get_meta(&"rime_prick", 0) != get_instance_id() \
			or res.is_empty() or res.get("blocked", false) or res.get("cocoon", false) or res.get("clot", false):
		return
	_contact(f, p, h)


func _contact(f: Fighter, p: VoxelPart, h: HitEvent) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	if not f is Creature:
		# A frost spot would stiffen the joint in Fire.step. Keep the
		# pale edge attached to the wound without freezing the limb.
		etches.append({"p": p, "local": p.to_local(h.point), "born": age})
		ClothLayer.frost(f, p, h.point, 0.18)
	after_hit(f, p, h)


func before_hit(_f: Fighter, _h: HitEvent) -> void: pass
func after_hit(_f: Fighter, _p: VoxelPart, _h: HitEvent) -> void: pass
func surface_at(_foot: Vector3) -> void: pass
func held_over(_f: Fighter, _from: Vector3, _to: Vector3) -> void: pass


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	shards = shards.filter(func(e): return age - float(e.born) < 0.24)
	etches = etches.filter(func(e): return age - float(e.born) < float(cfg.etch_s))
	if held >= 0.0:
		_lance(dt)
	else:
		jet.clear()
	if not crest.is_empty():
		_advance(dt)
	if age >= spec.duration_s:
		for post: Dictionary in posts.duplicate():
			_open(post)
		spire = Vector3.INF
	var f := sprung(true)
	if f != null:
		var at: Vector3 = trap.at
		var p := leg(f) if not f is Creature else brushes(f, at + UP * 0.48, float(trap.r) + 0.42)
		if is_instance_valid(p) and sees(at + UP * 0.12, p.global_position):
			_touch(f, p, p.global_position, p.global_position - at)
			trap.clear()
	if age < _next_probe:
		return
	_next_probe = age + float(cfg.probe_s)
	if age >= float(cfg.arm_s):
		for post: Dictionary in posts.duplicate():
			_probe(post.at, float(cfg.gate_m), is_instance_valid(post.body))
			if not post.tried and age >= float(cfg.wall_s):
				_place(post)
	if spire.is_finite() and age >= float(cfg.raise_s):
		_probe(spire, float(cfg.reach_m), false)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.state = SolidPieces.GONE
			note("melted", p.pos)
	for post: Dictionary in posts.duplicate():
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at, post.at, post.at + UP * float(cfg.wall_h))) <= r:
			_open(post)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
	if spire.is_finite() and at.distance_to(Geometry3D.get_closest_point_to_segment(at, spire, spire + UP * 2.0)) <= r:
		spire = Vector3.INF


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if spire.is_finite() and near_flat(spire, at, float(cfg.reach_m)):
		return spire
	for post: Dictionary in posts:
		if near_flat(post.at, at, float(cfg.gate_m)):
			return post.at
	return Vector3.INF


func busy() -> bool:
	return not posts.is_empty() or spire.is_finite() or not crest.is_empty() or not shards.is_empty() or not etches.is_empty() or age < _pending


func retire() -> void:
	super()
	for post: Dictionary in posts.duplicate():
		_open(post)
	trap.clear()
	jet.clear()
	crest.clear()
	shards.clear()
	etches.clear()
	coat = 0.0
	held = -1.0
	spire = Vector3.INF
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	for post: Dictionary in posts.duplicate():
		_open(post)
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return Art.glows(self)
