extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The spell first lands a watched lens. Only then is the edge drawn,
## from the viewer toward the caster, with no preference for a hand.
const Edge := preload("res://scripts/duel/pairs/sight_edge_art.gd")
var threads := []
var _dull := false
var _cut := {}
var _ledger := {}


func core() -> Color:
	return Edge.GILT


func flight(t: float, speed: float) -> Array:
	var out := super(t, speed)
	if not _dull:
		Edge.flight(out, t)
	return out


func busy() -> bool:
	return super() or not threads.is_empty()


## Intersect the exact segment in the local frame of each candidate.
## Order by entry distance, not by part order or closeness of centres.
static func first_on_line(f: Fighter, brow: VoxelPart, eye: Vector3, end: Vector3, margin: float) -> Dictionary:
	var best := INF
	var result := {"p":brow, "at":eye, "n":0.0}
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p == brow or p.missing or p.severed or p == f.head:
			continue
		var box := AABB(-p.half_ext, p.half_ext * 2.0)
		var entry: Variant = box.grow(margin).intersects_segment(p.to_local(eye), p.to_local(end))
		if not entry is Vector3:
			continue
		var at := p.to_global((entry as Vector3).clamp(-p.half_ext, p.half_ext))
		var dist := eye.distance_to(at)
		if dist < best:
			best = dist
			result = {"p":p, "at":at, "n":dist}
	return result


func _line(f: Fighter) -> Dictionary:
	var eye := Sight.point(f)
	var p := Sight.brow(f)
	var target := Sight.point(source)
	if not eye.is_finite() or not target.is_finite() or not is_instance_valid(p):
		return {}
	if spec.form == "wall" and not pane.is_empty():
		var half: Vector3 = pane.side * float(pane.r)
		var cross := Geometry3D.get_closest_points_between_segments(eye, target, pane.at - half, pane.at + half)
		target = cross[1]
	elif spec.form == "raise" and tower.is_finite():
		target = tower
	if not sees(eye, target) or eye.distance_to(target) < 0.021:
		return {}
	var hit := first_on_line(f, p, eye, target, float(cfg.clear_m))
	# A physical grab at the enchanted sleeve has a known endpoint.
	# No hand override for ranged attacks, even during a drawing.
	if spec.form == "imbue" and not f is Creature and f.holding != null and f.arm.has(f.holding.side):
		var hand: VoxelPart = f.arm[f.holding.side].fore
		if is_instance_valid(hand) and not hand.severed and not hand.missing and sees(eye, hand.global_position):
			hit = {"p":hand, "at":hand.global_position, "n":eye.distance_to(hand.global_position)}
	hit["eye"] = eye
	hit["to"] = target
	return hit


func gazed(f: Fighter, brow: VoxelPart, _at: Vector3, first: bool) -> void:
	if not first:
		for q: Dictionary in threads:
			if q.f == f:
				q.last = age
		return
	if _dull or not is_instance_valid(brow):
		return
	var hit := _line(f)
	if hit.is_empty():
		return
	var time := float(cfg.beam_set_s) if spec.form == "beam" else float(cfg.grit_s)
	threads.append({"f":f, "line":hit, "start":age, "ready":age + time, "last":age, "spent":false, "until":age + time + float(cfg.linger_s)})
	cue("stone_whistle", hit.eye)
	note("thread", hit)


func _trace(q: Dictionary) -> void:
	var f: Fighter = q.f
	if not home.can_hit(f) or not is_instance_valid(source) or not source.alive or DuelDodge.passing(f):
		threads.erase(q)
		return
	if q.spent:
		if age >= q.until:
			threads.erase(q)
		return
	if spec.form == "beam" and (held < 0.0 or age - q.last > float(cfg.beam_grace_s)):
		threads.erase(q)
		return
	var hit := _line(f)
	if hit.is_empty():
		threads.erase(q)
		note("cover", f)
		return
	q.line = hit
	if age < q.ready or _cut.has(f):
		return
	q.spent = true
	_cut[f] = true
	var d: Vector3 = hit.eye.direction_to(hit.to)
	var p: VoxelPart = hit.p
	if not is_instance_valid(p) or warded(f, -d, hit.at, "blades"):
		return
	var j := budget * float(cfg.cut_k) * Tuning.f("combo.payload_share")
	# A shallow, non-severing payload uses only the reserved slice.
	var direction := d if float(hit.n) > 0.0 else -d
	var h := blow(f, p, hit.at, direction, j, "blades", "cut")
	if h == null:
		return
	h.can_sever = false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"depth_k", float(cfg.depth_k))
	h.set_meta(&"mind_cast", cast_id)
	var tangent := d.cross(UP).normalized()
	if tangent.is_zero_approx():
		tangent = Vector3.RIGHT
	tangent = tangent.rotated(d, PI / 6.0)
	SpellHits.set_edge(h, tangent * float(cfg.half_edge_m) * 2.0)
	SpellHits.set_cast(h, _ledger)
	q.line.at = h.point
	splash(h.point, -direction, 10, 2.79, 0.046, [Edge.GILT, Lens.ROSE, Edge.WHITE], 0.96)
	cue("impact_blades_body", h.point)
	note("sight_cut", p)
	note("cuts", int(told.get("cuts", 0)) + 1)


func work(dt: float) -> void:
	super(dt)
	if retired or not home.live():
		threads.clear()
		return
	for q: Dictionary in threads.duplicate():
		_trace(q)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school not in ["earth", "light"]:
		return
	if school == "earth":
		for p: SolidPieces.Piece in thrown:
			if not _dull and p.in_flight() and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
				_dull = true
				splash(p.pos, UP, 8, 2.36, 0.048, [Edge.GILT, Edge.TARNISH], 0.37)
				note("dull", p.pos)
	for q: Dictionary in threads.duplicate():
		if q.spent:
			continue
		var point := Geometry3D.get_closest_point_to_segment(at, q.line.eye, q.line.to)
		if at.distance_to(point) <= r and sees(at, point):
			threads.erase(q)
			note("dull" if school == "earth" else "clear", point)
			cue("brand_clang", point)


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	super(a, b, width, skin)
	for q: Dictionary in threads.duplicate():
		var pts := Geometry3D.get_closest_points_between_segments(a, b, q.line.eye, q.line.to)
		if not q.spent and (q.f == skin or pts[0].distance_to(pts[1]) < width):
			threads.erase(q)
			note("clear", pts[1])


func paint(out: Array) -> void:
	super(out)
	Edge.paint(self, out)


func glows() -> Array:
	if not threads.is_empty():
		return [{"at":threads[0].line.at, "c":Edge.GILT, "e":1.63, "r":1.43}]
	return []
