extends RefCounted
## The one look of the spellbook, for the big book at the lectern and for the small one in the hand: it is made of cells, like
## everything else in the world. book_cells.gd has the recipes, tools/bake_book.gd turns the book, the ring and the plates into the
## pictures of art/book/; lines and ribbons are laid out once, when a page is opened. A frame costs only the light that runs along.
## What has to be drawn and read is not: a spell's line is as crisp as the letters (spell_line.gd, ink_line.gd).
##   drawing()   a spell's line on the page       silk()   the ribbon's material (silk_ribbon.gd is the one that moves)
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
const SKINS := {     # its picture; how much of it, seen from its edge, does not stretch; how far it reaches out of its button
	"brass": ["button_brass", 42, 18],
	"tab": ["button_tab", 36, 18],
	"slip": ["button_slip", 30, 18],
	"entry": ["entry", 36, 18],
	"focus": ["focus", 30, 24],
	"field": ["field", 42, 18],                     # the calm ground a spell is drawn on
	"card": ["card", 24, 18],                       # the same, small, in the list
}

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


# ------------------------------------------------------------------------------------------------ lines

const Line := preload("res://scripts/ordan/book/spell_line.gd")
const Ink := preload("res://scripts/ordan/book/ink_line.gd")


## A spell's line on the page: crisp, each part its own colour, its middle in the middle of `room`. Returns the node; its parts, as laid
## out, are its meta "parts". opts: see Ink.spell; most: no larger than this.
static func drawing(parts: Array, room: Rect2, width: float, colours: Array, opts := {}, most := INF) -> MeshInstance2D:
	var there: Array = Ink.laid(parts, room, width, most)
	var ink := Ink.new(width)
	ink.lip = opts.get("lip", 0.0)
	ink.spell(there, colours, opts)
	var node := line(ink)
	node.set_meta("parts", there)
	return node


static func line(ink: Ink) -> MeshInstance2D:
	var node := MeshInstance2D.new()
	node.mesh = ink.mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/line_page.gdshader")
	mat.set_shader_parameter("trail", maxf(40.0, ink.length * 0.22))
	node.material = mat
	return node


## The colours of a spell's three parts (first sign, second sign, ending).
static func hues(subject: String, payload: String) -> Array:
	return Ink.colours(Caster.school_color(subject), Caster.school_color(payload) if payload != "" else Color.WHITE)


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


## A ribbon for the page. cells: its length and width; tails: 2, when it lies loose. Its signs: threads().
static func silk(cells: Vector2i, colour: Color, tails := 1, phase := 0.0) -> ShaderMaterial:
	var v: RefCounted = Cells.ribbon(cells.x, cells.y, colour, tails)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/silk_page.gdshader")
	mat.set_shader_parameter("cells", v.picture())
	mat.set_shader_parameter("grid", Vector2(cells + Vector2i(2, 2)))
	mat.set_shader_parameter("rise", 0.30)
	mat.set_shader_parameter("fall", 0.42)
	mat.set_shader_parameter("cloth", Vector2(cells) * CELL)
	mat.set_shader_parameter("phase", phase)
	mat.set_shader_parameter("sway", 0.0 if still() else 0.075)
	return mat


## One or two signs in light thread, `high` units high, for a ribbon `cloth` units large that runs to the left from x = 0.
static func threads(schools: Array, cloth: Vector2, high: float, width: float, loose: bool, on_page := true) -> Ink:
	var ink := Ink.new(width, on_page)
	var signs := schools.filter(func(id: String) -> bool: return id != "").map(func(id: String) -> PackedVector2Array: return Line.sign_of(id))
	var cell := cloth.y / 11.0
	var gap := high * 0.24
	var wide := -gap
	var boxes := []
	for sign: PackedVector2Array in signs:
		var box := Line.bounds(sign)
		var k := (high - width) / maxf(box.size.y, box.size.x * 0.86)
		boxes.append([box, k])
		wide += box.size.x * k + width + gap
	var x := -cloth.x + cell * (7.0 if signs.size() == 1 else 5.0)
	if loose:
		x = -(cloth.x + wide) * 0.5
	for i in signs.size():
		var box: Rect2 = boxes[i][0]
		var k: float = boxes[i][1]
		var out := PackedVector2Array()
		for p: Vector2 in signs[i]:
			out.append((p - box.position) * k + Vector2(x + width * 0.5, -box.size.y * k * 0.5))
		ink.stroke(out, THREAD)
		x += box.size.x * k + width + gap
	return ink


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
