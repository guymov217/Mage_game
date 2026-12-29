extends "res://scripts/duel/pairs/cold_relic.gd"
## A real skeleton with a prickly reach. Its strike makes slippery
## glass. Only its broken bones leave standing ice points.
const Body := preload("res://scripts/duel/pairs/measure_body.gd")
const THRUST_S := 0.21


class Bay extends StaticBody3D:
	var strength := 0.0
	var foot := Vector3.ZERO

var beds := []
var bars := []
var crossed := {}
var barbed := true
var _spent := false
var _life := 0.0
var _swing := -1.0
var _aim: Fighter
var _counter := {}
var _check := 0.0
var _bars_up := false
var _crumbles := true


func start() -> void:
	_life = Tuning.f("combo.caltrops.s")
	super()


func nova() -> void:
	var a := feet_point()
	volley(a + UP * 0.57, float(cfg.nova_m))
	for point: Vector3 in ring(12, float(cfg.nova_m) * 0.72, a):
		if sees(a + UP * 0.24, point + UP * 0.24):
			_bed(point, 0.92)


func follow(at: Vector3, mode: String) -> void:
	var foot := ground(at + UP * 0.34, 6.0)
	if not foot.is_finite():
		return
	if mode in ["bolt", "rune"]:
		_bed(foot, float(cfg.patch_m))
		return
	var stock := Hands.nearest(self, foot, float(cfg.stock_m))
	if not assemble(stock, stock.get("at", foot), flat_aim(), 1.0):
		# A splintered fan has no arms without a skeleton. Its loose
		# thorns still bite at the impact point.
		_bed(foot, float(cfg.patch_m) * 0.81)


func _bed(at: Vector3, r: float) -> void:
	if retired or not at.is_finite() or beds.size() >= 14:
		return
	beds.append({"at":at,"r":r,"born":age,"end":age + _life})
	note("scattered", at)
	cue("ice_crack", at)


func _walk_over() -> void:
	beds = beds.filter(func(e): return age < e.end)
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or crossed.has(f.get_instance_id()):
			continue
		for e: Dictionary in beds:
			if age < float(e.born) + 0.18 or flat_gap(f, e.at) > float(e.r):
				continue
			var from: Vector3 = e.at + UP * 0.18
			var p := brushes(f, from, float(e.r)) if f is Creature else leg(f)
			if not is_instance_valid(p) or absf(p.global_position.y - from.y) > 0.71 or not sees(from, p.global_position):
				continue
			if not prick(f, p, p.global_position, UP, true):
				continue
			crossed[f.get_instance_id()] = age
			var secs := float(cfg.ankle_s) * float(home.room.dazes(f))
			if secs > 0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f, secs):
				f.slow(secs, float(cfg.walkaway))
			note("sole", f)
			break


func _make_bars() -> void:
	_bars_up = true
	for a: Vector3 in posts:
		var collider := Bay.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.74, 1.45, 0.28)
		var t := Transform3D(Basis.looking_at(flat_aim(), UP), a + UP * 0.76)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = MASK | VoxelPart.LAYER_BODY
		q.transform = t
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			collider.free()
			_bed(a, float(cfg.patch_m) * 0.76)
			continue
		var frame := CollisionShape3D.new()
		frame.shape = shape
		collider.add_child(frame)
		collider.collision_layer = VoxelPart.LAYER_WORLD
		collider.foot = a
		collider.strength = float(cfg.bar_J)
		court.add_child(collider)
		collider.global_transform = t
		bars.append(collider)
	posts.clear()


func _open(bar: Bay, scatter: bool) -> void:
	bars.erase(bar)
	if scatter:
		_bed(bar.foot, float(cfg.patch_m))
	bar.collision_layer = 0
	bar.queue_free()


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first", false):
		return
	var col: Object = hit.get("collider")
	if col is Bay and col in bars:
		var b := col as Bay
		b.strength -= maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0)))
		if b.strength <= 0.0 or p.school in ["fire", "life"]:
			_open(b, p.school not in ["fire", "life"])
		return
	if is_instance_valid(walker) and col == walker:
		if p.school == "life":
			_crumbles = false
		elif p.school == "fire":
			barbed = false
	super(p, hit)


func dismiss(body: Walker) -> void:
	if walker == body and barbed and _crumbles and not retired:
		_bed(body.global_position, float(cfg.patch_m) * 1.24)
	super(body)


func _barbs() -> void:
	if not barbed:
		return
	for f: Fighter in others():
		if not eligible(f) or not Body.hostile(self, f) or _counter.has(f.get_instance_id()):
			continue
		if f is Creature:
			var p := brushes(f, walker.global_position + UP * 0.84, float(cfg.body_m))
			if p != null and p.linear_velocity.length() > 1.12:
				_reflect(f, p)
			continue
		for side: String in ["L", "R"]:
			if not f.arm.has(side):
				continue
			var fore: VoxelPart = f.arm[side].fore
			if not is_instance_valid(fore) or fore.severed or fore.missing:
				continue
			var reaching := float(f.fist_swing[side]) > 0.0 or float(f.jab_t[side]) > 0.0 or f.reach[side] != null
			var into := (walker.global_position - fore.global_position).slide(UP).normalized()
			if (reaching or fore.linear_velocity.dot(into) > 1.7) and walker.gap(fore.global_position) <= float(cfg.grip_m):
				_reflect(f, fore)
				if _counter.has(f.get_instance_id()):
					break


func _reflect(f: Fighter, p: VoxelPart) -> void:
	# Reaching only selects a candidate. Trace the actual shoulder and crown
	# spines drawn in cold_relic_art, stopping on the first obstruction.
	var side := walker.face.cross(UP)
	var space := get_world_3d().direct_space_state
	var mask := Walker.MASK | VoxelPart.LAYER_BODY
	for s: float in [-1.0, 1.0]:
		var shoulder := walker.global_position + UP * 1.18 + side * s * 0.27
		for i in 5:
			var root := shoulder - UP * 0.105 * i
			var tip := root + (side * s + UP * (1.22 - i * 0.29)) * (0.219 * 1.51)
			if i == 4:
				root = walker.global_position + UP * 1.62 + side * s * 0.071
				tip = root + (UP + side * s * 0.37) * (0.219 * 1.17)
			var ray := PhysicsRayQueryParameters3D.create(root, tip, mask, [walker.get_rid()])
			ray.hit_from_inside = true
			var hit := space.intersect_ray(ray)
			var body := hit.get("collider") as VoxelPart
			if not is_instance_valid(body) or body.host_part(hit.shape) != p or not walker.clear_to(hit.position):
				continue
			if prick(f, p, hit.position, tip - root, true):
				_counter[f.get_instance_id()] = true
				note("barbs", p)
			return


func _punch(touch: Dictionary) -> void:
	_spent = true
	var p: VoxelPart = touch.get("part")
	if not is_instance_valid(p) or not eligible(_aim) or not Body.hostile(self, _aim) or p.fighter != _aim or p.severed or p.missing:
		note("miss")
		return
	var at: Vector3 = touch.at
	if prick(_aim, p, at, touch.way, true, not barbed):
		note("swing_at", at)
		note("swing", _aim)
		if barbed:
			var ground_at := walker.floor_at(Vector3(at.x, walker.global_position.y, at.z))
			if ground_at.is_finite():
				make_ice(float(cfg.slick_s)).pour(ground_at, float(cfg.slick_m))
				note("slick", ground_at)


func act(dt: float) -> void:
	# One swing cannot also bill its contact as a retaliatory thorn.
	if _swing < 0.0 or (_spent and walker.fist <= 0.0):
		_barbs()
	if _spent:
		walker.recover_hand(dt)
		walker.fist = maxf(0.0, walker.fist - 3.7 * dt)
		return
	if _swing >= 0.0:
		var progress := clampf((age - _swing) / THRUST_S, 0.0, 1.0)
		walker.fist = smoothstep(0.35, 1.0, progress)
		var touch := walker.swing_hand(progress)
		if not touch.is_empty() or progress >= 1.0:
			_punch(touch)
		return
	var a := walker.global_position + UP
	var best := INF
	_aim = null
	for f: Fighter in others():
		if not eligible(f) or not Body.hostile(self, f):
			continue
		var point := skin_at(f, a)
		if preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(f, source, _aim, a.distance_to(point), best) and walker.clear_to(point):
			best = a.distance_to(point)
			_aim = f
			var d := (point - a).slide(UP).normalized()
			if not d.is_zero_approx():
				walker.face = d
	if not is_instance_valid(_aim):
		return
	if best <= float(cfg.reach_m):
		_swing = age
		walker.wind_hand(skin_at(_aim, a), float(cfg.reach_m), 1.0)
		note("thrust", _aim)
		cue("bone_click", a)
		return
	var start := walker.global_position
	var goal := walker.floor_at(start + walker.face * float(cfg.walk_mps) * dt)
	if goal.is_finite():
		walker.move_and_collide(goal - start)
		walker.stride += start.distance_to(walker.global_position) * 7.12


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not _bars_up and not posts.is_empty() and age >= float(cfg.arm_s) + 0.11:
		_make_bars()
	if age >= spec.duration_s and not bars.is_empty():
		for b: Bay in bars.duplicate():
			_open(b, true)
	if not beds.is_empty() and age >= _check:
		_check = age + float(cfg.probe_s)
		_walk_over()


func _melt(at: Vector3, r: float) -> void:
	var count := beds.size()
	beds = beds.filter(func(e): return not near_flat(e.at, at, r + e.r))
	if bars.size() > 0:
		for b: Bay in bars.duplicate():
			if near_flat(b.foot, at, r + 0.31):
				_open(b, false)
	if count != beds.size():
		note("melted")


func flame(at: Vector3, r: float) -> void:
	super(at, r)
	_melt(at, r)
	if ice != null:
		ice.melt(at, r)
	if is_instance_valid(walker) and walker.gap(at) <= r:
		barbed = false
		note("dull")


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if school == "life":
		if is_instance_valid(walker) and walker.gap(at) <= r:
			_crumbles = false
		_melt(at, r)
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
				p.state = SolidPieces.GONE
				note("dust")
	super(school, at, r, energy, from)


func busy() -> bool:
	return super() or not bars.is_empty() or not beds.is_empty()


func hazard(at: Vector3) -> Vector3:
	for e: Dictionary in beds:
		if near_flat(e.at, at, float(e.r)):
			return e.at
	for b: Bay in bars:
		if near_flat(b.foot, at, 0.85):
			return b.foot
	return super(at)


func _clear_bars() -> void:
	for b: Bay in bars.duplicate():
		if is_instance_valid(b):
			_open(b, false)
	bars.clear()


func retire() -> void:
	_clear_bars()
	beds.clear()
	super()


func _exit_tree() -> void:
	_clear_bars()
	super()


func paint(out: Array) -> void:
	super(out)
	Frost.caltrops(self, out)
