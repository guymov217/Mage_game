extends MultiMeshInstance3D
## Cubes one can see through: water that has stopped like glass, blue ice with something standing in it. A picture only.
## A cell: [where, size (float or Vector3), colour, depth of colour 0..1, light in its edges, how it turns (Basis, optional)].
const DEPTH := preload("res://art/shaders/vfx/fx_shape_voxel_depth.gdshader")
const CLEAR := preload("res://scripts/duel/pairs/clear_matter.gdshader")
static var _mat: ShaderMaterial = null
static var _box: BoxMesh = null
var bend := 1.0


static func at(holder: Node) -> Node:
	if DisplayServer.get_name() == "headless":
		return null
	var c := new()
	c.top_level = true
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder.add_child(c)
	return c


func _init() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = DEPTH
		var skin := ShaderMaterial.new()
		skin.shader = CLEAR
		skin.render_priority = 1
		_mat.next_pass = skin
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _box
	multimesh = mm
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_cells(cells: Array) -> void:
	multimesh.instance_count = cells.size()
	for i in cells.size():
		var c: Array = cells[i]
		var size: Vector3 = c[1] if c[1] is Vector3 else Vector3.ONE * float(c[1])
		var turn: Basis = c[5] if c.size() > 5 else Basis.IDENTITY
		multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(size), c[0]))
		multimesh.set_instance_color(i, c[2])
		multimesh.set_instance_custom_data(i, Color(float(c[3]), float(c[4]), bend, 0.0))


## A round drop: a ball stepped out of small cells.
static func drop(out: Array, p: Vector3, r: float, tint: Color, depth: float, light: float) -> void:
	out.append([p, r * 1.36, tint, depth, light])
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		out.append([p + d * r * 0.72, r * 0.86, tint, depth, light])
