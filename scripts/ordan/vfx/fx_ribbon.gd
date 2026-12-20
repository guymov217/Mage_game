class_name FxRibbon
extends MeshInstance3D
## A trail or a beam (bible 2.2 "Trail", 4.3): a camera-facing ribbon that tapers from the head to the tail, scrolls its
## pattern along itself and is cut on the effect-voxel grid (fx_ribbon.gdshader). Per school a pattern (DESIGN "השובל
## מדבר", the trail speaks): fire tongues, a water crest, earth grit, air twin strands, an ice glint line, a telekinetic
## braid. Camera-facing, so it is never a flat card seen edge-on (bible 8.5). One cached material per school; the fade,
## energy and seed are per-node instance uniforms.
##   var rb := FxRibbon.make("fire", 0.22)
##   rb.push(head_pos, t); rb.rebuild(cam_pos)

const SHADER := "res://art/shaders/vfx/fx_ribbon.gdshader"
const PATTERN_SCHOOLS := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]

static var _mats := {}

var school := "fire"
var width := 0.2
var keep_s := 0.25                 # how long a point stays in the trail
var max_len := 3.0                 # and the longest it gets (bible 4.1: 0.25 s of path, max 3 m)
var max_points := 24
var taper := 1.0                   # 1: tapers to nothing at the tail; 0: constant width (a beam)
var pts: Array = []                # [{p: Vector3, t: float}], head first
var _im: ImmediateMesh


static func material_for(sid: String) -> ShaderMaterial:
	if _mats.has(sid):
		return _mats[sid]
	var pal := VfxPalette.get_default()
	var m := ShaderMaterial.new()
	m.shader = load(SHADER)
	var idx := PATTERN_SCHOOLS.find(sid)
	m.set_shader_parameter("pattern", int(VfxData.school(sid, "trail_pattern")) if idx >= 0 else 4)
	m.set_shader_parameter("c_core", pal.color(sid, "core"))
	m.set_shader_parameter("c_body", pal.color(sid, "body"))
	m.set_shader_parameter("c_edge", pal.color(sid, "edge"))
	m.set_shader_parameter("c_accent", pal.color(sid, "matter") if sid == "fire" else pal.color(sid, "accent"))
	m.set_shader_parameter("vox", float(VfxData.arr("vfx.voxel_m")[0]))
	var sc: Dictionary = VfxData.dict("vfx.trail.scroll")
	m.set_shader_parameter("scroll", float(sc.get(sid, 0.0)))
	m.set_shader_parameter("step_hz", VfxData.f("vfx.texture_step_hz"))
	_mats[sid] = m
	return m


static func make(sid: String, width_m := -1.0, seed_ := 0) -> FxRibbon:
	var rb := FxRibbon.new()
	rb.name = "Ribbon"
	rb.school = sid
	var wd: Dictionary = VfxData.dict("vfx.trail.width_m")
	rb.width = width_m if width_m > 0.0 else float(wd.get(sid, 0.15))
	var tr: Array = VfxData.arr("vfx.form.bolt.trail_s")
	rb.keep_s = float(tr[0])
	rb.max_len = float(tr[1])
	rb.max_points = VfxData.i("vfx.trail.segments")
	rb._im = ImmediateMesh.new()
	rb.mesh = rb._im
	rb.material_override = material_for(sid)
	rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rb.top_level = true   # (its points are world positions)
	rb.set_instance_shader_parameter("seed", float(seed_ % 997) / 997.0)
	rb.set_instance_shader_parameter("energy", float(VfxData.school(sid, "body_energy")) + 0.6)
	return rb


func set_fade(f: float) -> void:
	set_instance_shader_parameter("fade", clampf(f, 0.0, 1.0))


func set_energy(e: float) -> void:
	set_instance_shader_parameter("energy", e)


func set_beam(on: bool) -> void:
	set_instance_shader_parameter("beam", 1.0 if on else 0.0)
	taper = 0.0 if on else 1.0


## A new head point at time `t` (s); points older than keep_s or past max_len drop off the tail.
func push(p: Vector3, t: float) -> void:
	pts.push_front({"p": p, "t": t})
	while pts.size() > max_points:
		pts.pop_back()
	while pts.size() > 2 and t - float(pts.back().t) > keep_s:
		pts.pop_back()
	var acc := 0.0
	for k in range(1, pts.size()):
		acc += (pts[k].p as Vector3).distance_to(pts[k - 1].p)
		if acc > max_len:
			pts.resize(k + 1)
			break


## Ages the trail with no new head (after an impact the tail runs out).
func age_out(t: float) -> void:
	while pts.size() > 0 and t - float(pts.back().t) > keep_s:
		pts.pop_back()


## A straight line of `n` points from `a` (head) to `b` (a beam).
func set_line(a: Vector3, b: Vector3, n := 8) -> void:
	pts.clear()
	for k in n:
		pts.append({"p": a.lerp(b, float(k) / float(n - 1)), "t": 0.0})


func length_m() -> float:
	var acc := 0.0
	for k in range(1, pts.size()):
		acc += (pts[k].p as Vector3).distance_to(pts[k - 1].p)
	return acc


## The mesh, facing `eye` (the camera's position; world space). Points are world positions: the ribbon node sits at the
## origin with an identity transform (top_level).
func rebuild(eye: Vector3) -> void:
	_im.clear_surfaces()
	if pts.size() < 2:
		return
	var total := maxf(length_m(), 0.0001)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var acc := 0.0
	for k in pts.size():
		var p: Vector3 = pts[k].p
		if k > 0:
			acc += p.distance_to(pts[k - 1].p)
		var tan: Vector3
		if k == 0:
			tan = (pts[1].p as Vector3) - p
		else:
			tan = p - (pts[k - 1].p as Vector3)
		if tan.length() < 0.00001:
			tan = Vector3.FORWARD
		var side := tan.cross(eye - p)
		if side.length() < 0.00001:
			side = tan.cross(Vector3.UP)
		side = side.normalized()
		var u := acc / total
		var w := width * lerpf(1.0, 1.0 - u, taper)
		w = maxf(w, 0.0)
		_im.surface_set_uv(Vector2(u, 0.0))
		_im.surface_set_uv2(Vector2(w, acc))
		_im.surface_add_vertex(p - side * w * 0.5)
		_im.surface_set_uv(Vector2(u, 1.0))
		_im.surface_set_uv2(Vector2(w, acc))
		_im.surface_add_vertex(p + side * w * 0.5)
	_im.surface_end()
