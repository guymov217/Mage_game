extends Node3D
## Movable type and a double-gated cartographer's folio. The baked parts
## move about their hinges. Only trails, runes and sparks change per frame.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const INK := Color("201c38")
const BLUE := Color("31507c")
const SEA := Color("12666e")
const BRASS := Color("995534")
const GOLD := Color("ffbb50")
const IVORY := Color("fff2b1")
const CYAN := Color("61ffe5")
const LILAC := Color("c69aff")
const RED := Color("df2447")
const ROSE := Color("ff7580")
const FLAME := Color("ff7021")
const SPINE := Vector3(0.52, 1.62, 0)

var _points: Array[Vector3]
var _letter: VoxelShape
var _covers: Array[VoxelShape] = []
var _strips: Array[VoxelShape] = []
var _fx := VoxelShape.new()
var _lamp := OmniLight3D.new()
var _frame := -1
var _still := false
var _type_samples := {}


func build(lift: bool, targets: Array[Vector3]) -> void:
	_points = targets
	var frame := []
	if lift:
		_type(frame)
		var prefs: Variant = Save.get_value("settings",{})
		if prefs is Dictionary:
			set_motion_preference(str(prefs.get("camera_motion","normal")))
		add_to_group(&"ordan_motion_preferences")
		for glyph: String in ["M","omega","infinity","C","wave"]:
			var glyph_points := GlyphBank.canonical_path(glyph)
			var rect := Rect2(glyph_points[0],Vector2.ZERO)
			for point in glyph_points:
				rect = rect.expand(point)
			var path := PackedVector2Array()
			for point in QPointRecognizer.resample(glyph_points,44 if glyph=="infinity" else 23):
				path.append((point-rect.get_center())/maxf(rect.size.x,rect.size.y))
			_type_samples[glyph] = path
	else:
		_folio(frame)
	_part(frame, Vector3.ZERO)
	add_child(_fx)
	add_child(_lamp)
	_lamp.omni_range = 3.8
	_lamp.light_color = LILAC if lift else IVORY


func _part(cells: Array, at: Vector3) -> VoxelShape:
	var part := VoxelShape.new()
	part.set_cubes(cells)
	part.position = at
	add_child(part)
	return part


func _put(out: Array, p: Vector3, size: float, col: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(p, size, col, glow, 0.0 if glow >= 0.5 else 1.0))


func _line(out: Array, a: Vector3, b: Vector3, size: float, col: Color, glow := 0.0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / size))
	for i in n + 1:
		_put(out, a.lerp(b, i / float(n)), size, col, glow)


func _star(out: Array, at: Vector3, r: float, col: Color, flat := false) -> void:
	for i in 8:
		var ray := Z.rotated(Y if flat else X, i * PI / 4)
		_line(out, at, at + ray * r * (0.54 if i % 2 else 1.0), 0.052, col, 0.78)
	_put(out, at, 0.136, IVORY, 1.3)


func _foot(out: Array, base: Vector3, width: float, depth: float) -> void:
	for i in 3:
		var p := base + Y * (0.1 + i * 0.18)
		var w := width - i * 0.052
		var h := depth - i * 0.052
		for side: float in [-1.0, 1.0]:
			var edge := p + X * h * side
			_line(out, edge - Z * w, edge + Z * w, 0.20, BLUE if i == 1 else INK)
			_line(out, edge - Z * w + Y * 0.09, edge + Z * w + Y * 0.09, 0.066, GOLD, 0.22)
			edge = p + Z * w * side
			_line(out, edge - X * h, edge + X * h, 0.20, INK)
			_put(out, edge - X * (h + 0.05), 0.20, BRASS)
	var rows := ceili(2.0 * depth / 0.19)
	for row in rows:
		var mid := base + Y * 0.465 + X * ((row + 0.5) / rows - 0.5) * 2 * depth
		_line(out, mid - Z * width, mid + Z * width, 0.20, INK)


func _type(out: Array) -> void:
	_foot(out, _points[0] * Vector3(1,0,1), 0.63, 0.55)
	var socket := _points[2]
	_foot(out, socket * Vector3(1,0,1), 0.78, 0.55)
	var tile := []
	for j in range(-3, 4):
		for k in range(-3, 4):
			var point := Vector3(0, j * 0.181, k * 0.181)
			var rim := maxi(absi(j), absi(k)) == 3
			_put(tile, point, 0.189, BRASS if rim else BLUE)
			_put(tile, point + X * 0.16, 0.186, INK)
			if rim:
				_put(tile, point - X * 0.105, 0.083, GOLD, 0.30)
	# Inlaid Omega and its negative impression on the punch.
	for i in 28:
		var a := lerpf(-2.38, 2.38, i / 27.0)
		var mark := Y * (0.025 + cos(a) * 0.327) + Z * sin(a) * 0.326
		_put(tile, mark - X * 0.155, 0.10, IVORY, 0.98)
		_put(out, socket + mark + X * 0.37, 0.095, LILAC, 0.34)
	for side: float in [-1.0, 1.0]:
		var bar := Vector3(-0.155, -0.245, side * 0.20)
		_line(tile, bar, bar + Z * side * 0.21, 0.10, IVORY, 0.98)
		_put(tile, Vector3(-0.125, 0.545 * side, 0.545), 0.134, CYAN, 0.74)
		_put(tile, Vector3(-0.125, 0.545 * side,-0.545), 0.134, CYAN, 0.74)
		var pillar := socket + Z * side * 0.853
		_line(out, pillar - Y * 2.02, pillar + Y * 0.77, 0.24, BLUE)
		_line(out, pillar - Y * 1.83 - X * 0.135, pillar - X * 0.135 + Y * 0.70, 0.077, GOLD, 0.24)
		for dy in [-1.76, -0.84, 0.68]:
			_put(out, pillar + Y * dy, 0.31, BRASS)
		_line(out, pillar + Y * 0.73, socket + Y * 1.22, 0.165, GOLD, 0.33)
		_line(out, pillar - Y * 0.77, socket - Y * 0.77, 0.17, GOLD, 0.26)
	for j in range(-3,4):
		var row := socket + X * 0.54 + Y * j * 0.211
		_line(out, row - Z * 0.68, row + Z * 0.68, 0.22, INK)
	_letter = _part(tile, _points[0])


func _folio(out: Array) -> void:
	_foot(out, Vector3(0.46,0,0), 1.55, 0.43)
	# An inset compass, intentionally unlit while the book is tied.
	var pad := _points[2] + Y * 0.032
	for i in 8:
		var axis := X.rotated(Y, PI * i / 4)
		var tip := pad + axis * (0.67 if i % 2 else 0.94)
		for side: float in [-1.0, 1.0]:
			var corner := pad + axis.rotated(Y, PI * side / 8) * 0.49
			_line(out, corner, tip, 0.080, GOLD, 0.32)
			_line(out, corner, pad, 0.063, BRASS)
		_put(out, tip, 0.134, GOLD, 0.20)
	for j in range(-6,7):
		var row := SPINE + Y * j * 0.17
		_line(out, row - Z * 1.42, row + Z * 1.42, 0.18, IVORY if j % 3 else GOLD)
		# Cartographic contours hidden beneath the covers.
		for k in range(-9,10):
			var wave := cos(j * 0.82 + k * 0.35) + sin(k * 0.80 - j * 0.44)
			var coast := SEA if wave > 0.18 else (CYAN if wave > -0.18 else BLUE)
			_put(out, row - X * 0.146 + Z * k * 0.149, 0.17, coast, 0.21)
	for i in 2:
		var s := i * 2.0 - 1.0
		var cover := []
		for j in range(-6,7):
			var row := Y * j * 0.17
			_line(cover, row, row - Z * s * 1.42, 0.172, INK if absi(j) == 6 else SEA)
			for k in [0.042,1.32]:
				_put(cover, row - X * 0.113 - Z * s * k, 0.077, GOLD, 0.24)
		for dy: float in [-0.95,0.95]:
			var rim := Y * dy - X * 0.112
			_line(cover, rim, rim - Z * s * 1.42, 0.075, GOLD, 0.27)
			_line(cover, rim - Z * s * 1.04, -X * 0.11 - Z * s * 1.39 + Y * dy * 0.58, 0.082, BRASS)
		var pivot := Vector3(0.155, SPINE.y, 1.42 * s)
		_covers.append(_part(cover, pivot))
		for half in 2:
			var half_ribbon := []
			var end := Y * (half * 2 - 1) * 1.13
			for k in range(-1,2):
				var hem := Z * k * 0.119
				_line(half_ribbon, hem, hem + end, 0.125, ROSE if k == 0 else RED, 0.18)
			for k in 3:
				var bead := end * k * 0.415 - X * 0.077
				_put(half_ribbon, bead, 0.11, GOLD, 0.63)
			_strips.append(_part(half_ribbon, _points[i]))


func set_motion_preference(mode: String) -> void:
	_still = mode in ["off","reduced"]


# White infinity under the shooter's feet, then arrowheads pointing
# along the shot. No input snaps to this line.
func _lane(out: Array, mark: Vector3, at: Vector3, time: float) -> void:
	for p: Vector2 in _type_samples.infinity:
		_put(out,mark-X*p.x*1.48-Z*p.y*1.48,0.11,Color.WHITE,0.96)
	for i in 3:
		var tip := mark+Z*(1.05+0.64*i)
		var energy := 0.77 if _still else 0.83+0.32*cos(4.2*time-1.7*i)
		for s: float in [-1.0,1.0]:
			_line(out,tip,tip-Z*0.19+X*0.18*s,0.084,Color.WHITE,energy)
	# From the launch side the flat tile would otherwise be edge on.
	for s: float in [-1.0,1.0]:
		_line(out,at-Z*0.66+Y*s*0.49,at-Z*0.66+Y*s*0.18,0.119,BRASS)
	_put(out,at-Z*0.69,0.20,Color.WHITE,1.15)


func _letters(out: Array, age: float) -> void:
	var cross := Vector3(-0.88,0.0,0.475)
	for i in 5:
		var curve := (i-2)*0.54
		var t := 0.76 if _still else clampf((age-0.05*absf(i-2))*1.5,0,1)
		var open := 1.0-pow(1.0-t,2)
		var center := _points[2]-X*0.78+(cross*sin(curve)+Y*cos(curve))*1.72*open
		center += Y*0.36*sin(PI*t)
		var color := Color.WHITE if i==2 else (CYAN if i%2==0 else IVORY)
		for p: Vector2 in _type_samples[["M","omega","infinity","C","wave"][i]]:
			_put(out,center+(cross*p.x-Y*p.y)*0.58*open,0.064,color,1.06)


func pose(time: float, phase: int, focus: Vector3, cuts: Array[float], completed: float,
		mark := Vector3.INF, launched := false) -> void:
	if _letter:
		_letter.position = focus
	var frame := floori(time * 30.0)
	if frame == _frame:
		return
	_frame = frame
	var out := []
	var age := time - completed if completed >= 0.0 else 0.0
	_lamp.position = focus - X * 0.78 + Y * 0.54
	_lamp.light_energy = 1.09 + 0.16 * sin(time * 4.4)
	if _letter:
		if completed < 0.0:
			_star(out, focus + Y * (0.99 + 0.062 * sin(time * 3.2)), 0.22, GOLD)
		if mark.is_finite():
			_lane(out,mark,focus,time)
		if launched:
			_letters(out,age)
		for i in 38:
			var a := i * 2.40 + time * 1.6
			var path := fposmod(i * 0.417 + time * 0.64, 1.0)
			var ray := Vector3(cos(a), 0, sin(a)) * 0.75
			var source := _points[0] * Vector3(1,0,1) + Y * 0.56
			var p := source.lerp(focus + Y * 0.45, path) + ray
			_put(out, p, 0.043 + 0.028 * path, CYAN if i % 4 == 0 else LILAC, 0.81)
		if phase == 1:
			for i in 3:
				var lead := focus.lerp(_points[2], 0.31 + 0.135 * i + 0.065 * sin(time * 3.3))
				for s in [-1,1]:
					_line(out, lead, lead - Z * 0.124 + Y * s * 0.14, 0.055, LILAC, 0.93)
	else:
		_book_pose(out, time, phase, cuts, age)
	if age > 0.6 and not launched:
		var destination := _points[2] if _letter else SPINE - X * 0.56
		var reveal := smoothstep(0.59, 1.20, age)
		for i in 52:
			var angle := i * TAU / 52 + time
			var ray := Vector3(-0.32, sin(angle), cos(angle))
			_put(out, destination + ray * reveal * (1.18 + 0.05 * sin(i * 3.0)), 0.082 * reveal, CYAN if i % 3 else IVORY, 1.03)
		if reveal > 0.6:
			_star(out, destination - X * 0.41 + Y * 1.14, 0.36, CYAN)
	_fx.set_cubes(out)


func _book_pose(out: Array, time: float, phase: int, cuts: Array[float], age: float) -> void:
	var open := smoothstep(0.14, 1.14, age)
	for i in 2:
		var s := 2.0 * i - 1.0
		_covers[i].rotation.y = s * open * 2.64
		var cut := smoothstep(0.0, 0.49, time - cuts[i]) if cuts[i] >= 0.0 else 0.0
		for half in 2:
			var ribbon := _strips[2 * i + half]
			ribbon.visible = cut < 1.0
			ribbon.scale.y = maxf(0.01, 1.0 - cut)
			ribbon.position = _points[i] + Y * (half * 2 - 1) * cut * 1.13 - X * sin(cut * PI) * 0.23
		if cuts[i] < 0.0:
			var tie := _points[i] - X * 0.15
			for j in 4:
				_line(out, tie + Y.rotated(X, j * PI / 2) * 0.315, tie + Y.rotated(X, (j+1) * PI / 2) * 0.315, 0.079, GOLD, 0.64)
			_star(out, tie, 0.17, IVORY)
	if phase > 0:
		var pad := _points[2] + Y * 0.092
		_star(out, pad, 0.64, FLAME, true)
		_lamp.light_color = FLAME.lerp(CYAN, open)
		for i in 32:
			var h := fposmod(time * 0.87 + i * 0.678, 1.0)
			var ray := Z.rotated(Y, time + i * 2.4)
			var p := pad + Y * 0.84 * h + ray * 0.68 * (1.0 - h)
			if age > 0.0:
				p = p.lerp(SPINE - X * 0.55 + ray * 0.29, open * h)
			_put(out, p, 0.080 * (1.0 - h) + 0.021, IVORY if i % 3 else FLAME, 1.17)
