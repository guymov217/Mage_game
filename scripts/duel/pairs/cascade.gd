extends "res://scripts/duel/pairs/door_cast.gd"
const Screen := preload("res://scripts/duel/pairs/hanging_water.gd")
var beads := []
var pillars := []
var mist: Node
var screen: Node
var _soaked := {}


func nova() -> void:
	# A broad opening splash centred on the caster, one shield column.
	_point(feet_point(), float(cfg.blast_m) + 0.74, 0.81)


func unfold(q: Dictionary) -> void:
	var duration := Tuning.f("combo.cascade.duration_s")
	if spec.form == "raise":
		duration *= 1.32
	elif spec.form in ["beam", "wall", "burst", "imbue"]:
		duration *= 0.66
	q["end"] = age + duration
	q["width"] = float(cfg.thin_m) if spec.form == "raise" else minf(1.16, float(q.r))
	q["patch"] = {}
	q["flow"] = []
	q["dry"] = false
	if not is_instance_valid(screen):
		screen = Screen.new()
		screen.bind(self)
	var n := 6
	for i in n:
		var at: Vector3 = q.at.lerp(q.exit, (float(i) + 0.5) / n)
		beads.append({"at":at, "r":float(q.width) * 0.93, "owner":q, "single":q.single})
	cue("rain_blown", q.at)
	home.touch("water", "", q.at, 0.0, q.exit, self, source.slot)
	note("pour", q.at)
	_shower(q, true)


# The outlet can lie inside a large collider, below its centre. Follow
# the water down through the same six visible beads. A live cell itself
# must be inside the column, below the mouth, with clear line of sight.
func _fall_skin(q: Dictionary, beast: Creature, radius: float) -> Dictionary:
	var above: Vector3 = q.exit
	var mark: Vector3 = q.at
	var fringe := {}
	for i in 7:
		var sample := above.lerp(mark, 0.0 if i == 0 else (float(i) - 0.5) / 6.0)
		var cell := beast._nearest(sample)
		if not beast.visual.cells.has(cell):
			continue
		var at := beast.cell_world(cell)
		var gap := (at - mark).slide(UP).length()
		if at.y > above.y or at.y < mark.y or gap > radius or not sees(above, at):
			continue
		var part := beast.body_for(beast._section(cell))
		if not is_instance_valid(part) or part.fighter != beast or part.freeze or part.severed or part.missing:
			continue
		var touch := {"part":part, "at":at, "gap":gap}
		if gap <= float(q.width):
			return touch
		if fringe.is_empty():
			fringe = touch
	return fringe


func _shower(q: Dictionary, opening: bool) -> void:
	var radius := float(q.r) if opening else float(q.width)
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not eligible(f, q.single) or struck.has(id):
			continue
		var gap := flat_gap(f, q.at)
		if gap > radius:
			continue
		var above: Vector3 = q.exit
		var p: VoxelPart
		var at: Vector3
		if f is Creature:
			var touch := _fall_skin(q, f as Creature, radius)
			if touch.is_empty():
				continue
			at = touch.at
			p = touch.part
			gap = touch.gap
		else:
			if absf(f.torso.global_position.y - q.at.y) > float(cfg.drop_m):
				continue
			p = brushes(f, above, radius + 1.72)
			if not is_instance_valid(p):
				continue
			at = p.global_position
			if not sees(above, at):
				continue
		var radial := (at - (q.at as Vector3)).slide(UP).normalized()
		if radial.is_zero_approx():
			radial = flat_aim()
		var impact := Vector3.DOWN
		if get_meta(&"rolled_receipt","")=="space+chaos":
			if Mouth.guarded(self,f,q.gate,at,"water"):
				continue
			impact = above.direction_to(at)
		var paid := deliver(f, p, at, impact, radial, float(q.k), float(cfg.push_mps) * (0.73 if gap < float(q.width) else 1.0))
		if paid == null:
			continue
		splash(at, radial, 8, 1.87, 0.078, Lip.SEA, 0.74)
		# A splash at the rim wets and shoves. Only the dense stream pins.
		if gap > float(q.width):
			note("fringe", id)
			continue
		var span := control(f, float(cfg.pin_s))
		if span <= 0.0:
			continue
		if f is Creature:
			f.stagger = maxf(f.stagger, span)
		else:
			f.fall(span)
		q.flow.append({"f":f, "until":age + span})
		note("pinned", id)


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	if read:
		if not sees(q.exit, q.at + UP * 0.19):
			finish(q)
			note("roof", q.at)
			return
		_shower(q, false)
	for row: Dictionary in q.flow.duplicate():
		if age >= float(row.until) or not is_instance_valid(row.f) or not eligible(row.f, q.single):
			q.flow.erase(row)
			continue
		var f: Fighter = row.f
		if flat_gap(f, q.at) > q.width or is_instance_valid(f.grabbed_by) or not sees(q.exit, f.torso.global_position):
			q.flow.erase(row)
			continue
		var dv := minf(maxf(0.0, f.torso.linear_velocity.y + 2.1), dt * float(cfg.force_hz) * Tuning.f("combo.payload_share"))
		f.torso.apply_central_impulse(Vector3.DOWN * dv * f.torso.mass)


func accepts(b: Dictionary, p: SolidPieces.Piece) -> bool:
	# A triggered coat has no permission to catch a bystander's shot.
	return not retired and p.form in ["bolt", "burst"] and b in beads and (b.single == 0 or (is_instance_valid(p.caster) and p.caster.get_instance_id() == b.single))


func catch_piece(b: Dictionary, p: SolidPieces.Piece, at: Vector3) -> bool:
	if not accepts(b, p):
		return false
	p.pos = at
	p.state = SolidPieces.GONE
	p.outcome = "screen"
	note("screened", p.id)
	if p.school == "fire" or p.heat > 0.0:
		if not is_instance_valid(mist):
			mist = Steam.new(self)
			add_child(mist)
		mist.burst(at, 8, 1.39, 0.32, 0.76)
		note("steam", p.id)
		cue("bubble_pop", at)
	splash(at, UP, 8, 1.3, 0.068, Lip.SEA, 0.71)
	return true


func closed(q: Dictionary) -> void:
	for b: Dictionary in beads.duplicate():
		if is_same(b.owner, q):
			beads.erase(b)
	if not retired and not q.dry:
		var limit := minf(Tuning.f("combo.cascade.puddle_radius"), float(Tuning.value("lab.lift_water").floor_r_m))
		var radius := minf(limit, float(q.width))
		# A curtain shares one residual pool for the whole cast.
		if not _soaked.has("pool"):
			var patch: Dictionary = home.water_floor.lay(q.at, radius, 2.64)
			if not patch.is_empty():
				_soaked["pool"] = patch
				note("puddle", patch)


func _column(q: Dictionary) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.75, float(cfg.drop_m) - 0.19, 0.72)
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = shape
	check.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	for offset: Vector3 in [Vector3.ZERO, q.axis, -q.axis, q.axis.cross(UP), -q.axis.cross(UP)]:
		var a: Vector3 = q.at + offset * 0.64
		var foot := ground(a)
		if not foot.is_finite() or absf(foot.y - a.y) > 0.11 or not sees(q.exit, foot + UP * 0.36):
			continue
		var centre := foot + UP * (shape.size.y * 0.5 + 0.051)
		check.transform = Transform3D(Basis.IDENTITY, centre)
		if not get_world_3d().direct_space_state.intersect_shape(check, 1).is_empty():
			continue
		var body := StaticBody3D.new()
		body.collision_layer = VoxelPart.LAYER_WORLD
		var shell := CollisionShape3D.new()
		shell.shape = shape
		body.add_child(shell)
		add_child(body)
		body.global_position = centre
		pillars.append({"body":body, "at":foot, "until":age + float(cfg.ice_s), "h":shape.size.y})
		note("pillar", foot)
		cue("ice_crack", centre)
		return
	note("crowded", q.at)


func cold(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in fields.duplicate():
		var centre := Geometry3D.get_closest_point_to_segment(at, q.at, q.exit)
		if centre.distance_to(at) <= r + float(q.width):
			q.dry = true
			finish(q)
			_column(q)


func _thaw(p: Dictionary) -> void:
	if is_instance_valid(p.body):
		p.body.collision_layer = 0
		p.body.queue_free()
	pillars.erase(p)
	note("thaw", p.at)


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: Dictionary in pillars.duplicate():
		if Geometry3D.get_closest_point_to_segment(at, p.at, p.at + UP * float(p.h)).distance_to(at) <= r + 0.42:
			_thaw(p)


func after(_dt: float) -> void:
	for p: Dictionary in pillars.duplicate():
		if age >= float(p.until):
			_thaw(p)


func busy() -> bool:
	return super() or not pillars.is_empty() or (is_instance_valid(mist) and not mist.parcels.is_empty())


func retire() -> void:
	super()
	beads.clear()
	for p: Dictionary in pillars.duplicate():
		_thaw(p)


func details(out: Array) -> void:
	for q: Dictionary in fields:
		var t := age - float(q.t)
		var width := float(q.width)
		Lip.lip(out, q.exit, Vector3.DOWN, width * 0.91, -t, 1.0)
		for i in 9:
			var a := Vector3.RIGHT.rotated(UP, TAU * i / 9.0)
			for j in 12:
				var u := fposmod(float(j) / 12.0 + t * (0.95 + 0.021 * i), 1.0)
				var r := 0.46 + i % 3 * 0.17 + sin(u * 5.6 + t * 2.4 + i) * 0.066
				var at: Vector3 = q.exit.lerp(q.at, u) + a * width * r
				out.append(VoxelShape.cube(at, 0.236 - u * 0.082, Lip.SEA[1 + (i + j) % 4], 0.72))
			for j in 4:
				var phase := fposmod(t * 2.13 + i * 0.31 + j * 0.25, 1.0)
				var speed := float(q.r) if t < 0.42 else width * 1.21
				var drop: Vector3 = q.at + a * phase * speed + UP * (0.1 + 0.33 * sin(phase * PI))
				out.append(VoxelShape.cube(drop, 0.144 - 0.058 * phase, Lip.SALT, 0.99))
	for p: Dictionary in pillars:
		for i in 12:
			var a: Vector3 = p.at + UP * (float(p.h) * (i + 0.5) / 12.0)
			for side: int in [-1, 1]:
				for j: int in [-1, 1]:
					var spot := a + Vector3(side, 0, j) * 0.167
					out.append(VoxelShape.cube(spot, 0.375, Lip.SEA[3] if (i + j + side) % 3 else Lip.SALT, 0.69))
