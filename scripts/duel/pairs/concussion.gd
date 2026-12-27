extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Psychic + Earth. The pink lens can pass an averted face.
## The grit inside it can still be blown aside after the lens lands.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Brow := preload("res://scripts/duel/pairs/stone_brow.gd")
const Art := preload("res://scripts/duel/pairs/concussion_art.gd")
var stones := []
var echoes := []
var _stripped := false


func core() -> Color:
	return Art.OCHRE


func flight(t: float, speed: float) -> Array:
	var out := super(t, speed)
	if not _stripped:
		Art.flight(out, t)
	return out


func busy() -> bool:
	return super() or not stones.is_empty() or not echoes.is_empty() or Mind.busy(self)


func gazed(f: Fighter, brow: VoxelPart, at: Vector3, first: bool) -> void:
	if _stripped or not is_instance_valid(brow):
		return
	if not first:
		# A held beam may deepen an existing lag but can never hold
		# the timer open, even if the enemy looks away and back.
		if spec.form == "beam" and Mind.owns(self, f):
			var q := Mind.current(f)
			var strength := float(cfg.helmet_k) if q.get_meta(&"guarded", false) else 1.0
			var cap := 0.16 * strength
			var delta := float(cfg.beam_lag_gain) * strength * get_physics_process_delta_time()
			Mind.lengthen(self, f, minf(delta, maxf(0.0, cap - q.delay)))
			told["beam_lag"] = q.delay
		return
	var away := Sight.point(source).direction_to(at)
	var from := at - away * float(cfg.start_m)
	if spec.form == "rune":
		from = at + UP * float(cfg.start_m)
	elif spec.form == "raise" and tower.is_finite():
		from = tower
	elif spec.form == "wall" and not pane.is_empty():
		from = pane.at + pane.side * clampf((at - pane.at).dot(pane.side), -float(pane.r), float(pane.r))
	if not sees(from, at):
		note("cover", at)
		return
	stones.append({"from":from, "at":at, "f":f, "p":brow, "d":away, "last":from,
		"born":age, "land":age + float(cfg.windup_s), "helmet":Brow.helmet(f)})
	note("grit", from)


func _scatter(q: Dictionary, why: String) -> void:
	stones.erase(q)
	splash(q.last, UP, 10, 2.1, 0.052, [Art.OCHRE, Art.SHALE, Lens.PEARL], 0.38)
	note(why, q.last)


func _advance(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or DuelDodge.passing(f):
		_scatter(q, "escaped")
		return
	var at := Sight.point(f)
	if not at.is_finite() or at.distance_to(q.at) > float(cfg.slip_m):
		_scatter(q, "escaped")
		return
	var u := clampf((age - float(q.born)) / float(cfg.windup_s), 0.0, 1.0)
	var point: Vector3 = q.from.lerp(at, u * u)
	if not sees(q.last, point):
		_scatter(q, "cover")
		return
	q.last = point
	if age < q.land:
		return
	stones.erase(q)
	if warded(f, q.d, at, "earth"):
		return
	var k := float(cfg.burst_k) if spec.form == "burst" else 1.0
	var reduction := float(cfg.helmet_k) if q.helmet else 1.0
	var weight := Tuning.f("combo.payload_share") * k
	var h := blow(f, p, at, q.d, budget * weight * float(cfg.hit_k), "earth")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"mind_cast", cast_id)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(weight))
	var strength := clampf(spec.power, 0.74, 1.0)
	var span := Tuning.f("combo.concussion.s") * k * strength * reduction
	var delay := Tuning.f("combo.concussion.lag_s") * reduction
	if Mind.lag(self, f, span, delay):
		Mind.current(f).set_meta(&"guarded", q.helmet)
		echoes.append({"f":f, "trail":[], "next":age})
		note("lag", f)
		if q.helmet:
			note("helmet", f)
	# One brow snap, local to the struck part, separate from the lens's
	# whole-body recoil. There is no extra fall or duplicate body credit.
	if not p.freeze:
		var impulse: Vector3 = q.d * float(cfg.snap_mps) * weight * reduction * float(home.room.yields(f))
		p.apply_central_impulse(impulse * p.mass)
	splash(h.point, -q.d, 16, 2.66, 0.061, [Art.OCHRE, Art.SHALE, Lens.ROSE], 0.51)
	cue("rock_knock", h.point)
	note("brow_stone", p)


func _ghost(q: Dictionary) -> void:
	var f: Fighter = q.f
	if not Mind.owns(self, f):
		echoes.erase(q)
		return
	if age < q.next:
		return
	q.next = age + float(cfg.step_s)
	var head := Sight.point(f)
	if not head.is_finite():
		Mind.clear_cast(self, f)
		return
	var foot := ground(f.torso.global_position)
	q.trail.append({"head":head, "foot":foot, "t":age})
	while not q.trail.is_empty() and age - float(q.trail[0].t) > float(cfg.trail_s):
		q.trail.pop_front()


func work(dt: float) -> void:
	super(dt)
	if retired or not home.live():
		stones.clear()
		for q: Dictionary in echoes:
			Mind.clear_cast(self, q.f)
		echoes.clear()
		return
	for q: Dictionary in stones.duplicate():
		_advance(q)
	for q: Dictionary in echoes.duplicate():
		_ghost(q)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school != "light":
		return
	for q: Dictionary in echoes:
		if is_instance_valid(q.f) and Brow.top(q.f).distance_to(at) < r + 0.34:
			Mind.clear_cast(self, q.f)
			note("clear", at)
	for q: Dictionary in stones.duplicate():
		if at.distance_to(q.last) <= r or at.distance_to(q.at) <= r:
			_scatter(q, "clear")


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	super(a, b, width, skin)
	for q: Dictionary in echoes:
		if not Mind.owns(self, q.f):
			continue
		var at := Brow.top(q.f)
		if q.f == skin or Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) < width + 0.22:
			Mind.clear_cast(self, q.f)
			note("clear", at)


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if not _stripped and p.in_flight() and at.distance_to(p.pos) <= r + p.radius and sees(at, p.pos):
			_stripped = true
			splash(p.pos, UP, 14, 2.17, 0.053, [Art.OCHRE, Art.SHALE], 0.21)
			note("separated", p.pos)
	for q: Dictionary in stones.duplicate():
		var point := Geometry3D.get_closest_point_to_segment(at, q.last, q.at)
		if at.distance_to(point) <= r + float(cfg.wind_m) and sees(at, point):
			_scatter(q, "separated")


func paint(out: Array) -> void:
	super(out)
	Art.paint(self, out)


func glows() -> Array:
	if not stones.is_empty():
		return [{"at":stones[0].last, "c":Art.OCHRE, "e":1.35, "r":1.89}]
	if tower.is_finite():
		return [{"at":tower, "c":Lens.ROSE, "e":1.29, "r":2.26}]
	return []
