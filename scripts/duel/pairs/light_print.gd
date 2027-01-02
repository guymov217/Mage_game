extends "res://scripts/duel/pairs/parade_image.gd"
## Somebody's exact figure at one instant, made of light: every fold of the robe as it is drawn right then, and never moved again.
## Its surfaces are the body's own shader with another skin at the end, so the bends of knee and elbow stay where they were.
## Drawing only. Amber is an opaque glass, pearl lets the hall through.
const BODY := "res://shaders/voxel_body.gdshader"
const HEAD := "uniform vec4 lp_deep : source_color = vec4(1.0);\nuniform vec4 lp_edge : source_color = vec4(1.0);\nuniform vec4 lp_rim : source_color = vec4(1.0);\nuniform float lp_glow = 0.6;\nuniform float lp_alpha = 1.0;\nuniform float lp_top = 1e9;\nuniform float lp_folds = 0.5;\n"
const TAIL := """	{
		vec3 lp_at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		if (lp_at.y > lp_top) { discard; }
		float lp_line = 1.0 - smoothstep(0.0, 0.07, lp_top - lp_at.y);
		float lp_f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.7);
		float lp_c = clamp(dot(c, vec3(0.35, 0.5, 0.15)) * 2.6, 0.0, 1.0);
		vec3 lp_body = mix(lp_deep.rgb, lp_edge.rgb, lp_c * lp_folds);
		ALBEDO = lp_body;
		EMISSION = lp_body * lp_glow * (0.55 + 0.45 * lp_c) + lp_rim.rgb * (lp_f * lp_glow * 1.5 + lp_line * 1.6);
		METALLIC = 0.0;
		ROUGHNESS = 0.22;
		SPECULAR = 0.6;
		RIM = 0.0;
		//ALPHA
	}
"""
const MARK := "	RIM_TINT = 0.6;\n"
static var _made_of := {}
var deep := Color("a85a12")
var edge := Color("ffd88a")
var rim := Color("ffd88a")
var glow := 0.55
var folds := 0.55
var alpha := 1.0
var top := 1e9                       # what lies above it is not there yet
var shared := {}                     # not empty: figures of one fan use one set of surfaces, and the body's own cells
var mats: Array = []
var done := false


## The skin `src` with the light at its end (kept for each surface shader that asks).
static func shader(src: Shader, clear: bool) -> Shader:
	var key := "%d %s" % [src.get_instance_id(), clear]
	if not _made_of.has(key):
		var sh := Shader.new()
		var head := "shader_type spatial;\n" + ("render_mode depth_prepass_alpha;\n" if clear else "") + HEAD
		var tail := TAIL.replace("//ALPHA", "ALPHA = lp_alpha < 0.02 ? 0.0 : clamp(lp_alpha + lp_f * 0.35, 0.0, 1.0);") if clear else TAIL
		sh.code = src.code.replace("shader_type spatial;", head).replace(MARK, MARK + tail)
		_made_of[key] = sh
	return _made_of[key]


## Off the screen nothing is copied: the picture is taken once, at the first frame drawn.
func _pose() -> void:
	if done:
		return
	super()
	if _pieces.is_empty():
		return
	done = true
	for row: Dictionary in _pieces.values():
		var image: GeometryInstance3D = row.image
		if row.seen != _stamp or not is_instance_valid(image):
			continue
		if image is MultiMeshInstance3D and image.multimesh != null and shared.is_empty():
			image.multimesh = image.multimesh.duplicate()
		var src := image.material_override
		if src == null and image is MultiMeshInstance3D and image.multimesh.mesh != null:
			src = image.multimesh.mesh.surface_get_material(0)
		image.material_overlay = null
		image.material_override = _made(src)


func _made(src: Material) -> ShaderMaterial:
	var m: ShaderMaterial
	var key := src.get_instance_id() if src != null else 0
	if shared.has(key):
		return shared[key]
	var clear := alpha < 0.999
	if src is ShaderMaterial and (src as ShaderMaterial).shader != null and (src as ShaderMaterial).shader.code.contains(MARK):
		m = src.duplicate()
		m.shader = shader((src as ShaderMaterial).shader, clear)
	else:
		m = ShaderMaterial.new()
		m.shader = shader(load(BODY), clear)
	if shared.is_empty():
		# (The robe's holes live in a picture of its own: this figure keeps the one of its instant, whatever happens to him.)
		var cloth: Variant = m.get_shader_parameter("cloth_tex")
		if cloth is Texture2D and (cloth as Texture2D).get_image() != null:
			m.set_shader_parameter("cloth_tex", ImageTexture.create_from_image((cloth as Texture2D).get_image()))
	m.set_shader_parameter("lp_deep", deep)
	m.set_shader_parameter("lp_edge", edge)
	m.set_shader_parameter("lp_rim", rim)
	m.set_shader_parameter("lp_folds", folds)
	mats.append(m)
	if not shared.is_empty():
		shared[key] = m
	_tell(m)
	return m


func _tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("lp_glow", glow)
	m.set_shader_parameter("lp_alpha", alpha)
	m.set_shader_parameter("lp_top", top)


func show_as(new_glow: float, new_alpha: float, new_top := 1e9) -> void:
	if is_equal_approx(glow, new_glow) and is_equal_approx(alpha, new_alpha) and is_equal_approx(top, new_top):
		return
	glow = new_glow
	alpha = new_alpha
	top = new_top
	for m: ShaderMaterial in mats:
		_tell(m)


## Each piece of a fan's figure fades by itself; the surfaces stay shared.
func thin(through: float) -> void:
	for row: Dictionary in _pieces.values():
		if is_instance_valid(row.image) and row.seen == _stamp:
			row.image.transparency = clampf(through, 0.0, 1.0)
