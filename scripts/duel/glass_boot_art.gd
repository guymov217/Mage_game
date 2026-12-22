extends MultiMeshInstance3D
## Hollow cut-glass overshoes. Fit to the surviving foot voxels once.
## The cuff grows up the shin and two little skate marks follow each stop.
const CAP := 48
const EDGE := Color("f5ffb3")
const JADE := Color("6ce286")
const MINT := Color("baffec")
const BLUE := Color("51b5bb")
var soles := []
var reduced := false
var born := 0.0
var used := 0


func fit(f: Fighter, reduce: bool) -> void:
	reduced = reduce
	born = RuneTrap.clock()
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = CAP
	mm.visible_instance_count = 0
	multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	material_override = mat
	for shin: VoxelPart in RuneTrap.shins_of(f):
		var corners := f._foot_corners(shin)
		if corners.size() != 4:
			continue
		var cell := shin.vf * shin.part_scale
		var lo: Vector3 = corners[0]
		var hi: Vector3 = corners[3]
		soles.append({"shin":shin, "base": (lo + hi) * 0.5, "span": hi - lo + Vector3.ONE * cell, "cell":cell})


func _facet(frame: Transform3D, at: Vector3, extent: Vector3, tint: Color, roll := 0.0) -> void:
	var basis_ := Basis(Vector3.BACK, roll) * Basis.from_scale(extent)
	multimesh.set_instance_transform(used, frame * Transform3D(basis_, at))
	multimesh.set_instance_color(used, tint)
	used += 1


func paint(f: Fighter, braking: bool, left: float) -> void:
	used = 0
	var velocity := f.torso.linear_velocity.slide(Vector3.UP)
	var rise := float(RuneTrap.row_of("alchemy").knock.push_s)
	var growth := 1.0 if reduced else smoothstep(0.0, rise, minf(left, RuneTrap.clock() - born))
	for sole: Dictionary in soles:
		if not is_instance_valid(sole.shin):
			continue
		var shin: VoxelPart = sole.shin
		if shin.severed or shin.missing:
			continue
		var frame := shin.draw_turn * shin.global_transform
		frame.origin = frame * (sole.base as Vector3) + shin.draw_shift
		var c := float(sole.cell)
		var w := float(sole.span.x) + c
		var d := float(sole.span.z) + c
		var h := c * (1.4 + 3.2 * growth)
		var tint := EDGE if braking else MINT
		_facet(frame, Vector3.ZERO, Vector3(w, c, d), BLUE)
		for sign_: float in [-1.0, 1.0]:
			var x := sign_ * w * 0.5
			var z := sign_ * d * 0.5
			_facet(frame, Vector3(x, c, 0), Vector3(c * 0.55, c, d), tint)
			_facet(frame, Vector3(0, c, z), Vector3(w, c, c * 0.55), JADE)
			_facet(frame, Vector3(x, h * 0.5, 0), Vector3(c, h, c), MINT)
			_facet(frame, Vector3(x, h, 0), Vector3(c * 0.75, c * 0.75, w), JADE)
			_facet(frame, Vector3(0, h, x), Vector3(w, c * 0.75, c * 0.75), JADE)
			_facet(frame, Vector3(0, h, x + sign_ * c * 0.5), Vector3(c * 1.6, c * 1.6, c), tint, PI * 0.25)
		if reduced or not braking or not f.on_ground or absf(frame.origin.y - f.ground_level) > 3.0 * c \
				or velocity.length() <= Tuning.f("rune.step_mps"):
			continue
		var track := Transform3D(Basis.looking_at(velocity, Vector3.UP), frame.origin)
		track.origin.y = f.ground_level + 0.012
		var trail := minf(0.48, velocity.length() * 0.12)
		for i in 4:
			var x := w * 0.29 * (-1.0 if i % 2 == 0 else 1.0)
			_facet(track, Vector3(x, 0, trail * (0.25 + i * 0.26)), Vector3(c * 0.6, 0.011, trail * 0.37), MINT if i < 2 else JADE)
	multimesh.visible_instance_count = used
