extends MeshInstance3D
## Double-sided folded paper. One surface for the bird and the warning.
## Local positions use the same flight line and footprint as the sweep.
const U := Vector3.UP
const WHITE := Color("fff4cf")
const INK := Color("213449")
const RUST := Color("e77537")
const SKY := Color("83eecf")
const BLUE := Color("439aa8")
var pen := ImmediateMesh.new()
var mat := StandardMaterial3D.new()
var crane := false
var forward := Vector3.FORWARD
var right := Vector3.RIGHT
var span := 0.0
var width := 0.0
var reduced := false
var facets := 0


func setup(diver: bool, axis: Vector3, extent: float, half_width: float, quiet: bool) -> void:
	crane = diver
	forward = axis
	right = axis.cross(U)
	span = extent
	width = half_width
	reduced = quiet
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh = pen
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _fold(a: Vector3, b: Vector3, c: Vector3, ink: Color) -> void:
	pen.surface_set_color(ink)
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)
	facets += 1


func _mark(t: float) -> void:
	var pad := U * 0.10
	for sign_x: float in [-1.0, 1.0]:
		var side := right * sign_x
		for end: float in [-1.0, 1.0]:
			var tip := forward * end * span
			if crane:
				# Four split quills bound a diamond under the descending beak.
				var corner := tip.lerp(side * span, 0.5)
				_fold(pad + tip, pad + corner, pad + corner * 0.73, RUST)
				_fold(pad + side * span, pad + corner, pad + corner * 0.83, WHITE)
			else:
				var rail := side * width
				_fold(pad + rail, pad + rail + tip, pad + rail * 0.77 + tip * 0.8, SKY)
		for j in 3:
			var lead := span * (j * 0.52 - 0.70)
			var arrow := pad + U * 0.025 + forward * lead
			if crane:
				arrow = pad + U * (0.36 + j * 0.23 + (1.0 - t) * 0.3)
				_fold(arrow, arrow + side * 0.19 + U * 0.13, arrow + U * 0.065, WHITE)
			else:
				_fold(arrow, arrow + side * width * 0.61 - forward * 0.22, arrow - forward * 0.09, WHITE)


func pose(anchor: Vector3, warn: float, pass_t: float, exit_t: float) -> void:
	visible = exit_t < 1.0
	if not visible:
		return
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	facets = 0
	if exit_t <= 0.0:
		_mark(warn)
	var centre := anchor
	if not reduced:
		centre += U * (exit_t * exit_t * 0.85)
	var scale_k := (0.47 + 0.53 * smoothstep(0.0, 0.26, warn)) * (1.0 - exit_t * exit_t)
	var pitch := -0.92 * smoothstep(0.46, 1.0, warn) if crane else -0.1
	var azimuth := forward.rotated(right, lerpf(pitch, 0.52, exit_t)) * scale_k
	var up := right.cross(azimuth)
	var crest := centre + up * 0.17
	var keel := centre - up * 0.14
	var bow := centre + azimuth * 0.34
	var tail := centre - azimuth * (0.78 if crane else 0.51) + up * (0.55 if crane else 0.11)
	var flap := 0.17 if reduced else sin((warn + pass_t * 0.55 + exit_t * 0.23) * TAU * 1.45) * 0.31
	var face := bow + up * (0.48 if crane else 0.14) + azimuth * 0.16
	var bill := face + azimuth * (0.32 if crane else 0.22) - up * 0.12
	for sign_x: float in [-1.0, 1.0]:
		var side := right * sign_x * scale_k
		var root := centre + side * 0.13
		var ear := face + side * 0.058
		_fold(root, tail, crest, WHITE)
		_fold(root, tail, keel, RUST if crane else INK)
		_fold(root, bow, keel, INK if crane else BLUE)
		_fold(root, bow, crest, SKY if crane else WHITE)
		_fold(ear, bow, crest, WHITE)
		_fold(ear, face + up * 0.086, crest, RUST if crane else SKY)
		_fold(ear, face + up * 0.086, bill, INK if crane else RUST)
		_fold(ear, bow, bill, RUST if crane else WHITE)
		var hinge := root + side * 0.44 + up * (0.16 + flap)
		var joint := hinge - azimuth * 0.39 - up * 0.18
		var tip := hinge + side * (0.32 if crane else 0.56) - azimuth * 0.41
		tip += up * ((0.49 if crane else -0.22) + flap)
		_fold(bow, root, hinge, WHITE)
		_fold(root, hinge, joint, RUST if crane else BLUE)
		_fold(crest, joint, root, WHITE)
		_fold(hinge, tip, joint, WHITE if crane else SKY)
		_fold(tip, joint, tip - azimuth * 0.11 - up * 0.08, RUST if crane else INK)
		if crane:
			_fold(joint, root, tail - up * 0.19, SKY)
		else:
			_fold(hinge, joint, bow - up * 0.045, BLUE)
			_fold(tail, root, tail + side * 0.20 - azimuth * 0.08, WHITE)
	pen.surface_end()
