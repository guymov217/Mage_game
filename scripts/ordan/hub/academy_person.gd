class_name AcademyPerson
extends MeshInstance3D
## One of the people of the academy (docs/tech/academy_people.md): a sculpted mesh (art/people/, tools/gen_academy_people.py)
## in colours of their own, posed by shaders/academy_person.gdshader. Scenery: no body, no colliders, no random numbers.
const FILE := "res://data/academy_people.json"
const SLOTS := ["skin", "lip", "hair", "beard", "brow", "iris", "white", "dark", "robe", "lining", "trim", "sash", "tunic", "boot",
	"felt", "band", "extra", "extra2", "leather", "metal", "glow", "wood", "blush"]

static var _data := {}
static var _paints := {}            # id and colours -> material

var id := ""
var shoulder := Vector3.ZERO
var elbow := Vector3.ZERO
var wrist := Vector3.ZERO
var eye := Vector3.ZERO             # between the eyes, in the person's own space (as all of these)
var tip := Vector3.ZERO             # the top of the hat
var hold := Vector3.ZERO            # between the hands
var shade: MeshInstance3D            # the coarse twin that throws the shadow
var _gaze := Vector2.ZERO


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _data


## Person `id_`, wearing `colors` (slot name -> hex) over their own.
static func make(id_: String, colors := {}, seed_ := 0) -> AcademyPerson:
	var p := AcademyPerson.new()
	p.id = id_
	p.mesh = load("res://art/people/%s.res" % id_)
	p.material_override = _paint(id_, colors, p.mesh)
	for k: String in ["shoulder", "elbow", "wrist", "eye", "tip", "hold"]:
		p.set(k, p.mesh.get_meta(k))
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.shade = MeshInstance3D.new()
	p.shade.mesh = p.mesh.get_meta("shade")
	p.shade.material_override = p.material_override
	p.shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	p.shade.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.shade.visibility_range_end = float(data().shade_m)
	p.add_child(p.shade)
	p._set_pose(&"who", fposmod(seed_ * 0.618034, 1.0))
	return p


static func _paint(id_: String, colors: Dictionary, m: Mesh) -> ShaderMaterial:
	var key := id_ + JSON.stringify(colors)
	if _paints.has(key):
		return _paints[key]
	var c: Dictionary = (data().base.colors as Dictionary).duplicate()
	c.merge(data().people[id_].get("colors", {}), true)
	c.merge(colors, true)
	var skin := Color(String(c.skin))
	var hair := Color(String(c.hair))
	var own := {"lip": skin * Color(0.86, 0.6, 0.6), "blush": skin * Color(0.99, 0.87, 0.84), "brow": hair.darkened(0.1).lerp(skin, 0.18), "beard": hair, "white": Color("d8d2c4"), "dark": Color("17110f"),
		"felt": Color(String(c.robe)).darkened(0.12), "band": Color(String(c.trim)).lerp(Color(String(c.robe)), 0.22)}
	var paint := PackedColorArray()
	for s: String in SLOTS:
		paint.append(Color(String(c[s])) if c.has(s) else own[s])
	paint[SLOTS.find("lining")] = Color(String(c.lining)).lerp(Color(String(c.robe)), 0.45)   # (a closed sleeve, not a dark hole)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/academy_person.gdshader")
	mat.set_shader_parameter(&"paint", paint)
	mat.set_shader_parameter(&"fill", float(data().fill))
	for k: String in ["shoulder", "elbow", "neck", "tall"]:
		mat.set_shader_parameter(StringName(k), m.get_meta(k))
	_paints[key] = mat
	return mat


func _set_pose(what: StringName, v: Variant) -> void:
	set_instance_shader_parameter(what, v)
	shade.set_instance_shader_parameter(what, v)


## The free arm turned at the shoulder, and the forearm at the elbow before it.
func reach(turn: Basis, bend := Basis.IDENTITY) -> void:
	_set_pose(&"arm_turn", _quat(turn))
	_set_pose(&"elbow_turn", _quat(bend))


## The free arm straight out along `way` (the person's own space), `k` of the way there.
func point(way: Vector3, k := 1.0) -> void:
	var upper := (elbow - shoulder).normalized()
	reach(Basis(Quaternion.IDENTITY.slerp(Quaternion(upper, way.normalized()), k)),
		Basis(Quaternion.IDENTITY.slerp(Quaternion((wrist - elbow).normalized(), upper), k * 0.92)))


## The head turned toward a point of the person's own space, no further than a neck goes; `k` eases it.
func look(at: Vector3, k := 1.0) -> void:
	var to := at - eye
	var want := Vector2(clampf(atan2(to.x, to.z), -0.95, 0.95), clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.4, 0.35))
	_gaze = _gaze.lerp(want, k)
	_set_pose(&"gaze", _gaze)


func ahead(k := 1.0) -> void:
	if _gaze.length_squared() > 1e-6:
		_gaze = _gaze.lerp(Vector2.ZERO, k)
		_set_pose(&"gaze", _gaze)


func walk(phase: float) -> void:
	_set_pose(&"step_phase", phase)


static func _quat(b: Basis) -> Vector4:
	var q := b.get_rotation_quaternion()
	return Vector4(q.x, q.y, q.z, q.w)
