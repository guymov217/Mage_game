extends "res://scripts/duel/pairs/pair_forms.gd"
## Two orders of the same ingredients. This is the transport, contact
## and cover. The pin and the sheath each own their controls and timers.
const Art := preload("res://scripts/duel/pairs/bound_ice_art.gd")
const Palm := preload("res://scripts/duel/pairs/searing_lips.gd")
var spikes := false
var jet := {}
var posts := []
var front := {}
var marks := {}
var _seen := {}
var _posts_at := 0.0
var _await_hits := 0.0
var _disarmed := false


func start() -> void:
	lasting = true
	spikes = spec.subject == "ice"
	court.hits.landed.connect(_landed)
	court.solid.contacted.connect(_knock)
	super()


func release_look() -> Dictionary:
	var cold := spec.subject == "ice"
	return {"chunks": Art.COLD if cold else Art.CLEAR, "light": Art.FROST if cold else Art.WHITE,
		"sparks": [Art.WHITE, Art.BLUE], "shape": "scale" if cold else "block", "n": 13}


func bolt() -> void:
	_launch(ev.aim_dir, 1.0)
	cue("shard_out" if spikes else "orb_seat", ev.tip)


func burst() -> void:
	for i in [-1, 0, 1]:
		var axis := flat_aim().cross(UP)
		# A sloping rake can catch the cuff and hem on the same foe.
		if spikes:
			axis = (axis + UP * 1.56).normalized()
		_launch((ev.aim_dir + axis * tan(deg_to_rad(float(cfg.burst_deg))) * float(i)).normalized(), 1.0 / 3.0)
	cue("shard_out" if spikes else "orb_seat", ev.tip)


func _launch(dir: Vector3, k: float) -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body(spec.subject, budget * k, _impact.bind(k), Art.flight.bind(spikes, calm), ev.tip, dir, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.kind = "stab" if spikes else "blunt"
		p.mass_kg = float(cfg.body_kg) * k
		p.heat = -1.0 if spikes else 0.0
		p.can_sever = false
		p.set_meta(&"bound_share", k)


func _impact(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif is_instance_valid(hit.get("fighter")):
		_touch(hit.fighter, hit.part, hit.at, hit.dir, k)
	else:
		splash(hit.at, hit.normal, 12, 2.7, 0.051, Art.COLD, 0.35, 0.81)
		cue("ice_crack", hit.at)
		note("cover", hit.at)


func beam() -> void:
	super()
	_channel(0.0)
	cue("ice_grow", ev.tip)


func _channel(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or _disarmed:
		return
	var f: Fighter = jet.hit.get("fighter")
	if not _allowed(f):
		return
	if not struck.has(f.get_instance_id()) and not marks.has(f.get_instance_id()):
		_touch(f, jet.hit.part, jet.hit.at, jet.dir, 1.0)
	elif marks.has(f.get_instance_id()) and (friend(f) or not warded(f, jet.dir, jet.to, spec.subject)):
		drive(marks[f.get_instance_id()], jet.hit.part, dt)


func nova() -> void:
	front = {"at": source.torso.global_position, "r": 0.0}
	cue("shard_out" if spikes else "ice_grow", front.at)


func _wave(dt: float) -> void:
	var at: Vector3 = front.at
	var r := minf(float(cfg.nova_m), float(front.r) + dt * float(cfg.wave_mps))
	for q: Array in near(at, r):
		var point := skin_at(q[0], at)
		# near() admits a beast via the true box surface, but q[1]
		# is only the lower bound of its enclosing sphere.
		var distance := at.distance_to(point) if q[0] is Creature else float(q[1])
		if distance >= float(front.r) - 0.21:
			_touch(q[0], q[2], point, point - at, 1.0)
	front.r = r
	if r >= float(cfg.nova_m):
		front.clear()


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.23):
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func _spring() -> void:
	if trap.is_empty() or age < float(trap.arm):
		return
	# Never spend a trap on a dodger or let one idle friend permanently
	# suppress the scan for an enemy standing on the same plate.
	for f: Fighter in others():
		if not _allowed(f) or f.in_air() or flat_gap(f, trap.at) > float(trap.r):
			continue
		if trap.get("heel", 0) != f.get_instance_id():
			trap["heel"] = f.get_instance_id()
			return
		var at: Vector3 = trap.at
		var p := brushes(f, at + UP * 0.34, float(trap.r) + 0.36) if f is Creature else leg(f)
		if not _live(p) or not sees(at + UP * 0.13, p.global_position):
			continue
		trap.clear()
		note("sprung", f)
		_touch(f, p, p.global_position, p.global_position - at, 1.0)
		return
	trap.erase("heel")


func wall() -> void:
	for foot: Vector3 in row(int(cfg.post_n), float(cfg.half_m)):
		_add_post(foot)
	if not posts.is_empty():
		cue("ice_grow", posts[posts.size() >> 1].at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		_add_post(at)
		cue("chunk_rise", at)


func _add_post(at: Vector3) -> void:
	if sees(ev.tip, at + UP * 0.75):
		posts.append({"at": at, "body": null, "plain": false, "shut": false})


func _shut(post: Dictionary) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(cfg.post_w), float(cfg.post_h), 0.4)
	var tr := Transform3D(Basis.looking_at(flat_aim(), UP), post.at + UP * (0.044 + shape.size.y * 0.5))
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = shape
	test.transform = tr
	test.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(test, 1).is_empty():
		_drop(post)
		return
	var frame := CollisionShape3D.new()
	frame.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.add_child(frame)
	court.add_child(body)
	body.global_transform = tr
	post.body = body
	post.shut = true


func _drop(post: Dictionary) -> void:
	if is_instance_valid(post.body):
		post.body.collision_layer = 0
		post.body.queue_free()
	posts.erase(post)


func _zone(post: Dictionary) -> void:
	var at: Vector3 = post.at + UP * 0.92
	var reach := float(cfg.rise_m) if spec.form == "raise" else 0.89
	for f: Fighter in others():
		if not _allowed(f) or struck.has(f.get_instance_id()) or marks.has(f.get_instance_id()) or flat_gap(f, at) > reach:
			continue
		var limb := brushes(f, at, reach + 0.37) if f is Creature else f.torso
		if spec.form == "wall" and not f is Creature:
			var fore := Palm.hand(f, at)
			if _live(fore) and at.distance_to(fore.global_position) <= 0.88:
				limb = fore
		if not _live(limb):
			continue
		var point := skin_at(f, at) if f is Creature else limb.global_position
		var offset := point - at
		if absf(offset.y) > 1.16:
			continue
		var face := flat_aim() if offset.dot(flat_aim()) > 0.0 else -flat_aim()
		var start := at + face * 0.215 if post.shut else at
		if sees(start, point):
			_touch(f, limb, point, point - start, 1.0, post)


func _knock(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first", false):
		return
	for post: Dictionary in posts.duplicate():
		if not is_instance_valid(post.body) or post.body != hit.get("collider"):
			continue
		if p.school in ["space", "fire"]:
			return # UniquePairs.touch delivers the counter in one place.
		if post.plain:
			_drop(post)
			note("shattered", hit.at)
			cue("ice_crack", hit.at)
		else:
			note("ring", hit.at)
			cue("orb_seat", hit.at)
		return


func imbue() -> void:
	set_coat(_shed)
	arm()
	cue("ice_grow", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not _live(p):
		return
	if not told.has("shed"):
		splash(p.global_position, UP, 7, 1.62, 0.042, Art.CLEAR, 0.53, 0.74)
		note("shed", p)
	if h.school == "fire":
		flame(h.point, 0.39)
	elif h.school == "space":
		felt("space", h.point, 0.39, 0.0, h.point)
	else:
		retort(h, p)


static func _live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing and not p.stone


func _allowed(f: Fighter) -> bool:
	return not retired and home.can_hit(f) and f != source and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id()) \
		and (f is Creature or not spikes or not friend(f))


func controls(f: Fighter, seconds: float) -> bool:
	if f is Creature and ((f as Creature).reactor().guarded() or float(home.room.yields(f)) <= 0.0):
		return false
	return (f is Creature or f.state == "stand") and not Knockback.guarded(f) and RuneTrap.claim_control(f, seconds)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, post := {}) -> bool:
	if not _allowed(f) or not _live(p) or p.fighter != f or _seen.has(p.get_instance_id()):
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and (not spikes or spec.form != "burst"):
		return false
	if not f is Creature and friend(f):
		return lend(f, p, at)
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return false
	_seen[p.get_instance_id()] = true
	var h := blow(f, p, at, way, budget * k * float(cfg.hit_k), spec.subject, "stab" if spikes else "blunt")
	if h == null:
		return false
	h.set_meta(&"bound_ice", get_instance_id())
	h.set_meta(&"bound_post", post)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	if spikes:
		h.set_meta(&"wsz", 0.57)
		h.set_meta(&"depth_k", clampf(spec.power, 0.58, 1.22))
	eats(h, float(cfg.gouge_m) * clampf(sqrt(spec.power * k), 0.63, 1.0))
	_await_hits = age + 0.19
	if first:
		var across := way.slide(UP).normalized()
		var dv := float(cfg.push_mps) * clampf(sqrt(spec.power * k), 0.68, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
		pay_off(f, flat_aim() if across.is_zero_approx() else across, dv, Art.pay(spikes), spec.subject)
	if f is Creature:
		bind_part(f, p, h, post)
	cue("impact_ice_body", h.point)
	note("hit", p)
	return true


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not _live(p):
		return
	if h.get_meta(&"bound_ice", 0) != get_instance_id():
		if marks.has(f.get_instance_id()) and h.momentum() > 0.05:
			reaction(marks[f.get_instance_id()], h, p)
		return
	if _allowed(f) and not f is Creature and not res.is_empty() and not res.get("blocked", false) \
			and not res.get("clot", false) and not res.get("cocoon", false):
		bind_part(f, p, h, h.get_meta(&"bound_post"))


func arm() -> void: pass
func retort(_h: HitEvent, _p: VoxelPart) -> void: pass
func lend(_f: Fighter, _p: VoxelPart, _at: Vector3) -> bool: return false
func drive(_m: Dictionary, _p: VoxelPart, _dt: float) -> void: pass
func bind_part(_f: Fighter, _p: VoxelPart, _h: HitEvent, _post: Dictionary) -> void: pass
func reaction(_m: Dictionary, _h: HitEvent, _p: VoxelPart) -> void: pass
func release_mark(_m: Dictionary) -> void: pass
func tend(_dt: float) -> void: pass
func dissolve(_at: Vector3, _r: float, _fire: bool) -> void: pass
func waiting() -> bool: return false


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if not spikes:
		for p: SolidPieces.Piece in thrown:
			if not p.in_flight() or not _owns_flight(p) or p.ward_hit:
				continue
			var hit := meet_friend(p)
			if hit.is_empty():
				continue
			if sees(p.pos, hit.at):
				_impact(p, hit, float(p.get_meta(&"bound_share")))
			else:
				note("cover", hit.at)
	if held >= 0.0:
		_channel(dt)
	else:
		jet.clear()
	if not front.is_empty():
		_wave(dt)
	_spring()
	if age >= _posts_at and not posts.is_empty():
		_posts_at = age + float(cfg.scan_s)
		var arm_s := float(cfg.rise_s if spec.form == "raise" else cfg.arm_s)
		for post: Dictionary in posts.duplicate():
			if age >= spec.duration_s:
				_drop(post)
			elif age >= arm_s:
				if not post.plain:
					_zone(post)
				if not post.shut and age >= arm_s + 0.11:
					_shut(post)
	tend(dt)


func busy() -> bool:
	return not marks.is_empty() or not posts.is_empty() or not front.is_empty() or age < _await_hits or waiting()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for post: Dictionary in posts:
		if not post.plain and near_flat(post.at, at, float(cfg.rise_m) if spec.form == "raise" else 0.89):
			return post.at
	return Vector3.INF


func ice_points() -> Array:
	return posts.map(func(p): return p.at + UP * 0.94)


func _erase(at: Vector3, r: float, fire: bool) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_flight(p) and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			note("melted" if fire else "unbound", p.pos)
	if not trap.is_empty() and trap.at.distance_to(at) <= r + 0.25:
		trap.clear()
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at, jet.from, jet.to).distance_to(at) <= r:
		_disarmed = true
		held = -1.0
		jet.clear()
	for post: Dictionary in posts.duplicate():
		var local := Basis.looking_at(flat_aim(), UP).inverse() * (at - (post.at as Vector3))
		var edge := local.clamp(Vector3(-float(cfg.post_w)*0.5, 0.0, -0.21), Vector3(float(cfg.post_w)*0.5, float(cfg.post_h), 0.21))
		if local.distance_to(edge) > r:
			continue
		if fire or spikes:
			_drop(post)
		else:
			post.plain = true
		note("melted" if fire else "unbound", at)
		cue("steam_hiss" if fire else "ice_crack", at)
	dissolve(at, r, fire)


func flame(at: Vector3, r: float) -> void:
	_erase(at, r, true)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "space":
		_erase(at, r, false)


func shatter(at: Vector3, r: float) -> void:
	for post: Dictionary in posts.duplicate():
		if post.plain and (post.at + UP * 0.93).distance_to(at) <= r + 0.42:
			_drop(post)
			note("shattered", at)


func _clean() -> void:
	for m: Dictionary in marks.values():
		release_mark(m)
	marks.clear()
	for post: Dictionary in posts.duplicate():
		_drop(post)


func _owns_flight(p: SolidPieces.Piece) -> bool:
	# Catcher holds the original body before its caster field changes.
	return p.caster == source and not p.has_meta(&"catcher_hold") and not p.has_meta(&"catcher_return")


func retire() -> void:
	super()
	_clean()
	front.clear()
	jet.clear()
	trap.clear()
	coat = 0.0
	held = -1.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_flight(p):
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	_clean()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not posts.is_empty():
		return [{"at": posts[posts.size() >> 1].at + UP, "c": Art.BLUE if spikes else Art.FROST, "e": 2.11, "r": 2.75}]
	if not front.is_empty():
		return [{"at": front.at, "c": Art.WHITE, "e": 1.53, "r": 3.21}]
	return []
