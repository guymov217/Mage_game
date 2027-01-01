extends RefCounted
## The one look of the spellbook, for the big book at the lectern and for the small one in the hand: it is made of cells, like
## everything else in the world. book_cells.gd has the recipes, tools/bake_book.gd turns the book, the ring and the plates into the
## pictures of art/book/; ink and ribbons are laid out cell by cell here, once, when a page is opened. A frame costs only the light
## that runs along the ink.
##   ink()    a drawing as blocks of ink          silk()   the ribbon's material (silk_ribbon.gd is the one that moves)
##   skin()   brass plate, cloth tab, paper tag, list entry, as a style box          dress()  a button in one of them
const Cells := preload("res://scripts/ordan/book/book_cells.gd")
const CELL := 6.0                                  # page units
const PLATE := Rect2(-108, -71, 1656, 942)         # the open book's picture on the 1440 x 800 sheet
const DESK := Vector2(1980, 1200)
const INK := Color("2c1f33")
const SEPIA := Color("6a3b20")
const LINE := Cells.PAPER_LINE
const GILT := Color("ffe6ac")
const THREAD := Cells.CREAM
const TAILED := ["bolt", "beam", "wall", "rune", "raise"]      # endings that go somewhere: their way is pointed out
const SKINS := {     # its picture; how much of it, seen from its edge, does not stretch; how far it reaches out of its button
	"brass": ["button_brass", 42, 18],
	"tab": ["button_tab", 36, 18],
	"slip": ["button_slip", 30, 18],
	"entry": ["entry", 36, 18],
	"focus": ["focus", 30, 24],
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


## The place on the page's own grid of cells nearest to `p`.
static func snap(p: Vector2) -> Vector2:
	return Vector2(roundf(p.x / CELL) * CELL, roundf((p.y - 1.0) / CELL) * CELL + 1.0)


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


# ------------------------------------------------------------------------------------------------ ink

static func bounds(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box


## A drawing on the page, `most` cells long on its longer side, `wide` cells thick, its middle at `centre`. opts: see Cells.ink.
static func ink(points: PackedVector2Array, centre: Vector2, most: int, wide: int, colour: Color, opts := {}) -> ColorRect:
	var v: RefCounted = Cells.ink(points, most, wide, colour, opts)
	var two: Array = v.picture()
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(v.size.x + 2, v.size.y + 2) * CELL
	var drawn: Vector2i = v.get_meta("drawn")
	r.position = snap(centre - Vector2(drawn) * CELL * 0.5) - Vector2(v.get_meta("zero") + Vector2i.ONE) * CELL
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/ink_page.gdshader")
	mat.set_shader_parameter("cells", two[0])
	mat.set_shader_parameter("when", two[1])
	mat.set_shader_parameter("grid", Vector2(v.size.x + 2, v.size.y + 2))
	mat.set_shader_parameter("rise", 0.52 if wide > 1 else 0.26)
	mat.set_shader_parameter("fall", 0.34 if wide > 1 else 0.16)
	mat.set_shader_parameter("shine", colour.lerp(Color("ffe08a"), 0.72))
	r.material = mat
	return r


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


## A ribbon for the page. cells: its length and width; signs: one or two symbol ids, `high` cells high; tails: 2, when it lies loose.
static func silk(cells: Vector2i, colour: Color, signs: Array, high: int, tails := 1, phase := 0.0) -> ShaderMaterial:
	var v: RefCounted = Cells.ribbon(cells.x, cells.y, colour, paths(signs), high, tails)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/silk_page.gdshader")
	mat.set_shader_parameter("cells", v.picture()[0])
	mat.set_shader_parameter("grid", Vector2(cells + Vector2i(2, 2)))
	mat.set_shader_parameter("rise", 0.30)
	mat.set_shader_parameter("fall", 0.42)
	mat.set_shader_parameter("cloth", Vector2(cells) * CELL)
	mat.set_shader_parameter("phase", phase)
	mat.set_shader_parameter("sway", 0.0 if still() else 0.075)
	return mat


static func paths(signs: Array) -> Array:
	return signs.filter(func(s: String) -> bool: return s != "").map(func(s: String) -> PackedVector2Array: return GlyphBank.canonical_path(s))


# ------------------------------------------------------------------------------------------------ what can be pressed

## Nine pieces of a picture drawn at the page's scale (StyleBoxTexture would draw its margins in pixels); what lies between the
## corners is repeated every three cells, so that no cell is stretched out of shape.
class PlateBox extends StyleBox:
	var tex: Texture2D
	var keep := 30.0
	var reach := 18.0
	var tint := Color.WHITE
	var shift := Vector2.ZERO

	func _draw(to: RID, rect: Rect2) -> void:
		var r := rect.grow(reach)
		r.position += shift
		var whole := tex.get_size() / SHARP
		var xs := _cut(r.position.x, r.size.x, whole.x)
		var ys := _cut(r.position.y, r.size.y, whole.y)
		for x: Array in xs:
			for y: Array in ys:
				RenderingServer.canvas_item_add_texture_rect_region(to, Rect2(x[0], y[0], x[1], y[1]), tex.get_rid(),
					Rect2(x[2] * SHARP, y[2] * SHARP, x[3] * SHARP, y[3] * SHARP), tint)

	## [from, length, from in the picture, length there] of every piece along one side.
	func _cut(from: float, long: float, whole: float) -> Array:
		var k := minf(keep, long * 0.5)
		var out := [[from, k, 0.0, k]]
		var middle := long - k * 2.0
		var n := maxi(1, roundi(middle / REPEAT)) if middle > 0.5 else 0
		for i in n:
			out.append([from + k + middle * i / n, middle / n, keep, minf(REPEAT, middle)])
		out.append([from + long - k, k, whole - k, k])
		return out

	const SHARP := 1.5          # (pixels a unit in the pictures)
	const REPEAT := 18.0


static func skin(kind: String, tint := Color.WHITE, shift := Vector2.ZERO) -> PlateBox:
	var s := PlateBox.new()
	var row: Array = SKINS[kind]
	s.tex = picture(row[0])
	s.keep = row[1]
	s.reach = row[2]
	s.tint = tint
	s.shift = shift
	s.content_margin_left = 12.0
	s.content_margin_right = 12.0
	s.content_margin_top = 2.0 + maxf(0.0, shift.y)
	s.content_margin_bottom = 2.0
	return s


## Dress a button: brass (what the page wants you to do), tab (another part of the book), slip (small things), entry (a line of the list).
static func dress(b: Button, kind: String, chosen := false) -> void:
	match kind:
		"entry":
			b.add_theme_stylebox_override("normal", skin("entry") if chosen else StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover", skin("entry", Color(1.05, 1.04, 1.0) if chosen else Color(1, 1, 1, 0.50)))
			b.add_theme_stylebox_override("pressed", skin("entry", Color(0.88, 0.84, 0.80), Vector2(0, 1.5)))
		_:
			b.add_theme_stylebox_override("normal", skin(kind, Color(1.35, 1.35, 1.25) if chosen else Color.WHITE))
			b.add_theme_stylebox_override("hover", skin(kind, Color(1.14, 1.12, 1.04), Vector2(0, -1.5)))
			b.add_theme_stylebox_override("pressed", skin(kind, Color(0.84, 0.81, 0.79), Vector2(0, 2.0)))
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
