extends RefCounted
## The one look of the spellbook, for the big book at the lectern and for the small one in the hand: leather, brass, paper, ink, silk
## and wax. The pictures come from tools/bake_book_look.py (art/book/), the moving parts are three small shaders (art/shaders/book/).
## Everything here is made once, when a page is opened; a frame costs only the light that runs along the ink.
##   ink()      a drawn line as iron-gall ink, a ColorRect        world_ink()  the same on a leaf of the book in the hand
##   Ribbon     a silk ribbon with the signs sewn on              silk()       the material both books' ribbons use
##   skin()     brass plate, leather tab, paper slip, list entry  route()      a line's corners with a pen's breathing width

const PLATE := Rect2(-46, -40, 1540, 880)          # the open book's picture on the 1440 x 800 sheet (REGION in the generator)
const INK := Color("2a2230")
const SEPIA := Color("5a3413")
const PAPER := Color("fff0cf")
const GILT := Color("ffe0a0")
const THREAD := Color("fff2d4")
const CORNERS := 64                                # (line_at[64] in stroke.gdshaderinc)
const NIB := 0.72                                  # the pen's edge: thin along this angle, full across it
const TAILED := ["bolt", "beam", "wall", "rune", "raise"]      # endings that go somewhere: their way is pointed out
const SKINS := {     # picture, its pixels per unit, margins that do not stretch (left, top, right, bottom), how far it reaches out
	"brass": ["button_brass", 1.5, [30, 22, 30, 22], [6, 4, 6, 8]],
	"tab": ["button_tab", 1.5, [22, 24, 22, 20], [5, 4, 5, 5]],
	"slip": ["button_slip", 1.5, [16, 16, 16, 16], [5, 4, 5, 8]],
	"entry": ["brush", 1.0, [60, 40, 60, 40], [6, 2, 6, 2]],
	"focus": ["focus", 1.5, [26, 26, 26, 26], [12, 12, 12, 12]],
}
const RUN_S := 1.9                                 # the light needs this long from a line's start to its end ..
const REST_S := 2.3                                # .. and then lets the reader read

static var _tex := {}
static var _grid := {}


static func picture(key: String) -> Texture2D:
	if not _tex.has(key):
		_tex[key] = load("res://art/book/%s.webp" % key)
	return _tex[key]


## Does the player want things to keep still?
static func still() -> bool:
	var prefs: Variant = Save.get_value("settings", {})
	return prefs is Dictionary and prefs.get("camera_motion") in ["reduced", "off"]


# ------------------------------------------------------------------------------------------------ colours

static func luma(c: Color) -> float:
	return c.r * 0.30 + c.g * 0.59 + c.b * 0.11


## A school's colour as ink: dark enough to read on paper, whatever the school.
static func pigment(school: Color) -> Color:
	var c := school.lerp(INK, 0.30)
	var l := luma(c)
	if l > 0.27:
		c = Color(c.r * 0.27 / l, c.g * 0.27 / l, c.b * 0.27 / l)
	return c


## A school's colour as dyed silk: light thread must stand out on it.
static func dye(school: Color) -> Color:
	var c := school.lerp(Color("3a1a20"), 0.34)
	var l := luma(c)
	var k := clampf(l, 0.20, 0.335) / maxf(l, 0.01)
	return Color(minf(c.r * k, 0.9), minf(c.g * k, 0.9), minf(c.b * k, 0.9))


# ------------------------------------------------------------------------------------------------ lines

## The corners of a drawn line that matter, at most `most`, each with its arc length and the pen's half width there. The pen has a
## broad edge, so the width follows the way it goes; it leans a little at the start and lifts at the end.
static func route(points: PackedVector2Array, width: float, seed := 0, most := CORNERS) -> PackedVector4Array:
	var out := PackedVector4Array()
	if points.size() < 2:
		return out
	var fit := width * 0.07
	var pts := _simple(points, fit)
	while pts.size() > most * 3 / 4:
		fit *= 1.5
		pts = _simple(points, fit)
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	var every := maxf(total / maxf(1.0, most - pts.size() - 1), width * 0.6)          # (long straights get corners too: the width breathes there)
	var fine := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		var n := floori(pts[i].distance_to(pts[i - 1]) / every)
		for j in range(1, n + 1):
			fine.append(pts[i - 1].lerp(pts[i], j / (n + 1.0)))
		fine.append(pts[i])
	var s := 0.0
	for i in fine.size():
		if i > 0:
			s += fine[i].distance_to(fine[i - 1])
		var way := fine[mini(i + 1, fine.size() - 1)] - fine[maxi(i - 1, 0)]
		var w := 0.80 + 0.36 * absf(sin(way.angle() + NIB))
		w *= 1.0 + 0.07 * sin(s / width * 0.55 + seed) + 0.05 * sin(s / width * 1.3 + seed * 2.0)
		w *= 1.0 + 0.16 * exp(-s / width) - 0.30 * exp(-(total - s) / (width * 0.9))
		out.append(Vector4(fine[i].x, fine[i].y, s, width * 0.5 * w))
	return out


static func _simple(points: PackedVector2Array, fit: float) -> PackedVector2Array:
	var keep := PackedByteArray()
	keep.resize(points.size())
	keep[0] = 1
	keep[-1] = 1
	var todo := [Vector2i(0, points.size() - 1)]
	while not todo.is_empty():
		var r: Vector2i = todo.pop_back()
		var far := fit
		var at := -1
		for i in range(r.x + 1, r.y):
			var d := points[i].distance_to(Geometry2D.get_closest_point_to_segment(points[i], points[r.x], points[r.y]))
			if d > far:
				far = d
				at = i
		if at > 0:
			keep[at] = 1
			todo.append(Vector2i(r.x, at))
			todo.append(Vector2i(at, r.y))
	var out := PackedVector2Array()
	for i in points.size():
		if keep[i] == 1 and (out.is_empty() or points[i].distance_squared_to(out[-1]) > 1e-6):
			out.append(points[i])
	return out


static func bounds(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box


## A sign's path laid into a square of `size` round `centre` (its longer side fills it).
static func laid(path: PackedVector2Array, centre: Vector2, size: float) -> PackedVector2Array:
	var box := bounds(path)
	var k := size / maxf(0.001, maxf(box.size.x, box.size.y))
	var out := PackedVector2Array()
	for p in path:
		out.append(centre + (p - box.get_center()) * k)
	return out


static func _set_line(mat: ShaderMaterial, line: PackedVector4Array) -> void:
	var full := line.duplicate()
	mat.set_shader_parameter("line_n", line.size())
	mat.set_shader_parameter("line_long", maxf(1.0, line[-1].z if not line.is_empty() else 1.0))
	full.resize(CORNERS)
	mat.set_shader_parameter("line_at", full)


## The red barbs of an ending that ends at `tip` going `way`; with `from`, its red shaft as well.
static func barbs(tip: Vector2, way: Vector2, reach: float, from := Vector2.INF) -> PackedVector4Array:
	var out := PackedVector4Array()
	var v := way.normalized()
	if from != Vector2.INF:
		out.append(Vector4(from.x, from.y, tip.x, tip.y))
	else:
		var root := tip - v * 0.5
		out.append(Vector4(root.x, root.y, tip.x, tip.y))
	for s: float in [-0.60, 0.60]:
		var b := tip - v.rotated(s) * reach
		out.append(Vector4(tip.x, tip.y, b.x, b.y))
	return out


static func _ink_material(shader: String, line: PackedVector4Array, school: Color, opts: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/%s.gdshader" % shader)
	mat.set_shader_parameter("dense", picture("ink"))
	mat.set_shader_parameter("pigment", opts.get("pigment", pigment(school)))
	mat.set_shader_parameter("shine", school.lerp(Color("ffd890"), 0.30))
	mat.set_shader_parameter("bead", opts.get("bead", 0.0))
	mat.set_shader_parameter("aged", opts.get("aged", 0.0))
	var red: PackedVector4Array = opts.get("barbs", PackedVector4Array())
	mat.set_shader_parameter("barb_n", red.size())
	mat.set_shader_parameter("barb_w", opts.get("barb_w", 3.0))
	if not red.is_empty():
		red = red.duplicate()
		red.resize(4)
		mat.set_shader_parameter("barb", red)
	_set_line(mat, line)
	return mat


## A line of ink on the page, in the page's own units. opts: bead (the red start's radius), barbs, barb_w, seed, aged, pigment.
static func ink(points: PackedVector2Array, width: float, school: Color, opts := {}) -> ColorRect:
	var box := bounds(points)
	for b: Vector4 in opts.get("barbs", PackedVector4Array()):
		box = box.expand(Vector2(b.x, b.y)).expand(Vector2(b.z, b.w))
	box = box.grow(maxf(width * 1.6, float(opts.get("bead", 0.0)) * 1.6) + 10.0)
	var here := PackedVector2Array()
	for p in points:
		here.append(p - box.position)
	var moved := opts.duplicate()
	var red := PackedVector4Array()
	for b: Vector4 in opts.get("barbs", PackedVector4Array()):
		red.append(b - Vector4(box.position.x, box.position.y, box.position.x, box.position.y))
	moved.barbs = red
	var line := route(here, width, int(opts.get("seed", 0)))
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = box.position
	r.size = box.size
	r.material = _ink_material("ink_page", line, school, moved)
	r.material.set_shader_parameter("area", box.size)
	r.set_meta("long", line[-1].z if not line.is_empty() else 1.0)
	return r


## The same for a leaf of the book in the hand, whose UV runs over `area` page units (x right, y down).
static func world_ink(line: PackedVector4Array, area: Vector2, school: Color, opts := {}) -> ShaderMaterial:
	var mat := _ink_material("ink_leaf", line, school, opts)
	mat.set_shader_parameter("area", area)
	return mat


## Where the running light is at `t` seconds, as a share of the whole drawing (may pass 1 to run out), or -1 while it rests.
static func light_at(t: float) -> float:
	var u := fmod(t, RUN_S + REST_S) / RUN_S
	return u * 1.2 if u <= 1.0 else -1.0


# ------------------------------------------------------------------------------------------------ silk

## The flat grid a ribbon bends: UV 0..1 both ways. 3D vertices, so that both books can use it.
static func grid(along := 28, across := 2) -> ArrayMesh:
	var key := Vector2i(along, across)
	if _grid.has(key):
		return _grid[key]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in along + 1:
		for j in across + 1:
			uv.append(Vector2(i / float(along), j / float(across)))
			v.append(Vector3.ZERO)
	for i in along:
		for j in across:
			var a := i * (across + 1) + j
			idx.append_array([a, a + across + 1, a + 1, a + 1, a + across + 1, a + across + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-400, -200, -50), Vector3(800, 400, 100))          # (the shader moves it)
	_grid[key] = mesh
	return mesh


## cloth: length and width in page units; signs: one or two symbol ids, sewn `at` units along it (the middle), each `px` high.
static func silk(shader: String, cloth: Vector2, colour: Color, signs: Array, at: float, px: float, phase := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/%s.gdshader" % shader)
	mat.set_shader_parameter("weave", picture("silk"))
	mat.set_shader_parameter("cloth", cloth)
	mat.set_shader_parameter("phase", phase)
	mat.set_shader_parameter("sway", 0.0 if still() else 0.075)
	mat.set_shader_parameter("thread", THREAD)
	dye_silk(mat, colour)
	sew(mat, signs, at, px)
	return mat


static func dye_silk(mat: ShaderMaterial, colour: Color) -> void:
	mat.set_shader_parameter("dye", colour)


static func sew(mat: ShaderMaterial, signs: Array, at: float, px: float) -> void:
	var all := PackedVector4Array()
	var used := signs.filter(func(s: String) -> bool: return s != "")
	for k in used.size():
		var c := Vector2(-at + (k - (used.size() - 1) * 0.5) * px * 1.24, 0.0)
		var line := route(laid(GlyphBank.canonical_path(used[k]), c, px), px * 0.135, k, CORNERS / maxi(1, used.size()))
		if k > 0:
			line[0].w = -line[0].w          # (a new sign: no thread runs over from the last one)
		all.append_array(line)
	_set_line(mat, all)


## A ribbon of the open book. Its node stands where it leaves the leaf; it runs to the left.
class Ribbon extends MeshInstance2D:
	var key := ""
	var full := Vector2(150, 54)
	var _mat: ShaderMaterial
	var _tween: Tween

	func _init(cloth: Vector2, colour: Color, signs: Array, at: float, px: float, phase := 0.0) -> void:
		full = cloth
		mesh = grid()
		_mat = silk("silk_page", cloth, colour, signs, at, px, phase)
		material = _mat

	func put(parameter: String, value: Variant) -> void:
		_mat.set_shader_parameter(parameter, value)

	## It hangs from the book's edge: free after `held` units, and its tail bends down.
	func hang(held: float, droop := 0.30) -> Ribbon:
		put("free_at", held)
		put("droop", droop)
		return self

	## It lies flat on the page; loose: both of its ends are seen.
	func lie(loose: bool) -> Ribbon:
		put("free_at", full.x * 2.0)
		put("loose", 1.0 if loose else 0.0)
		put("pulled", 0.0 if loose else 1.0)
		return self

	func light(k: float) -> void:
		put("lit", k)

	## Out of the slit (or back into it). With reduced motion it is simply there.
	func draw_out(out := true, then := Callable()) -> void:
		if _tween != null:
			_tween.kill()
		if still() or not is_inside_tree():
			put("slide", 0.0 if out else full.x + 20.0)
			put("swing", 0.0)
			if then.is_valid():
				then.call()
			return
		_tween = create_tween()
		if out:
			_come(0.0)
			_tween.tween_method(_come, 0.0, 2.6, 2.6)
		else:
			_tween.tween_method(_go, 0.0, 1.0, 0.24)
		if then.is_valid():
			_tween.tween_callback(then)

	func _come(t: float) -> void:
		put("slide", full.x * (1.0 - _ease(t / 0.55)))
		put("swing", 0.62 * exp(-maxf(0.0, t - 0.30) * 2.0) * sin(t * 7.4) * smoothstep(0.0, 0.25, t))

	func _go(t: float) -> void:
		put("slide", (full.x + 20.0) * t * t)

	static func _ease(u: float) -> float:          # (quick out, a little too far, back)
		var v := clampf(u, 0.0, 1.0) - 1.0
		return 1.0 + 2.2 * v * v * v + 1.2 * v * v


# ------------------------------------------------------------------------------------------------ what can be pressed

## Nine pieces of a picture drawn at the page's scale (StyleBoxTexture would draw its margins in pixels).
class Skin extends StyleBox:
	var tex: Texture2D
	var per := 1.0
	var keep := [0, 0, 0, 0]
	var reach := [0, 0, 0, 0]
	var tint := Color.WHITE
	var shift := Vector2.ZERO

	func _draw(to: RID, rect: Rect2) -> void:
		var r := Rect2(rect.position - Vector2(reach[0], reach[1]) + shift, rect.size + Vector2(reach[0] + reach[2], reach[1] + reach[3]))
		var whole := tex.get_size()
		var k := minf(1.0, minf(r.size.x / (keep[0] + keep[2] + 1.0), r.size.y / (keep[1] + keep[3] + 1.0)))
		var xs := [r.position.x, r.position.x + keep[0] * k, r.end.x - keep[2] * k, r.end.x]
		var ys := [r.position.y, r.position.y + keep[1] * k, r.end.y - keep[3] * k, r.end.y]
		var us := [0.0, keep[0] * per, whole.x - keep[2] * per, whole.x]
		var vs := [0.0, keep[1] * per, whole.y - keep[3] * per, whole.y]
		for i in 3:
			for j in 3:
				var a := Vector2(xs[i], ys[j])
				var b := Vector2(us[i], vs[j])
				RenderingServer.canvas_item_add_texture_rect_region(to, Rect2(a, Vector2(xs[i + 1], ys[j + 1]) - a), tex.get_rid(),
					Rect2(b, Vector2(us[i + 1], vs[j + 1]) - b), tint)


static func skin(kind: String, tint := Color.WHITE, shift := Vector2.ZERO) -> Skin:
	var s := Skin.new()
	var row: Array = SKINS[kind]
	s.tex = picture(row[0])
	s.per = row[1]
	s.keep = row[2]
	s.reach = row[3]
	s.tint = tint
	s.shift = shift
	s.content_margin_left = 12.0
	s.content_margin_right = 12.0
	s.content_margin_top = 2.0 + maxf(0.0, shift.y)
	s.content_margin_bottom = 2.0
	return s


## Dress a button: brass (what the page wants you to do), tab (another part of the book), slip (small things), entry (a line of the list).
static func dress(b: Button, kind: String, chosen := false) -> void:
	var gold := Color("e7a94f")
	match kind:
		"entry":
			b.add_theme_stylebox_override("normal", skin("entry", Color(gold, 0.62)) if chosen else StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover", skin("entry", Color(gold, 0.74 if chosen else 0.36)))
			b.add_theme_stylebox_override("pressed", skin("entry", Color("c07f34", 0.72)))
		_:
			b.add_theme_stylebox_override("normal", skin(kind, Color("ffe2ae") if chosen else Color.WHITE))
			b.add_theme_stylebox_override("hover", skin(kind, Color(1.16, 1.14, 1.06) if kind != "slip" else Color("ffe9bd"), Vector2(0, -1)))
			b.add_theme_stylebox_override("pressed", skin(kind, Color(0.84, 0.81, 0.77), Vector2(0, 1.5)))
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new() if kind == "entry" else skin(kind, Color(1, 1, 1, 0.30)))
	b.add_theme_stylebox_override("focus", skin("focus"))
	var word := {"brass": Color("2b1506"), "tab": GILT}.get(kind, INK) as Color
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, word)
	b.add_theme_color_override("font_disabled_color", Color(word, 0.38))
	if kind in ["brass", "tab"]:          # (cut into the metal; stamped in gold)
		b.add_theme_color_override("font_shadow_color", Color(1.0, 0.92, 0.66, 0.55) if kind == "brass" else Color(0, 0.05, 0.05, 0.8))
		b.add_theme_constant_override("shadow_offset_x", 0)
		b.add_theme_constant_override("shadow_offset_y", 1)
