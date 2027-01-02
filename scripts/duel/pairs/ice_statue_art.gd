extends Node3D
## A man in clear blue ice: his own hat, beard and folds, pale bones inside. He stands in the pose he was caught in and never
## moves a limb. When he breaks, the ice comes apart in blocks and the bones fall among them. A picture only; it outlives its cast.
const Clear := preload("res://scripts/duel/pairs/clear_matter.gd")
const Print := preload("res://scripts/duel/pairs/body_print.gd")
const UP := Vector3.UP
const ICE := Color("4aa8ee")
const DEEP := Color("1a5aa6")
const CRACK := Color("f4fcff")
const BONE := Color("ffdf9c")
const DARK := Color("0f2436")
const LAST_S := 1.7
var print_: RefCounted
var k := 1.28
var glass: Node = null
var bone: VoxelShape = null
var _cells := []
var _dressed := false
var _broken := -1.0
var _chunks := {}                     # block -> [velocity, spin axis, turn speed, middle]
var _floor := 0.0
var _way := Vector3.ZERO
var _from := Transform3D()


static func stand(holder: Node, look: RefCounted, scale_k: float) -> Node3D:
	if DisplayServer.get_name() == "headless":
		return null
	var s := new()
	s.print_ = look
	s.k = scale_k
	s.top_level = true
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder.add_child(s)
	return s


static func _rnd(v: Vector3i, n: int) -> float:
	return fposmod(sin(float(v.x) * 12.9898 + float(v.y) * 78.233 + float(v.z) * 37.719 + n * 4.137) * 43758.5453, 1.0)


func _dress() -> void:
	_dressed = true
	glass = Clear.at(self)
	glass.top_level = false
	glass.transform = Transform3D.IDENTITY      # (leaving the top level keeps the place in the world: he stands in the ice, not beside it)
	glass.bend = 0.2        # (bent more, the bones in it are broken to pieces)
	bone = VoxelShape.new()
	bone.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(bone)
	var s: float = print_.cell * k
	for key: Vector3i in print_.shell():
		var p := Vector3(key) * s
		var own: Color = print_.cells[key]
		var dark := 1.0 - own.get_luminance()
		var c := ICE.lerp(own.lerp(DEEP, 0.45), 0.42)
		var depth := 0.10 + 0.20 * dark
		var light := 0.3
		# white cracks run through the whole block, across everything he wears
		var a := absf(fposmod(p.x * 1.1 + p.y * 1.7 + p.z * 0.6 + 0.16 * sin(p.y * 9.0), 0.74) - 0.37)
		var b := absf(fposmod(p.x * -1.9 + p.y * 0.8 + p.z * 1.3 + 0.12 * sin(p.x * 13.0), 1.05) - 0.52)
		if a < s * 0.42 or b < s * 0.36:
			c = CRACK
			depth = 0.6
			light = 1.1
		elif not print_.cells.has(key + Vector3i.UP) and _rnd(key, 1) > 0.86:
			c = CRACK                     # rime on every upper face
			depth = 0.6
		_cells.append([p, s * 1.04, c, depth, light])
	glass.set_cells(_cells)
	bone.set_cubes(print_.bone_cubes(k, BONE, DARK))


func pose(at: Vector3, way: Vector3, tilt: float, growth: float) -> void:
	var axis := UP.cross(way).normalized()
	var turn := Basis.looking_at(way)
	if tilt > 0.0 and not axis.is_zero_approx():
		turn = Basis(axis, tilt) * turn
	global_transform = Transform3D(turn, at - UP * (1.0 - growth) * 2.3 * k)
	_floor = at.y


func shatter(way: Vector3, force: float) -> void:
	if _broken >= 0.0:
		return
	_broken = 0.0
	_way = way
	_from = global_transform
	for c: Array in _cells:
		c.append(_block(c[0], way, force))


func _block(p: Vector3, way: Vector3, force: float) -> Vector3i:
	var key := Vector3i((p * Vector3(3.4, 2.7, 3.4)).round())
	if not _chunks.has(key):
		var mid := _from * (Vector3(key) / Vector3(3.4, 2.7, 3.4))
		var out := (mid - _from.origin).slide(way.normalized() if not way.is_zero_approx() else UP)
		var v := way * force * (0.35 + 0.65 * _rnd(key, 2)) + UP * (0.8 + 2.1 * _rnd(key, 3)) + (out.normalized() if out.length() > 0.02 else Vector3.ZERO) * (0.5 + 1.6 * _rnd(key, 4))
		_chunks[key] = [v, Vector3(_rnd(key, 5) - 0.5, _rnd(key, 6) - 0.5, _rnd(key, 7) - 0.5).normalized(), 3.0 + 7.0 * _rnd(key, 8), mid]
	return key


func _process(dt: float) -> void:
	if not _dressed:
		if print_ == null or not print_.advance():
			return
		_dress()
	if _broken < 0.0:
		return
	_broken += dt
	if _broken >= LAST_S:
		queue_free()
		return
	var t := _broken
	var fade := clampf((LAST_S - t) * 2.6, 0.0, 1.0)
	var out := []
	var moves := {}
	for key: Vector3i in _chunks:
		var b: Array = _chunks[key]
		var mid: Vector3 = b[3] + (b[0] as Vector3) * t + Vector3.DOWN * 4.9 * t * t
		var spin := float(b[2]) * t
		if mid.y < _floor + 0.09:            # (down: it skids a little and lies)
			var v: Vector3 = b[0]
			var hit := (v.y + sqrt(maxf(0.0, v.y * v.y + 19.6 * maxf(0.0, b[3].y - _floor - 0.09)))) / 9.8
			var slide_ := minf(t, hit + 0.18)
			mid = Vector3(b[3].x + v.x * slide_, _floor + 0.09, b[3].z + v.z * slide_)
			spin = float(b[2]) * hit
		moves[key] = Transform3D(Basis(b[1], spin), mid)
	for c: Array in _cells:
		var key: Vector3i = c[-1]
		var home := _from * (Vector3(key) / Vector3(3.4, 2.7, 3.4))
		var off: Vector3 = _from * (c[0] as Vector3) - home
		var m: Transform3D = moves[key]
		var p: Vector3 = m * off
		p.y = maxf(p.y, _floor + 0.02)
		out.append([p, float(c[1]) * fade, c[2], c[3], c[4], m.basis * _from.basis])
	glass.top_level = true
	glass.global_transform = Transform3D.IDENTITY
	glass.set_cells(out)
	bone.top_level = true
	_fall_bones(t, fade)


func _fall_bones(t: float, fade: float) -> void:
	var out := []
	for i in print_.bones.size():
		var b: Array = print_.bones[i]
		var a: Vector3 = _from * (b[0] * k)
		var c: Vector3 = _from * (b[1] * k)
		var mid := a.lerp(c, 0.5)
		var r := Vector3i(i, i * 3, i * 7)
		var v := _way * (0.4 + 1.5 * _rnd(r, 1)) + UP * (1.0 + 1.6 * _rnd(r, 2)) + Vector3(_rnd(r, 3) - 0.5, 0.0, _rnd(r, 4) - 0.5) * 1.8
		var hit := (v.y + sqrt(v.y * v.y + 19.6 * maxf(0.0, mid.y - _floor - 0.05))) / 9.8
		var s := minf(t, hit)
		var turn := Basis(Vector3(_rnd(r, 5) - 0.5, 0.2, _rnd(r, 6) - 0.5).normalized(), s * (4.0 + 5.0 * _rnd(r, 7)))
		var at := Vector3(mid.x + v.x * minf(t, hit + 0.12), maxf(_floor + 0.05, mid.y + v.y * s - 4.9 * s * s), mid.z + v.z * minf(t, hit + 0.12))
		var half := turn * (c - a) * 0.5
		if t > hit:
			half.y *= 0.15
		var m := clampf(float(b[2]) * 0.42, 0.024, 0.045) * k * fade
		if b[3] == "skull":
			out.append(VoxelShape.cube(at + UP * 0.05, 0.16 * k * fade, BONE, Print.GLOW))
			for j: float in [-1.0, 1.0]:
				out.append(VoxelShape.cube(at + UP * 0.06 + turn * Vector3(j * 0.042, 0.02, -0.07) * k, 0.045 * k * fade, DARK, 0.0))
			continue
		var n := 5
		for j in n:
			var u := j / float(n - 1) * 2.0 - 1.0
			out.append(VoxelShape.cube(at + half * u, m * (1.6 if absf(u) > 0.9 else 1.1), BONE, Print.GLOW))
	bone.global_transform = Transform3D.IDENTITY
	bone.set_cubes(out)
