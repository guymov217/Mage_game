extends RefCounted
## Shared meshes for the arena props. Every prop has one opaque draw, with
## a second transparent draw for the glass. Coordinates are in metres.
const BRASS := "c49156"
const GOLD := "f0c788"
const IRON := "36404d"
const BONE := "e0d2b4"
const SOUL := "74ded1"
static var _models := {}
var _blocks := []
var _glass := []


static func dress(parent: Node3D, kind: String) -> Node3D:
	if not _models.has(kind):
		var kit := new()
		match kind:
			"oil", "acid": kit._vat(kind == "oil")
			"flask": kit._flask()
			"seed", "hedge": kit._garden(kind == "hedge")
			"glass": kit._panel()
			"tomb": kit._tomb()
			"court_lantern": kit._court_lantern()
			"bell", "tower_bell": kit._market_bell(kind == "tower_bell")
			"bell_foot": kit._bell_foot()
			"bell_shell": kit._bell_shell()
			"bones": kit._guard()
			"sign_anchor": kit._anchor()
			"sign_rope": kit._ropes()
			"sign_alchemy_lab", "sign_greenhouse", "sign_graveyard", "sign_bell_market": kit._sign(kind)
			_: kit._trim(kind)
		_models[kind] = kit._batches()
	var model := Node3D.new()
	model.name = kind.capitalize()
	for mesh: MultiMesh in _models[kind]:
		var part := MultiMeshInstance3D.new()
		part.multimesh = mesh
		part.extra_cull_margin = 0.08
		if mesh.use_custom_data == false:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(part)
	parent.add_child(model)
	return model


static func accent(parent: Node3D, id: String) -> void:
	# The unbroken art disappears on the first chip. Don't leave a plaque
	# hovering over rubble when the wall splits into independent chunks.
	var wall := parent
	if parent is Breakable and is_instance_valid(parent.visual):
		parent = parent.visual
	wall.set_meta(&"trim", dress(parent, "wall_" + id))   # (its blocks fly off at that chip: Smash)


func _batches() -> Array[MultiMesh]:
	var result: Array[MultiMesh] = []
	for transparent in [false, true]:
		var blocks := _glass if transparent else _blocks
		if blocks.is_empty():
			continue
		var cube := BoxMesh.new()
		if transparent:
			var glass := StandardMaterial3D.new()
			glass.vertex_color_use_as_albedo = true
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.albedo_color.a = 0.51
			glass.roughness = 0.19
			cube.material = glass
		else:
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://scripts/ordan/maps/relic_blocks.gdshader")
			cube.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = not transparent
		mm.mesh = cube
		mm.instance_count = blocks.size()
		for i in blocks.size():
			var row: Array = blocks[i]
			mm.set_instance_transform(i, row[0])
			mm.set_instance_color(i, row[1])
			if not transparent:
				mm.set_instance_custom_data(i, row[2])
		result.append(mm)
	return result


func _box(p: Vector3, size: Vector3, tint: String, glow := 0.0, bob := 0.0, frame := Basis.IDENTITY) -> void:
	var rows := _glass if glow < 0.0 else _blocks
	rows.append([Transform3D(frame.scaled_local(size), p), Color(tint).srgb_to_linear(),
		Color(glow, bob, fposmod(rows.size() * 0.618, 1.0), 1.0)])


func _ring(y: float, radius: float, height: float, tint: String, glow := 0.0) -> void:
	# A stepped octagon built from six strips with no coplanar overlaps.
	for j in 6:
		var width: float = [1.18, 1.73, 2.0, 2.0, 1.73, 1.18][j] * radius
		_box(Vector3(0, y, (j - 2.5) * radius / 3.0), Vector3(width, height, radius / 3.0), tint, glow)


func _vat(oil: bool) -> void:
	var liquid := "ffa743" if oil else "b6e85b"
	var froth := "ffd290" if oil else "e2fa9a"
	var shell := "8e5540" if oil else "43646b"
	var edge := BRASS if oil else "87a79a"
	_ring(0.13, 0.50, 0.14, IRON)
	_ring(0.61, 0.54, 0.83, shell)
	_ring(0.29, 0.575, 0.10, edge)
	_ring(0.98, 0.58, 0.15, IRON)
	_ring(1.11, 0.605, 0.12, edge)
	_ring(1.18, 0.52, 0.06, IRON)
	_ring(1.215, 0.48, 0.055, liquid, 0.64)
	for j in 4:
		var face := Basis(Vector3.UP, j * PI / 2.0)
		for s: float in [-1.0, 1.0]:
			_box(face * Vector3(s * 0.30, 0.64, 0.46), Vector3(0.09, 0.63, 0.12), IRON, 0, 0, face)
			_box(face * Vector3(s * 0.31, 1.005, 0.51), Vector3(0.065, 0.065, 0.065), GOLD)
		_box(face * Vector3(0.28, 0.10, 0.33), Vector3(0.19, 0.20, 0.19), IRON)
		# Amber level gauges vs wide green inspection portholes.
		var width := 0.18 if oil else 0.35
		_box(face * Vector3(0, 0.63, 0.55), Vector3(width + 0.08, 0.49, 0.065), IRON, 0, 0, face)
		_box(face * Vector3(0, 0.63, 0.59), Vector3(width, 0.38, 0.02), liquid, 0.55, 0, face)
		for k in 3:
			var x := width * 0.32 if oil else 0.0
			_box(face * Vector3(x, 0.52 + k * 0.11, 0.61), Vector3(width - 2*x, 0.034, 0.03), edge, 0, 0, face)
	for j in 10:
		var p := Vector3(0.34 * sin(j * 2.1), 1.26, 0.32 * cos(j * 1.3))
		_box(p, Vector3.ONE * (0.05 + 0.024 * (j % 3)), froth, 0.4, 0.047)


func _flask() -> void:
	_ring(0.07, 0.34, 0.14, IRON)
	_ring(0.17, 0.395, 0.08, BRASS)
	_ring(0.265, 0.42, 0.11, "ad3440", 0.27)
	_ring(0.495, 0.46, 0.35, "df4543", 0.48)
	_ring(0.715, 0.435, 0.09, "ff7955", 0.63)
	_ring(0.81, 0.37, 0.10, "aa3c44", 0.22)
	_ring(0.91, 0.26, 0.10, "73394a")
	_ring(1.02, 0.16, 0.12, IRON)
	_ring(1.125, 0.22, 0.09, GOLD)
	_ring(1.235, 0.14, 0.13, "955e44")
	for j in 4:
		var face := Basis(Vector3.UP, j * PI / 2.0)
		_box(face * Vector3(-0.22, 0.61, 0.412), Vector3(0.048, 0.24, 0.027), "ffbca4", 0.30, 0, face)
		_box(face * Vector3(-0.15, 0.78, 0.375), Vector3(0.074, 0.065, 0.035), "ffd8ac", 0.24, 0, face)
		# Fitted black and brass hazard plate with an ivory burst.
		var tilt := face * Basis(Vector3.BACK, PI * 0.25)
		_box(face * Vector3(0, 0.50, 0.456), Vector3(0.316, 0.316, 0.028), GOLD, 0, 0, tilt)
		_box(face * Vector3(0, 0.50, 0.473), Vector3(0.26, 0.26, 0.023), IRON, 0, 0, tilt)
		for k in 4:
			_box(face * Vector3(0, 0.50, 0.49), Vector3(0.042, 0.275 - (k % 2) * 0.065, 0.015 + k * 0.002),
				"ffdea4", 0.24, 0, face * Basis(Vector3.BACK, k * PI * 0.25))


func _garden(grown: bool) -> void:
	# The same terracotta trough at both stages makes the origin of the
	# grown cover legible after a water spell, including from the far side.
	_box(Vector3(0, 0.055, 0), Vector3(2.48, 0.11, 0.77), "6f453c")
	_box(Vector3(0, 0.19, 0), Vector3(2.40, 0.17, 0.70), "a3694a")
	_box(Vector3(0, 0.315, 0), Vector3(2.6, 0.09, 0.85), "d08c65")
	_box(Vector3(0, 0.362, 0), Vector3(2.45, 0.032, 0.70), "3f3231")
	for side: float in [-1.0, 1.0]:
		for i in range(-3, 4):
			_box(Vector3(i * 0.35, 0.19, side * 0.36), Vector3(0.09, 0.09, 0.05),
				BRASS, 0, 0, Basis(Vector3.BACK, PI/4))
	if not grown:
		for i in range(-4, 5):
			var p := Vector3(i * 0.258, 0.40, 0.105 * cos(i * 2.6))
			_box(p, Vector3(0.245, 0.14, 0.295), "367061")
			for s: float in [-1.0, 1.0]:
				var leaf := Basis(Vector3.UP, i * 2.2) * Basis(Vector3.BACK, 0.7 * s)
				_box(p + leaf * Vector3(0.128 * s, 0, 0), Vector3(0.26, 0.108, 0.12),
					"80ab61" if s > 0 else "609552", 0, 0, leaf)
			if i % 2 == 0:
				_box(p + Vector3.UP * 0.118, Vector3(0.055, 0.20, 0.055), "739353")
				_box(p + Vector3.UP * 0.22, Vector3(0.092, 0.133, 0.092), "efae78", 0.23)
		return
	# A solid green heart. The outer layers are coarser towards the soil,
	# then open into small sunlit tips, buds and four-petalled flowers.
	_box(Vector3(0, 1.32, 0), Vector3(2.48, 1.90, 0.615), "27574b")
	var leaves := ["255249", "30644b", "397650", "518850", "759e59", "93b962"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	for i in 11:
		var at := Vector3((i - 5) * 0.228, 2.26 + rng.randf_range(-0.06, 0.04), 0)
		_box(at, Vector3(0.235, 0.212, 0.63), leaves[rng.randi_range(3, 5)])
	for side: float in [-1.0, 1.0]:
		for i in 9:
			for row in 6:
				var p := Vector3((i - 4) * 0.28 + rng.randf_range(-0.027, 0.027),
					0.56 + 0.319 * row + rng.randf_range(-0.041, 0.041), side * rng.randf_range(0.29, 0.35))
				var value := clampi(row - 1 + rng.randi_range(-1, 2), 0, 5)
				_box(p, Vector3(rng.randf_range(0.24, 0.323), rng.randf_range(0.29, 0.362), 0.14), leaves[value])
				if (row * 7 + i * 3) % 8 == 0:
					p.z = side * 0.421
					_flower(p, side, "ecabbb" if row % 2 else "fff0c7")
				elif (i + 3 * row) % 4 == 1:
					_box(p + Vector3(0.05, 0.10, side * 0.064), Vector3(0.14, 0.062, 0.074),
						leaves[mini(value + 1, 5)], 0, 0, Basis(Vector3.BACK, sin(i * 6.8)))


func _flower(p: Vector3, side: float, tint: String) -> void:
	for k in 4:
		var axis := Basis(Vector3.BACK, k * PI / 2.0 + 0.32)
		_box(p + axis * Vector3.UP * 0.066, Vector3(0.072, 0.084, 0.046), tint, 0.07, 0, axis)
	_box(p + Vector3(0, 0, 0.016 * side), Vector3(0.066, 0.066, 0.053), "e5ad63", 0.2)


func _panel() -> void:
	# Four-way symmetry, designed to be read looking up through the pane.
	var enamel := "447d78"
	var lead := "345052"
	var panes := ["63959c", "8cbdb3", "a3c9be", "85b1bc"]
	for i in 4:
		for j in 4:
			var p := Vector3((i - 1.5) * 0.70, 0, (j - 1.5) * 0.70)
			_box(p, Vector3(0.69, 0.034, 0.69), panes[(i + j * 3) % 4], -1.0)
	for quarter in 4:
		var face := Basis(Vector3.UP, quarter * PI * 0.5)
		_box(face * Vector3(0, 0, 1.44), Vector3(2.88, 0.14, 0.12), lead, 0, 0, face)
		_box(face * Vector3(0, -0.04, 1.42), Vector3(2.76, 0.084, 0.05), BRASS, 0, 0, face)
		_box(face * Vector3(1.4, 0, 1.4), Vector3(0.20, 0.18, 0.20), BRASS)
		_box(face * Vector3(0, 0, 0.70), Vector3(2.80, 0.066, 0.035), lead, 0, 0, face)
		_box(face * Vector3(0, 0, 0.70), Vector3(0.052, 0.082, 1.40), enamel, 0, 0, face)
		# One diagonal of the brass diamond and a pair of leaf studs.
		var tilt := face * Basis(Vector3.UP, PI * 0.25)
		_box(face * Vector3(0.675, 0, 0.675), Vector3(1.91, 0.095, 0.051), BRASS, 0, 0, tilt)
		_box(face * Vector3(0.25, -0.025, 0.25), Vector3(0.15, 0.075, 0.36), enamel, 0.18, 0, tilt)
		_box(face * Vector3(1.12, -0.025, 1.12), Vector3(0.15, 0.075, 0.36), GOLD, 0, 0, tilt)
		# Hang each corner from the bracket beneath the roof at 11.72 m.
		var pin := face * Vector3(1.4, 0, 1.4)
		_box(pin + Vector3.UP * 2.46, Vector3(0.03, 4.88, 0.03), lead)
		for y: float in [0.15, 0.31, 4.82]:
			_box(pin + Vector3.UP * y, Vector3(0.072, 0.09, 0.072), BRASS)
		_box(face * Vector3(0.7, 4.90, 0.7), Vector3(0.078, 0.10, 2.02), lead, 0, 0, tilt)
	_box(Vector3.UP * 4.92, Vector3(0.32, 0.16, 0.32), BRASS)
	_box(Vector3.ZERO, Vector3(0.32, 0.15, 0.32), BRASS, 0, 0, Basis(Vector3.UP, PI/4))
	_box(Vector3.ZERO, Vector3(0.21, 0.18, 0.21), "90dbc5", 0.37)


func _tomb() -> void:
	var slate := "545871"
	var edge := "86879a"
	var worn := "b1afae"
	# Worn stepped plinth and paired fluted shafts flanking the tablet.
	_box(Vector3.UP * 0.080, Vector3(1.50, 0.16, 0.65), slate)
	_box(Vector3.UP * 0.205, Vector3(1.39, 0.09, 0.57), edge)
	_box(Vector3.UP * 0.865, Vector3(1.22, 1.23, 0.42), "73788c")
	_box(Vector3.UP * 1.485, Vector3(1.38, 0.13, 0.52), edge)
	for i in 4:
		_box(Vector3.UP * (1.59 + i * 0.088), Vector3(1.17 - i * 0.235, 0.089, 0.425),
			edge if i % 2 == 0 else "797d90")
	for x: float in [-0.53, 0.53]:
		_box(Vector3(x, 0.84, 0), Vector3(0.156, 1.14, 0.465), edge)
		for y: float in [0.32, 1.36]:
			_box(Vector3(x, y, 0), Vector3(0.224, 0.135, 0.502), worn)
		for dx: float in [-0.039, 0.039]:
			_box(Vector3(x + dx, 0.84, 0), Vector3(0.038, 0.96, 0.48), "656a80")
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0, 0.84, side * 0.213), Vector3(0.804, 1.02, 0.028), "46495f")
		_box(Vector3(0, 0.84, side * 0.228), Vector3(0.724, 0.93, 0.023), "595f77")
		# A pair of stone wings around the hollow founder's medallion.
		for s: float in [-1.0, 1.0]:
			for k in 3:
				_box(Vector3((0.231 - k * 0.028) * s, 1.188 - k * 0.09, side * 0.242),
					Vector3(0.255 - k * 0.05, 0.069, 0.058), worn, 0, 0, Basis(Vector3.BACK, s * 0.30))
		var diamond := Basis(Vector3.BACK, PI / 4)
		_box(Vector3(0, 1.09, side * 0.258), Vector3(0.238, 0.238, 0.071), BRASS, 0, 0, diamond)
		_box(Vector3(0, 1.09, side * 0.29), Vector3(0.157, 0.157, 0.046), IRON, 0, 0, diamond)
		_box(Vector3(0, 1.09, side * 0.309), Vector3(0.075, 0.075, 0.026), SOUL, 0.25, 0, diamond)
		for i in 4:
			_box(Vector3(0, 0.788 - i * 0.078, side * 0.24), Vector3(0.50 - i * 0.063, 0.031, 0.022), edge)
		for k in 5:
			var p := Vector3((0.62 - k * 0.083) * side, 0.18 + 0.05 * sin(k * 2.1), side * 0.26)
			_box(p, Vector3(0.112, 0.08, 0.12), "486056" if k % 2 else "667959")


func _spar(a: Vector3, b: Vector3, thickness: float, tint: String) -> void:
	var along := a.direction_to(b)
	var side := along.cross(Vector3.FORWARD).normalized()
	var frame := Basis(side, along.cross(side), along)
	_box((a + b) * 0.5, Vector3(thickness, thickness, a.distance_to(b)), tint, 0, 0, frame)


func _guard() -> void:
	# Moon guard with hands folded around the pommel of a point-down sword.
	# The skull, ribs and blade sit in separate planes to read in profile.
	var dark := "282938"
	var patina := "38605f"
	var ivory := "b1a689"
	_box(Vector3(0, 1.10, -0.061), Vector3(0.086, 0.78, 0.098), ivory)
	_box(Vector3(0, 0.805, 0), Vector3(0.265, 0.12, 0.174), BONE)
	_box(Vector3(0, 0.903, 0), Vector3(0.302, 0.085, 0.205), patina)
	_box(Vector3(0, 0.903, 0.114), Vector3(0.099, 0.087, 0.052), BRASS)
	_box(Vector3(0, 1.198, 0.116), Vector3(0.05, 0.32, 0.066), BONE)
	_box(Vector3(0, 1.355, 0.132), Vector3(0.095, 0.095, 0.056), SOUL, 0.89, 0, Basis(Vector3.BACK, PI/4))
	_box(Vector3(0, 1.391, -0.036), Vector3(0.46, 0.082, 0.126), ivory)
	for s: float in [-1.0, 1.0]:
		for r in 4:
			var y := 1.302 - r * 0.072
			var w := 0.151 - 0.017 * r
			_box(Vector3(w * 0.5 * s, y, 0.085), Vector3(w, 0.047, 0.054), BONE, 0, 0, Basis(Vector3.BACK, 0.16 * s))
			_box(Vector3(w * s, y + 0.012, 0), Vector3(0.044, 0.046, 0.188), ivory)
			_box(Vector3(w * 0.5 * s, y + 0.012, -0.087), Vector3(w, 0.042, 0.05), BONE)
		# Asymmetric footing, hinged knees, paired shin bones and brass cuffs.
		var knee := Vector3(0.163 * s, 0.441, 0.059 * s)
		var ankle := Vector3(0.166 * s, 0.101, 0.075 * s - 0.044)
		_spar(Vector3(0.098 * s, 0.802, 0), knee, 0.076, ivory)
		_box(knee, Vector3(0.119, 0.11, 0.118), BONE)
		for dx: float in [-0.029, 0.029]:
			_spar(knee + Vector3.RIGHT * dx, ankle + Vector3.RIGHT * dx, 0.039, BONE)
		_box(ankle + Vector3.UP * 0.042, Vector3(0.122, 0.08, 0.124), patina)
		_box(ankle + Vector3(0, -0.049, 0.049), Vector3(0.137, 0.104, 0.23), ivory)
		var shoulder := Vector3(0.23 * s, 1.387, 0)
		var elbow := Vector3(0.266 * s, 1.048, 0.057)
		var hand := Vector3(0.043 * s, 1.052 + 0.043 * s, 0.234)
		_spar(shoulder, elbow, 0.072, BONE)
		_box(shoulder, Vector3(0.19, 0.12, 0.243), patina)
		_box(shoulder + Vector3.DOWN * 0.07, Vector3(0.214, 0.038, 0.258), BRASS)
		_box(elbow, Vector3.ONE * 0.098, ivory)
		_spar(elbow, hand, 0.068, BONE)
		_spar(elbow.lerp(hand, 0.56), elbow.lerp(hand, 0.84), 0.097, patina)
		_box(hand, Vector3(0.11, 0.092, 0.098), BONE)
		for i in 3:
			_box(hand + Vector3(-0.03 * s, i * 0.027 - 0.027, 0.052), Vector3(0.067, 0.021, 0.036), ivory)
	# Skull has a recessed bridge, flat brow, teeth, helmet band and ear guards.
	_box(Vector3(0, 1.674, 0.014), Vector3(0.349, 0.293, 0.289), BONE)
	_box(Vector3(0, 1.544, 0.067), Vector3(0.25, 0.115, 0.211), dark)
	_box(Vector3(0, 1.496, 0.069), Vector3(0.22, 0.064, 0.217), ivory)
	_box(Vector3(0, 1.59, 0.16), Vector3(0.05, 0.052, 0.045), dark)
	for k in range(-2, 3):
		_box(Vector3(k * 0.038, 1.548, 0.174), Vector3(0.029, 0.055, 0.034), BONE)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 0.087, 1.656, 0.154), Vector3(0.113, 0.096, 0.047), dark)
		_box(Vector3(s * 0.081, 1.648, 0.177), Vector3(0.063, 0.039, 0.023), "83fff4", 2.4)
		_box(Vector3(s * 0.093, 1.717, 0.162), Vector3(0.149, 0.051, 0.058), BONE, 0, 0, Basis(Vector3.BACK, 0.20 * s))
		_box(Vector3(s * 0.181, 1.752, -0.016), Vector3(0.035, 0.204, 0.103), BRASS)
	_box(Vector3.UP * 1.783, Vector3(0.394, 0.059, 0.371), BRASS)
	_box(Vector3.UP * 1.835, Vector3(0.34, 0.067, 0.32), patina)
	_box(Vector3.UP * 1.882, Vector3(0.221, 0.039, 0.257), patina)
	_box(Vector3(0, 0.536, 0.234), Vector3(0.074, 0.711, 0.036), "b5d8d2", 0.24)
	_box(Vector3(0, 0.134, 0.234), Vector3(0.044, 0.105, 0.026), "b5d8d2", 0.24)
	_box(Vector3(0, 1.013, 0.234), Vector3(0.04, 0.23, 0.044), dark)
	_box(Vector3(0, 0.911, 0.234), Vector3(0.287, 0.045, 0.064), BRASS)
	_box(Vector3(0, 1.138, 0.234), Vector3.ONE * 0.079, SOUL, 0.8)
	for k in 9:
		var a := k * 2.4
		_box(Vector3(0.36 * cos(a), 0.28 + k * 0.138, 0.23 * sin(a)), Vector3.ONE * 0.035, SOUL, 0.68, 0.074)


func _trim(kind: String) -> void:
	for s: float in [-1.0, 1.0]:
		for x: float in [-1.04, 1.04]:
			var p := Vector3(x, 0.485, 0.267 * s)
			match kind:
				"wall_alchemy_lab":
					_box(p, Vector3(0.123, 0.662, 0.056), IRON)
					for y: float in [-0.27, 0.0, 0.27]:
						_box(p + Vector3(0, y, 0.033 * s), Vector3(0.067, 0.067, 0.042), BRASS)
				"wall_greenhouse":
					for i in 5:
						var offset := Vector3(0.075 * cos(i * 2.1), 0.298 - i * 0.095, 0.018 * s)
						_box(p + offset, Vector3(0.19, 0.119, 0.068), "537751" if i % 2 else "769660",
							0, 0, Basis(Vector3.BACK, 0.4 * cos(i * PI)))
					_flower(p + Vector3(0, 0.14, 0.07 * s), s, "dda39c")
				"wall_bell_market":
					_box(p, Vector3(0.27, 0.66, 0.076), "873657")
					for j in 3:
						var pos := p + Vector3(0, 0.20 - j * 0.20, 0.052 * s)
						_box(pos, Vector3(0.115, 0.115, 0.045), GOLD, 0.12, 0, Basis(Vector3.BACK, PI * 0.25))
				"wall_graveyard":
					var tilt := Basis(Vector3.BACK, PI / 4)
					_box(p, Vector3(0.191, 0.191, 0.072), IRON, 0, 0, tilt)
					_box(p + Vector3(0, 0, 0.038 * s), Vector3(0.119, 0.119, 0.046), "939498", 0, 0, tilt)


# The copper yoke stays aloft on two levitation gems after a sever.
func _anchor() -> void:
	_box(Vector3.ZERO, Vector3(2.55, 0.13, 0.21), IRON)
	_box(Vector3(0, 0.074, 0), Vector3(2.72, 0.05, 0.22), BRASS)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(0.86 * s, 0, 0)
		_box(p, Vector3(0.23, 0.20, 0.25), BRASS)
		_box(p + Vector3.UP * 0.23, Vector3(0.16, 0.26, 0.16), SOUL, 1.18, 0.025, Basis(Vector3.BACK, PI * 0.25))
		_box(p + Vector3.UP * 0.48, Vector3.ONE * 0.075, SOUL, 1.62, 0.043)
		_box(Vector3(1.30 * s, 0.055, 0), Vector3(0.16, 0.23, 0.23), GOLD, 0.18)
		for j in 5:
			_box(Vector3(s * (0.18 + j * 0.124), 0, 0), Vector3(0.052, 0.062, 0.22), SOUL, 0.72)


func _ropes() -> void:
	for s: float in [-1.0, 1.0]:
		var x := s * 0.86
		_box(Vector3(x, 1.31, 0), Vector3(0.069, 1.04, 0.069), "895536")
		for i in 10:
			_box(Vector3(x, 0.83 + i * 0.103, 0), Vector3(0.085, 0.05, 0.085), "f1c586", 0.16, 0.0, Basis(Vector3.BACK, 0.34))
		_box(Vector3(x, 0.80, 0), Vector3(0.18, 0.158, 0.22), BRASS)
		_box(Vector3(x, 1.30, 0), Vector3(0.133, 0.15, 0.132), "ff9b54", 0.92)


func _court_lantern() -> void:
	# Eight tarnished ribs keep the little flame legible across both approaches.
	_ring(0.035, 0.168, 0.07, IRON)
	_ring(0.083, 0.151, 0.026, BRASS)
	_ring(0.116, 0.122, 0.04, "673e34")
	_ring(0.244, 0.097, 0.216, "ff993b", 0.68)
	_ring(0.247, 0.102, 0.121, "ffe49c", 1.12)
	for i in 8:
		var turn := Basis(Vector3.UP, i * PI * 0.25)
		_box(turn * Vector3(0, 0.244, 0.123), Vector3(0.024, 0.256, 0.025), IRON, 0, 0, turn)
	_ring(0.367, 0.148, 0.044, BRASS)
	_ring(0.407, 0.129, 0.036, IRON)
	_ring(0.445, 0.085, 0.04, "49736a")
	_ring(0.477, 0.05, 0.024, GOLD)
	for x: float in [-0.054, 0.054]:
		_box(Vector3(x, 0.52, 0), Vector3(0.018, 0.081, 0.021), IRON)
	_box(Vector3(0, 0.556, 0), Vector3(0.126, 0.019, 0.021), BRASS)


func _market_bell(hanging: bool) -> void:
	# Stepped, flared bronze shell. Its gold mouth and striking weight
	# contrast with the aubergine plinth from every approach.
	if not hanging:
		_bell_foot()
	else:
		_ring(0.65, 0.068, 0.16, IRON)
	_bell_shell()


## The plinth and the post inside, which carries the bell by its crown.
func _bell_foot() -> void:
	_ring(0.10, 0.70, 0.20, IRON)
	_ring(0.215, 0.64, 0.07, BRASS)
	_ring(0.31, 0.48, 0.12, "692d58")
	_ring(0.39, 0.52, 0.05, GOLD)
	_ring(1.02, 0.07, 1.20, IRON)


func _bell_shell() -> void:
	_ring(0.56, 0.135, 0.20, "ffd888", 1.2)
	_ring(0.71, 0.67, 0.11, "75442f")
	_ring(0.792, 0.69, 0.06, GOLD, 0.34)
	for i in 9:
		var width := 0.365 + 0.285 * pow(1.0 - i / 8.0, 2.4)
		_ring(0.861 + i * 0.081, width, 0.081, "b56d36" if i > 1 else "d48c49")
	for i in 8:
		var turn := Basis(Vector3.UP, i * PI * 0.25)
		_box(turn * Vector3(0, 1.284, 0.387), Vector3(0.133, 0.133, 0.041), "ffea9a", 0.84, 0,
			turn * Basis(Vector3.BACK, PI * 0.25))
	_ring(1.10, 0.494, 0.055, GOLD, 0.18)
	_ring(1.46, 0.392, 0.063, GOLD)
	_ring(1.58, 0.26, 0.082, BRASS)
	_ring(1.66, 0.155, 0.082, IRON)
	_box(Vector3(0, 1.76, 0), Vector3.ONE * 0.152, "fdb6a1", 0.83, 0.02, Basis(Vector3.FORWARD, 0.65))


func _sign(kind: String) -> void:
	# Two readable faces, inset woven heraldry and a different device for
	# each arena. The plank extends to the full width of the collision face.
	var field := "31586d"
	var thread := "9af8f7"
	var crest := ["..###..", "...#...", "...#...", "..#.#..", ".#####.", ".#####.", "..###.."]
	if kind == "sign_greenhouse":
		field = "28634c"
		thread = "d2fe92"
		crest = ["...#...", "..###..", "...#...", "##.#.##", ".#####.", "...#...", "..###.."]
	elif kind == "sign_bell_market":
		field = "7c2647"
		thread = "ffdd79"
		crest = ["...#...", "..###..", ".#####.", ".#####.", ".#####.", "#######", "...#..."]
	elif kind == "sign_graveyard":
		field = "653555"
		thread = "ffcde7"
		crest = ["..###..", ".#####.", "#######", "#..#..#", ".#####.", "..#.#..", "..###.."]
	for i in 5:
		_box(Vector3(0, (i - 2) * 0.262, 0), Vector3(2.30, 0.255, 0.174), "98553b" if i % 2 else "793e32")
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0, s * 0.71, 0), Vector3(2.36, 0.15, 0.25), "473742")
		_box(Vector3(0, s * 0.68, 0), Vector3(2.36, 0.031, 0.261), GOLD, 0.32)
		_box(Vector3(0.86 * s, 0, 0), Vector3(0.14, 1.48, 0.22), "473742")
		for y: float in [-0.58, -0.33, 0.33, 0.58]:
			_box(Vector3(s * 0.86, y, 0), Vector3(0.068, 0.071, 0.26), GOLD, 0.18)
		for p: float in [-1.0, 1.0]:
			_box(Vector3(s * 1.08, p * 0.654, 0), Vector3(0.18, 0.261, 0.271), BRASS)
			_box(Vector3(s * 0.63, p * 0.31, 0), Vector3(0.18, 0.042, 0.23), GOLD)
	_box(Vector3.ZERO, Vector3(1.08, 1.27, 0.206), BRASS)
	_box(Vector3.ZERO, Vector3(1.002, 1.27, 0.218), field)
	for j in 7:
		for i in 7:
			if crest[j][i] == "#":
				_box(Vector3((i - 3) * 0.12, (3 - j) * 0.12, 0), Vector3(0.119, 0.119, 0.239), thread, 0.8)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0, s * 0.552, 0), Vector3(0.84, 0.035, 0.225), GOLD, 0.23)
		_box(Vector3(0.86 * s, 0, 0), Vector3(0.222, 0.222, 0.245), GOLD, 0.24, 0.0, Basis(Vector3.BACK, PI / 4.0))
		_box(Vector3(0.86 * s, 0, 0), Vector3(0.116, 0.116, 0.27), thread, 0.89, 0.0, Basis(Vector3.BACK, PI / 4.0))
