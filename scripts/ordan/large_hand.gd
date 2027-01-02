extends RefCounted
## His hand made large (GrowingWizard.hand), drawn by a model of its own: at five times its size the hand he has is five sausages. Cells as fine as
## his body's are at that size (tools/gen_large_hand.py -> data/large_hand.json), his own skin's colour, a palm, the ball of the thumb, knuckles,
## nails and lines, and fingers on joints: it rests, opens, closes to a fist, grabs, flicks (growing.poses). Made for the left hand about its wrist
## (fingers -y, palm -x, thumb +z); the right one is its mirror.
##   curl(pose)              how far each joint is bent in it
##   chain(curl)             where each piece stands, for the left hand about its wrist
##   box(curl, side, size)   all of it in the forearm's frame (GrowingWizard's shape for it)
##   make(skin, side) / put(hand, curl)   the drawn one, and its fingers bent

const FILE := "res://data/large_hand.json"
const LAYER := 1 << 5      # its own visual layer: a wand's glow is made for a man's hand, and over one this near it the whole palm was green
const NAMES := ["rest", "slap", "fist", "grab", "flick_load", "flick_out"]
## A cell's sides, as the generator names them: +x -x +y -y +z -z.
const SIDES := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]

static var _data := {}
static var _meshes := {}
static var _making := {}


static func pieces() -> Array:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data.pieces


## Degrees: the thumb's two joints, across the palm, out from it; then knuckle and middle joint of each finger from the first; then how far they spread.
static func curl(pose: String) -> PackedFloat32Array:
	return PackedFloat32Array(Tuning.value("growing.poses")[pose])


static func chain(c: PackedFloat32Array) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var all := pieces()
	for i in all.size():
		var p: Dictionary = all[i]
		if i == 0:
			out.append(Transform3D.IDENTITY)
			continue
		var at := Vector3(p.at[0], p.at[1], p.at[2])
		var turn := Basis()
		if i <= 2:      # (the thumb)
			if i == 1:
				var b: Array = p.basis
				turn = Basis(Vector3.UP, -deg_to_rad(c[2])) * Basis(Vector3.RIGHT, -deg_to_rad(c[3])) * Basis(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), Vector3(b[6], b[7], b[8]))
			turn = turn * Basis(Vector3.BACK, -deg_to_rad(c[i - 1]))
		else:
			var finger := (i - 3) / 3
			var joint := (i - 3) % 3
			var bend := c[4 + finger * 2] if joint == 0 else (c[5 + finger * 2] * (1.0 if joint == 1 else 0.7))
			turn = Basis(Vector3.RIGHT, -deg_to_rad(float(p.spread) * c[12])) * Basis(Vector3.BACK, -deg_to_rad(bend))
		out.append(out[int(p.on)] * Transform3D(turn, at))
	return out


## `curl` eased toward what the fingers are to do; true while it changes. (A flicked finger is there at once, a hand that closes is not.)
static func bend(curl: PackedFloat32Array, what: String, dt: float) -> bool:
	var want := PackedFloat32Array(Tuning.value("growing.poses")[what])
	var q := 1.0 - exp(-dt * float(Tuning.value("growing.hand")["snap" if what == "flick_out" else "bend"]))
	var moved := false
	for i in curl.size():
		if absf(want[i] - curl[i]) > 0.05:
			curl[i] = lerpf(curl[i], want[i], q)
			moved = true
	return moved


static func box(c: PackedFloat32Array, side: String, size: float) -> AABB:
	var all := pieces()
	var at := chain(c)
	var out := AABB(Vector3.ZERO, Vector3.ZERO)
	for i in all.size():
		var r := Vector3.ONE * float(all[i].r)
		out = out.merge(AABB(at[i].origin - r, r * 2.0)).merge(AABB(at[i] * Vector3(0.0, -float(all[i].length) + r.x, 0.0) - r, r * 2.0))
	if side == "R":
		out.position.x = -out.end.x
	return AABB(out.position * size, out.size * size)


static func make(skin: Color, side: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Large"
	var flip := Node3D.new()
	flip.name = "Flip"
	flip.scale = Vector3(-1.0 if side == "R" else 1.0, 1.0, 1.0)
	root.add_child(flip)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = Tuning.f("wizard.hand_roughness")
	for m: Mesh in meshes(skin):
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.layers = LAYER
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		flip.add_child(mi)
	put(root, curl("rest"))
	return root


static func put(hand: Node3D, c: PackedFloat32Array) -> void:
	var flip := hand.get_child(0)
	var at := chain(c)
	for i in at.size():
		(flip.get_child(i) as Node3D).transform = at[i]


## Its pieces in this skin are made (kept: one set for each skin met), off the game's own thread: a thirtieth of a second's work. True once they are there.
static func ready(skin: Color) -> bool:
	var key := skin.to_rgba32()
	if _meshes.has(key):
		return true
	_begin(skin)
	return WorkerThreadPool.is_task_completed(_making[key][0])


static func _begin(skin: Color) -> void:
	var key := skin.to_rgba32()
	if _making.has(key):
		return
	var all := pieces()
	var got := []
	got.resize(all.size())
	_making[key] = [WorkerThreadPool.add_task(func() -> void:
		for i in all.size():
			got[i] = _surface(all[i], skin)), got]


static func meshes(skin: Color) -> Array:
	var key := skin.to_rgba32()
	if not _meshes.has(key):
		_begin(skin)
		WorkerThreadPool.wait_for_task_completion(_making[key][0])
		var out := []
		for a: Array in _making[key][1]:
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.append(m)
		_meshes[key] = out
		_making.erase(key)
	return _meshes[key]


static func _surface(p: Dictionary, skin: Color) -> Array:
	var cell := float(_data.cell)
	var lo := Vector3(p.lo[0], p.lo[1], p.lo[2])
	var b := Marshalls.base64_to_raw(p.cells)
	var corners := []
	for n: Vector3 in SIDES:
		var u := Vector3(absf(n.y) + absf(n.z), absf(n.x), 0.0) * 0.5
		var v := n.cross(u)
		corners.append([(n * 0.5 - u - v) * cell, (n * 0.5 - u + v) * cell, (n * 0.5 + u + v) * cell, (n * 0.5 + u - v) * cell])
	var at := PackedVector3Array()
	var face := PackedVector3Array()
	var tone := PackedColorArray()
	var idx := PackedInt32Array()
	for i in int(p.n):
		var o := i * 11
		var mid := lo + Vector3(b[o] + 0.5, b[o + 1] + 0.5, b[o + 2] + 0.5) * cell
		var n := Vector3(b.decode_s8(o + 3), b.decode_s8(o + 4), b.decode_s8(o + 5)).normalized()
		var c := Color(b[o + 6], b[o + 7], b[o + 8]) / 127.5
		if b[o + 10] == 0:
			c = Color(minf(1.0, c.r * skin.r), minf(1.0, c.g * skin.g), minf(1.0, c.b * skin.b))
		c.a = 1.0
		for s in 6:
			if b[o + 9] & (1 << s):
				var k := at.size()
				for q: Vector3 in corners[s]:
					at.append(mid + q)
					face.append(n)
					tone.append(c)
				idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_NORMAL] = face
	a[Mesh.ARRAY_COLOR] = tone
	a[Mesh.ARRAY_INDEX] = idx
	return a
