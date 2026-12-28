extends "res://scripts/duel/pairs/transmute_cast.gd"
## Air is the travelling body. The first facing patch has one brief
## gold edge during which reversed S still rescues the original cell.
const Wind := preload("res://scripts/duel/pairs/gale.gd")
const Cut := preload("res://scripts/duel/pairs/cut_panel.gd")
var wind: Wind
var patches := []
var touched := {}
var spent_paths := []


func start() -> void:
	wind = Wind.new(self, float(cfg.speed_mps))
	super()


func bolt() -> void:
	_blow(float(cfg.angle_deg), float(cfg.range_m))


func burst() -> void:
	_blow(float(cfg.fan_deg), float(cfg.burst_m))


func _blow(angle: float, reach: float) -> void:
	var g := wind.blow(ev.tip, ev.aim_dir, angle, reach, float(cfg.wind_s))
	g["tested"] = false
	cue("rain_blown", ev.tip)


func _front(g: Dictionary) -> void:
	# The advancing front samples flesh and cover at its real distance.
	# A closed aperture blocks the wind, even while feathers build up.
	var list := []
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		for a: Vector3 in meets_at(f, g.from, g.dir, float(g.far)):
			var w := wind.at(g, a)
			if float(w[0]) <= 0.0 or not sees(g.from, a) or _spent(g.from, a):
				continue
			var p := brushes(f, a, 0.72)
			if p != null:
				list.append({"f":f, "p":p, "at":a, "d":w[1], "k":lerpf(0.76, 1.0, float(w[0])), "gap":a.distance_squared_to(g.from)})
				break
	list.sort_custom(func(i, j): return i.gap < j.gap)
	for q: Dictionary in list:
		_impact(q.f, q.p, q.at, q.d, q.k, false)
	if not g.tested and wind.head(g) > 0.1:
		var hit := SpellPhysics.beam_contact(g.from, g.from + g.dir * wind.head(g), source)
		if not hit.is_empty() and ev.tip.distance_to(hit.at) <= wind.head(g):
			g.tested = true
			if not is_instance_valid(hit.get("fighter")):
				obstacle(SolidPieces.breakable_of(hit.get("collider")), hit.at, hit.get("n", -g.dir), g.dir)


func present(q: Dictionary) -> void:
	if spec.form != "nova":
		return
	var origin: Vector3 = q.at + UP * 0.73
	for i in 12:
		var d := flat_aim().rotated(UP, TAU * i / 12)
		var h := SpellPhysics.beam_contact(origin, origin + d * float(q.r), source)
		if not h.is_empty() and origin.distance_to(h.at) <= float(q.r) and not is_instance_valid(h.get("fighter")):
			obstacle(SolidPieces.breakable_of(h.get("collider")), h.at, h.get("n", -d), d)


func obstacle(b: Breakable, a: Vector3, n: Vector3, d: Vector3) -> void:
	if not is_instance_valid(b) or n.y > 0.61 or touched.has(b.get_instance_id()) or touched.size() >= (4 if spec.form == "nova" else 1):
		return
	var strip := spec.form == "beam"
	var r := float(cfg.slit_m if strip else cfg.patch_m) * Tuning.f("combo.payload_share") * clampf(sqrt(spec.power), 0.62, 1.0)
	var cells := Cut.take(self, Cut.cut(b, a, d, r, int(cfg.chip_n), strip))
	if cells.is_empty():
		return
	touched[b.get_instance_id()] = true
	patches.append({"cells":cells, "at":a, "d":d, "due":age + float(cfg.tear_s)})
	note("marked_panel", a)


func dress(q: Dictionary) -> void:
	if not Plate.take(self, q.cell):
		note("bare", q.p)
		return
	patches.append({"plate":q.cell, "ticket":q.ticket, "at":q.p.to_global(q.cell.lp), "d":q.d, "due":age + float(cfg.tear_s)})
	note("marked_plate", q.p)


func _release_patch(q: Dictionary) -> void:
	patches.erase(q)
	if q.has("plate"):
		Plate.release(self, q.plate)
	else:
		Cut.release(self, q.cells)


# A front spends pressure where it bores a hole. Keep the small
# removed shapes in their local coordinates for the remainder of this
# gust. Its sides stay live, and a fresh cast sees the actual opening.
func _spent(a: Vector3, b: Vector3) -> bool:
	for patch: Dictionary in spent_paths:
		var inv: Transform3D = patch.inv
		var bounds: AABB = patch.box
		if bounds.intersects_segment(inv * a, inv * b) != null:
			return true
	return false


func _remember_cut(cells: Array) -> void:
	if wind.gusts.is_empty():
		return
	# Cut.remove releases its own claims and queues removed shapes.
	# Intact supports and foreign claims are not part of our cut.
	for cell: Dictionary in cells:
		var cs: CollisionShape3D = cell.shape if is_instance_valid(cell.shape) else null
		if cs == null or not cs.is_inside_tree() or not cs.is_queued_for_deletion() or cs.has_meta(Cut.CLAIM):
			continue
		var box: AABB
		if cs.shape is BoxShape3D:
			var size := (cs.shape as BoxShape3D).size
			box = AABB(-size * 0.5, size)
		elif cs.shape is ConvexPolygonShape3D:
			var points := (cs.shape as ConvexPolygonShape3D).points
			if points.is_empty():
				continue
			box = AABB(points[0], Vector3.ZERO)
			for p: Vector3 in points:
				box = box.expand(p)
		else:
			continue
		spent_paths.append({"inv":cs.global_transform.affine_inverse(), "box":box})


# This piece settles against the world. A nonzero, otherwise unused layer
# keeps Chunk._come_clear from turning it into body-contact debris later.
const FLAKE_LAYER := 1 << 29


func _shed_cell(cell: Dictionary, h: HitEvent, wind_dir: Vector3) -> bool:
	var part: VoxelPart = cell.p
	if not is_instance_valid(h) or h.caster_id != source.slot or h.get_meta(&"transmute_owner", 0) != get_instance_id():
		return false
	if part.freeze or part.stone or part.is_queued_for_deletion() or not part.is_inside_tree() or part.mm == null:
		return false
	# A nested styled hit can split debris. Do not borrow its style or
	# remove a cell that cannot be handed to a single body.
	if not Chunk.style.is_empty():
		return false
	var original := []
	# The same route as Fighter._shed_plates. With an output array the
	# fighter detaches the actual shell without also spawning a copy.
	cell.f._knock_plate(part, cell.ad, int(cell.ci), wind_dir, 0.0, true, original)
	var spin := wind_dir.cross(UP) * 4.6 + UP * 1.8
	var flake := Chunk.spawn(part, original, Vector3.ZERO, null, Vector3.ZERO, 0.0, spin)
	if is_instance_valid(flake):
		var outward := part.global_position.direction_to(flake.global_position)
		var peel := (outward + UP * 0.85 + wind_dir.cross(UP) * 0.27).normalized()
		var launch := part.velocity_at(flake.global_position).limit_length(0.48) + peel * 2.08
		flake.linear_velocity = launch.limit_length(minf(2.35, 0.14 / flake.mass))
		flake.collision_layer = FLAKE_LAYER
		flake.collision_mask = VoxelPart.LAYER_WORLD
		flake.set_meta(&"ord_winnow_cell", {"actor":get_instance_id(), "serial":cast_id,
			"receipt":ev.get_instance_id(), "slot":h.caster_id, "hit":h.get_instance_id(),
			"target":cell.f.get_instance_id(), "part":part.get_instance_id(),
			"gear":cell.ad.node.get_instance_id(), "index":int(cell.ci)})
	cell.f.armor_changed()
	return true


func _pluck(q: Dictionary) -> void:
	var took := false
	if q.has("plate"):
		var p: Dictionary = q.plate
		if Plate.live(self, p) and _still_opposed(p.f) and _shed_cell(p, q.ticket, q.d):
			took = true
			note("plucked", p.p)
	else:
		var n := Cut.remove(self, q.cells)
		if n > 0:
			took = true
			_remember_cut(q.cells)
			note("hole", n)
	_release_patch(q)
	if took:
		glint(q.at, q.d)
		cue("chunk_rise", q.at)
		for i in 19:
			var v: Vector3 = (q.d + UP * (0.42 + 0.56 * rnd(i, 1)) + q.d.cross(UP) * (rnd(i, 2) - 0.5)) * 2.92
			fling(q.at, v, 0.067, Etch.WHITE if i % 4 else Etch.GOLD, 0.76, 0.61)


func travel(dt: float) -> void:
	wind.step(dt)
	for g: Dictionary in wind.gusts:
		_front(g)
	for q: Dictionary in patches.duplicate():
		if q.has("plate") and is_instance_valid(q.plate.p):
			q.at = q.plate.p.to_global(q.plate.lp)
		if age >= float(q.due):
			_pluck(q)


func counter(at: Vector3, r: float) -> void:
	for q: Dictionary in patches.duplicate():
		if at.distance_to(q.at) <= r + 0.25:
			_release_patch(q)
			note("undone", q.at)


func extra() -> bool:
	return not patches.is_empty() or not wind.gusts.is_empty()


func clear_all() -> void:
	wind.gusts.clear()
	spent_paths.clear()
	for q: Dictionary in patches.duplicate():
		_release_patch(q)


func details(out: Array) -> void:
	for g: Dictionary in wind.gusts:
		for i in 9:
			var dir: Vector3 = g.dir.rotated(UP, (float(i) - 4.0) * float(g.half) * 0.217)
			var a: Vector3 = g.from + dir * wind.head(g) + UP * 0.19 * sin(1.74 * i)
			var b := a - dir * minf(wind.head(g), 0.45 + 0.36 * rnd(i, 7))
			Etch.line(out, a, b, 0.064, Etch.GOLD if i % 4 == 0 else Etch.WHITE)
	for q: Dictionary in patches:
		Etch.quill(out, q.at - q.d * 0.15, UP + q.d * 0.31, q.d.cross(UP), 0.42)
