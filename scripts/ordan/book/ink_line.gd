extends RefCounted
## Crisp plain lines for the spellbook (the thread on a ribbon, the last seal) as one mesh whose edges are measured in the shader, so that
## they stay sharp at every size, on the big page (MeshInstance2D, line_page.gdshader) and in the hand (line_world.gdshader). A spell's
## own line is light_line.gd.
##   var ink := Ink.new(13.0, flat)           the line's width, in the units its points come in; flat: y goes down (a page), else up
##   ink.stroke(points, colour)    ink.ring()    ink.dot()
##   ink.mesh()                               one surface; CUSTOM0: how far outside each of up to three edges, and the way along the line
const FAR := -1000.0
var wide := 13.0
var flat := true
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _e := PackedFloat32Array()
var _i := PackedInt32Array()
var _pad := 2.0


func _init(width: float, on_page := true) -> void:
	wide = width
	flat = on_page
	_pad = width * (0.30 if on_page else 0.45)


# ------------------------------------------------------------------------------------------------ shapes

## A line of even width, round at its ends and at hairpins, pointed at every other corner. from: where on the whole way it begins.
func stroke(points: PackedVector2Array, colour: Color, from := 0.0, width := 0.0) -> void:
	var half := (width if width > 0.0 else wide) * 0.5
	var p := PackedVector2Array()
	var way := PackedFloat32Array()
	var at := from
	for i in points.size():          # (only where the line bends, and never two points in one spot)
		if i > 0:
			at += points[i].distance_to(points[i - 1])
		if p.size() > 0 and i < points.size() - 1:
			var a := points[i] - p[-1]
			var b := points[i + 1] - points[i]
			if a.length() < half * 0.16 or absf(a.angle_to(b)) < 0.002:
				continue
		if p.size() > 0 and points[i].distance_to(p[-1]) < half * 0.04:
			continue
		p.append(points[i])
		way.append(at)
	if p.size() < 2:
		return
	dot(p[0], half, colour, way[0])
	var out := half + _pad
	var left := -1
	for i in p.size():
		var to := (p[mini(i + 1, p.size() - 1)] - p[mini(i, p.size() - 2)]).normalized()
		var was := (p[maxi(i, 1)] - p[maxi(i, 1) - 1]).normalized()
		var turn := was.angle_to(to)
		var hairpin := absf(turn) > deg_to_rad(128.0)
		if hairpin:
			left = _pair(p[i], was.orthogonal() * out, half, colour, way[i], left)
			dot(p[i], half, colour, way[i])
			left = _pair(p[i], to.orthogonal() * out, half, colour, way[i], -1)
		else:
			var side := (was + to).normalized().orthogonal()
			left = _pair(p[i], side * out / cos(turn * 0.5), half, colour, way[i], left)
	dot(p[-1], half, colour, way[-1])


## Two corners across the line, joined to the two before them.
func _pair(p: Vector2, side: Vector2, half: float, colour: Color, at: float, before: int) -> int:
	var n := _v.size()
	_corner(p + side, colour, _pad, -half * 2.0 - _pad, FAR, at)
	_corner(p - side, colour, -half * 2.0 - _pad, _pad, FAR, at)
	if before >= 0:
		_i.append_array([before, before + 1, n, n, before + 1, n + 1])
	return n


func dot(p: Vector2, radius: float, colour: Color, at := 0.0) -> void:
	var n := _v.size()
	_corner(p, colour, -radius, FAR, FAR, at)
	for k in 28:
		_corner(p + Vector2.from_angle(TAU * k / 28.0) * (radius + _pad) * 1.006, colour, _pad, FAR, FAR, at)
		_i.append_array([n, n + 1 + k, n + 1 + (k + 1) % 28])


func ring(p: Vector2, radius: float, width: float, colour: Color, at := 0.0) -> void:
	var loop := PackedVector2Array()
	for k in 33:
		loop.append(p + Vector2.from_angle(TAU * k / 32.0) * radius)
	stroke(loop, colour, at, width)


func _corner(p: Vector2, colour: Color, a: float, b: float, c: float, at: float) -> void:
	_v.append(Vector3(p.x, p.y if flat else -p.y, 0))
	_c.append(colour)
	_e.append_array([a, b, c, at])


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_CUSTOM0] = _e
	a[Mesh.ARRAY_INDEX] = _i
	var out := ArrayMesh.new()
	if _v.size() > 2:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out
