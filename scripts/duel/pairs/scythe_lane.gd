extends RefCounted
## The physical lane for one tick. X spans the gold edge, Z follows the sweep
## and Y is the narrow normal. A low elbow is not hit just because its owner is.
const UP := Vector3.UP
var base: Vector3
var d: Vector3
var across: Vector3
var normal: Vector3
var length: float
var half: float
var thin: float
var eye: Vector3
var inner := 0.0
var outer := INF
var flat := false
var _box: AABB


func _init(a: Vector3, b: Vector3, w: float, h: float, origin: Vector3) -> void:
	base = a
	d = a.direction_to(b)
	across = d.cross(UP)
	across = across.normalized() if across.length_squared() > 0.00001 else Vector3.RIGHT
	normal = across.cross(d).normalized()
	length = a.distance_to(b)
	half = w
	thin = h
	eye = origin
	_box = AABB(Vector3(-half, -thin, -0.002), Vector3(half * 2.0, thin * 2.0, length + 0.004))


func _inside(p: Vector3) -> bool:
	if not _box.has_point(p):
		return false
	if not flat:
		return true
	var r := (_point(p) - eye).slide(UP).length()
	return r >= inner and r <= outer


func _local(p: Vector3) -> Vector3:
	var v := p - base
	return Vector3(v.dot(across), v.dot(normal), v.dot(d))


func _point(p: Vector3) -> Vector3:
	return base + across * p.x + normal * p.y + d * p.z


## The rope's ends can both lie outside the lane. Clip the strand, not its nodes.
func segment(a: Vector3, b: Vector3) -> Vector3:
	var x := _local(a)
	var y := _local(b)
	if _inside(x):
		return a
	if _inside(y):
		return b
	var hit: Variant = _box.intersects_segment(x, y)
	if hit == null:
		return Vector3.INF
	if not flat:
		return _point(hit)
	# A wide chord may cross both rims between the same two rope knots.
	var v := (b - a).slide(UP)
	var from := (a - eye).slide(UP)
	if v.length_squared() < 0.000001:
		return _point(hit) if _inside(hit) else Vector3.INF
	var near := -v.dot(from) / v.length_squared()
	var square := (from + v * near).length_squared()
	for r: float in [outer - 0.001, inner + 0.001]:
		if r * r < square:
			continue
		var dt := sqrt((r * r - square) / v.length_squared())
		for t: float in [near - dt, near + dt]:
			if t >= 0.0 and t <= 1.0 and _inside(x.lerp(y, t)):
				return a.lerp(b, t)
	return Vector3.INF


## Intersect the real oriented limb with the strip. Most misses are rejected
## by three inexpensive projections, before testing individual edges.
func box(xf: Transform3D, ext: Vector3) -> Vector3:
	var q := _local(xf.origin)
	var inv := xf.basis.transposed()
	if absf(q.y) > thin + absf(ext.dot((inv * normal).abs())) or absf(q.x) > half + ext.dot((inv * across).abs()):
		return Vector3.INF
	var span := ext.dot((inv * d).abs())
	if q.z < -span or q.z > length + span:
		return Vector3.INF
	var at := _point(q.clamp(_box.position, _box.end) * Vector3(1.0, 0.0, 1.0))
	if flat:
		var radial := (at - eye).slide(UP)
		var radius := clampf(radial.length(), inner + 0.0001, outer - 0.0001)
		at = eye + radial.normalized() * radius
	var loc := xf.affine_inverse() * at
	if loc.abs().x <= ext.x and loc.abs().y <= ext.y and loc.abs().z <= ext.z:
		return at
	# A pitched or twisted forearm may meet the plane away from its centre.
	# Opposite box edges are clipped in their actual world orientations.
	for axis in 3:
		var i := (axis + 1) % 3
		var j := (axis + 2) % 3
		for k in 4:
			var p := -ext
			if k & 1:
				p[i] = ext[i]
			if k & 2:
				p[j] = ext[j]
			var a := xf * p
			p[axis] = ext[axis]
			var cross := segment(a, xf * p)
			if cross.is_finite():
				return cross
	return Vector3.INF
