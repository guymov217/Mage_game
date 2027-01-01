extends Node3D
## Two batches for the whole court. The mosaic is paint on the flagstones;
## only the water moves. There is no invisible parapet around the jets.
const DEEP := Color("13324c")
const FLOW := Color("237d9a")
const FOAM := Color("93faff")
const STREAMS := 5
const BEADS := 9
const LOW_M := 0.16           # a jet beside a special thing that plays
var _court: Courtyard
var _tiles := []
var _jets: MultiMesh
var _arcs := []
var _age := 0.0
var _since := 0.0
var _low := {}                # pad -> how far its jets have sunk (0 to 1): a special thing plays beside it (map_things.gd)


func dress(c: Courtyard, theme: String, pads: Array[Vector3], r: float, height: float) -> void:
	_court = c
	var gold := Color("e3ab58") if theme == "alchemy_lab" else Color("c0dee2")
	var ink := Color("305443") if theme == "greenhouse" else Color("413448")
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	for pad: Vector3 in pads:
		var facing := atan2(pad.z, pad.x)
		# Eleven strips of deep water with reflected slivers of light.
		for j in range(-5, 6):
			var z := float(j) / 5.8
			var span := sqrt(1.0 - z * z)
			_inlay(pad + Vector3.BACK * z * r, Vector2(2.0 * r * span, r / 5.8), DEEP.lerp(FLOW, 0.32 + 0.16 * cos(j * 1.5)))
			var glint := Vector3(sin(j * 2.6) * span * 0.48, 0.009, z) * r
			_inlay(pad + glint, Vector2(0.34 * span, 0.034), FLOW.lerp(FOAM, 0.3))
		for j in 24:
			var a := facing + TAU * j / 24.0
			var n := Vector3(cos(a), 0, sin(a))
			_inlay(pad + n * r, Vector2(0.13, r * 0.275), ink, a)
			_inlay(pad + n * (r - 0.055) + Vector3.UP * 0.01, Vector2(0.032, r * 0.23), FOAM, a)
			if theme == "greenhouse":
				# Paired reed leaves with a gold midrib.
				if j % 3 == 0:
					_inlay(pad + n * r + Vector3.UP * 0.014, Vector2(0.29, 0.106), Color("7bd28c"), a + 0.62)
					_inlay(pad + n * r + Vector3.UP * 0.025, Vector2(0.17, 0.035), Color("f4d67d"), a + 0.62)
			elif theme == "alchemy_lab" and j % 4 == 0:
				# Six points of a copper condenser.
				_inlay(pad + n * r + Vector3.UP * 0.012, Vector2(0.17, 0.17), gold, a + PI * 0.25)
				_inlay(pad + n * r + Vector3.UP * 0.025, Vector2(0.08, 0.08), DEEP, a + PI * 0.25)
			elif theme == "graveyard" and j % 3 == 0:
				# Silver vanes of an eight-pointed compass.
				_inlay(pad + n * (r - 0.045) + Vector3.UP * 0.012, Vector2(0.35, 0.076), gold, a)
				_inlay(pad + n * r + Vector3.UP * 0.023, Vector2(0.08, 0.13), Color("9b89d0"), a)
		for stream in STREAMS:
			var theta := facing + TAU * stream / STREAMS
			var ray := Vector3(cos(theta), 0, sin(theta))
			var h := height * (1.0 if stream == 0 else (0.35 if stream % 2 == 0 else 0.68))
			_arcs.append([pad, ray * r, h, sqrt(8.0 * h / gravity), stream * 0.37])
			_inlay(pad + ray * 0.14 + Vector3.UP * 0.017, Vector2(0.24, 0.074), gold, theta)
	var floor_art := _batch("SpringMosaics", _tiles.size(), false)
	for i in _tiles.size():
		floor_art.set_instance_transform(i, _tiles[i][0])
		floor_art.set_instance_color(i, _tiles[i][1])
	_tiles.clear()
	_jets = _batch("ArcSpray", _arcs.size() * BEADS, true)
	for i in _jets.instance_count:
		_jets.set_instance_color(i, [FOAM, Color("3cd8f5"), Color("d5faff")][i % 3])
	_flow()


func _inlay(at: Vector3, size: Vector2, tint: Color, yaw := 0.0) -> void:
	var axes := Basis(Vector3.UP, -yaw).scaled_local(Vector3(size.x, 0.007, size.y))
	_tiles.append([Transform3D(axes, at + Vector3.UP * 0.01), tint])


func _batch(label: String, count: int, luminous: bool) -> MultiMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.24
	mat.roughness = 0.28
	if luminous:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := BoxMesh.new()
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var view := MultiMeshInstance3D.new()
	view.name = label
	view.multimesh = mm
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return mm


func _process(dt: float) -> void:
	if not is_instance_valid(_court):
		return
	var calm: bool = is_instance_valid(_court.hud) and _court.hud.reduce_motion
	_since += dt
	if not calm:
		_age += dt
	if _since >= 1.0 / 30.0:
		if _sink(_since) or not calm:
			_flow()
		_since = 0.0


## The jets beside a special thing sink while it plays and beside its ruin: water must not stand between it and who looks at it.
func _sink(dt: float) -> bool:
	if _court.things == null:
		return false
	var moved := false
	for arc: Array in _arcs:
		if not _low.has(arc[0]):
			_low[arc[0]] = 0.0
	for pad: Vector3 in _low:
		var was: float = _low[pad]
		_low[pad] = move_toward(was, 1.0 if _court.things.hushes(pad) else 0.0, dt / 0.5)
		moved = moved or _low[pad] != was
	return moved


func _flow() -> void:
	var i := 0
	for arc: Array in _arcs:
		var origin: Vector3 = arc[0]
		var low: float = _low.get(origin, 0.0)
		var ray: Vector3 = arc[1] * lerpf(1.0, 0.6, low)
		var h: float = lerpf(arc[2], LOW_M, low)
		var phase: float = _age / arc[3] + arc[4]
		for j in BEADS:
			var u := fposmod(phase + float(j) / BEADS, 1.0)
			var p := origin + ray * lerpf(0.13, 0.92, u) + Vector3.UP * (0.05 + 4.0 * (h - 0.05) * u * (1.0 - u))
			var v := ray * 0.79 + Vector3.UP * (4.0 * (h - 0.05) * (1.0 - 2.0 * u))
			var axis := v.normalized()
			var across := axis.cross(Vector3.UP).normalized()
			var basis3 := Basis(across, axis, across.cross(axis))
			basis3 = basis3.scaled_local(Vector3(0.043, 0.046 + v.length() * 0.023, 0.043))
			_jets.set_instance_transform(i, Transform3D(basis3, p))
			i += 1
