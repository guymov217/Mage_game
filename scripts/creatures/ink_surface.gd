extends RefCounted
## Cosmetic ink shared by a drop's poses. Stains are attached to the encounter,
## so they outlive the drop but disappear if the trial is restarted.
const DECAL := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform float density = 1.0;
uniform float vertical;
uniform float angle;
void fragment() {
    vec2 p = floor((UV * 2.0 - 1.0) * 24.0) / 24.0;
    float a = atan(p.y, p.x+0.00001) + angle;
    float r = 0.57 + 0.065*cos(5.0*a) + 0.07*sin(7.0*a+1.3) + 0.035*cos(13.0*a);
    float d = length(p * vec2(1.0,1.17)) - r;
    for (int i=0;i<9;i++) {
        float f = float(i);
        float t = f * 2.4 + angle;
        vec2 at = vec2(cos(t),sin(t))*(0.78+0.08*cos(f*0.7));
        float radius = 0.077 + 0.032*sin(f*1.9);
        d = min(d, length(p-at)-radius);
    }
    if (vertical>0.5 && p.y>0.0) {
        float drip = abs(p.x + 0.17) + 0.06*p.y - 0.10;
        d = min(d, max(drip,p.y-0.84));
        d = min(d,length(p-vec2(-0.17,0.84))-0.074);
        d = min(d, max(abs(p.x-0.24)-0.033,p.y-0.69));
    }
    if (d>0.0) {discard;}
    ALBEDO = mix(vec3(0.011,0.015,0.051), vec3(0.024,0.035,0.095),smoothstep(-0.13,0.0,d));
    ROUGHNESS = 0.18;
    SPECULAR = 0.7;
    ALPHA = 0.95*density;
}
"""
const BRIDGE_CELLS := 30
const WORLD_MASK := 1 # VoxelPart.LAYER_WORLD
const MARK_CAP := 72
const GROUP := &"ordan_ink_marks"
static var _stain_shader: Shader
static var _lifetime := 0.0
var _bridge: MultiMeshInstance3D
var _owner: Node3D
var _state := ""
var _ink := Vector4.ZERO
var _spent := false
var _gathered := 0.0
var _regather := 0.0


func _init(visual: Node3D) -> void:
	_owner = visual
	if _lifetime<=0.0:
		var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/ink_drops.json"))
		_lifetime = float(rules.death.stain_s.value)
		_stain_shader = Shader.new()
		_stain_shader.code = DECAL


func _room() -> Node:
	# Visual -> body -> actor -> room. A detached preview has no encounter.
	var node: Node = _owner
	for i in 3:
		if not node.get_parent():
			break
		node = node.get_parent()
	return node


func stain(point: Vector3, normal: Vector3, radius: float) -> void:
	if radius<=0.0 or not _owner.is_inside_tree():
		return
	var room := _room()
	var marks := _owner.get_tree().get_nodes_in_group(GROUP)
	if marks.size()>=MARK_CAP:
		marks[0].remove_from_group(GROUP)
		marks[0].queue_free()
	var n := normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	var up := Vector3.UP if absf(n.y)<0.98 else Vector3.FORWARD
	var side := up.cross(n).normalized()
	var mat := ShaderMaterial.new()
	mat.shader = _stain_shader
	mat.set_shader_parameter("vertical",1.0 if absf(n.y)<0.6 else 0.0)
	mat.set_shader_parameter("angle",fposmod(point.dot(Vector3(2.3,3.1,4.7)),TAU))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*radius*2.0
	quad.material = mat
	var patch := MeshInstance3D.new()
	patch.mesh = quad
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(patch)
	patch.add_to_group(GROUP)
	patch.global_transform = Transform3D(Basis(side,n.cross(side),n),point+n*0.004)
	patch.reset_physics_interpolation()
	var fade := patch.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fade.tween_interval(_lifetime-2.0)
	fade.tween_method(_fade.bind(mat),1.0,0.0,2.0)
	fade.tween_callback(patch.queue_free)


func spill(radius: float) -> void:
	if _spent or not _owner.is_inside_tree():
		return
	_spent = true
	if _bridge:
		_bridge.hide()
	if _state!="dried":
		var source := _owner.global_position
		var query := PhysicsRayQueryParameters3D.create(source+Vector3.UP*0.05,source+Vector3.DOWN*12.0,WORLD_MASK)
		var hit := _owner.get_world_3d().direct_space_state.intersect_ray(query)
		var at: Vector3 = hit.get("position",Vector3(source.x,0.0,source.z))
		stain(at,hit.get("normal",Vector3.UP),radius)
	var finish := _owner.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	finish.tween_method(_evaporate,0.0,1.0,0.55 if _state=="frozen" else 0.32)
	finish.tween_callback(_owner.hide)


func _evaporate(amount: float) -> void:
	if _ink.x<=0:
		_ink.x=1.0
	_ink.w = amount
	for mesh: MeshInstance3D in _owner._parts:
		mesh.set_instance_shader_parameter("ink",_ink)
	for cap: MultiMeshInstance3D in _owner._caps.values():
		cap.hide()


func _make_bridge() -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.16
	material.metallic = 0.14
	var bead := BoxMesh.new()
	bead.material = material
	bead.size = Vector3.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = bead
	batch.instance_count = BRIDGE_CELLS
	_bridge = MultiMeshInstance3D.new()
	_bridge.multimesh = batch
	_owner.add_child(_bridge)
	_bridge.top_level = true


func _join(a, dt: float) -> void:
	if _bridge:
		_bridge.hide()
	var serial := int(a.memory.get("partner",-1))
	if serial<=int(a.serial) or _state not in ["gather","merge"]:
		_gathered = 0.0
		return
	var mate = null
	for other in a.director.active:
		if is_instance_valid(other) and other.serial==serial and other.alive:
			mate = other
			break
	if not mate:
		return
	if not _bridge:
		_make_bridge()
	_gathered += dt
	_bridge.show()
	var start: Vector3 = a.pos()
	var stop: Vector3 = mate.pos()
	var span := stop - start
	var distance := span.length()
	var waist := smoothstep(0.0,0.3,_gathered)
	var thickness := 0.035 + 0.025*waist + (0.028 if _state=="merge" else 0.0)
	_bridge.global_position = start
	for i in BRIDGE_CELLS:
		var u := (i+0.5)/BRIDGE_CELLS
		var arch := sin(PI*u)
		var height := minf(0.12,distance*0.25) * arch * (0.72+0.28*cos(a.age*11.0))
		var offset := span*u + Vector3.UP*height
		var flow := fposmod(2.0*u-a.age*2.8,1.0)
		var bead := smoothstep(0.0,0.18,flow)*(1.0-smoothstep(0.18,0.34,flow))
		var w := maxf(distance*1.3/BRIDGE_CELLS,thickness*(1.7-1.1*arch)) * (1.0+0.43*bead)
		_bridge.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*w),offset))
		var color := Color("141936").lerp(Color("2c3a78"),bead)
		_bridge.multimesh.set_instance_color(i,Color("9eaae2") if flow>0.15 and flow<0.22 else color)


func step(a, dt: float, state: String) -> void:
	if state!=_state:
		_regather = 0.0
	_state = state
	if _spent:
		return
	_join(a,dt)
	var n := int(a.memory.get("units",6 if _owner._model=="great_ink_drop" else 1))
	var held := 1.0 if _state=="held" else 0.0
	var watered := clampf((1.0-float(a.memory.get("dilution",1.0)))*2.0,0.0,1.0)
	_ink = Vector4(n,watered,held,0.0)
	if _state=="regather":
		_regather += dt
	for mesh: MeshInstance3D in _owner._parts:
		mesh.set_instance_shader_parameter("ink",_ink)


func gather_wave() -> float:
	return sin(PI*clampf(_regather/0.75,0.0,1.0))


func release() -> void:
	if is_instance_valid(_bridge):
		_bridge.hide()
		_bridge.queue_free()


static func _fade(amount: float, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("density",amount)
