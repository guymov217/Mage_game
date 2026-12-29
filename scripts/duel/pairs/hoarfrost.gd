extends "res://scripts/duel/pairs/pair_forms.gd"
## Nature + Ice. The line starts wet, then turns to white briars at its
## leading end. The caster gets one grab, never a fresh one each tick.
const Knot := preload("res://scripts/duel/pairs/hoar_knot.gd")
const Art := preload("res://scripts/duel/pairs/hoar_art.gd")
var knots: Array[Knot] = []
var line := PackedVector3Array()
var dest := Vector3.INF
var root_left := 0.0
var advance := 0.0
var patch: Array[Dictionary] = []
var posts: Array[Dictionary] = []
var tree := {}
var lashes: Array[Dictionary] = []
var _spent := {}
var _rest := -1.0
var _answer := Vector3.INF
var _rolled_sender := {}


func start() -> void:
	court.solid.contacted.connect(_contact)
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.ROOT, "shape": "leaf", "sparks": Art.WHITE, "light": Art.WHITE[1], "n": 22}


func busy() -> bool:
	return dest.is_finite() or root_left > 0.0 or not knots.is_empty() or not patch.is_empty() or not posts.is_empty() \
		or not tree.is_empty() or not lashes.is_empty() or _answer.is_finite()


func _run(reach: float) -> void:
	var foot := ground(source.torso.global_position)
	if not foot.is_finite() or not ev.lock_point.is_finite():
		held = -1.0
		return
	line.append(foot)
	dest = foot + (ev.lock_point - foot).slide(UP).limit_length(reach)
	lasting = spec.form in ["beam", "wall", "raise", "rune"]
	cue("root_creep", ev.tip)


func bolt() -> void: _run(by_size("reach_m"))
func burst() -> void: _run(float(cfg.burst_m))
func wall() -> void: _run(by_size("reach_m"))
func raise() -> void: _run(by_size("reach_m"))
func rune() -> void: _run(by_size("reach_m"))


func beam() -> void:
	super()
	_run(float(cfg.beam_m))


func nova() -> void:
	_radial(feet_point(), float(cfg.nova_m))


func imbue() -> void:
	set_coat(_shed)
	cue("ice_grow", source.torso.global_position)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	coat = 0.0
	splash(part.global_position, -h.velocity.normalized(), 21, 2.3, 0.093, Art.WHITE, 0.33, 1.0)
	note("shed")
	# Never enqueue a counterattack during HitQueue.drain. The coat
	# spends itself even if the striker kept out of its short reach.
	if h.heat <= 0.0 and h.school != "fire":
		_answer = feet_point()
		if get_meta(&"rolled_receipt", "") == "chaos+ice":
			_rolled_sender = coat_hit(h, _answer)


## Charred soil takes up moisture. A real puddle on top restores it.
func damp(at: Vector3) -> bool:
	if home.soaked(at):
		return true
	for m: Dictionary in home.scar.marks:
		if m.kind == "char" and at.distance_to(m.at) <= float(m.r) + float(cfg.dry_margin_m):
			return false
	return true


func _stop(reason: String) -> void:
	dest = Vector3.INF
	root_left = 0.51
	if reason != "arrived":
		held = -1.0
	note(reason, line[-1])


func _travel(dt: float) -> void:
	var stride := float(cfg.step_m)
	var up := UP * float(cfg.step_up_m)
	var space := get_world_3d().direct_space_state
	advance += dt * float(cfg.root_mps)
	while advance >= stride and dest.is_finite():
		advance -= stride
		var p := line[-1]
		var delta := (dest - p).slide(UP)
		if delta.is_zero_approx():
			_stop("arrived")
			_arrive(p)
			return
		var q := p + delta.limit_length(stride)
		var ray := PhysicsRayQueryParameters3D.create(p + up * 0.61, q + up * 0.61, MASK)
		ray.hit_from_inside = true
		var down := PhysicsRayQueryParameters3D.create(q + up, q - up, MASK)
		down.hit_from_inside = true
		var under := space.intersect_ray(down)
		if under.is_empty() or (under.normal as Vector3).y < 0.65 or not space.intersect_ray(ray).is_empty():
			_stop("blocked")
			return
		var foot: Vector3 = under.position
		line.append(foot)
		if spec.form == "beam" and line.size() % 3 == 0:
			_put(foot, float(cfg.ridge_m), float(cfg.ridge_s), "ridge")
		if spec.form in ["bolt", "beam"]:
			for f: Fighter in others():
				if flat_gap(f, foot) <= float(cfg.catch_m) and _touch(f, foot):
					if spec.form == "bolt":
						_stop("arrived")
						return
		if delta.length() <= stride or (line.size() - 1) * stride >= by_size("reach_m"):
			_stop("arrived")
			_arrive(foot)


func _arrive(at: Vector3) -> void:
	match spec.form:
		"bolt", "beam":
			for f: Fighter in others():
				if flat_gap(f, at) <= float(cfg.catch_m) * 1.5:
					_touch(f, at)
		"burst": _radial(at, float(cfg.burst_radius_m))
		"rune":
			set_trap(at, minf(float(cfg.snare_m), spec.radius_m))
			cue("rune_carve", at)
		"wall":
			var cross := flat_aim().cross(UP)
			for i in int(cfg.fence_n):
				var p := at + cross * float(cfg.fence_step_m) * (float(i) - 0.5 * (int(cfg.fence_n) - 1))
				var foot := ground(p, 0.32)
				if foot.is_finite() and sees(at + UP * 0.16, foot + UP * 0.16):
					posts.append({"at": foot, "i": i, "t": age, "wet": damp(foot)})
			cue("ice_grow", at)
		"raise":
			var moist := damp(at)
			tree = {"at": at, "t": age, "wet": moist, "body": null}
			for f: Fighter in others():
				if flat_gap(f, at) < float(cfg.tree_radius_m):
					_touch(f, at, float(cfg.tree_hit_k), false)
			cue("ice_grow", at)


func _put(at: Vector3, r: float, life: float, kind: String) -> void:
	patch.append({"at": at, "r": r, "t": age, "life": life, "kind": kind, "wet": damp(at)})


func _radial(at: Vector3, r: float, reply := {}) -> void:
	_put(at, r, 0.63, "burst")
	for f: Fighter in others():
		if (reply.is_empty() or coat_from(f, reply)) and flat_gap(f, at) <= r:
			_touch(f, at)
	cue("root_burst", at)


func _touch(f: Fighter, from: Vector3, strength := 1.0, can_bind := true) -> bool:
	if not home.can_hit(f) or not is_instance_valid(source) or friend(f) or struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
		return false
	if not f is Creature and (f.in_air() or DuelDodge.passing(f)):
		return false
	var limb := brushes(f, from + UP * 0.18, 99.0) if f is Creature else leg(f)
	if not is_instance_valid(limb) or limb.missing or limb.severed:
		return false
	var eye := from + UP * 0.24
	var p := skin_at(f, eye) if f is Creature else limb.global_position
	if not p.is_finite() or absf(p.y - from.y) > maxf(1.6, float(home.room.drop_m())) or not sees(eye, p):
		return false
	var dir := flat_aim()
	var away := (p - from).slide(UP)
	if spec.form not in ["bolt", "beam"] and away.length() > 0.2:
		dir = away.normalized()
	if warded(f, dir, p, "nature"):
		return true
	var way := (dir + UP * float(cfg.lift_k)).normalized()
	var h := blow(f, limb, p, way, budget * strength, "nature")
	if h == null:
		return false
	h.set_meta(&"hoar_root", cast_id)
	eats(h, float(cfg.bruise_m) * sqrt(strength))
	note("thorn", limb)
	var floor_ := ground(f.torso.global_position) if not f is Creature else from
	var wet := floor_.is_finite() and damp(floor_) and damp(from)
	if not wet:
		note("dry")
	elif can_bind and not _spent.has(f.get_instance_id()):
		_tie(f, limb, floor_)
	lashes.append({"a": from, "b": p, "birth": age, "wet": wet})
	pay_off(f, way, float(cfg.recoil_mps) * sqrt(strength), {"kind": "plaster", "colors": Art.WHITE if wet else Art.ROOT,
		"fill": 0.15, "size": 0.076, "climb_s": 0.14, "burn_s": 0.31, "linger_s": 1.24, "top": 0.46}, "nature")
	return true


func _tie(f: Fighter, leg_: VoxelPart, at: Vector3) -> void:
	var secs := Tuning.f("combo.hoarfrost.hold_s")
	if f is Creature:
		if float(home.room.yields(f)) <= 0.0:
			return
		secs *= float(cfg.beast_k) * float(home.room.dazes(f))
	elif f.state != "stand" or leg_ not in RuneTrap.shins_of(f):
		return
	if Knockback.guarded(f):
		note("immune")
		return
	_spent[f.get_instance_id()] = true
	var knot := Knot.new()
	add_child(knot)
	knot.tie(self, f, leg_, at, secs)
	knots.append(knot)
	if not knot.done:
		home.scar.mark(knot.bind_at - UP * 0.2, 0.31, "frost")
		note("bound", leg_.part_name)
		cue("ice_grow", knot.bind_at)


func _landed(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if retired or h.has_meta(&"hoar_root"):
		return
	for k: Knot in knots:
		if k.f == f and not k.done:
			k.on_hit(h, part, res)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first", false) or hit.get("body", false):
		return
	var col: Variant = hit.get("collider")
	if not is_instance_valid(col):
		return
	if not tree.is_empty() and tree.body == col:
		if p.school == "fire":
			_drop_tree()
		else:
			_splinter()
	if p.kind == "blunt":
		for k: Knot in knots:
			if not k.done and k.peg == col:
				k.knocks()


func _tree_body() -> void:
	var at: Vector3 = tree.at
	var radius := float(cfg.branch_m)
	var cyl := CylinderShape3D.new()
	cyl.height = float(cfg.tree_m)
	cyl.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cyl
	q.transform = Transform3D(Basis.IDENTITY, at + UP * (cyl.height * 0.5 + 0.05))
	q.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = cyl
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	b.add_child(cs)
	b.position = to_local(q.transform.origin)
	add_child(b)
	tree.body = b
	note("tree", at)


func _drop_tree() -> void:
	if not tree.is_empty() and is_instance_valid(tree.body):
		tree.body.collision_layer = 0
		tree.body.queue_free()
	tree.clear()


func _splinter() -> void:
	if tree.is_empty():
		return
	var at: Vector3 = tree.at
	var wet: bool = tree.wet
	_drop_tree()
	cue("ice_crack", at)
	splash(at + UP * 1.48, UP, 31, 2.55, 0.128, Art.WHITE, 0.18, 1.0)
	if not wet:
		return
	note("spikes", at)
	for f: Fighter in others():
		if not is_instance_valid(source) or friend(f) or flat_gap(f, at) > float(cfg.spike_reach_m):
			continue
		var from := at + UP * 1.42
		var p := brushes(f, from, 99.0) if f is Creature else leg(f)
		if p == null or not sees(from, p.global_position):
			continue
		var dir := from.direction_to(p.global_position)
		if warded(f, dir, p.global_position, "ice"):
			continue
		var h := blow(f, p, p.global_position, dir, budget * (1.0 - float(cfg.tree_hit_k)), "ice", "stab")
		if h != null:
			h.set_meta(&"hoar_root", cast_id)
			h.set_meta(&"bone_safe", true)
			lashes.append({"a": from, "b": p.global_position, "birth": age, "wet": true})


func _field(dt: float) -> void:
	if not tree.is_empty():
		if age - float(tree.t) >= float(cfg.life_s):
			_drop_tree()
		elif age - float(tree.t) >= float(cfg.rise_s) and tree.body == null:
			_tree_body()
	for s: Dictionary in posts.duplicate():
		var t := age - float(s.t)
		if t >= float(cfg.life_s):
			posts.erase(s)
		elif t >= float(cfg.wake_s):
			for f: Fighter in others():
				if flat_gap(f, s.at) <= float(cfg.fence_m) and _touch(f, s.at, 1.0, s.wet):
					posts.erase(s)
					break
	for s: Dictionary in patch.duplicate():
		if age - float(s.t) >= float(s.life):
			patch.erase(s)
		elif s.kind == "ridge":
			for f: Fighter in others():
				if flat_gap(f, s.at) <= float(s.r):
					_touch(f, s.at, 1.0, s.wet)
	for k: Knot in knots.duplicate():
		k.step(dt)
		if k.done:
			var melted := k.why == "melted"
			if melted:
				home.water_floor.lay(k.bind_at - UP * (float(cfg.knot_radius_m) + 0.032), 0.49, 1.7)
			if k.why not in ["no_anchor", "immune", "gone"]:
				cue("steam_hiss" if melted else "ice_crack", k.bind_at)
				splash(k.bind_at, UP, 18, 2.35, 0.075, Art.WHITE, 0.35, 1.0)
			note(k.why)
			root_left = maxf(root_left, 0.34)
			knots.erase(k)
			k.queue_free()


func work(dt: float) -> void:
	if retired:
		for k: Knot in knots:
			k.release("gone")
		dest = Vector3.INF
		root_left = 0.0
		held = -1.0
		coat = 0.0
		_answer = Vector3.INF
		posts.clear()
		patch.clear()
		_drop_tree()
	if not trap.is_empty():
		var f := sprung()
		if f != null and _touch(f, trap.at):
			trap.clear()
	if held >= 0.0:
		var jet := stream(dt)
		if jet.is_empty():
			if dest.is_finite():
				_stop("released")
		elif dest.is_finite():
			dest = line[0] + ((jet.to as Vector3) - line[0]).slide(UP).limit_length(float(cfg.beam_m))
	if _answer.is_finite():
		_radial(_answer, float(cfg.coat_m), _rolled_sender)
		_rolled_sender = {}
		_answer = Vector3.INF
	root_left = maxf(0.0, root_left - dt)
	if dest.is_finite():
		_travel(dt)
	_field(dt)
	lashes = lashes.filter(func(s): return age - float(s.birth) < 0.31)


func _near_line(a: Vector3, b: Vector3, r: float) -> bool:
	if not dest.is_finite():
		return false
	for p: Vector3 in line:
		var foot := Geometry3D.get_closest_point_to_segment(p, a, b) if a != b else a
		if foot.distance_to(p) < r + 0.085:
			return true
	return false


func flame(at: Vector3, r: float) -> void:
	if _near_line(at, at, r):
		_stop("burnt")
		home.scar.mark(at, r, "char")
	for k: Knot in knots:
		if not k.done and (k.bind_at.distance_to(at) < r + float(cfg.knot_radius_m) or k.legs.any(func(p): return is_instance_valid(p) and p.global_position.distance_to(at) < r)):
			k.release("melted")
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at) <= r:
		trap.clear()
	if not tree.is_empty() and _near_tree(at, r):
		_drop_tree()
	if coat > 0.0 and is_instance_valid(source) and source.torso.global_position.distance_to(at) < r + 0.42:
		coat = 0.0
		note("shed")
	_clear_at(at, r)


func _near_tree(at: Vector3, r: float) -> bool:
	var stem: Vector3 = tree.at
	return Geometry3D.get_closest_point_to_segment(at, stem, stem + UP * float(cfg.tree_m)).distance_to(at) <= r + float(cfg.branch_m)


func _clear_at(at: Vector3, r: float) -> void:
	for field: Array in [patch, posts]:
		for s: Dictionary in field.duplicate():
			if (s.at as Vector3).distance_to(at) <= r + 0.15:
				field.erase(s)


func blade(a: Vector3, b: Vector3, r: float) -> void:
	if _near_line(a, b, r):
		_stop("cut")
		cue("root_snap", b)
	_clear_at(b, r)


func shatter(at: Vector3, r: float) -> void:
	for k: Knot in knots:
		if k.bind_at.distance_to(at) < r + float(cfg.knot_radius_m):
			k.knocks()
	if not tree.is_empty() and _near_tree(at, r):
		_splinter()
	_clear_at(at, r)


func ice_points() -> Array:
	var out := []
	for k: Knot in knots:
		if not k.done:
			out.append(k.bind_at)
	for s: Dictionary in posts:
		if s.wet:
			out.append(s.at + UP * 0.58)
	if not tree.is_empty() and tree.wet:
		out.append(tree.at + UP * 1.4)
	return out


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, trap.r):
		return trap.at
	for s: Dictionary in posts:
		if near_flat(s.at, at, float(cfg.fence_m)):
			return s.at
	for s: Dictionary in patch:
		if s.kind == "ridge" and near_flat(s.at, at, s.r):
			return s.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)
