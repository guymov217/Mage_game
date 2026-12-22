extends RefCounted
## The lake stays thawed across waves. Only a stranded host may mend a
## single footing. Ordinary return, gate, warning and ice events still own
## all actors, collisions and replication.
const Ice := preload("res://scripts/ordan/maps/lake_ice.gd")
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
var _serial := 0
var _due := 0.0
var _next_return := 0.0


func for_return(m: DuelMatch) -> Vector3:
	if m.clock < _next_return:
		return Vector3.INF
	# Stagger multiple stranded allies within the normal intermission.
	_next_return = m.clock + Tuning.f("open.creature_warning_s") / m.score.size()
	return _footing(m, false)


func watch(m: DuelMatch, sent: int, end: int) -> void:
	var b: Beasts = m.coop_rules.beasts
	# A portal can also lose its floor during its tell. Never replace that
	# gate here. A full warning at the new pad belongs to _open_gate.
	var serial: int = b.arrival.get("serial", sent + 1)
	if serial > end or not b.active.is_empty() or m.coop_rules.expected(serial) == Beasts.Storm.ID:
		_serial = 0
		return
	if serial != _serial:
		_serial = serial
		_due = m.clock + Tuning.f("open.creature_warning_s")
		return
	if m.clock < _due:
		return
	_due = m.clock + Tuning.f("open.creature_warning_s")
	if b.arrival.is_empty():
		if b._retry > m.clock:
			_footing(m, true)
	else:
		var at: Vector3 = b.arrival.at
		var gap := minf(Tuning.f("open.creature_gap_m"), b._gate_radius(b.arrival.cid) + 0.35)
		if not m.court.safe_return(at) or not b._clear_of_players(at, gap) or not b._fits(at + Vector3.UP * b._lift):
			_footing(m, true)


func _box(width: float, bottom: float, mask: int) -> PhysicsShapeQueryParameters3D:
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, Tuning.f("env.lane_y1_m") - bottom, width)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = mask
	return query


func _footing(m: DuelMatch, gate: bool) -> Vector3:
	if m.decided or not m.opts.coop or m.opts.arena != "lake" or m.opts.get("replica", false):
		return Vector3.INF
	var b: Beasts = m.coop_rules.beasts
	var ice: Ice = m.court.get_node("LakeIce")
	if ice._water.is_empty() or not b.active.is_empty() or (gate and b._gate == null) \
			or (not gate and not b.arrival.is_empty()):
		return Vector3.INF
	var players := PackedVector2Array()
	for i in m.score.size():
		if not m.is_out(i):
			var p := m.wizard(i).f.torso.global_position
			players.append(Vector2(p.x, p.z))
	if players.is_empty():
		return Vector3.INF
	var gap2 := pow(Tuning.f("open.creature_gap_m"), 2)
	var offset := Vector3(1, 0, 1) * Tuning.f("open.return_margin_m")
	var radius := ice._pitch
	if gate:
		radius = maxf(radius, (b._gate.shape as CylinderShape3D).radius)
	var area := m.court._return_bounds().grow(-radius)
	var space := m.court.get_world_3d().direct_space_state
	var top := Tuning.f("env.lane_y1_m")
	var base := Tuning.f("env.lane_y0_m")
	var bed := Tuning.f("lake.bed_y_m")
	var cover := _box(2.0 * ice._pitch, base, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	var bodies := _box(2.0 * ice._pitch, bed, VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE \
			| VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_WEAPON | Breakable.LAYER_RUBBLE)
	var best := Vector3.INF
	var missing: Array[Vector2i] = []
	var farthest := 0.0
	# Same integer seams as the dense gate search. Prefer an existing
	# dry seam to any repair, then the fewest cells, then the most space.
	for z in range(ceili(area.position.y), floori(area.end.y) + 1):
		for x in range(ceili(area.position.x), floori(area.end.x) + 1):
			var point := Vector3(x, 0, z)
			var lo := ice.cell_at(point - offset)
			var hi := ice.cell_at(point + offset)
			if hi - lo != Vector2i.ONE or not b.clear_of_creatures(point):
				continue
			var wet: Array[Vector2i] = []
			for cell: Vector2i in [lo, lo + Vector2i.RIGHT, lo + Vector2i.DOWN, hi]:
				if not ice.frozen(cell):
					wet.append(cell)
			if best.is_finite() and wet.size() > missing.size():
				continue
			var nearest := INF
			for player in players:
				nearest = minf(nearest, player.distance_squared_to(Vector2(x, z)))
			if nearest < gap2 or (wet.size() == missing.size() and nearest <= farthest):
				continue
			cover.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * ((top + base) * 0.5))
			bodies.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * ((top + bed) * 0.5))
			if not space.intersect_shape(cover, 1).is_empty() or not space.intersect_shape(bodies, 1).is_empty():
				continue
			if gate and not b._fits(point + Vector3.UP * b._lift):
				continue
			best = point
			missing = wet
			farthest = nearest
	for cell in missing:
		ice.freeze(cell)
	return best if best.is_finite() and m.court.safe_return(best) else Vector3.INF
