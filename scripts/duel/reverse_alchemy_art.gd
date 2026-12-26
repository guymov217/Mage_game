extends MeshInstance3D
## A faceted translucent cover block or an articulated basalt boot.
## All geometry is local to the struck face or supporting flagstone.
const UP := Vector3.UP
const SEA := Color("3acace")
const FROST := Color("d6fbff")
const BLUE := Color("235095")
const ROCK := Color("534859")
const OCHRE := Color("b28355")
const GOLD := Color("ffcf60")
var pen := ImmediateMesh.new()
var still := false
var axis := Vector3.FORWARD
var side := Vector3.RIGHT
var far := Vector3.ZERO
var glass: StandardMaterial3D
var coated := []
var frame := -1
var scatter := 0.0


func _ready() -> void:
	set_process(false)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	mesh = pen


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	pen.surface_set_color(tint)
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)


func _ribbon(a: Vector3, b: Vector3, half: Vector3, tint: Color) -> void:
	_tri(a-half, a+half, b-half, tint)
	_tri(a+half, b+half, b-half, tint)


func _coat(root: Node) -> void:
	if not is_instance_valid(root):
		return
	if root is MeshInstance3D:
		var part := root as MeshInstance3D
		coated.append([part, part.material_override])
		part.material_override = glass
	for child in root.get_children():
		_coat(child)


func _restore() -> void:
	for entry: Array in coated:
		if is_instance_valid(entry[0]) and entry[0].material_override == glass:
			entry[0].material_override = entry[1]
	coated.clear()


func cover(block: Breakable, near_face: Vector3, far_face: Vector3, normal: Vector3) -> void:
	global_position = near_face
	axis = normal
	side = axis.cross(UP).normalized()
	far = far_face - near_face
	glass = StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color("6fe8ff62")
	glass.roughness = 0.09
	glass.metallic = 0.18
	glass.emission_enabled = true
	glass.emission = Color("123155")
	# Isolate one rendered block, never change a shared wall material.
	if is_instance_valid(block.structure):
		block.structure.unbatch(block.node)
	_coat(block.visual if is_instance_valid(block.visual) else block._root)
	crack(0.0)


func crack(progress: float) -> void:
	var step := floori(progress * (3.0 if still else 20.0))
	if step == frame:
		return
	frame = step
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in 2:
		var centre := -axis * 0.025 if face == 0 else far + axis * 0.025
		var vertical := side.cross(axis).normalized()
		for i in 9:
			var angle := i * TAU / 9.0 + sin(i * 17.0) * 0.14
			var spoke := side * cos(angle) + vertical * sin(angle)
			var across := spoke.cross(axis)
			var elbow := centre + spoke * (0.115 + 0.042 * cos(i * 2.0))
			var tip := elbow + across * (0.07 * cos(i * 5.0)) + spoke * (0.05 + 0.22 * progress)
			_tri(centre, elbow - across * 0.027, tip + across * 0.04, Color(SEA if i % 2 else BLUE, 0.51))
			_ribbon(centre, elbow, across * 0.009, FROST)
			_tri(elbow - across * 0.008, elbow + across * 0.008, tip, FROST)
			if progress > 0.4:
				_tri(elbow, elbow + spoke * 0.022, tip + across * (0.113 * progress), SEA)
	pen.surface_end()


func boot(anchor: Vector3, shin: VoxelPart, progress: float) -> void:
	frame += 1
	if frame % 3 != 0 and progress > 0.0:
		return
	global_position = anchor
	var toe := shin.global_transform * Vector3(0, -shin.half_ext.y, 0) - anchor
	var ankle := toe + UP * 0.14
	var rim := GOLD.lerp(OCHRE, progress)
	var up := 0.21 if still else 0.21 * clampf(0.25 + progress * 8.0, 0.25, 1.0)
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# A square-cut overshoe with seven interlocking chiselled plates.
	# The engraved seams stretch from the moving boot to the fixed footfall.
	for i in 7:
		var a := Vector3.RIGHT.rotated(UP, i * TAU / 7.0)
		var b := Vector3.RIGHT.rotated(UP, (i + 1) * TAU / 7.0)
		var foot := a * 0.235 + UP * 0.018
		var heel := b * 0.235 + UP * 0.018
		var crown := ankle + a * 0.14 + UP * up * (0.62 + 0.34 * sin(i * 2.1))
		var ridge := ankle + b * 0.14 + UP * up * (0.62 + 0.34 * sin((i + 1) * 2.1))
		var centre := (foot + heel + crown + ridge) * 0.25 + (a + b) * 0.035
		_tri(foot, heel, centre, ROCK)
		_tri(centre, heel, ridge, ROCK.lerp(OCHRE, 0.45))
		_tri(centre, ridge, crown, OCHRE)
		_tri(centre, crown, foot, ROCK.lerp(OCHRE, 0.18))
		_ribbon(crown, ridge, UP * 0.012, rim)
		_tri(foot, foot + b * 0.022, centre + a * 0.007, GOLD)
		_tri(foot, heel, (a + b) * 0.19 + UP * 0.017, ROCK)
	pen.surface_end()


func finish(burst: bool) -> void:
	_restore()
	if not burst or still:
		queue_free()
		return
	set_process(true)


func _process(dt: float) -> void:
	scatter += dt
	if scatter >= 0.31:
		queue_free()
		return
	var fade := 1.0 - scatter / 0.31
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 17:
		var wing := side * cos(i * 2.4) + UP * sin(i * 2.4)
		var v := axis * (3.5 + 3.6 * fposmod(i * 0.72, 1.0)) + wing * 2.3 + UP * 0.9
		var p := far + v * scatter - UP * (4.9 * scatter * scatter)
		var cut := wing * 0.034 * fade
		_tri(p - cut, p + cut, p + v * 0.038, Color(FROST, fade))
		_tri(p - cut, p + cut, p - axis * 0.093, Color(SEA, fade))
	pen.surface_end()


func _exit_tree() -> void:
	_restore()
