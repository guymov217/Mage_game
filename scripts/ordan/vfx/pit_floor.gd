class_name PitFloor
extends RefCounted
## The floor a Pit opens in (bible 4.6 reversed; DESIGN: "a pit opens: the earth goes down instead of up"). The map's
## floor art is one voxel mesh, so the Pit cannot move its voxels: it hides them inside a disc stepped on the floor's own
## voxel grid (a world-space discard patched into a copy of the floor's material, shaders/voxel.gdshader, never edited) and
## the RaiseFx draws the sinking floor plug and the well's wall in their place. restore() gives the floor back its own
## materials the frame the plug is level again, so nothing pops. Drawing only: the floor's collision is the map's.
##   var pf := PitFloor.new()
##   pf.cut(floor_nodes, centre, radius)     # pf.restore() later
##   PitFloor.floor_colors(floor_nodes, centre, radius) -> [dark, mid, light]   (the plug is the floor's own stone)

const HOLE_UNIFORMS := "\nuniform vec3 pit_centre = vec3(0.0);\nuniform float pit_r = 0.0;\nuniform float pit_cell = 0.1;\nvarying vec3 pit_w;\n"
const HOLE_VERTEX := "\n\tpit_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;"
const HOLE_FRAGMENT := "\n\tif (pit_r > 0.0) { vec2 pit_q = (floor((pit_w.xz - pit_centre.xz) / pit_cell) + 0.5) * pit_cell; if (length(pit_q) < pit_r) { discard; } }"
const PLAIN := "shader_type spatial;\nuniform vec4 albedo : source_color = vec4(0.05, 0.06, 0.08, 1.0);\nuniform float roughness = 1.0;\n"

static var _patched := {}         # source shader path / key -> Shader with the hole

var _saved: Array = []            # [MeshInstance3D, surface, Material (override before), is_override]
var cut_at := Vector3.ZERO
var cut_r := 0.0


## The shader `src` with the stepped world-space disc discard added (null if its code has no vertex/fragment to patch).
static func patched(src: Shader, key: String) -> Shader:
	if _patched.has(key):
		return _patched[key]
	var code := src.code
	var head := code.find("\n", code.find("shader_type"))
	if head < 0:
		return null
	code = code.insert(head, HOLE_UNIFORMS)
	if code.find("void vertex() {") < 0:
		code = code + "\nvoid vertex() {\n}\n"
	code = code.replace("void vertex() {", "void vertex() {" + HOLE_VERTEX)
	if code.find("void fragment() {") < 0:
		return null
	code = code.replace("void fragment() {", "void fragment() {" + HOLE_FRAGMENT)
	var sh := Shader.new()
	sh.code = code
	_patched[key] = sh
	return sh


## A plain dark ground (the lab's wide backdrop plane) with the same hole.
static func plain_shader() -> Shader:
	if _patched.has("_plain"):
		return _patched["_plain"]
	var sh := Shader.new()
	sh.code = PLAIN + HOLE_UNIFORMS + "void vertex() {" + HOLE_VERTEX + "\n}\nvoid fragment() {" + HOLE_FRAGMENT + "\n\tALBEDO = albedo.rgb;\n\tROUGHNESS = roughness;\n}\n"
	_patched["_plain"] = sh
	return sh


static func mesh_instances(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(mesh_instances(c))
	return out


## Hides the floor inside the disc (`radius` at `centre`, stepped on `cell`): every mesh under `roots` gets a copy of its
## material with the hole. Call restore() to give them back.
func cut(roots: Array, centre: Vector3, radius: float, cell: float) -> void:
	restore()
	cut_at = centre
	cut_r = radius
	for root: Variant in roots:
		if root == null or not is_instance_valid(root):
			continue
		for mi: MeshInstance3D in mesh_instances(root as Node):
			if mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				var ov := mi.get_surface_override_material(s)
				var cur: Material = ov if ov != null else mi.mesh.surface_get_material(s)
				var m: ShaderMaterial = null
				if cur is ShaderMaterial and (cur as ShaderMaterial).shader != null:
					var src := (cur as ShaderMaterial).shader
					var sh := patched(src, src.resource_path if src.resource_path != "" else str(src.get_instance_id()))
					if sh == null:
						continue
					m = (cur as ShaderMaterial).duplicate() as ShaderMaterial
					m.shader = sh
				elif cur is StandardMaterial3D:
					m = ShaderMaterial.new()
					m.shader = plain_shader()
					m.set_shader_parameter("albedo", (cur as StandardMaterial3D).albedo_color)
					m.set_shader_parameter("roughness", (cur as StandardMaterial3D).roughness)
				else:
					continue
				m.set_shader_parameter("pit_centre", centre)
				m.set_shader_parameter("pit_r", radius)
				m.set_shader_parameter("pit_cell", cell)
				_saved.append([mi, s, ov])
				mi.set_surface_override_material(s, m)


func restore() -> void:
	for sv: Array in _saved:
		var mi: MeshInstance3D = sv[0]
		if is_instance_valid(mi):
			mi.set_surface_override_material(int(sv[1]), sv[2])
	_saved.clear()
	cut_r = 0.0


func is_cut() -> bool:
	return not _saved.is_empty()


## The floor's own colours inside the disc (its top faces' vertex colours): [dark, mid, light], so the plug that sinks is
## the floor's stone (bible 1.2: debris from a surface uses that surface's own colours). `fallback` when none are found.
static func floor_colors(roots: Array, centre: Vector3, radius: float, fallback: Array) -> Array:
	var cols: Array = []
	for root: Variant in roots:
		if root == null or not is_instance_valid(root):
			continue
		for mi: MeshInstance3D in mesh_instances(root as Node):
			if mi.mesh == null or not mi.is_inside_tree():
				continue
			var xf := mi.global_transform
			for s in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(s)
				var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var cs: Variant = a[Mesh.ARRAY_COLOR]
				var ns: Variant = a[Mesh.ARRAY_NORMAL]
				if not (cs is PackedColorArray) or (cs as PackedColorArray).size() != vs.size():
					continue
				for k in vs.size():
					if ns is PackedVector3Array and (ns as PackedVector3Array)[k].y < 0.9:
						continue
					var w := xf * vs[k]
					if Vector2(w.x - centre.x, w.z - centre.z).length() < radius:
						cols.append((cs as PackedColorArray)[k])
	if cols.size() < 3:
		return fallback
	cols.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	# (the mesh's colours are linear, as the floor shader takes them; effect cubes are authored in sRGB)
	var out := []
	for q in [0.2, 0.5, 0.8]:
		out.append((cols[int(cols.size() * q)] as Color).linear_to_srgb())
	return out
