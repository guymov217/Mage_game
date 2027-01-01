extends MultiMeshInstance3D
## A thing's body in voxels: cells [middle, size, colour], out of which a blow takes the ones at the point it landed. What is
## under them has to be there (never hollow): fill it at least one crater deep. `mend` puts them all back (it stands again).
static var _box: BoxMesh
static var _mat: StandardMaterial3D

var cells: Array = []
var gone := {}      # index -> true


func set_cells(list: Array) -> void:
	if _box == null:
		_box = BoxMesh.new()
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.85
	cells = list
	gone.clear()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _box
	mm.instance_count = list.size()
	multimesh = mm
	if material_override == null:
		material_override = _mat
	for i in list.size():
		mm.set_instance_color(i, list[i][2])
	mend()


func mend() -> void:
	gone.clear()
	for i in cells.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(cells[i][1]), cells[i][0]))


## Every cell within `r` of `at` (the world's) goes; at least the one nearest to it. Returns how many.
func carve(at: Vector3, r: float) -> int:
	var spot := global_transform.affine_inverse() * at
	var best := -1
	var least := INF
	var n := 0
	for i in cells.size():
		if gone.has(i):
			continue
		var far := spot.distance_to(cells[i][0])
		if far < least:
			least = far
			best = i
		if far <= r:
			_off(i)
			n += 1
	if n == 0 and best >= 0:
		_off(best)
		n = 1
	return n


func _off(i: int) -> void:
	gone[i] = true
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), cells[i][0]))
