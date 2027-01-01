extends MultiMeshInstance3D
## The edge of the ground a special thing is about to strike, in chalk on the floor (map_thing.gd danger). Everybody sees the
## same one: it is laid out from the thing's own row and clock.
const STEP := 0.34
const TINT := Color("ffe2a8")
static var _mesh: BoxMesh
var _laid := 0


func _init() -> void:
	if _mesh == null:
		_mesh = BoxMesh.new()
		_mesh.size = Vector3(0.24, 0.025, 0.07)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = TINT
		_mesh.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true


func lay(areas: Array) -> void:
	var key := hash(areas)
	if key == _laid:
		return
	_laid = key
	var bars := []
	for a: Dictionary in areas:
		if a.has("from"):
			_strip(bars, a.from, a.to, a.r)
		else:
			_arc(bars, a.at, a.r, 0.0, TAU)
			if float(a.get("inner", 0.0)) > 0.0:
				_arc(bars, a.at, a.inner, 0.0, TAU)
	multimesh.instance_count = bars.size()
	for i in bars.size():
		multimesh.set_instance_transform(i, bars[i])


static func _bar(at: Vector3, along: Vector3) -> Transform3D:
	return Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(at.x, 0.03, at.z))


static func _arc(bars: Array, at: Vector3, r: float, from: float, span: float) -> void:
	var n := maxi(3, roundi(r * span / STEP))
	for i in n:
		var a := from + span * (i + 0.5) / n
		bars.append(_bar(at + Vector3(sin(a), 0, cos(a)) * r, Vector3(cos(a), 0, -sin(a))))


static func _strip(bars: Array, from: Vector3, to: Vector3, r: float) -> void:
	var w := (to - from).slide(Vector3.UP)
	var along := w.normalized() if w.length() > 0.01 else Vector3.BACK
	var side := along.cross(Vector3.UP)
	var n := maxi(1, roundi(w.length() / STEP))
	for i in n:
		var p := from + w * ((i + 0.5) / n)
		bars.append(_bar(p + side * r, along))
		bars.append(_bar(p - side * r, along))
	var yaw := atan2(along.x, along.z)
	_arc(bars, to, r, yaw - PI * 0.5, PI)
	_arc(bars, from, r, yaw + PI * 0.5, PI)
