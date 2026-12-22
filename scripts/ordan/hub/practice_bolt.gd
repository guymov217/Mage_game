class_name PracticeBolt
extends Node3D
## The practice yard's stand-in spell (docs/style/hud_hub.md B5: casting is free in the yard; things break and the
## academy repairs them). Until the spell runtime lands from phase 2 / P3 (then the yard casts the real spells and this
## file goes), a stroke drawn in the yard is read by the Recognizer and, when it reads as a glyph, this bolt flies from
## the wand's tip to the locked point in the glyph's school colour: a bright core, a short tapering trail, a light;
## at the end a flash ring and a strike on whatever Breakable it meets (hub.practice_bolt_J). A stroke that reads as
## nothing fizzles at the wand (grey puff). Deterministic: moved by the physics clock, a ray each step.

signal prop_struck(prop: Breakable, at: Vector3, ink: Color)

var from := Vector3.ZERO
var dir := Vector3.FORWARD
var color := Color(0.9, 0.8, 0.6)
var travelled := 0.0
var exclude: Array[RID] = []
var visuals := true
var hit_point: Variant = null
var hit_collider: Object = null
var on_ward := Callable()        # Callable(at: Vector3): it struck the academy ward
var _core: MeshInstance3D
var _trail: Array = []           # MeshInstance3D, the trail's beads (back to front)
var _light: OmniLight3D
var _done := false


static func fire(parent: Node3D, tip: Vector3, target: Vector3, color_: Color, exclude_: Array[RID], visuals_: bool) -> PracticeBolt:
	var b := PracticeBolt.new()
	b.name = "PracticeBolt"
	b.from = tip
	b.dir = (target - tip).normalized() if target.distance_to(tip) > 0.05 else Vector3.FORWARD
	b.color = color_
	b.exclude = exclude_
	b.visuals = visuals_
	parent.add_child(b)
	b.global_position = tip
	b.top_level = true
	if visuals_:
		b._make()
	return b


func _make() -> void:
	_core = _bead(0.11, color.lightened(0.55), 4.0)
	for i in 7:
		var k := 1.0 - float(i + 1) / 8.0
		var c := color
		c.a = 0.55 * k
		_trail.append(_bead(0.09 * k + 0.02, c, 2.0 * k))
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.light_energy = 2.5
	_light.omni_range = 4.5
	add_child(_light)


func _bead(r: float, c: Color, e: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = Color(c.r, c.g, c.b)
	m.emission_energy_multiplier = e
	sm.material = m
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	return mi


func _physics_process(dt: float) -> void:
	if _done:
		return
	var step := Tuning.f("hub.practice_bolt_speed_mps") * dt
	var p0 := global_position
	var p1 := p0 + dir * step
	var q := PhysicsRayQueryParameters3D.create(p0, p1, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_impact(hit.position, hit.normal, hit.collider)
		return
	global_position = p1
	travelled += step
	if travelled > Tuning.f("hub.practice_bolt_range_m"):
		_impact(p1, -dir, null)


func _process(_dt: float) -> void:
	if _core == null or _done:
		return
	var p := get_global_transform_interpolated().origin if is_inside_tree() else global_position
	_core.global_position = p
	for i in _trail.size():
		var back := minf(travelled, 0.16 * float(i + 1))
		(_trail[i] as Node3D).global_position = p - dir * back


func _impact(at: Vector3, normal: Vector3, collider: Object) -> void:
	_done = true
	hit_point = at
	hit_collider = collider
	if collider is Breakable and is_instance_valid(collider):
		var prop := collider as Breakable
		if prop.struck(at, Tuning.f("hub.practice_bolt_J"), dir):
			prop_struck.emit(prop, at, color)
	elif collider != null and on_ward.is_valid() and (collider as Node).name == "WardPlane":
		on_ward.call(at)
	if not visuals:
		queue_free()
		return
	for t in _trail:
		(t as Node).queue_free()
	_trail.clear()
	if Fx.current != null:
		Fx.current.burst("sparks", at, 14, normal, 0.8, color.lightened(0.3))
	# The flash: a ring that opens and fades, the core that swells and goes, the light that drops.
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.18
	tm.outer_radius = 0.24
	tm.rings = 24
	tm.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = color.lightened(0.4)
	tm.material = m
	ring.mesh = tm
	ring.top_level = true
	add_child(ring)
	ring.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal.normalized())), at + normal * 0.05)
	_core.global_position = at
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE * 5.0, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.tween_property(_core, "scale", Vector3.ONE * 2.6, 0.12)
	tw.tween_property(_core, "transparency", 1.0, 0.25).set_delay(0.08)
	tw.tween_property(_light, "light_energy", 0.0, 0.3)
	_light.global_position = at + normal * 0.3
	_light.light_energy = 5.0
	tw.chain().tween_callback(queue_free)


## A stroke that read as nothing: a small grey puff at the wand, no bolt.
static func fizzle(at: Vector3) -> void:
	if Fx.current != null:
		Fx.current.burst("dust", at, 6, Vector3.UP, 0.4, Color(0.55, 0.55, 0.55, 0.4))
