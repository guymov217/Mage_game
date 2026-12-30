extends "res://scripts/duel/pairs/door_cast.gd"
const CreatureSurfaceTrace := preload("res://scripts/creatures/creature_trace.gd")
const BLOCK_M := 0.253
const Stone := preload("res://scripts/duel/pairs/crater_stone.gd")
var rocks := []
var slides := {}
var _flank := 1.0
var _counter := {}


func start() -> void:
	court.hits.landed.connect(_wall_landed)
	super()


func _opposed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(source) or not source.alive or not f.alive or not eligible(f):
		return false
	# GravityCast.eligible already rejects allied summons.
	return true


func _wall_landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if not _counter.has(h):
		return
	var r: Dictionary = _counter[h]
	if r.f != f or r.p != p or res.is_empty() or res.get("blocked", false) or res.get("stopped", false) or res.get("clot", false) or res.get("cocoon", false) or res.get("stone", false):
		_counter.erase(h)
		return
	r.ready = true


func _tumble(f: Fighter) -> void:
	var id := f.get_instance_id()
	var span := control(f, float(cfg.tumble_s))
	if span > 0.0:
		if f is Creature:
			f.stagger = maxf(f.stagger, span)
		else:
			f.fall(span)
		note("tumbled", id)


func _counter_face(h: HitEvent, r: Dictionary) -> void:
	var q: Dictionary = r.q
	if retired or age >= float(r.until) or not _opposed(r.f) or not fields.has(q) or q.get("turned", false) or h.caster_id != source.slot:
		_counter.erase(h)
		return
	var f: Fighter = r.f
	var p: VoxelPart = r.p
	if f is Creature:
		if (not r.ready and trial_id <= 0) or (trial_id > 0 and f.last_spell_id != trial_id) or f.visual.cell_count() >= int(r.before):
			return
	elif not r.ready:
		return
	_counter.erase(h)
	if not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.stone or p.freeze or flat_gap(f, q.at) > float(q.r):
		return
	var d: Vector3 = q.dir
	var point := skin_at(f, q.at + d * float(cfg.side_m)) if f is Creature else p.global_position
	if r.clap:
		var live := false
		for other: Dictionary in fields:
			if other == q or not other.has("clap") or other.clap == q.clap or other.get("turned", false):
				continue
			live = flat_gap(f, other.at) <= float(other.r) and sees(other.exit, point) and not Mouth.guarded(self, f, other.gate, point, "earth")
			break
		if not live:
			return
	elif _backstop(f, d).get("rid", RID()) != r.wall:
		return
	var second := blow(f, p, point, -d, minf(left_for(f), h.momentum()), "earth")
	if second == null:
		return
	second.set_meta(&"school_trial", true)
	second.set_meta(&"crush_wall", true)
	second.set_meta(&"crush_origin", h.get_instance_id())
	if spec.form in ["wall", "imbue"] or spec.size_class == RecognitionResult.Size.SMALL:
		second.set_meta(&"bone_safe", true)
	eats(second, float(cfg.pit_m) * 0.86)
	note("clap" if r.clap else "crush", f.get_instance_id())
	cue("rock_knock", second.point)
	_tumble(f)


func exit_vector(at: Vector3) -> Vector3:
	if spec.form in ["raise", "rune"]:
		# The same clear shaft check is used for a floor mouth. The
		# actual slab rises, and the guard test is vertical.
		return UP * float(cfg.drop_m)
	var side := flat_aim().cross(UP) * _flank
	if spec.form == "nova":
		side = (feet_point() - at).slide(UP).normalized()
	var aim := UP * 1.02 + side * float(cfg.side_m)
	if spec.form in ["bolt", "beam", "imbue", "wall"] and not Mouth.clear(self, at, at + aim, 0.31):
		aim = UP * 1.02 - side * float(cfg.side_m)
	return aim


func _point(at: Vector3, r: float, k: float, wait := 0.0, single := 0) -> void:
	var n := marks.size()
	super(at, r, k, wait, single)
	if marks.size() > n:
		var q: Dictionary = marks.back()
		q["rise"] = spec.form in ["raise", "rune"]
		if q.rise:
			q.exit = q.at + UP * 0.082
			q.dir = UP
		if spec.form == "burst":
			q["clap"] = _flank


func burst() -> void:
	var at := ground(feet_point() + flat_aim() * float(cfg.blast_m))
	if not at.is_finite() or not sees(ev.tip, at + UP * 0.49):
		return
	for s: int in [1, -1]:
		_flank = float(s)
		_point(at, float(cfg.burst_m), 0.76)
	_flank = 1.0


func unfold(q: Dictionary) -> void:
	q["end"] = age + float(cfg.slab_s) + 0.19
	q["spent"] = false
	cue("rock_knock", q.exit)
	note("ejected", q.exit)


func _opposite(q: Dictionary) -> bool:
	if not q.has("clap"):
		return false
	for other: Dictionary in fields:
		if other != q and other.has("clap") and other.clap != q.clap and not other.get("turned", false):
			return true
	return false


func _backstop(f: Fighter, d: Vector3) -> Dictionary:
	var a := f.torso.global_position
	var reach := Tuning.f("combo.side_crush.gap_m")
	var query := PhysicsRayQueryParameters3D.create(a, a + d * reach, MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE)
	var skip: Array[RID] = []
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed:
			skip.append(part.get_rid())
	query.exclude = skip
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query)


## Project the slab's visible blocks through the creature's actual pose,
## not through its full movement box. Sweep only the inscribed sphere
## of each block and stop at the first exposed face along this lane.
func _slab_skin(q: Dictionary, a: Creature) -> Dictionary:
	var mouth: Vector3 = q.exit
	var axis: Vector3 = q.dir
	var side := axis.cross(UP)
	var span := float(cfg.side_m)
	var size := BLOCK_M
	var best := {}
	var limit := 1.0
	for i in 7:
		for j in 6:
			if i in [0, 6] and j in [0, 5]:
				continue
			var start := mouth + side * size * (i - 3) + UP * size * (j - 2.5)
			var hit := CreatureSurfaceTrace.actor(a, start, axis * span, size * 0.5, limit)
			if hit.is_empty() or float(hit.fraction) <= CreatureSurfaceTrace.EPS:
				continue
			var at: Vector3 = hit.position
			if (at - mouth).dot(axis) < 0.07:
				continue
			limit = float(hit.fraction)
			best = hit
			best["start"] = start
	if best.is_empty() or not sees(best.start, best.position):
		return {}
	return best


func _slam(q: Dictionary, f: Fighter, clap: bool) -> void:
	var id := f.get_instance_id()
	if not _opposed(f) or not eligible(f, q.single) or struck.has(id) or flat_gap(f, q.at) > q.r:
		return
	var d: Vector3 = q.dir
	var from: Vector3 = q.exit
	var p := brushes(f, from, float(cfg.side_m) + float(q.r)) if f is Creature else f.torso
	if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
		return
	var point := skin_at(f, from) if f is Creature else p.global_position
	if f is Creature and not q.rise:
		var delta := (point - from).slide(UP)
		if delta.dot(d) < 0.07 or delta.slide(d).length() > float(q.r) + 0.17:
			var contact := _slab_skin(q, f)
			if contact.is_empty():
				return
			point = contact.position
			p = contact.collider
			if not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.freeze:
				return
	if absf(point.y - q.at.y) > 2.39 or not sees(from, point):
		return
	if not q.rise:
		var radial := (point - from).slide(UP)
		if get_meta(&"rolled_receipt","")=="space+chaos" and absf(d.y)>0.99:
			radial = point-from
		if radial.dot(d) < 0.07 or radial.slide(d).length() > float(q.r) + 0.17 or Mouth.guarded(self, f, q.gate, point, "earth"):
			return
	var wall_ := {} if q.rise or clap else _backstop(f, d)
	var crush := clap or not wall_.is_empty()
	var speed := minf(Tuning.f("combo.max_push"), float(cfg.push_mps))
	var push := flat_aim() if q.rise else d
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := deliver(f, p, point, d, push, q.k, speed * (0.53 if crush else 1.0))
	if h == null:
		return
	splash(h.point, d, 7, 1.68, 0.084, Lip.ORE, 0.71)
	if q.rise:
		var up := 1.18 if spec.form == "rune" else 1.89
		if mobile(f) and sees(f.torso.global_position, f.torso.global_position + UP * 0.68):
			f.torso.apply_central_impulse(UP * minf(h.momentum(), up * f.torso.mass))
		note("tipped", id)
	elif crush:
		# Two opposite blows on one part in the same step would merge
		# to a zero impulse. Let the exact first one land, then check
		# the opposite face before consuming the rest of this budget.
		_counter[h] = {"f":f, "p":p, "q":q, "wall":wall_.get("rid", RID()), "clap":clap,
			"until":age + 0.155, "ready":false, "before":before}
		return
	if spec.form == "rune":
		_tumble(f)
	elif not q.rise and mobile(f):
		slides[id] = {"f":f, "d":d, "until":age + float(cfg.slide_s), "v":speed}
		note("thrown", id)


func _leave(q: Dictionary) -> void:
	if rocks.size() >= int(cfg.slab_n):
		return
	var dim := Vector3(0.76, 0.27, 0.48)
	if q.rise:
		dim = Vector3(0.48, 1.49 if spec.form == "raise" else 0.55, 0.48)
	var at: Vector3 = q.at if q.rise else q.at - q.dir * 0.84
	var p := Stone.deposit(self, at, dim, 7.7, Vector3.ZERO, q.rise)
	if p != null:
		note("slab", p)


func refresh(q: Dictionary, _dt: float, _read: bool) -> void:
	if q.spent or age - float(q.t) < float(cfg.slab_s):
		return
	q.spent = true
	if q.get("turned", false):
		return
	var clap := _opposite(q)
	for f: Fighter in others():
		_slam(q, f, clap)
	_leave(q)


func after(dt: float) -> void:
	for h: HitEvent in _counter.keys():
		_counter_face(h, _counter[h])
	for id: int in slides.keys():
		var row: Dictionary = slides[id]
		if age >= float(row.until) or not is_instance_valid(row.f) or not eligible(row.f) or not mobile(row.f):
			slides.erase(id)
			continue
		var f: Fighter = row.f
		var d: Vector3 = row.d
		var v := f.torso.linear_velocity.slide(UP)
		var next := float(row.v) * clampf((float(row.until) - age) / float(cfg.slide_s), 0.0, 1.0)
		if f.last_move.dot(d) < -0.18 or not _backstop(f, d).is_empty() or v.dot(d) < -0.17:
			slides.erase(id)
			continue
		if v.dot(d) < next:
			carry(f, v.slide(d) + d * next, 7.9, dt)


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in fields:
		if q.spent or q.get("turned", false):
			continue
		var spot := _centre(q)
		if spot.distance_to(at) <= 0.83 + r:
			q["turned"] = true
			q["spent"] = true
			q["away"] = spot.direction_to(at).cross(UP)
			splash(spot, UP, 14, 1.82, 0.059, Lip.ORE, 0.89)
			note("deflected", spot)


func _centre(q: Dictionary) -> Vector3:
	var u := clampf((age - float(q.t)) / float(cfg.slab_s), 0.0, 1.0)
	var from: Vector3 = q.exit
	if q.rise:
		return from + UP * u * 0.94
	return from + q.dir * float(cfg.side_m) * u


func busy() -> bool:
	return super() or not slides.is_empty() or not _counter.is_empty()


func retire() -> void:
	_counter.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_wall_landed):
		court.hits.landed.disconnect(_wall_landed)
	slides.clear()
	super()


func details(out: Array) -> void:
	for q: Dictionary in fields:
		var t := age - float(q.t)
		var d: Vector3 = q.dir
		var side: Vector3 = d.cross(UP) if not q.rise else q.axis
		var rise: Vector3 = UP if not q.rise else side.cross(UP)
		var centre := _centre(q)
		if q.get("turned", false):
			centre += q.away * 4.33 * t + UP * t
			rise = rise.rotated(side, t * 9.3)
		Lip.lip(out, q.exit, d, 0.81, t, 1.0)
		var size := BLOCK_M * minf(1.0, 0.28 + t * 9.8)
		for i in 7:
			for j in 6:
				if i in [0, 6] and j in [0, 5]:
					continue
				var face := centre + side * size * (i - 3) + rise * size * (j - 2.5)
				var n := (i * 23 + j * 17) % 3
				out.append(VoxelShape.cube(face, size, Lip.ORE[n], 0.37))
				if j == 2 or i == 3:
					out.append(VoxelShape.cube(face + d * size * 0.48, size * 0.51, Lip.JADE if j == 2 else Lip.ORE[3], 1.03))
