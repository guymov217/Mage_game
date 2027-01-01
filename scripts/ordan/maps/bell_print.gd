extends RefCounted
## The print of a face in a market bell: who is thrown into it head first leaves his own there, eyes screwed shut and mouth
## open. Drawn only. It stands on the bronze, one smooth plate along its slope, on the side he came from, and when the bell comes apart it goes
## off as a plate of its own.
const Models := preload("res://scripts/ordan/maps/relic_models.gd")
const FACE := [
	"...rrrrr...",
	"..rdddddr..",
	".rdddddddr.",
	"rdkdddddkdr",
	"rddkdddkddr",
	"rdkdddddkdr",
	"rddddkddddr",
	"rdddkkkdddr",
	"rdddddddddr",
	".rddkkkddr.",
	".rddkkkddr.",
	"..rdddddr..",
	"...rrrrr..."]
const TINT := {"r": ["ffd08a", 0.3], "d": ["8a4a28", 0.0], "k": ["26100e", 0.0]}
const CELL := 0.042
const LOW := 1.12          # the middle of the plate is where his head was, between these: lower it would hang under the lip,
const HIGH := 1.5          # higher over the crown (a head higher than that leaves its print at the bell's shoulder)


## On the shell, in the shell's own frame (its foot at the floor). `from`: the side he came from, flat. `up`: how high.
static func wrap(parent: Node3D, from: Vector3, up: float) -> Node3D:
	var model := Node3D.new()
	model.name = "Face"
	for mesh: MultiMesh in _wrapped(from, up)._batches():
		var part := MultiMeshInstance3D.new()
		part.multimesh = mesh
		model.add_child(part)
	parent.add_child(model)
	return model


static func _wrapped(from: Vector3, up: float) -> Models:
	var kit := Models.new()
	kit._bell_shell()
	var strips := kit._blocks.duplicate()
	kit._blocks.clear()
	var want := clampf(up, LOW, HIGH)
	var aside := Vector3.UP.cross(from)
	# The plate leans as the bell does between its lower and its upper edge, and lies on the outermost step under it.
	# (Leaning, it comes out higher than the spot on the bell's axis it is measured from: that spot is moved down till it fits.)
	var mid := Vector3.UP * want
	var half := size().y * 0.5
	var lean := Vector3.UP
	var out := from
	var proud := 0.0
	for turn in 6:
		lean = (Vector3.UP * size().y + from * (_skin(strips, Vector3.UP * (want + half), from) - _skin(strips, Vector3.UP * (want - half), from))).normalized()
		out = aside.cross(lean)
		proud = 0.0
		for k in range(-6, 7):
			proud = maxf(proud, _skin(strips, mid + lean * (half * k / 6.0), out))
		mid = Vector3.UP * (want - out.y * (proud - 0.02))
	_cells(func(u: float, v: float, tint: Array):
		kit._box(mid + aside * u + lean * v + out * (proud - 0.02), Vector3(CELL, CELL, 0.09), tint[0], tint[1], 0.0, Basis(aside, lean, out)))
	return kit


## Flat, both sides the same, its middle in the middle.
static func plate() -> Array[MultiMesh]:
	var kit := Models.new()
	_cells(func(u: float, v: float, tint: Array): kit._box(Vector3(u, v, 0), Vector3(CELL, CELL, 0.06), tint[0], tint[1]))
	return kit._batches()


static func size() -> Vector3:
	return Vector3((FACE[0] as String).length() * CELL, FACE.size() * CELL, 0.06)


static func _cells(put: Callable) -> void:
	for row in FACE.size():
		var line: String = FACE[row]
		for col in line.length():
			if TINT.has(line[col]):
				put.call((col - (line.length() - 1) * 0.5) * CELL, ((FACE.size() - 1) * 0.5 - row) * CELL, TINT[line[col]])


## How far out the bronze goes at `at`, along `out`.
static func _skin(strips: Array, at: Vector3, out: Vector3) -> float:
	var far := 0.0
	for row: Array in strips:
		var back := (row[0] as Transform3D).affine_inverse()
		var a := back * at
		var d := back.basis * out
		var enter := -INF
		var leave := INF
		for k in 3:
			if absf(d[k]) < 1e-6:
				if absf(a[k]) > 0.5:
					leave = -INF
				continue
			var one := (-0.5 - a[k]) / d[k]
			var two := (0.5 - a[k]) / d[k]
			enter = maxf(enter, minf(one, two))
			leave = minf(leave, maxf(one, two))
		if leave > enter:
			far = maxf(far, leave)
	return far
