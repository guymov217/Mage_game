extends RefCounted
## What a man looks like at one instant, as cells: his skin, robe, beard and hat as they are drawn, in his own pose, with his own
## holes. For pairs that make a likeness of him in another matter (ice, blood, stone). Read at once, sorted over a few frames.
## A cell: Vector3i in a grid of `cell` metres, in his own frame (feet at the origin, facing -Z) -> his colour there.
const UP := Vector3.UP
const GLOW := 1.15                    # (the bones carry their own light: they are seen through what stands round them)
var cell := 0.05
var cells := {}
var bones := []                       # [a, b, thick, kind] in the same frame; kind: bone | skull | ribs
var ready := false
var _todo := []                       # [buffer, stride, transform into the frame, instances, step]
var _at := 0


static func of(f: Fighter, grid := 0.05) -> RefCounted:
	var p := new()
	p.cell = grid
	p._read(f)
	return p


static func facing(f: Fighter) -> Vector3:
	var yaw := f.yaw
	var w := f.get_parent() as Wizard
	if w != null:
		yaw = w.face_yaw
	return Vector3(sin(yaw), 0.0, cos(yaw))


static func foot_of(f: Fighter) -> Vector3:
	var low := INF
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			low = minf(low, p.global_position.y - (p.global_basis * p.half_ext).abs().y if String(p.part_name).begins_with("shin") or f is Creature else INF)
	var at := f.torso.global_position
	return Vector3(at.x, low if low < INF else at.y - 1.1, at.z)


func _read(f: Fighter) -> void:
	var frame := Transform3D(Basis.looking_at(facing(f)), foot_of(f)).affine_inverse()
	_skeleton(f, frame)
	if DisplayServer.get_name() == "headless":
		ready = true
		return
	var total := 0
	# His own hat belongs to him even when it has just been knocked off: nobody would know him without it.
	var hat: WizardHat = f.get_parent().get_node_or_null("Hat") as WizardHat if is_instance_valid(f.get_parent()) else null
	var felt: MultiMeshInstance3D = hat.mi if hat != null and is_instance_valid(hat.mi) else null
	if felt != null and is_instance_valid(f.head) and not f.head.severed and not f.head.missing:
		_todo.append([felt.multimesh.buffer, 20, frame * f.head.global_transform, felt.multimesh.instance_count, 1])
		total += felt.multimesh.instance_count
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.severed or part.missing:
			continue
		for child in part.get_children():
			var mm := child as MultiMeshInstance3D
			# (layers 0: the coarse tiles under his hat and his wand, kept for the blows and never drawn)
			if mm == null or mm == felt or mm.layers == 0 or not mm.is_visible_in_tree() or mm.multimesh == null or mm.multimesh.instance_count == 0 or not mm.multimesh.use_colors:
				continue
			var n := mm.multimesh.visible_instance_count
			n = mm.multimesh.instance_count if n < 0 else n
			total += n
			_todo.append([mm.multimesh.buffer, 16 + (4 if mm.multimesh.use_custom_data else 0), frame * mm.global_transform, n, 1])
	var step := maxi(1, ceili(total / 30000.0))
	for t: Array in _todo:
		t[4] = step


## Works for at most `us` microseconds. True when the likeness is whole.
func advance(us := 2500) -> bool:
	if ready:
		return true
	var stop := Time.get_ticks_usec() + us
	while not _todo.is_empty():
		var t: Array = _todo[0]
		var buf: PackedFloat32Array = t[0]
		var stride: int = t[1]
		var xf: Transform3D = t[2]
		while _at < int(t[3]):
			var i := _at * stride
			_at += int(t[4])
			if absf(buf[i]) + absf(buf[i + 1]) + absf(buf[i + 2]) > 1e-5:
				var p := xf * Vector3(buf[i + 3], buf[i + 7], buf[i + 11])
				var key := Vector3i((p / cell).round())
				if not cells.has(key):
					cells[key] = Color(buf[i + 12], buf[i + 13], buf[i + 14])
			if (_at & 63) == 0 and Time.get_ticks_usec() > stop:
				return false
		_at = 0
		_todo.pop_front()
	ready = true
	return true


## Cells with an open side: nobody sees the rest.
func shell() -> Array:
	var out := []
	for key: Vector3i in cells:
		for d: Vector3i in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			if not cells.has(key + d):
				out.append(key)
				break
	return out


func _skeleton(f: Fighter, frame: Transform3D) -> void:
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var xf := frame * p.global_transform
		var axis := p.half_ext.max_axis_index()
		var way := Vector3.ZERO
		way[axis] = p.half_ext[axis] * 0.86
		var kind := "bone"
		if p == f.head:
			kind = "skull"
		elif p == f.torso:
			kind = "ribs"
			way = Vector3(0.0, p.half_ext.y * 0.92, 0.0)
		bones.append([xf * -way, xf * way, minf(p.half_ext[(axis + 1) % 3], p.half_ext[(axis + 2) % 3]), kind])


## The skeleton as cubes for VoxelShape, `k` times his size.
func bone_cubes(k: float, tint: Color, dark: Color) -> Array:
	var out := []
	for b: Array in bones:
		var a: Vector3 = b[0] * k
		var c: Vector3 = b[1] * k
		var m := clampf(float(b[2]) * 0.42, 0.024, 0.045) * k
		if a.y > c.y:
			var s := a
			a = c
			c = s
		match b[3]:
			"skull":
				var mid := a.lerp(c, 0.5)
				out.append(VoxelShape.cube(mid + UP * 0.03 * k, 0.15 * k, tint, GLOW))
				out.append(VoxelShape.cube(mid - UP * 0.055 * k + Vector3.FORWARD * 0.03 * k, 0.10 * k, tint, GLOW))
				for s: float in [-1.0, 1.0]:
					out.append(VoxelShape.cube(mid + Vector3(s * 0.038, 0.03, -0.062) * k, 0.042 * k, dark, 0.0))
					out.append(VoxelShape.cube(mid + Vector3(s * 0.022, -0.085, -0.072) * k, 0.022 * k, dark, 0.0))
			"ribs":
				var n := 9
				for i in n:
					out.append(VoxelShape.cube(a.lerp(c, i / float(n - 1)) + Vector3.BACK * 0.05 * k, 0.045 * k, tint, GLOW))
				for i in 5:
					var y := a.lerp(c, 0.42 + 0.12 * i)
					var w := (0.115 + 0.02 * sin(i * 0.9)) * k
					for j in range(-5, 6):
						var t := j / 5.0 * 2.5
						out.append(VoxelShape.cube(y + Vector3(sin(t) * w, -0.02 * absf(t) * k * 0.6, -cos(t) * w * 0.72 - 0.01 * k), 0.026 * k, tint, GLOW))
				for s: float in [-1.0, 1.0]:
					for j in 5:
						out.append(VoxelShape.cube(c + Vector3(s * (0.03 + 0.035 * j), -0.02 - 0.005 * j, -0.03) * k, 0.032 * k, tint, GLOW))
						out.append(VoxelShape.cube(a + Vector3(s * (0.02 + 0.022 * j), 0.012 * j, 0.01) * k, 0.045 * k, tint, GLOW))
			_:
				var n := maxi(2, ceili(a.distance_to(c) / (m * 0.9)))
				for i in n + 1:
					var end := i == 0 or i == n
					out.append(VoxelShape.cube(a.lerp(c, float(i) / n), m * (1.5 if end else 1.0), tint, GLOW))
	return out
