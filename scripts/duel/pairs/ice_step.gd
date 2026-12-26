extends "res://scripts/duel/pairs/pair_forms.gd"
## Levitation then Ice. The slow lilac core flattens into a public
## step. The top is safe to land on. The fast rim locks one joint.
const Shelf := preload("res://scripts/duel/pairs/thin_shelf.gd")
const Frost := preload("res://scripts/duel/pairs/shiver_frost.gd")
const Art := preload("res://scripts/duel/pairs/ice_step_art.gd")
var frost: Frost
var decks: Array = []
var globes: Array = []
var pending := Vector3.INF
var beam_to := Vector3.INF
var raised := Vector3.INF
var _watch := false
var _glide := Vector3.ZERO


func start() -> void:
	frost = Frost.new(self)
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.ICE, "light": Art.LILAC, "sparks": [Art.WHITE, Art.LILAC], "n": 17}


func busy() -> bool:
	return not decks.is_empty() or not globes.is_empty() or not frost.joints.is_empty() or pending.is_finite()


func _orb(at: Vector3, goal: Vector3, role: String, width: float, depth: float, delay := 0.0) -> void:
	if not at.is_finite() or not goal.is_finite():
		return
	globes.append({"at": at, "goal": goal, "role": role, "w": width, "d": depth, "ready": age + delay,
		"dir": at.direction_to(goal), "r": float(cfg.orb_m), "start": at})


func bolt() -> void:
	var reach := clampf(ev.tip.distance_to(ev.lock_point), 0.88, float(cfg.range_m))
	_orb(ev.tip, ev.tip + ev.aim_dir * reach, "step", float(cfg.size_m), float(cfg.step_depth_m))
	cue("bubble_out", ev.tip)


func burst() -> void:
	var root := feet_point()
	var length_ := float(cfg.stair_m)
	for i in 3:
		var at := root + flat_aim() * length_ * (i + 0.92) + UP * float(cfg.step_h) * (i + 1)
		_orb(ev.tip, at, "stair", float(cfg.size_m), length_ * 0.96, i * 0.043)
	cue("shard_out", ev.tip)


func beam() -> void:
	super()
	cue("ice_grow", ev.tip)


func nova() -> void:
	var root := feet_point() + UP * 0.86
	for i in 7:
		var d := flat_aim().rotated(UP, TAU * i / 7.0)
		_orb(root + d * 0.48, root + d * float(cfg.nova_m), "ring", float(cfg.size_m) * 0.91, float(cfg.step_depth_m))
	cue("bubble_out", root)


func wall() -> void:
	pending = spot_ahead()
	if pending.is_finite():
		cue("ice_grow", pending)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func raise() -> void:
	# The energy at the marked floor splinters towards the caster.
	# The usable step always lifts under his own boots.
	raised = spot_ahead()
	var foot := feet_point()
	if raised.is_finite() and sees(foot + UP * 0.54, raised + UP * 0.54):
		_splinters(raised + UP * 0.38, float(cfg.raise_m), false)
	_underfoot(foot, "lift")


func imbue() -> void:
	set_coat(_shed)
	_underfoot(feet_point(), "glide")


func _underfoot(foot: Vector3, role: String) -> void:
	var target := float(cfg.glide_h if role == "glide" else cfg.lift_m)
	var top := foot + UP * 0.035
	if not sees(source.torso.global_position, source.torso.global_position + UP * (target + 1.03)):
		return
	var width := float(cfg.size_m)
	var s := _place(top, Vector3(width, float(cfg.thick_m), float(cfg.step_depth_m)), flat_aim(), role)
	if s != null:
		s.anchor = foot + UP * target
		note("underfoot", foot)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	note("shed")
	for s: Shelf in decks:
		if s.role == "glide":
			s.drop()
	if is_instance_valid(p):
		splash(p.global_position, UP, 14, 1.9, 0.073, Art.ICE)


func _place(top: Vector3, size: Vector3, forward: Vector3, role: String) -> Shelf:
	var s := Shelf.new()
	var dir := forward.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	if not s.build(self, top, Basis.looking_at(dir, UP), size, role, float(cfg.grip), float(cfg.slide_min_mps)):
		return null
	decks.append(s)
	note("parked", top)
	cue("ice_grow", top)
	splash(top, UP, 9, 1.44, 0.063, Art.ICE, 0.41, 0.86)
	return s


func _lock(f: Fighter, p: VoxelPart, at: Vector3, direction: Vector3) -> bool:
	if f == source or not is_instance_valid(p) or p.severed or p.missing or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	if struck.has(f.get_instance_id()):
		return false
	var way := flat_aim() if direction.is_zero_approx() else direction.normalized()
	if warded(f, way, at, "levitation"):
		return false
	var k := clampf(spec.power, Tuning.f("combo.min_body_impact"), 1.0)
	var h := blow(f, p, at, way, budget * float(cfg.body_k) * k, "levitation", "blunt")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	var dir := way.slide(UP).normalized()
	pay_off(f, flat_aim() if dir.is_zero_approx() else dir, float(cfg.recoil_mps) * sqrt(k), Art.trace(), "ice")
	# The ordinary stage-one ice rule. A second, sufficiently heavy hit
	# must arrive later, on this same limb. A torso never qualifies.
	frost.mark(f, p, at, -way, true, false)
	note("edge", p)
	cue("ice_crack", at)
	return true


func _splinters(centre: Vector3, reach: float, fan: bool) -> void:
	for q: Array in near(centre, reach):
		var f: Fighter = q[0]
		var p: VoxelPart = q[2]
		var way := centre.direction_to(p.global_position)
		if fan and way.slide(UP).angle_to(flat_aim()) > deg_to_rad(float(cfg.frost_fan_deg)):
			continue
		if not f is Creature:
			p = leg(f)
		if is_instance_valid(p) and sees(centre, p.global_position):
			_lock(f, p, p.global_position, way)


func _opened() -> bool:
	if spec.form != "bolt":
		return false
	var hand: Caster = home.room.hand(ev.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input):
		return false
	var down := hand.input.fire_held and hand.input.fire_hand == ev.hand
	if down and age >= float(cfg.open_s):
		_watch = true
	return _watch and not down


func _travel(b: Dictionary, dt: float, stop: bool) -> void:
	if age < float(b.ready):
		return
	var at: Vector3 = b.at
	var next := at.move_toward(b.goal, dt * float(cfg.walk_mps))
	var query := PhysicsRayQueryParameters3D.create(at, next + (b.dir as Vector3) * float(b.r), MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var plant := stop or not hit.is_empty() or next.is_equal_approx(b.goal)
	if not hit.is_empty():
		next = hit.position + hit.normal * (float(cfg.thick_m) + 0.12)
	b.at = next
	for f: Fighter in others():
		if DuelDodge.passing(f) or struck.has(f.get_instance_id()):
			continue
		var p := brushes(f, next, float(b.r))
		if p == null or not sees(next, p.global_position):
			continue
		var point := p.to_global(p.to_local(next).clamp(-p.half_ext, p.half_ext))
		_lock(f, p, point, b.dir)
		if blocked.has(f.get_instance_id()):
			globes.erase(b)
			return
		if b.role == "step":
			# Leave the physical edge just outside the struck body.
			next -= (b.dir as Vector3).slide(UP).normalized() * float(b.d) * 0.42
			plant = true
			break
	if not plant:
		return
	globes.erase(b)
	var floor_ := ground(next, 2.4)
	if floor_.is_finite():
		next.y = maxf(next.y, floor_.y + float(cfg.thick_m) + 0.1)
	var dir: Vector3 = b.dir if b.role == "ring" else flat_aim()
	_place(next, Vector3(b.w, float(cfg.thick_m), b.d), dir, b.role)


func _trip() -> void:
	var f := sprung(true)
	if f == null:
		return
	var point: Vector3 = trap.at + UP * 0.16
	var p := brushes(f, point, float(trap.r) + 0.34)
	if p == null or not sees(point, p.global_position):
		return
	trap.clear()
	_lock(f, p, p.global_position, point.direction_to(p.global_position))
	_place(point, Vector3(float(cfg.size_m), 0.14, float(cfg.step_depth_m)), flat_aim(), "trip")


func _fence() -> void:
	var foot := pending
	pending = Vector3.INF
	var h := float(cfg.wall_h)
	var centre := foot + UP * h * 0.5
	var side := flat_aim().cross(UP)
	var half := float(cfg.wall_w) * 0.5
	for fraction: float in [1.0, 0.79, 0.58, 0.4]:
		var span := half * fraction
		if not sees(centre - side * span, centre + side * span):
			continue
		for f: Fighter in others():
			var at := centre + side * clampf((f.torso.global_position - centre).dot(side), -span, span)
			var p := brushes(f, at, 0.76)
			if p != null and sees(at, p.global_position):
				_lock(f, p, p.global_position, at.direction_to(p.global_position))
		_place(foot + UP * h, Vector3(span * 2.0, h, 0.17), flat_aim(), "fence")
		return


func _tow(dt: float) -> void:
	var ray := stream(dt)
	if ray.is_empty():
		beam_to = Vector3.INF
		return
	if decks.is_empty():
		if told.has("parked"):
			held = -1.0
			return
		var at := feet_point() + UP * 0.47 + flat_aim() * 0.83
		_place(at, Vector3(float(cfg.tow_width_m), float(cfg.thick_m), 0.82), flat_aim(), "tow")
	var aim: Vector3 = ray.dir
	var limit := minf(float(cfg.beam_m), ev.tip.distance_to(ev.lock_point))
	beam_to = ray.from + aim * limit
	if not decks.is_empty():
		# Follow the live aim in the horizontal plane. The plate stays
		# low enough to meet a shin instead of following the eyes.
		beam_to.y = decks[0].top.y


func _motion(s: Shelf, dt: float) -> Vector3:
	if s.role == "tow" and beam_to.is_finite():
		return (beam_to - s.top).limit_length(dt * float(cfg.beam_mps))
	if s.role not in ["lift", "glide"]:
		return Vector3.ZERO
	var rise := maxf(0.0, s.anchor.y - s.top.y)
	if rise > 0.001:
		var up := minf(rise, dt * float(cfg.lift_mps))
		return UP * up
	if s.role == "glide" and is_instance_valid(source) and s.across(source.torso.global_position):
		var key: Vector3 = ev.caster.move_world.slide(UP).limit_length(1.0)
		var goal := key * float(cfg.glide_mps)
		_glide = _glide.move_toward(goal, dt * (1.58 if key.is_zero_approx() else 7.7))
		return _glide * dt
	return Vector3.ZERO


func _rim(s: Shelf) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if struck.has(id) or blocked.has(id) or s.riders.has(id) or DuelDodge.passing(f):
			continue
		var pos := f.torso.global_position
		if not s.across(pos, 1.21) and not f is Creature:
			continue
		var low := leg(f)
		if not s.vertical and is_instance_valid(low) and low.low_y() >= s.top.y - 0.11:
			continue
		# An edge must contact the actual nearest joint. Test the
		# oriented deck and the live oriented part, not a floor circle.
		var best := float(cfg.rim_m)
		var part: VoxelPart
		var contact := Vector3.ZERO
		var way := Vector3.ZERO
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.severed or p.missing:
				continue
			var edge := s.closest(p.global_position)
			var point := p.to_global(p.to_local(edge).clamp(-p.half_ext, p.half_ext))
			if edge.distance_to(point) > best:
				continue
			var q := PhysicsRayQueryParameters3D.create(edge, p.global_position, MASK, [s.body.get_rid()])
			if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				continue
			best = edge.distance_to(point)
			part = p
			contact = point
			way = edge.direction_to(p.global_position)
		if part != null:
			_lock(f, part, contact, way)


func _move(s: Shelf, dt: float) -> void:
	if age >= s.expires or (s.role == "glide" and coat <= 0.0):
		s.drop()
	if s.falling:
		if s.descend(dt):
			splash(s.top, UP, 23, 2.64, 0.074, Art.ICE, 0.32, 0.92)
			decks.erase(s)
		return
	var motion := _motion(s, dt)
	if not s.move(motion, dt):
		if s.role == "glide":
			_glide = Vector3.ZERO
		if s.role in ["glide", "lift"]:
			s.anchor = s.top
	_rim(s)


func work(dt: float) -> void:
	frost.step()
	if retired:
		return
	if pending.is_finite() and age >= float(cfg.wall_arm_s):
		_fence()
	if not trap.is_empty():
		_trip()
	if spec.form == "burst" and not told.has("splinters") and age > 0.11:
		_splinters(ev.tip, float(cfg.burst_m), true)
		note("splinters")
	if held >= 0.0:
		_tow(dt)
	var stop := _opened()
	for b: Dictionary in globes.duplicate():
		_travel(b, dt, stop)
	for s: Shelf in decks.duplicate():
		_move(s, dt)


func _counter(at: Vector3, r: float, warmth: bool) -> void:
	for b: Dictionary in globes.duplicate():
		if at.distance_to(b.at) <= r + float(b.r) and sees(at, b.at):
			globes.erase(b)
			if warmth:
				note("melted", b.at)
				cue("steam_hiss", b.at)
			else:
				var s := _place(b.at, Vector3(b.w, float(cfg.thick_m), b.d), flat_aim(), "fall")
				if s != null:
					s.drop()
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		trap.clear()
	if pending.is_finite() and at.distance_to(pending) <= r + 0.63:
		pending = Vector3.INF
	for s: Shelf in decks.duplicate():
		var edge := s.closest(at)
		if at.distance_to(edge) > r + 0.08:
			continue
		var query := PhysicsRayQueryParameters3D.create(at, edge, MASK, [s.body.get_rid()])
		if at.distance_to(edge) > 0.01 and not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		if warmth:
			s.close()
			decks.erase(s)
			splash(edge, UP, 15, 1.85, 0.075, Art.ICE)
			note("melted", edge)
			cue("steam_hiss", edge)
		else:
			s.drop()
		if s.role == "tow":
			held = -1.0
			beam_to = Vector3.INF
		if s.role == "glide":
			coat = 0.0


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "gravity":
		_counter(at, r, false)


func flame(at: Vector3, r: float) -> void:
	frost.melt(at, r)
	_counter(at, r, true)


func ice_points() -> Array:
	var out := []
	for s: Shelf in decks:
		if not s.falling:
			out.append(s.top)
	return out


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, trap.r):
		return trap.at
	if pending.is_finite() and near_flat(pending, at, float(cfg.wall_w) * 0.5):
		return pending
	for s: Shelf in decks:
		if not s.falling and s.across(at, 0.29):
			return s.top
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not globes.is_empty():
		return [{"at": globes[0].at, "c": Art.LILAC, "e": 1.7, "r": 2.3}]
	return []


func retire() -> void:
	super()
	for s: Shelf in decks:
		s.close()
	decks.clear()
	globes.clear()
	trap.clear()
	held = -1.0
	coat = 0.0
	pending = Vector3.INF
	beam_to = Vector3.INF


func _exit_tree() -> void:
	retire()
	if frost != null:
		frost.close()
	super()
