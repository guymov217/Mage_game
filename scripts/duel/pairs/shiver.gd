extends "res://scripts/duel/pairs/pair_forms.gd"
## Lightning + Ice. The last conducting film ahead of the ice front
## can carry a weak jump. A solid sleeve, dry joint, Ward or earth sink
## ends the path there. No ray after that endpoint may spend a Ward.
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Frost := preload("res://scripts/duel/pairs/shiver_frost.gd")
const Art := preload("res://scripts/duel/pairs/shiver_art.gd")
var frost: Frost
var lines: Array = []
var stakes: Array = []
var _launch := false
var _answer := {}
var _next := 0.0
var _fan := Vector3.INF


func start() -> void:
	frost = Frost.new(self)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.GOLD, Art.CREAM], "sparks": [Art.WHITE, Art.ICE], "light": Art.GOLD, "n": 16}


func busy() -> bool:
	return _launch or not _answer.is_empty() or not lines.is_empty() or not stakes.is_empty() or not frost.joints.is_empty()


func bolt() -> void:
	_launch = true
	cue("prism_ray", ev.tip)


func burst() -> void:
	_fan = ev.tip
	_launch = true
	cue("prism_split", ev.tip)


func beam() -> void:
	super()
	cue("charge_hum_rise", ev.tip)


func wall() -> void:
	# A lip of masonry beside the aimed lane can hide one post. Fit
	# both wires to the clear span instead of paying for an empty cast.
	# A low bell on the aimed line itself blocks every width: then the
	# fence stands just in front of it, still within its own reach.
	for back: float in cfg.fence_back_m:
		for scale_: float in [1.0, 0.84, 0.68, 0.52, 0.36]:
			var ends := row(2, float(cfg.wall_m) * scale_).map(func(p: Vector3) -> Vector3: return p if back == 0.0 else ground(p - flat_aim() * back))
			if ends.size() != 2 or not ends[0].is_finite() or not ends[1].is_finite():
				continue
			var high := UP * float(cfg.fence_h)
			if not sees(ends[0] + high, ends[1] + high) or not sees(ends[0] + high * 0.35, ends[1] + high * 0.35):
				continue
			stakes = ends
			_plant()
			return
	note("no_room")


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		stakes = [at]
		_plant()


func _plant() -> void:
	lasting = true
	_next = float(cfg.arm_s)
	cue("ice_grow", stakes[0])


func nova() -> void:
	_fan = feet_point() + UP * 0.82
	_launch = true
	cue("snow_glint", _fan)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed)
	cue("snow_glint", source.torso.global_position)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	coat = 0.0
	_answer = {"from": part.global_position, "seat": h.caster_id}
	note("shed")


func _grab() -> void:
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and source.grabbed_by == w and w.f.holding != null:
			coat = 0.0
			_answer = {"from": source.torso.global_position, "seat": w.f.slot, "hand": w.f.holding.side}
			note("burst_coat")
			return


func _reply() -> void:
	var q := _answer
	_answer = {}
	if not home.live() or not is_instance_valid(source) or not source.alive:
		return
	for f: Fighter in others():
		if f.slot != q.seat or brushes(f, q.from, float(cfg.coat_m)) == null:
			continue
		var point := skin_at(f, q.from)
		if q.has("hand") and f.arm.has(q.hand):
			point = f.arm[q.hand].fore.global_position
		_direct(q.from, f, point)
		return
	splash(q.from, UP, 18, 2.1, 0.056, [Art.ICE, Art.GOLD], 0.42)


func _direct(a: Vector3, f: Fighter, b: Vector3) -> void:
	if not DuelDodge.passing(f):
		_land(Arc.segment(self, a, b, {}, {"f": f}, true), false)


func _land(h: Dictionary, linked: bool) -> bool:
	var at: Vector3 = h.at
	lines.append({"from": h.a, "at": at, "born": age, "link": linked})
	if h.f == null:
		if h.kind == "grounded":
			cue("impact_earth", at)
		if h.kind in ["pool", "metal", "ground", "wall"]:
			home.touch("ice", "burn", at, 0.0, h.a, self, source.slot)
			splash(at, h.normal, 9, 2.1, 0.052, [Art.WHITE, Art.ICE], 0.46)
			note("surface", h.kind)
		return h.kind in ["pool", "metal"]
	var f: Fighter = h.f
	var p: VoxelPart = h.part
	if not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and spec.form != "beam":
		return false
	var way: Vector3 = h.a.direction_to(at)
	if way.is_zero_approx():
		way = flat_aim()
	var k := Tuning.f("combo.chain_link_share") if linked else 1.0
	var power := k * float(cfg.beam_k if spec.form == "beam" else cfg.bolt_k)
	var hit := blow(f, p, at, way, budget * power, "lightning", "burn")
	if hit == null:
		return false
	hit.set_meta(&"school_trial", true)
	hit.set_meta(&"bone_safe", true)
	hit.set_meta(&"shiver", true)
	hit.charge_e = float(cfg.charge) * k
	eats(hit, float(cfg.burn_m) * sqrt(k) * (1.0 if first else 0.46))
	if first:
		var flat := way.slide(UP).normalized()
		pay_off(f, flat_aim() if flat.is_zero_approx() else flat, float(cfg.recoil_mps) * sqrt(k), Art.touch(), "lightning")
		note("entry", p)
	var wet: bool = h.kind == "wet"
	if not first and is_instance_valid(Matter.current):
		wet = float(Matter.current.read(p).wet) > 0.05
	var wet_lock := frost.mark(f, p, at, h.normal, wet, linked)
	# The root's full ice is solid on an appendage. A wet trunk
	# merely stiffens. Link frost is too thin to prime a fracture.
	var through := wet_lock and (linked or p == f.torso)
	if first:
		cue("snow_glint" if wet_lock else "fuse_spit", at)
		if not through:
			note("stop", p)
	return through


## Walk the actual conducting path one segment at a time. Arc.shoot's
## full path would debit a Ward behind the first frozen joint.
func _chain() -> void:
	var h: Dictionary = Arc.shoot(self, ev.tip, ev.aim_dir, float(cfg.range_m), false)[0]
	var options := Arc.conductors(self, ev.tip)
	for n in Tuning.i("lightning.chain_links") + 1:
		if n > 0:
			note("links", n)
		if not _land(h, n > 0) or n == Tuning.i("lightning.chain_links"):
			return
		if h.f != null:
			options = options.filter(func(o): return o.get("f") != h.f)
		elif h.prop != null:
			options = options.filter(func(o): return o.get("prop") != h.prop)
		else:
			options = options.filter(func(o): return o.at.distance_squared_to(h.at) > 0.01)
		var pick := Arc.nearest(self, options, h.at, Tuning.f("lightning.chain_range_m"), Vector3.ZERO, h)
		if pick.is_empty():
			return
		h = Arc.segment(self, h.at, pick.at, h, pick, true)


func _spread() -> void:
	var burst_ := spec.form == "burst"
	var reach := float(cfg.burst_m if burst_ else cfg.nova_m)
	for found: Array in near(_fan, reach):
		var f: Fighter = found[0]
		# The closest point on a creature's bounding box can be empty
		# air. Trace into the selected nearby part, stopping at the first
		# actual skin contact, Ward or wall, as in the other Arc pairs.
		var part: VoxelPart = found[2]
		var mark := part.global_position
		var way := _fan.direction_to(mark).slide(UP)
		if burst_ and flat_aim().angle_to(way) > deg_to_rad(float(cfg.fan_deg)):
			continue
		_direct(_fan, f, mark)
	for i in 9:
		var a := deg_to_rad(float(cfg.fan_deg)) * (i - 4) / 4.0 if burst_ else TAU * i / 9.0
		var dir := flat_aim().rotated(UP, a)
		var end := _fan + dir * reach
		var q := PhysicsRayQueryParameters3D.create(_fan, end, MASK)
		var wall_: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		lines.append({"from": _fan, "at": wall_.get("position", end), "born": age, "link": true})


func _watch() -> void:
	var wall_ := stakes.size() == 2
	var bottom: Vector3 = stakes[0]
	var height := float(cfg.fence_h if wall_ else cfg.rod_h)
	for f: Fighter in others():
		var id := f.get_instance_id()
		if struck.has(id) or blocked.has(id) or DuelDodge.passing(f):
			continue
		var pos := f.torso.global_position
		var along := Geometry3D.get_closest_point_to_segment(pos, bottom, stakes[1]) if wall_ else bottom
		var centre := along + UP * clampf(pos.y - along.y, 0.17, height)
		var p := brushes(f, centre, float(cfg.fence_m if wall_ else cfg.rod_m))
		if p == null:
			continue
		# Start outside the victim even if the shoulder already occupies
		# the charged wire or the foot of the rod.
		var end: Vector3 = stakes[1] if wall_ else bottom
		var root := bottom if pos.distance_to(bottom) >= pos.distance_to(end) else end
		var origin := root + UP * height
		if sees(origin, p.global_position):
			_direct(origin, f, p.global_position)


func _step_on(f: Fighter) -> void:
	var foot: Vector3 = trap.at
	var p := brushes(f, foot, float(trap.r) + 0.3)
	if p == null:
		p = leg(f)
	if not is_instance_valid(p):
		return
	var from := foot + UP * 0.085
	if from.distance_to(p.global_position) < 0.39:
		from -= flat_aim() * 0.48
	if sees(from, p.global_position):
		_direct(from, f, p.global_position)
		trap.clear()


func work(dt: float) -> void:
	lines = lines.filter(func(l): return age - float(l.born) < float(cfg.flash_s))
	frost.step()
	if retired:
		stakes.clear()
		_answer.clear()
		coat = 0.0
		held = -1.0
		_launch = false
		return
	if _launch:
		_launch = false
		if spec.form == "bolt":
			_chain()
		else:
			_spread()
	if coat > 0.0:
		_grab()
	if not _answer.is_empty():
		_reply()
	if age >= spec.duration_s:
		stakes.clear()
	elif not stakes.is_empty() and age >= _next:
		_next = age + float(cfg.watch_s)
		_watch()
	var caught := sprung(true)
	if caught != null:
		_step_on(caught)
	var ray := stream(dt)
	if not ray.is_empty() and age >= _next:
		_next = age + float(cfg.beam_step_s)
		# Direct aim after the first discharge. Re-seeking a damp
		# chest every tick would prevent sweeping to the next limb.
		if struck.is_empty():
			_land(Arc.shoot(self, ray.from, ray.dir, float(cfg.beam_m), false)[0], false)
		else:
			_land(Arc.segment(self, ray.from, ray.from + ray.dir * float(cfg.beam_m)), false)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, trap.r):
		return trap.at
	if stakes.size() == 2:
		var point := Geometry3D.get_closest_point_to_segment(at, stakes[0], stakes[1])
		return point if near_flat(point, at, float(cfg.fence_m)) else Vector3.INF
	if stakes.size() == 1 and near_flat(stakes[0], at, float(cfg.rod_m)):
		return stakes[0]
	return Vector3.INF


func _cut(at: Vector3, r: float, event: String) -> void:
	if not trap.is_empty() and at.distance_to(trap.at) <= float(trap.r) + r:
		trap.clear()
		note(event, at)
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note(event, at)
	if stakes.is_empty():
		return
	var a: Vector3 = stakes[0]
	var b := a + UP * float(cfg.rod_h)
	if stakes.size() == 2:
		a = Geometry3D.get_closest_point_to_segment(at, a, stakes[1])
		b = a + UP * float(cfg.fence_h)
	var point := Geometry3D.get_closest_point_to_segment(at, a, b)
	if at.distance_to(point) < r + 0.18 and sees(at, point + UP * 0.025):
		stakes.clear()
		note(event, point)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "earth":
		_cut(at, r, "grounded")


func flame(at: Vector3, r: float) -> void:
	frost.melt(at, r)
	_cut(at, r, "melted")


func ice_points() -> Array:
	var points := []
	for q: Dictionary in frost.joints:
		if q.wet and is_instance_valid(q.p):
			points.append(q.p.to_global(q.at))
	return points


func paint(out: Array) -> void:
	Art.paint(self, out)


func _exit_tree() -> void:
	if frost != null:
		frost.close()
	super()
