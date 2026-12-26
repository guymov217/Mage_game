extends "res://scripts/duel/pairs/razor.gd"
## Blades then Air. A single narrow plane goes on past soft matter. The same
## edge tests limbs, ropes, and the hem of the nearest banner at their height.
const Lane := preload("res://scripts/duel/pairs/scythe_lane.gd")
const Silk := preload("res://scripts/duel/pairs/scythe_silk.gd")
const Wind := preload("res://scripts/duel/pairs/scythe_art.gd")
var flights := []
var fabric := Silk.new()
var harvested := {}                 # each limb once even when a Beam doubles back
var streaks := []
var plane: Lane
var pivot := Vector3.INF
var halo := Vector3.INF
var radius := 0.0
var _watch: SolidPieces


func start() -> void:
	fabric.setup(home, court)
	super()


func busy() -> bool:
	return not flights.is_empty() or not streaks.is_empty() or not fabric.hems.is_empty() or pivot.is_finite() or fan.is_finite() or not stuck.is_empty()


func release_look() -> Dictionary:
	return {"chunks": [Art.GOLD, Wind.MINT], "sparks": [Wind.SEA, Wind.MINT], "light": Wind.MINT, "n": 18}


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": [Wind.MINT, Wind.SEA, Art.GOLD], "size": 0.042,
		"fill": 0.065, "climb_s": 0.12, "burn_s": 0.04, "linger_s": 0.46, "top": 0.81}


func _prepare(h: HitEvent) -> void:
	h.can_sever = false
	h.set_meta(&"bone_safe", true)


func bolt() -> void:
	_launch(ev.tip, ev.aim_dir, 1.0)
	cue("stone_whistle", ev.tip)


func burst() -> void:
	var foot := feet_point()
	var way := flat_aim()
	for tier: float in cfg.tiers:
		var at := Vector3(ev.tip.x, foot.y + tier, ev.tip.z)
		if sees(ev.tip, at):
			_launch(at, way, 1.0 / 3.0)
	cue("release_blades", ev.tip)


## The core is a normal swept Bolt. Its centre can hit a Ward or another
## spell. On a soft contact the wind carries the same edge farther, with
## no second automatic Bolt and no new allowance against that body.
func _launch(at: Vector3, way: Vector3, k: float) -> void:
	var speed := maxf(spec.speed_mps, float(home.throw_mps())) * float(cfg.speed_k)
	var track := {"at": at, "from": at, "d": way, "speed": speed, "k": k, "half": float(cfg.span_m),
		"hit": {}, "m": 0.0, "range": float(cfg.burst_m) if spec.form == "burst" else float(cfg.flight_m)}
	var p := throw_body("blades", budget * k, _contact.bind(track), Wind.tip, at, way, speed)
	if p == null:
		return
	p.hits = 1
	p.kind = "cut"
	p.can_sever = false
	p.radius = float(cfg.band_m)
	p.half = Vector3.ZERO
	p.g = 0.0
	p.drag = 0.0
	track.p = p
	flights.append(track)


func _contact(p: SolidPieces.Piece, hit: Dictionary, track: Dictionary) -> void:
	if p.ward_hit or hit.get("ward", false) or hit.get("curtain", false):
		track.stopped = true
		if p.ward_hit:
			note("ward")
		return
	if not hit.get("first", false):
		return
	track.hit = hit
	p.state = SolidPieces.GONE
	# Breakable damage from the core was already queued by SolidPieces.
	if not hit.body:
		_prop(SolidPieces.breakable_of(hit.collider), hit.at, track.d, float(track.k), true)


func _fly(track: Dictionary, dt: float) -> void:
	var p: SolidPieces.Piece = track.p
	if track.get("stopped", false) or (p != null and not p.in_flight() and track.hit.is_empty()):
		track.p = null
		flights.erase(track)
		return
	var a: Vector3 = track.at
	var b: Vector3
	var stop := false
	if not track.hit.is_empty():
		b = track.hit.at
		stop = not track.hit.body
		track.p = null
		track.hit = {}
	elif p != null:
		b = p.pos
		if p.vel.length() > 0.1:
			track.d = p.vel.normalized()
	else:
		b = a + track.d * float(track.speed) * dt
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK))
		if not hit.is_empty():
			b = hit.position
			_prop(SolidPieces.breakable_of(hit.collider), b, track.d, float(track.k))
			stop = true
	var left := float(track.range) - float(track.m)
	if a.distance_to(b) >= left:
		b = a.move_toward(b, left)
		stop = true
	if a.distance_squared_to(b) > 0.000001:
		var lane := Lane.new(a, b, float(track.half), float(cfg.band_m), track.from)
		_mow(lane, float(track.k))
		track.m = float(track.m) + lane.length
		track.at = b
	if stop or track.get("stopped", false):
		if p != null:
			p.state = SolidPieces.GONE
		track.p = null
		flights.erase(track)
		splash(b, -track.d, 9, 2.7, 0.047, [Art.GOLD, Wind.MINT])


func wall() -> void:
	var at := spot_ahead()
	if at.is_finite():
		pivot = at + UP * float(cfg.waist_m)
		lasting = true
		cue("release_blades", pivot)


func raise() -> void:
	wall()


func nova() -> void:
	fan = feet_point() + UP * float(cfg.waist_m)
	cue("release_blades", fan)


func imbue() -> void:
	set_coat(_shake)
	_watch = court.solid
	_watch.blade_walls.append(self)
	_hat()
	cue("release_blades", halo)


## A lower hit still hurts. The hat shakes and sheds sparks where the rim
## is, so the owner sees the height that remained unguarded.
func _shake(_h: HitEvent, _p: VoxelPart) -> void:
	if not halo.is_finite() or told.has("shed"):
		return
	splash(halo, UP, 12, 2.4, 0.052, [Wind.MINT, Art.GOLD])
	note("shed", halo)


func _hat() -> void:
	var head: VoxelPart = source.by_name.get("head")
	if is_instance_valid(head) and not head.missing and not head.severed:
		halo = head.global_position + UP * float(cfg.hat_m)
	else:
		halo = source.torso.global_position + UP * 0.91


## Resolve against the same shortened flight segment as every other curtain.
## A side shot beneath the brim gets through. One downward strike spends it.
func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if coat <= 0.0 or p.caster == source or motion.y >= -0.00001 or not halo.is_finite():
		return {}
	var top := p.pos.y - SolidPieces.reach(p, UP) - halo.y
	if top < 0.0 or top > -motion.y:
		return {}
	var fraction := top / -motion.y
	var at := p.pos + motion * fraction
	at.y = halo.y
	if at.distance_to(halo) > float(cfg.disc_m) or not sees(halo, at):
		return {}
	return {"curtain": self, "at": at, "fraction": fraction}


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if coat <= 0.0:
		return false
	coat = 0.0
	_watch.cut_at_curtain(p, cut.at, UP)
	cue("brand_clang", cut.at)
	splash(cut.at, UP, 14, 2.75, 0.058, [Art.GOLD, Wind.MINT])
	note("burst_coat", cut.at)
	return true


func _exit_tree() -> void:
	for track: Dictionary in flights:
		if track.p != null:
			track.p.on_contact = Callable()
			track.p = null
	if is_instance_valid(_watch):
		_watch.blade_walls.erase(self)
	super()


func work(dt: float) -> void:
	fabric.step(dt)
	for s: Dictionary in streaks.duplicate():
		if age - float(s.born) > float(cfg.trail_s):
			streaks.erase(s)
	for s: Dictionary in stuck.duplicate():
		if age >= float(s.end) or not is_instance_valid(s.b) or s.b.broken:
			stuck.erase(s)
	for track: Dictionary in flights.duplicate():
		_fly(track, dt)
	if retired or age >= spec.duration_s:
		pivot = Vector3.INF
		coat = 0.0
	if coat > 0.0:
		_hat()
	if fan.is_finite():
		var next := spec.radius_m * minf(1.0, age / float(cfg.ring_s))
		_circle(fan, radius, next)
		radius = next
		if age >= float(cfg.ring_s):
			fan = Vector3.INF
	if sprung() != null:
		var low: Vector3 = trap.at + UP * float(cfg.tiers[0])
		_circle(low, 0.0, float(trap.r) + 0.22)
		trap.clear()
		splash(low, UP, 20, 2.9, 0.04, [Wind.MINT, Art.GOLD])
	var ray := stream(dt)
	if not ray.is_empty():
		var start: Vector3 = ray.from
		var end: Vector3 = start + ray.dir * float(cfg.beam_m)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, end, MASK))
		if not hit.is_empty():
			end = hit.position
		plane = Lane.new(start, end, float(cfg.span_m), float(cfg.band_m), start) if start.distance_to(end) > 0.02 else null
	elif pivot.is_finite():
		var d := flat_aim()
		if spec.form == "raise":
			d = d.rotated(UP, age * TAU * float(cfg.hunt_hz))
			var ray_end := pivot + d * float(cfg.hunt_m)
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pivot, ray_end, MASK))
			plane = Lane.new(pivot, hit.get("position", ray_end), 0.27, float(cfg.band_m), pivot)
		else:
			var v := d * float(cfg.wall_m)
			plane = Lane.new(pivot - v, pivot + v, spec.radius_m * float(cfg.wall_k), float(cfg.band_m), pivot)
	else:
		plane = null
	if age >= _next:
		_next = age + float(cfg.beat_s)
		if plane != null:
			_mow(plane, 1.0)
		if coat > 0.0:
			_circle(halo, 0.0, float(cfg.disc_m))


func _circle(centre: Vector3, inner: float, outer: float) -> void:
	if outer - inner < 0.001:
		return
	var v := flat_aim() * outer
	var circle := Lane.new(centre - v, centre + v, outer, float(cfg.band_m), centre)
	circle.flat = true
	circle.inner = inner
	circle.outer = outer
	_mow(circle, 1.0)


func _mow(lane: Lane, k: float) -> void:
	for f: Fighter in others():
		if left_for(f) < 0.10 or (not f is Creature and DuelDodge.passing(f)):
			continue
		var cuts := []
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed or harvested.has(p):
				continue
			var at := lane.box(p.global_transform, p.half_ext)
			if at.is_finite() and _clear(lane, at):
				cuts.append([p, at])
		if cuts.is_empty():
			continue
		# Split this contact over the limbs it actually crosses. Leave a
		# reserve for a trailing wrist or ankle in the following sweep.
		var portion := minf(budget * k, left_for(f) * 0.73) / (cuts.size() * maxf(0.001, budget))
		for cut: Array in cuts:
			var p: VoxelPart = cut[0]
			var at: Vector3 = cut[1]
			var d := lane.eye.direction_to(at).slide(UP).normalized() if lane.flat else lane.d
			if d.is_zero_approx():
				d = flat_aim()
			var free := left_for(f)
			_slice(f, p, at, d, portion, -PI / 6.0)
			if blocked.has(f.get_instance_id()):
				break
			if left_for(f) < free:
				harvested[p] = at
				streaks.append({"p": p, "local": p.to_local(at), "dir": d, "born": age})
				note("mown", harvested.size())
	fabric.cut(self, lane)


func _clear(lane: Lane, at: Vector3) -> bool:
	if not sees(lane.eye, at):
		return false
	if lane.flat or lane.eye == pivot:
		return true
	# The wing cannot appear on the far side of a door jamb just because
	# the wand sees around the jamb. Check its own strip of travel as well.
	var lip := lane.eye + lane.across * lane.across.dot(at - lane.eye)
	return sees(lane.eye, lip) and sees(lip, at)


func felt(school: String, at: Vector3, r: float, _energy: float, away: Vector3) -> void:
	if school != "earth":
		return
	for track: Dictionary in flights:
		if track.has("blunted"):
			continue
		var side: Vector3 = (track.d as Vector3).cross(UP).normalized() * float(track.half)
		var here: Vector3 = track.at
		var near := Geometry3D.get_closest_point_to_segment(at, here - side, here + side)
		if at.distance_to(near) > r or not sees(at, near):
			continue
		track.blunted = true
		track.half = by_size("half_m")
		track.k = float(track.k) * float(cfg.blunt_k)
		var turn := -1.0 if away.is_finite() and (track.d as Vector3).cross(at - away).y < 0.0 else 1.0
		track.d = (track.d as Vector3).rotated(UP, turn * float(cfg.deflect_rad))
		track.speed = float(track.speed) * float(cfg.blunt_k)
		track.from = here
		if track.p != null:
			track.p.vel = track.d * float(track.speed)
		for sign_: float in [-1.0, 1.0]:
			splash(here + side * sign_ * 0.61, UP, 10, 3.0, 0.055, [Wind.MINT, Art.GOLD])
		note("blunted", here)
		cue("brand_clang", here)
	if not trap.is_empty() and at.distance_to(trap.at) < r:
		trap.clear()
		note("buried", at)
	if pivot.is_finite() and at.distance_to(pivot) <= r + float(cfg.wall_m) and sees(pivot, at):
		pivot = Vector3.INF
		plane = null
		note("buried", at)
		splash(at, UP, 14, 2.8, 0.047, [Wind.MINT, Art.GOLD])


func hazard(at: Vector3) -> Vector3:
	if pivot.is_finite():
		if spec.form == "raise" and at.slide(UP).distance_to(pivot.slide(UP)) <= float(cfg.hunt_m):
			return pivot
		if plane != null and plane.segment(at, at + UP * 1.8).is_finite():
			return pivot
	return super(at)


func paint(out: Array) -> void:
	Wind.paint(self, out)


func glows() -> Array:
	return []
