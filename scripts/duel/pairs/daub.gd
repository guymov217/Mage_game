extends "res://scripts/duel/pairs/clay.gd"
## Each solid section borrows an existing, free piece of court rubble.
## Packing cannot put a collider through someone or borrow a second spell's ammunition.
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
var packed_n := 0
var _coat_at := Vector3.INF


func imbue() -> void:
	super()
	if is_instance_valid(source.torso):
		_stamp(source, source.torso, source.torso.global_position + flat_aim() * source.torso.half_ext.x)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if coat > 0.0 and is_instance_valid(p) and h.kind != "burn":
		_coat_at = p.to_local(h.point)
		note("coat_dent", h.point)
	super(h, p)


func stained(s: Dictionary) -> void:
	if not s.self:
		s["sag"] = 0.0


func lease_step(s: Dictionary, _dt: float) -> void:
	if s.self or s.baked:
		return
	var u := minf(1.0, (age - float(s.born)) / Tuning.f("combo.clay.sag_s"))
	s.sag = u * u
	if u >= 1.0:
		note("sagged", s.p)
		splash(s.p.to_global(s.lp), Vector3.DOWN, 19, 2.7, 0.067, Wheel.MUD)
		_peel(s, true)


func contact_prop(_b: Breakable, _at: Vector3, _n: Vector3) -> void:
	# Only loose matter can become a new barricade.
	pass


func placed(q: Dictionary) -> void:
	q.radius = Tuning.f("alchemy.disc_m")
	q["probe"] = age
	q["count"] = 0
	q["dir"] = flat_aim()
	if spec.form == "nova":
		var radial: Vector3 = (q.at - feet_point()).slide(UP)
		if not radial.is_zero_approx():
			q.dir = radial.normalized()
	if spec.form == "rune":
		q.radius = float(cfg.rune_m)
		return
	_pack(q)


func _pack(q: Dictionary) -> void:
	if q.hard or packed_n >= int(cfg.berm_n) or q.count >= int(cfg.collect_n) or age - float(q.t) > 0.61:
		return
	q.probe = age + 0.087
	var d: Vector3 = q.dir
	var side := d.cross(UP)
	for item: Node in get_tree().get_nodes_in_group(&"ammo"):
		if q.count >= int(cfg.collect_n) or packed_n >= int(cfg.berm_n):
			break
		if not Cargo.available(self, item):
			continue
		var block := item as Breakable.Piece
		var gap: Vector3 = block.global_position - q.at
		if absf(gap.y) > 0.92 or gap.slide(UP).length() > float(q.radius) or block.linear_velocity.length() > 5.7:
			continue
		if not Cargo.clear(self, q.at + UP * 0.25, block.global_position, block):
			continue
		# Try the centre and then the two shoulders of the wet mound.
		for i: int in [0, 1, -1]:
			var where: Vector3 = q.at + d * 0.62 + side * float(i) * 0.97
			var ray := PhysicsRayQueryParameters3D.create(where + UP * 0.34, where - UP * 0.35, VoxelPart.LAYER_WORLD)
			var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if floor_hit.is_empty() or floor_hit.normal.y < 0.85 or not Cargo.clear(self, where + UP * 0.24, block.global_position, block):
				continue
			if _stand_berm(q, block, floor_hit.position, d):
				q.count += 1
				break


func _stand_berm(q: Dictionary, b: Breakable.Piece, a: Vector3, d: Vector3) -> bool:
	var height := Tuning.f("combo.clay.berm_h")
	if spec.form == "raise":
		height *= 1.93
	elif spec.form == "beam":
		height *= 0.56
	var yaw := atan2(d.x, d.z)
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.89, height, 0.46)
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = slab
	probe.transform = Transform3D(Basis(UP, yaw), a + UP * (0.05 + 0.5 * height))
	probe.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	probe.exclude = [b.get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty():
		return false
	var receipt := Cargo.adopt(self, b)
	if receipt.is_empty():
		return false
	receipt["vis"] = b.visible
	b.visible = false
	b.global_position = a + UP * (height * 0.51)
	var wall_ := Breakable.make(court, "", "clay", court.to_local(a), yaw, slab, UP * height * 0.5, [], {}, false)
	wall_.has_chunk_model = false
	wall_.set_meta(SOFT, get_instance_id())
	var row := {"b":wall_, "at":a, "n":d, "r":height + 0.61, "born":age, "end":q.end,
		"packed":true, "hard":false, "frost":false, "sunk":true, "dents":[], "piece":receipt, "height":height}
	row["reply"] = _wall_blow.bind(row)
	wall_.hit.connect(row.reply)
	slabs.append(row)
	packed_n += 1
	note("packed", wall_)
	cue("rain_blown", a)
	return true


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	super(q, dt, read)
	if read and spec.form not in ["rune", "imbue"] and age >= float(q.probe):
		_pack(q)


func clear_slab(q: Dictionary) -> void:
	super(q)
	# A slab already detached during court teardown cannot emit a world-space break.
	if is_instance_valid(q.b) and q.b.is_inside_tree() and not q.b.broken:
		q.b.away()
	if Cargo.live(self, q.piece):
		var b: Breakable.Piece = q.piece.body
		b.visible = q.piece.vis
		Cargo.drop(self, q.piece, Vector3.UP * 0.42)
		note("unpacked", b)


func wet_at(at: Vector3) -> bool:
	for s: Dictionary in slabs:
		if not s.hard and is_instance_valid(s.b) and not s.b.broken and (s.at - at).slide(UP).length() < 0.64 and absf(s.at.y - at.y) < float(s.height) + 0.15:
			return true
	return false


func cold(at: Vector3, r: float) -> void:
	if retired:
		return
	for s: Dictionary in slabs:
		if not s.hard and at.distance_to(s.at) < float(s.r) + r:
			s.hard = true
			s.frost = true
			note("iced", at)
	for s: Dictionary in stains.values():
		if is_instance_valid(s.p) and s.p.to_global(s.lp).distance_to(at) < r + float(s.r):
			s.baked = true
	for q: Dictionary in fields:
		if at.distance_to(q.at) < r + float(q.radius):
			q.hard = true


func details(out: Array) -> void:
	for s: Dictionary in slabs:
		if not is_instance_valid(s.b) or s.b.broken:
			continue
		var t := age - float(s.born)
		var colors := Wheel.STREAM if s.frost else (Wheel.IVORY if s.hard else Wheel.MUD)
		var height := float(s.height)
		var rows := ceili(height / 0.122)
		var side: Vector3 = s.n.cross(UP)
		for j in rows:
			var u := float(j + 1) / float(rows)
			var span := 3 if u < 0.82 else 2
			for i in range(-span, span + 1):
				for k in range(-1, 2):
					var p: Vector3 = s.at + side * (i * 0.127 + 0.017 * sin(j + 2.37 * i)) + s.n * (k * 0.147 * (1.28 - u * 0.64))
					p += UP * ((j + 0.43) * height / rows + 0.038 * u * cos(i * 1.57 + k))
					var col: Color = colors[absi(j + i + k - 3) % 3]
					if j == rows - 1 or (k != 0 and j % 4 == 0):
						col = colors[3]
					out.append(VoxelShape.cube(p, 0.157, col, 0.49))
		if t < 0.37:
			for i in 13:
				var u := clampf(t / 0.37, 0.0, 1.0)
				var origin: Vector3 = s.piece.where + side * float(i - 6) * 0.059
				var p := origin.lerp(s.at + UP * height * 0.51, u) + UP * sin(u * PI) * (0.24 + 0.06 * i)
				out.append(VoxelShape.cube(p, 0.12, colors[i % 3], 0.67))
	for a: Dictionary in tracks.values():
		for i in 13:
			var d := flat_aim().rotated(UP, TAU * i / 13.0)
			var p: Vector3 = a.foot + d * 0.18 + UP * (0.137 + 0.041 * cos(2.14 * i))
			out.append(VoxelShape.cube(p, 0.118, Wheel.IVORY[i % 3], 0.51))
