class_name AcademyPerson
extends MeshInstance3D
## One of the people of the academy (docs/tech/academy_people.md): a sculpted mesh (art/people/, tools/gen_academy_people.py)
## in colours of their own, posed by shaders/academy_person.gdshader. Only solid() adds a capsule for walking in the academy.
const Motion := preload("res://scripts/ordan/hub/people_motion.gd")
const FILE := "res://data/academy_people.json"
const SLOTS := ["skin", "lip", "hair", "beard", "brow", "iris", "white", "dark", "robe", "lining", "trim", "sash", "tunic", "boot",
	"felt", "band", "extra", "extra2", "leather", "metal", "glow", "wood", "blush"]

static var _data := {}
static var _paints := {}            # id and colours -> material

var id := ""
var shoulder := Vector3.ZERO
var elbow := Vector3.ZERO
var wrist := Vector3.ZERO
var shoulder2 := Vector3.ZERO       # the other arm
var elbow2 := Vector3.ZERO
var wrist2 := Vector3.ZERO
var two_arms := true                # false: the other hand leans on a staff
var tall := 1.0
var _shape: CollisionShape3D
var _present := true
var motion: Motion                  # how he moves (people_motion.gd)
var glance := Vector2.ZERO          # what a habit adds to the gaze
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
	for k: String in ["shoulder", "elbow", "wrist", "shoulder2", "elbow2", "wrist2", "eye", "tip", "hold", "tall"]:
		p.set(k, p.mesh.get_meta(k))
	p.two_arms = int(p.mesh.get_meta("arms")) == 2
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.shade = MeshInstance3D.new()
	p.shade.mesh = p.mesh.get_meta("shade")
	p.shade.material_override = p.material_override
	p.shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	p.shade.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.shade.visibility_range_end = float(data().shade_m)
	p.add_child(p.shade)
	var own := fposmod(seed_ * 0.618034, 1.0)
	p._set_pose(&"who", own)
	p.add_to_group(&"academy_people")
	p.motion = Motion.new(p, own)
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
	for k: String in ["shoulder", "elbow", "shoulder2", "elbow2", "neck", "tall"]:
		mat.set_shader_parameter(StringName(k), m.get_meta(k))
	_paints[key] = mat
	return mat


func _set_pose(what: StringName, v: Variant) -> void:
	set_instance_shader_parameter(what, v)
	shade.set_instance_shader_parameter(what, v)


## Nobody walks through them (Guy, 25 December). On the layer a wizard's body meets but no spell and no camera asks about, from the
## hips up: a wizard is stopped by the chest, as at a wall, and never trips over a hem.
func solid() -> void:
	if _shape != null:
		return
	var body := AnimatableBody3D.new()
	body.name = "Solid"
	body.sync_to_physics = false
	body.collision_layer = VoxelPart.LAYER_WEAPON
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.25 * tall
	shape.height = 1.05 * tall
	cs.shape = shape
	cs.disabled = not _present
	cs.position = Vector3(0.0, 1.2 * tall, 0.0)
	body.add_child(cs)
	add_child(body)
	_shape = cs


## Someone who is not there today stops nobody.
func here(yes: bool) -> void:
	# More than one state change may arrive before deferred physics
	# updates run. Compare the request, not the previous physics tick.
	if _present != yes:
		_present = yes
		if _shape != null:
			_shape.set_deferred("disabled", not yes)


## What of him `cam` sees above the hip (Rect2() when he is not there or behind the camera).
func screen_box(cam: Camera3D) -> Rect2:
	if not _present or not is_visible_in_tree():
		return Rect2()
	var out := Rect2()
	var wide := cam.global_basis.x * 0.3 * tall
	for p: Vector3 in [global_position + Vector3.UP * (tip.y + 0.05), global_position + Vector3.UP * 0.9 * tall]:
		for side: Vector3 in [-wide, wide]:
			if cam.is_position_behind(p + side):
				return Rect2()
			var q := cam.unproject_position(p + side)
			out = out.expand(q) if out != Rect2() else Rect2(q, Vector2.ZERO)
	return out


func _process(dt: float) -> void:
	if is_visible_in_tree():
		motion.tick(dt)


## How arm `i` is held in the sculpture: which way its upper part and its forearm go. 0 is the free one.
func rest(i: int) -> Array:
	return [(elbow - shoulder).normalized(), (wrist - elbow).normalized()] if i == 0 else [(elbow2 - shoulder2).normalized(), (wrist2 - elbow2).normalized()]


func pose_arm(i: int, upper: Quaternion, fore: Quaternion) -> void:
	if i == 1 and not two_arms:
		return
	_set_pose(&"arm_turn" if i == 0 else &"arm2_turn", Vector4(upper.x, upper.y, upper.z, upper.w))
	_set_pose(&"elbow_turn" if i == 0 else &"elbow2_turn", Vector4(fore.x, fore.y, fore.z, fore.w))


func pose_body(gait: Vector4, spine: Vector4) -> void:
	_set_pose(&"gait", gait)
	_set_pose(&"spine", spine)
	_set_pose(&"gaze", _gaze + glance)


## Ask the free arm to turn at the shoulder, and its forearm at the elbow before it. No turn: it is his own again.
func reach(turn: Basis, bend := Basis.IDENTITY) -> void:
	if turn.is_equal_approx(Basis.IDENTITY) and bend.is_equal_approx(Basis.IDENTITY):
		motion.asked = [Vector3.ZERO, Vector3.ZERO]
		return
	var own := rest(0)
	motion.asked = [turn * (own[0] as Vector3), turn * (bend * (own[1] as Vector3))]


## Ask the free arm to point along `way` (the person's own space).
func point(way: Vector3) -> void:
	motion.asked = [way.normalized(), way.normalized()]


## The head turned toward a point of the person's own space, no further than a neck goes; `k` eases it.
func look(at: Vector3, k := 1.0) -> void:
	var to := at - eye
	var want := Vector2(clampf(atan2(to.x, to.z), -0.95, 0.95), clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.4, 0.35))
	_gaze = _gaze.lerp(want, k)


func ahead(k := 1.0) -> void:
	_gaze = _gaze.lerp(Vector2.ZERO, k)
