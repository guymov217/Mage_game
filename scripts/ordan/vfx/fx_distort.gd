class_name FxDistort
extends MeshInstance3D
## Screen-space distortion in a bounded mesh (bible 1.1 "Distortion"): heat haze (above great fire), a pressure ring (air:
## release and impact rings that expand at 8 m/s and thin out), a telekinetic lens (swirl and pull, its heart darkens the
## world to 45%), an air gust (3 open arcs that turn as they spread: air's spiral, never a closed ring). The quad faces the camera and its offset falls to zero at its rim, so it has no visible edge.
## Low graphics: no refraction; a thin outline ring of the same shape (emissive cubes) instead (bible 1.1, 6.11).

const SHADER := "res://art/shaders/vfx/fx_distort.gdshader"
const MODES := {"heat": 0, "ring": 1, "lens": 2, "gust": 3}

static var _mats := {}
static var _quad: QuadMesh = null

var mode := "ring"
var radius := 0.5                  # its world radius (m)
var grow := 0.0                    # m per s (rings expand)
var life := 0.3
var t := 0.0
var low := false
var _outline: VoxelShape = null


static func make(mode_: String, radius_m: float, life_s: float, rim := Color(0, 0, 0, 0), low_graphics := false) -> FxDistort:
	var d := FxDistort.new()
	d.name = "Distort_" + mode_
	d.mode = mode_
	d.radius = radius_m
	d.life = life_s
	d.low = low_graphics
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if low_graphics:
		d._outline = VoxelShape.new()
		var oc := rim if rim.a > 0.0 else Color(0.8, 0.85, 0.9)
		if mode_ == "gust":
			# (the same shape as the refraction: a 3-arm spiral, never a circle)
			var sp: Dictionary = VfxData.dict("vfx.air.spiral")
			d._outline.set_cubes(VoxelShape.spiral(1.0, int(sp.arms), float(sp.turns), float(sp.r_in), 0.04, oc, 0.6))
		else:
			d._outline.set_cubes(VoxelShape.ring(1.0, 32, 0.04, oc, 0.6))
		d.add_child(d._outline)
		return d
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(2, 2)
	d.mesh = _quad
	var key := "%s|%s" % [mode_, rim.to_html()]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SHADER)
		m.set_shader_parameter("mode", int(MODES.get(mode_, 1)))
		m.set_shader_parameter("px", VfxData.f("vfx.distort.px"))
		m.set_shader_parameter("darken", VfxData.f("vfx.distort.lens_darken"))
		m.set_shader_parameter("rim", rim)
		m.set_shader_parameter("ring_cover", VfxData.f("vfx.distort.ring_cover"))
		var gu: Dictionary = VfxData.dict("vfx.distort.gust")
		m.set_shader_parameter("arcs", float(gu.arcs))
		m.set_shader_parameter("arc_deg", float(gu.arc_deg))
		_mats[key] = m
	d.material_override = _mats[key]
	var st: Dictionary = VfxData.dict("vfx.distort.strength")
	d.set_instance_shader_parameter("strength", float(st.get(mode_, 1.0)))
	d._apply(0.0)
	return d


## Per frame (the director's clock). Returns false once spent.
func step(dt: float) -> bool:
	t += dt
	_apply(t)
	return t < life or life <= 0.0


func _apply(at: float) -> void:
	var r := radius + grow * at
	var f := 1.0 if life <= 0.0 else clampf(1.0 - at / life, 0.0, 1.0)
	if low:
		if _outline != null:
			_outline.scale = Vector3.ONE * r
			_outline.set_fade(f)
		return
	# (the quad is 2 x 2: its node scale is the radius, plus a margin so a ring is not cut at the edge)
	scale = Vector3.ONE * r * (1.25 if mode == "ring" or mode == "gust" else 1.0)
	set_instance_shader_parameter("fade", f)
	if mode == "gust":
		var u := 0.0 if life <= 0.0 else clampf(at / life, 0.0, 1.0)
		set_instance_shader_parameter("spin", float(VfxData.dict("vfx.air.spiral").spin_turns) * (1.0 - (1.0 - u) * (1.0 - u)) + (at * float(VfxData.dict("vfx.distort.gust").idle_turns_per_s) if life <= 0.0 else 0.0))
	set_instance_shader_parameter("ring_r", 0.8)
