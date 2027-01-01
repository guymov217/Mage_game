extends "res://scripts/duel/mirage_art.gd"
## A body that stands in two places at once: his own parts are drawn on one side of the far mouth, their image `shift` away
## on the other side of the near one, so the two pictures always add up to one man, cut exactly at the opening.
## The cut is the body shader's own "not drawn in here" ball (limb_b0/limb_b1), so large that its face is flat across the
## hole. What has no such shader (hands, eyes, wand, orb) is on one side or the other by its middle. Drawing only.
const R := 200.0
var shift := Vector3.ZERO     # the image stands at body - shift
var near_y := 0.0             # the near mouth's plane: the image shows above it
var far_y := 0.0              # the far mouth's plane: the body shows below it
var middle := Vector3.ZERO
var loose: Array = []         # his hat, a scrap: Node3D, drawn in both places like him
var _told := {}               # instance id -> [node, by its shader?]: what is cut now
static var _knows := {}       # shader -> bool


func start(who: Fighter, at: Vector3, by: Vector3) -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D(Basis.IDENTITY, at)
	_caster = who
	shift = by
	middle = at
	near_y = at.y
	far_y = at.y + by.y
	# (Last of all that is posed this frame, and still before the frame is handed over: told just before the drawing, the
	# numbers of his elbows and knees came a frame after his place, and in a fast fall his sleeves were drawn out into strings.)
	process_priority = 2000
	set_process(DisplayServer.get_name() != "headless")


func _process(_dt: float) -> void:
	_pose()


func _exit_tree() -> void:
	super()
	whole()


static func bows(g: GeometryInstance3D) -> bool:
	var m := g.material_override as ShaderMaterial
	if m == null and g is MeshInstance3D and (g as MeshInstance3D).mesh != null and (g as MeshInstance3D).mesh.get_surface_count() > 0:
		m = (g as MeshInstance3D).get_active_material(0) as ShaderMaterial
	elif m == null and g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and (g as MultiMeshInstance3D).multimesh.mesh != null:
		m = (g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
	if m == null or m.shader == null:
		return false
	if not _knows.has(m.shader):
		_knows[m.shader] = m.shader.code.contains("limb_b0")
	return _knows[m.shader]


func _sources() -> Array:
	var out := []
	if is_instance_valid(_caster) and _caster.is_inside_tree():
		for part: VoxelPart in _caster.parts:
			if is_instance_valid(part):
				for child in part.get_children():
					if child is GeometryInstance3D:
						out.append(child)
		var w := _caster.get_parent() as Wizard
		if w != null and is_instance_valid(w._wand_draw) and w.held_wand() != null:
			for piece in w._wand_draw.get_children():
				if piece is MeshInstance3D:
					out.append(piece)
			if is_instance_valid(w._tip_orb):
				out.append(w._tip_orb)
	for n: Variant in loose:
		if is_instance_valid(n) and (n as Node).is_inside_tree():
			if n is GeometryInstance3D:
				out.append(n)
			out.append_array((n as Node).find_children("*", "GeometryInstance3D", true, false))
	return out


func _pose() -> void:
	if is_queued_for_deletion() or not is_inside_tree():
		return
	_stamp += 1
	var centre := global_position + shift
	var fresh := {}
	for g: GeometryInstance3D in _sources():
		if g.is_queued_for_deletion() or (g.layers & 1) == 0:
			continue
		var soft := bows(g)
		_copy(g, centre)
		fresh[g.get_instance_id()] = [g, soft]
		if soft:
			_ball(g, Vector3(middle.x + shift.x, far_y + R, middle.z + shift.z))
		elif g.is_visible_in_tree():
			RenderingServer.instance_set_visible(g.get_instance(), _middle(g).y <= far_y)
		var row: Dictionary = _pieces.get(g.get_instance_id(), {})
		if not row.is_empty() and row.seen == _stamp:
			if soft:
				_ball(row.image, Vector3(middle.x, near_y - R, middle.z))
			else:
				row.image.visible = _middle(g).y - shift.y >= near_y
	for id: int in _told:
		if not fresh.has(id):
			_free(_told[id])
	_told = fresh
	_glow(_caster.get_parent() as Wizard if is_instance_valid(_caster) else null, centre)
	if _light != null and _light.global_position.y < near_y:
		_light.hide()
	for row: Dictionary in _pieces.values():
		if row.seen != _stamp:
			row.image.visible = false


func _middle(g: GeometryInstance3D) -> Vector3:
	return g.global_transform * g.get_aabb().get_center()


func _ball(g: GeometryInstance3D, c: Vector3) -> void:
	var b := Vector4(c.x, c.y, c.z, R)
	g.set_instance_shader_parameter(&"limb_b0", b)
	g.set_instance_shader_parameter(&"limb_b1", b)


static func _free(row: Array) -> void:
	if not is_instance_valid(row[0]):
		return
	var g: GeometryInstance3D = row[0]
	if row[1]:
		g.set_instance_shader_parameter(&"limb_b0", Vector4.ZERO)
		g.set_instance_shader_parameter(&"limb_b1", Vector4.ZERO)
	else:
		RenderingServer.instance_set_visible(g.get_instance(), g.is_visible_in_tree())


## Nothing of him is hidden any more.
func whole() -> void:
	for row: Array in _told.values():
		_free(row)
	_told.clear()


func cut_count() -> int:
	return _told.size()
