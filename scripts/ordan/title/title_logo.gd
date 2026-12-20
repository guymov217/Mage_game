class_name TitleLogo
extends Node3D
## The ORDAN logo on the title (docs/style/title_and_maker.md 2.2): carved-stone letters of our own (tools/gen_logo.py ->
## data/logo_ordan.json), never a font; a slab of stone voxels with a groove along every stroke that holds a warm
## parchment-brass light (title.groove_hex, never a school colour, never the Ward). A 3D thing held in front of the title
## camera, lit by the academy's moon and a faint warm fill, drawn over the world. Reveal (first show, 2 s): the groove's
## light runs through the letters left to right like a lit fuse while the stone fades in, the mark's rule last; idle: the
## light breathes +-6 % at 0.15 Hz.

const FILE := "res://data/logo_ordan.json"
const STONE := Color(0.40, 0.39, 0.41)
const BEVEL := Color(0.27, 0.26, 0.28)

var cell := 0.012                 # m per cell (set by fit())
var stone_mat: StandardMaterial3D
var groove_mats: Array = []       # one per letter, then the mark's
var reveal_t := -1.0              # < 0: shown whole
var _t := 0.0
var _data := {}


static func make(parent: Node3D) -> TitleLogo:
	var l := TitleLogo.new()
	l.name = "TitleLogo"
	parent.add_child(l)
	l._build()
	return l


func _build() -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	_data = JSON.parse_string(f.get_as_text()) if f != null else {}
	if _data.is_empty():
		return
	stone_mat = StandardMaterial3D.new()
	stone_mat.vertex_color_use_as_albedo = true
	stone_mat.roughness = 0.85
	stone_mat.no_depth_test = true
	stone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stone_mat.render_priority = 10
	var groove := Color.hex((Tuning.i("title.groove_hex") << 8) | 0xff)
	var w := float(_data.w)
	var h := float(_data.h)
	var parts: Array = []
	for l: Dictionary in _data.letters:
		parts.append([l.cells, float(l.x0)])
	parts.append([(_data.mark as Dictionary).cells, 0.0, float((_data.mark as Dictionary).y)])
	for i in parts.size():
		var cells: Array = parts[i][0]
		var x0: float = parts[i][1]
		var y0: float = parts[i][2] if (parts[i] as Array).size() > 2 else 0.0
		var gm := StandardMaterial3D.new()
		gm.albedo_color = groove
		gm.emission_enabled = true
		gm.emission = groove
		gm.emission_energy_multiplier = Tuning.f("title.groove_energy")
		gm.no_depth_test = true
		gm.render_priority = 11
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		groove_mats.append(gm)
		var stone_n := 0
		var glow_n := 0
		for c: Array in cells:
			if int(c[3]) == 1:
				glow_n += 1
			else:
				stone_n += 1
		for pass_ in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = pass_ == 0
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE
			mm.mesh = bm
			mm.instance_count = stone_n if pass_ == 0 else glow_n
			var k := 0
			for c: Array in cells:
				var glow := int(c[3]) == 1
				if glow != (pass_ == 1):
					continue
				var p := Vector3(x0 + float(c[0]) + 0.5 - w * 0.5, y0 + float(c[1]) + 0.5 - h * 0.5, float(c[2]))
				mm.set_instance_transform(k, Transform3D(Basis(), p))
				if pass_ == 0:
					var hsh := float(hash(Vector3i(int(c[0]) + int(x0), int(c[1]), int(c[2]))) % 1000) / 1000.0
					var base := BEVEL if int(c[3]) == 2 else STONE
					mm.set_instance_color(k, base * (0.9 + 0.2 * hsh))
				k += 1
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = stone_mat if pass_ == 0 else gm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.82, 0.62)
	fill.light_energy = Tuning.f("title.logo_fill")
	fill.omni_range = 4.0
	fill.position = Vector3(0, -h * 0.4, 30.0)
	fill.light_cull_mask = 1
	add_child(fill)
	set_meta("fill", fill)


## Fit to `cam` (a perspective camera; the logo `dist` in front of it): its width a share of the screen (title.logo_width_k,
## at most title.logo_max_px at 900 high), its cap height centred title.logo_y_k from the top.
func fit(cam: Camera3D, vs: Vector2, dist := 2.4) -> void:
	if _data.is_empty():
		return
	var fov := deg_to_rad(cam.fov)
	var view_h := 2.0 * dist * tan(fov * 0.5)
	var px_per_m := vs.y / view_h
	var want_px := minf(vs.x * Tuning.f("title.logo_width_k"), Tuning.f("title.logo_max_px") * vs.y / 900.0)
	var w_m := want_px / px_per_m
	cell = w_m / float(_data.w)
	scale = Vector3.ONE * cell
	var y_px := vs.y * Tuning.f("title.logo_y_k")
	var y_m := (vs.y * 0.5 - y_px) / px_per_m
	position = Vector3(0.0, y_m, -dist)
	var fill: OmniLight3D = get_meta("fill")
	fill.omni_range = 4.0 / cell


func reveal() -> void:
	reveal_t = 0.0
	_apply(0.0)


func skip_reveal() -> void:
	if reveal_t >= 0.0:
		reveal_t = Tuning.f("title.logo_reveal_s") + 0.4


## Fade the whole logo to `a` (the Settings page dims it to 30 %).
func dim(a: float) -> void:
	set_meta("dim", a)


func _apply(t: float) -> void:
	var full := Tuning.f("title.logo_reveal_s")
	var n := groove_mats.size() - 1
	var dim_a: float = get_meta("dim", 1.0)
	stone_mat.albedo_color = Color(1, 1, 1, clampf(t / full, 0.0, 1.0) * dim_a)
	var breathe := 1.0 + 0.06 * sin(_t * TAU * 0.15)
	for i in groove_mats.size():
		var gm: StandardMaterial3D = groove_mats[i]
		var k: float
		if i < n:
			k = clampf((t - float(i) * 0.12 * full / 2.0 / 0.6) / (full * 0.35), 0.0, 1.0)
		else:
			k = clampf((t - full) / 0.4, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		gm.albedo_color.a = k * dim_a
		gm.emission_energy_multiplier = Tuning.f("title.groove_energy") * k * breathe * dim_a


func _process(dt: float) -> void:
	_t += dt
	if reveal_t >= 0.0:
		reveal_t += dt
	_apply(reveal_t if reveal_t >= 0.0 else 99.0)
