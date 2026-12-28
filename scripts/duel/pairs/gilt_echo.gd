extends "res://scripts/duel/pairs/razor.gd"
## Flight records are short world strips. A surviving wound can deepen only
## when the same patch of that part is still on the live strip.

const Lane := preload("res://scripts/duel/pairs/scythe_lane.gd")
const Silk := preload("res://scripts/duel/pairs/scythe_silk.gd")
const Dial := preload("res://scripts/duel/pairs/gilt_edge_art.gd")
var fabric := Silk.new()
var lines := []
var shining := []
var _wounds := {}
var _echoed := {}
var _leased := {}
var _front := false
var _muted := false
var _deep := false
var _again := false
var _sleeve_at := Vector3.INF
var _last_beam := Vector3.INF


func start() -> void:
	fabric.setup(home, court)
	super()


func release_look() -> Dictionary:
	return {"chunks": Dial.GILT, "sparks": Dial.PALE, "light": Dial.PALE[1], "shape": "block", "n": 12}


func _drawing() -> Callable:
	return Dial.flying


func _impact_colors() -> Array:
	return Dial.GILT


func _flash() -> Dictionary:
	return Dial.flash()


func _enemy(f: Fighter, _delayed := false) -> bool:
	if not is_instance_valid(f) or not home.can_hit(f) or f == source or DuelDodge.passing(f):
		return false
	if f is Creature:
		return not _allied_summon(f)
	return not friend(f)


func _prepare(h: HitEvent) -> void:
	if not _again:
		return
	h.can_sever = false
	h.set_meta(&"gilt_replay", true)
	h.set_meta(&"bone_safe", true)
	var tier := clampi(spec.size_class, 0, 2)
	var size := mini(2, tier + 1) if _deep else mini(tier, 1)
	h.set_meta(&"depth_k", float(cfg.depth[size]))
	h.set_meta(&"echo_step", size)


func _record(a: Vector3, b: Vector3, turn: float, k: float, span := -1.0, radial := false) -> void:
	if retired or _muted or not a.is_finite() or not b.is_finite() or a.distance_squared_to(b) < 0.0009:
		return
	if lines.size() >= int(cfg.lane_n):
		return
	var lane := Lane.new(a, b, by_size("half_m") if span < 0.0 else span, float(cfg.band_m), a)
	lane.across = Art.edge(lane.d, turn)
	lane.normal = lane.across.cross(lane.d).normalized()
	if radial:
		lane.flat = true
		lane.outer = lane.length
	lines.append({"lane": lane, "a": a, "b": b, "k": k, "turn": turn, "at": age + Tuning.f("combo.time.replay_s")})
	note("inscribed", a)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if retired or not hit.get("first", false):
		return
	if not p.ward_hit and not hit.get("curtain", false) and not p.has_meta(&"blunted"):
		var a: Vector3 = p.get_meta(&"range_from")
		var edge: Vector3 = hit.at + hit.dir * (0.059 if hit.get("body", false) else -0.031)
		_record(a, edge, turn, k)
	_front = true
	super(p, hit, k, turn)
	_front = false


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if coat > 0.0 and is_instance_valid(sleeve):
		_sleeve_at = sleeve.global_position
		note("shed")
		if h.school == "chaos":
			_muted = true
	super(h, sleeve)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if retired or not _enemy(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	if SpellHits.turned_by_ice(p, "cut", "blades"):
		cue("brand_clang", at)
		note("ice", at)
		return
	var id := f.get_instance_id()
	var strike_k := 1.0 / (1.0 + Tuning.f("combo.payload_share"))
	var used := float(_leased.get(id, 0.0))
	var cost := minf(strike_k - used, k * strike_k)
	if cost <= 0.001:
		return
	var before := left_for(f)
	super(f, p, at, d, cost, turn)
	if left_for(f) >= before:
		return
	_leased[id] = used + cost
	if not _wounds.has(id):
		_wounds[id] = {"part": p.get_instance_id(), "local": p.to_local(at)}
		note("pressure", id)
		if f is Creature:
			note("beast_edge", id)
		if spec.form == "imbue":
			note("returned", id)
	if not _front and spec.form == "imbue" and _sleeve_at.is_finite():
		_record(_sleeve_at, at + d * 0.12, turn, 1.0)


func _strike_back(q: Dictionary, f: Fighter, p: VoxelPart, point: Vector3, same: bool) -> void:
	var id := f.get_instance_id()
	var lane: Lane = q.lane
	var d := lane.d
	if f.stone_n > 0 and p.stone or SpellHits.turned_by_ice(p, "cut", "blades"):
		note("ice", point)
		return
	if warded(f, d, point, "blades"):
		return
	var share_ := Tuning.f("combo.payload_share")
	var force := budget * float(q.k) * share_ / (1.0 + share_)
	var fresh := not struck.has(id)
	_sheet = float(q.turn)
	_again = true
	_deep = same
	var h := blow(f, p, point, d, force, "blades", "cut")
	_again = false
	_deep = false
	if h != null:
		_echoed[id] = true
		if fresh:
			pay_off(f, d, float(cfg.recoil_mps) * share_, _flash(), "blades")
		cue("impact_blades_body", point)
		note("deeper" if same else "crossing", id)


func _cross(q: Dictionary, f: Fighter) -> void:
	var id := f.get_instance_id()
	if _echoed.has(id) or blocked.has(id) or not _enemy(f, true):
		return
	var lane: Lane = q.lane
	var hit := {}
	var old: Dictionary = _wounds.get(id, {})
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var pt := lane.box(p.global_transform, p.half_ext)
		if not pt.is_finite():
			continue
		var same := false
		if int(old.get("part", 0)) == p.get_instance_id():
			var wound := p.to_global(old.local)
			var centre := Geometry3D.get_closest_point_to_segment(wound, q.a, q.b)
			var v := wound - centre
			if absf(v.dot(lane.across)) <= lane.half and absf(v.dot(lane.normal)) <= float(cfg.retrace_m) and absf(v.dot(lane.d)) <= 0.06:
				same = true
				pt = wound
		var lip := lane.eye + lane.across * (pt - lane.eye).dot(lane.across)
		if not sees(lane.eye, pt) or not sees(lane.eye, lip) or not sees(lip, pt):
			continue
		var gap := lane.eye.distance_squared_to(pt)
		if same or gap < float(hit.get("gap", INF)):
			hit = {"p": p, "at": pt, "same": same, "gap": gap}
		if same:
			break
	if not hit.is_empty():
		_strike_back(q, f, hit.p, hit.at, hit.same)


func _repeat(q: Dictionary) -> void:
	var lane: Lane = q.lane
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q.a, q.b, MASK))
	if not hit.is_empty():
		q.b = hit.position - lane.d * 0.02
		note("stopped", hit.position)
		if ((q.b as Vector3) - lane.eye).dot(lane.d) <= 0.03:
			return
		var clipped := Lane.new(lane.eye, q.b, lane.half, lane.thin, lane.eye)
		clipped.across = lane.across
		clipped.normal = lane.normal
		clipped.flat = lane.flat
		clipped.outer = clipped.length
		q.lane = clipped
	for f: Fighter in others():
		_cross(q, f)
	fabric.cut(self, q.lane)
	shining.append({"a": q.a, "b": q.b, "turn": q.turn, "born": age})
	if not told.has("replayed") or float(told.replayed) < age - 0.06:
		cue("stone_whistle", q.a)
	note("replayed", age)


# The golden teeth warn on placement. Only an armed line spends the first cut.
func _curtain() -> void:
	if age >= float(cfg.arm_s):
		super()


func _curtain_echo() -> void:
	if posts.is_empty():
		return
	for h: float in [0.39, 0.93, 1.48]:
		_record(posts[0] + UP * h, posts.back() + UP * h, 0.0, 1.0, 0.29)


func _ring_echo(a: Vector3, r: float) -> void:
	var n := int(cfg.ring_n)
	for i in n:
		var d := flat_aim().rotated(UP, TAU * i / n)
		_record(a, a + d * r, -PI / 6.0, 1.0, r * tan(PI / n), true)


func work(dt: float) -> void:
	fabric.step(dt)
	if retired:
		return
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_sleeve_at = source.torso.global_position
		_razor_reply = coat_grab(source.grabbed_by, _sleeve_at)
		coat = 0.0
		note("shed")
		note("burst_coat", _sleeve_at)
	if not posts.is_empty() and age > spec.duration_s:
		_curtain_echo()
	var field := fan
	var step_at: Vector3 = trap.get("at", Vector3.INF)
	var r := float(trap.get("r", 0.0))
	var saw_tick := held >= 0 and age >= _next
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.ward_hit or p.has_meta(&"blunted") or not p.has_meta(&"range_from"):
			continue
		var a: Vector3 = p.get_meta(&"range_from")
		if a.distance_to(p.pos) >= float(cfg.burst_m if spec.form == "burst" else cfg.air_m):
			_record(a, p.pos, 0.0, 0.333 if spec.form == "burst" else 1.0)
			p.state = SolidPieces.GONE
	super(dt)
	if field.is_finite() and not fan.is_finite():
		_ring_echo(field, spec.radius_m)
	if step_at.is_finite() and trap.is_empty() and told.has("sprung"):
		_ring_echo(step_at + UP * 0.32, r)
	if saw_tick and not saw.is_empty() and not saw.hit.get("ward", false):
		if not _last_beam.is_finite() or _last_beam.distance_to(saw.to) >= float(cfg.band_m) * 2.0:
			_record(saw.from, saw.to, sin(age * 14.0) * 0.6, 1.0)
			_last_beam = saw.to
	shining = shining.filter(func(s): return age - float(s.born) < float(cfg.shine_s))
	for q: Dictionary in lines.duplicate():
		if age >= float(q.at):
			lines.erase(q)
			_repeat(q)


func _close(q: Dictionary, at: Vector3, r: float) -> bool:
	return Geometry3D.get_closest_point_to_segment(at, q.a, q.b).distance_to(at) < r + float(q.lane.half)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if retired:
		return
	super(school, at, r, energy, from)
	if school not in ["chaos", "earth"]:
		return
	var active := false
	for q: Dictionary in lines.duplicate():
		if _close(q, at, r):
			lines.erase(q)
			active = true
	if school == "chaos":
		for p: SolidPieces.Piece in thrown:
			if p.in_flight() and at.distance_to(p.pos) <= r + p.radius:
				_muted = true
		if not trap.is_empty() and at.distance_to(trap.at) < r + float(trap.r):
			_muted = true
		if coat > 0.0 and at.distance_to(source.torso.global_position) < r:
			_muted = true
		if hunt.is_finite() and at.distance_to(hunt) < r + 0.55:
			_muted = true
		for post: Vector3 in posts:
			if near_flat(at, post, r):
				_muted = true
	if active or _muted:
		note("scrambled" if school == "chaos" else "blunted", at)


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in lines:
		if _close(q, at + UP * 0.93, 0.52):
			return Geometry3D.get_closest_point_to_segment(at, q.a, q.b)
	return super(at)


func busy() -> bool:
	return super() or not lines.is_empty() or not shining.is_empty() or not fabric.hems.is_empty()


func retire() -> void:
	super()
	lines.clear()
	shining.clear()
	posts.clear()
	stuck.clear()
	hunt = Vector3.INF
	fan = Vector3.INF
	held = -1.0
	coat = 0.0
	trap.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Art.paint(self, out, false)
	Dial.path_marks(self, out)


func glows() -> Array:
	if not shining.is_empty():
		return [{"at": shining[0].b, "c": Dial.PALE[1], "e": 0.83, "r": 2.68}]
	return Art.glows(self)
