class_name MasonryDraw
extends Node3D
## How intact masonry is drawn (docs/tech/destruction.md section 11.5): a generated asset's blocks repeat (the test
## room's 1379 blocks are 122 models), so each model is ONE MultiMeshInstance3D holding every intact block of it: 122 draw
## calls for the whole room instead of 1379. On a block's first change (chipped, creaking, falling, gone) its instance is
## hidden (a zero-size transform) and the block draws itself (its own whole mesh, then its pieces). Headless: nothing.

static var _whole := {}        # model -> [mesh, materials]
static var _convex := {}       # model -> Shape3D

var _of := {}                  # node id -> [MultiMesh, instance index]
var _xf := {}                  # node id -> its transform (world)
var _out := {}                 # node id -> true once unbatched
var _pending := {}             # model -> Array of [node id, xf]
var batches := 0
## (Sliced map assets, tools/slice_map_art.py) Every block is its own model, so intact blocks are drawn by DRAW CELLS: one
## mesh per few square metres of wall or floor, the sliced art itself. On the first change of a block of a cell the cell
## is hidden and each of its intact blocks draws itself (its whole mesh), so nothing is ever drawn twice or missing.
var _cell_of := {}             # node id -> cell index
var _cells: Array = []         # [MeshInstance3D, Array of node ids, expanded]
var block_of: Callable         # node id -> its Breakable (or null): set by Structure
var cells_open := 0


## A model's whole mesh and its materials (VoxelArt's shader per surface), read once.
static func _whole_of(model: String) -> Array:
	if _whole.has(model):
		return _whole[model]
	var n := VoxelArt.make(model)
	var out := [null, []]
	if n != null:
		var mis := n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D:
			mis.insert(0, n)
		if not mis.is_empty():
			var mi := mis[0] as MeshInstance3D
			var mats := []
			for s in mi.mesh.get_surface_count():
				mats.append(mi.get_surface_override_material(s))
			out = [mi.mesh, mats]
		n.free()
	_whole[model] = out
	return out


## A new MeshInstance3D of the model (its mesh shared), or null.
static func whole_mesh(model: String) -> MeshInstance3D:
	var w := _whole_of(model)
	if w[0] == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Whole"
	mi.mesh = w[0]
	for s in (w[1] as Array).size():
		if (w[1] as Array)[s] != null:
			mi.set_surface_override_material(s, (w[1] as Array)[s])
	mi.lod_bias = 128.0
	return mi


## The model's convex collision shape (made once, shared by every block of it).
static func convex(model: String) -> Shape3D:
	if _convex.has(model):
		return _convex[model]
	var sh: Shape3D = null
	if Breakable.hulls.has(model) and ((Breakable.hulls[model] as Dictionary).get("whole", []) as Array).size() >= 12:
		sh = Breakable.shape_of_points(Breakable.hulls[model].whole)
		_convex[model] = sh
		return sh
	var w := _whole_of(model)
	if w[0] != null:
		sh = (w[0] as Mesh).create_convex_shape(true, true)
	if sh == null:
		var b := BoxShape3D.new()
		b.size = (w[0] as Mesh).get_aabb().size if w[0] != null else Vector3.ONE * 0.5
		sh = b
	_convex[model] = sh
	return sh


func add(n: int, model: String, xf: Transform3D) -> void:
	if not _pending.has(model):
		_pending[model] = []
	(_pending[model] as Array).append([n, xf])


## The batches made (after every add).
func build() -> void:
	var models := _pending.keys()
	models.sort()
	for model in models:
		var w := _whole_of(model)
		if w[0] == null:
			continue
		# (The model's own mesh, its surfaces given VoxelArt's materials: every copy of it draws with them anyway.)
		var mesh: ArrayMesh = w[0]
		for s in (w[1] as Array).size():
			if (w[1] as Array)[s] != null:
				mesh.surface_set_material(s, (w[1] as Array)[s])
		var list: Array = _pending[model]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		var mmi := MultiMeshInstance3D.new()
		mmi.name = String(model)
		mmi.multimesh = mm
		# (The earth banks behind the walls throw no shadow that is seen: one pass fewer of their faces.)
		if String(model).contains("_earth_"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		var aabb := AABB()
		for i in list.size():
			var e: Array = list[i]
			mm.set_instance_transform(i, e[1])
			_of[e[0]] = [mm, i, mmi]
			_xf[e[0]] = e[1]
			var wb: AABB = (e[1] as Transform3D) * mesh.get_aabb()
			aabb = wb if i == 0 else aabb.merge(wb)
		mmi.custom_aabb = AABB(aabb.position - global_position, aabb.size)
		batches += 1
	_pending.clear()


## A draw cell of a sliced asset: `model` (e.g. "ac_court_e03:cell0007", in the map's frame, moved by `xf`) draws the
## intact blocks `ids` (node ids).
func add_cell(model: String, ids: Array, xf: Transform3D) -> void:
	var n := VoxelArt.make(model)
	if n == null:
		return
	var mis := n.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		n.free()
		return
	var mi := mis[0] as MeshInstance3D
	mi.get_parent().remove_child(mi)
	n.free()
	mi.name = "Cell%d" % _cells.size()
	add_child(mi)
	mi.transform = xf
	for id in ids:
		_cell_of[int(id)] = _cells.size()
	_cells.append([mi, ids, false])
	batches += 1


## Each floor cell in the courtyard holds only flagstones. Retain that layer on its individual blocks too.
func add_layer_to_cells(ids: Array, layer: int) -> void:
	for id in ids:
		if _cell_of.has(id):
			(_cells[int(_cell_of[id])][0] as MeshInstance3D).layers |= layer


## The cell of node `n` (if it has one) gives way to its blocks, each drawn by itself; `n` itself gets no mesh.
func _open_cell(n: int) -> void:
	if not _cell_of.has(n):
		return
	var c: Array = _cells[int(_cell_of[n])]
	if bool(c[2]):
		return
	c[2] = true
	cells_open += 1
	(c[0] as MeshInstance3D).visible = false
	for id in c[1]:
		var m := int(id)
		if m == n or _out.has(m):
			continue
		_out[m] = true
		var b: Breakable = block_of.call(m) if block_of.is_valid() else null
		if b != null and is_instance_valid(b) and not b._assembled and not is_instance_valid(b.visual):
			var mi := whole_mesh(b.model)
			if mi != null:
				mi.layers = (c[0] as MeshInstance3D).layers
				b.add_child(mi)
				b.visual = mi


## Node `n`'s instance hidden; its Breakable draws itself from now (its whole mesh, unless already in pieces).
func unbatch(n: int, b: Breakable) -> void:
	if _out.has(n):
		return
	_out[n] = true
	_open_cell(n)
	var lay := layers_of(n)
	hide_block(n)
	if b != null and is_instance_valid(b) and not b._assembled and not is_instance_valid(b.visual):
		var mi := whole_mesh(b.model)
		if mi != null:
			mi.layers = lay
			b.add_child(mi)
			b.visual = mi


## The render layers node `n` is drawn on where it stands.
func layers_of(n: int) -> int:
	if _cell_of.has(n):
		return (_cells[int(_cell_of[n])][0] as MeshInstance3D).layers
	return (_of[n][2] as MultiMeshInstance3D).layers if _of.has(n) else 1


func hide_block(n: int) -> void:
	_open_cell(n)
	if not _of.has(n):
		return
	var e: Array = _of[n]
	(e[0] as MultiMesh).set_instance_transform(int(e[1]), Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -50, 0)))
	_of.erase(n)
