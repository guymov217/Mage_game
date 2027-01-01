extends RefCounted
## The one look of the spellbook, for the big book at the lectern and for the small one in the hand: a book of the night, made of cells like
## everything else in the world, its pages as dark as the floor a rune burns in. What is written in it is light (light_line.gd) and the
## game's own lettering and panels: pale cream, a hairline of gold, a small gold diamond. book_cells.gd has the recipes of its body,
## tools/bake_book.gd turns them into art/book/.
##   drawing()   a spell's line on the page       silk()   the ribbon's material (silk_ribbon.gd is the one that moves)
##   skin()   a panel: button, list entry, the deep ground a spell shines on       dress()  a button in one of them
const Cells := preload("res://scripts/ordan/book/book_cells.gd")
const Light := preload("res://scripts/ordan/book/light_line.gd")
const CELL := 6.0                                  # page units
const PLATE := Rect2(-108, -71, 1656, 942)         # the open book's picture on the 1440 x 800 sheet
const DESK := Vector2(1980, 1200)
const INK := Color("ffedcb")                       # letters
const MOON := Color("a9bce6")                      # quieter letters
const GILT := Color("f2bd62")                      # letters that matter
const LINE := Color("b5843f")                      # hairlines
const NIGHT := Color("090d20")                     # the deepest ground
const THREAD := Cells.CREAM
const TAB := ["button_tab", 36, 18]                # its picture; how much of it, seen from its edge, does not stretch; how far it reaches out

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


## A school's colour as dyed silk: light thread must stand out on it.
static func dye(school: Color) -> Color:
	var c := school.lerp(Color("1a1c44"), 0.30)
	var l := luma(c)
	var k := clampf(l, 0.15, 0.235) / maxf(l, 0.01)
	return Color(minf(c.r * k, 0.9), minf(c.g * k, 0.9), minf(c.b * k, 0.9))


# ------------------------------------------------------------------------------------------------ lines

const Line := preload("res://scripts/ordan/book/spell_line.gd")
const Ink := preload("res://scripts/ordan/book/ink_line.gd")


## A spell's line on the page in the middle of `room`. Returns the node; its parts, as laid out, are its meta "parts". opts: see
## Light.build; most: no larger than this.
static func drawing(parts: Array, room: Rect2, width: float, hues: Array, opts := {}, most := INF) -> MeshInstance2D:
	var there: Array = Light.laid(Light.apart(parts), room, width, most)
	var made := Light.build(there, hues, width, opts)
	var node := MeshInstance2D.new()
	node.mesh = made.mesh
	node.material = made.matter
	node.set_meta("parts", there)
	return node


static func line(ink: Ink) -> MeshInstance2D:
	var node := MeshInstance2D.new()
	node.mesh = ink.mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/line_page.gdshader")
	node.material = mat
	return node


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


## One or two signs in thread that shines in their schools' colours, `high` units high, for a ribbon `cloth` units large that runs to the left from x = 0.
static func threads(schools: Array, cloth: Vector2, high: float, width: float, loose: bool, on_page := true) -> Ink:
	var ink := Ink.new(width, on_page)
	var named := schools.filter(func(id: String) -> bool: return id != "")
	var signs := named.map(func(id: String) -> PackedVector2Array: return Line.sign_of(id))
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
		ink.stroke(out, Light.tone_of(named[i]).lerp(Light.WAND, 0.42))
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


static func tab(tint := Color.WHITE, shift := Vector2.ZERO) -> PlateBox:
	var s := PlateBox.new()
	s.tex = picture(TAB[0])
	s.keep = TAB[1]
	s.reach = TAB[2]
	s.tint = tint
	s.shift = shift
	_margins(s, shift)
	return s


static func _margins(s: StyleBox, shift := Vector2.ZERO) -> void:
	s.content_margin_left = 12.0
	s.content_margin_right = 12.0
	s.content_margin_top = 2.0 + maxf(0.0, shift.y)
	s.content_margin_bottom = 2.0


## A panel as everywhere in the game: night blue in a hairline of gold. kind: its ground, its line, how much of the line is seen.
const PANELS := {
	"slip": ["131a38", "b5843f", 0.75],             # a small thing to press
	"brass": ["4a3517", "f2bd62", 1.0],             # what the page wants you to do
	"entry": ["2a2c4c", "f2bd62", 0.85],            # the chosen line of the list
	"field": ["090d20", "b5843f", 0.80],            # the deep ground a spell shines on
	"card": ["0b1026", "b5843f", 0.45],
	"focus": ["00000000", "ffdc92", 1.0],
}


static func skin(kind: String, bright := 1.0, seen := 1.0) -> StyleBoxFlat:
	var row: Array = PANELS[kind]
	var s := StyleBoxFlat.new()
	s.bg_color = Color(row[0]) * Color(bright, bright, bright, seen)
	s.border_color = Color(Color(row[1]), row[2] * seen)
	s.set_border_width_all(2 if kind == "focus" else 1)
	s.set_corner_radius_all(5)
	s.anti_aliasing_size = 0.8
	if kind == "focus":
		s.set_expand_margin_all(3.0)
	_margins(s)
	return s


## Dress a button: brass (what the page wants you to do), tab (another part of the book), slip (small things), entry (a line of the list).
static func dress(b: Button, kind: String, chosen := false) -> void:
	match kind:
		"entry":
			b.add_theme_stylebox_override("normal", skin("entry") if chosen else StyleBoxEmpty.new())
			b.add_theme_stylebox_override("hover", skin("entry", 1.12 if chosen else 1.0, 1.0 if chosen else 0.5))
			b.add_theme_stylebox_override("pressed", skin("entry", 0.8))
		"tab":
			b.add_theme_stylebox_override("normal", tab(Color(1.5, 1.4, 1.2) if chosen else Color.WHITE))
			b.add_theme_stylebox_override("hover", tab(Color(1.25, 1.2, 1.1), Vector2(0, -1.5)))
			b.add_theme_stylebox_override("pressed", tab(Color(0.84, 0.81, 0.79), Vector2(0, 2.0)))
		_:
			b.add_theme_stylebox_override("normal", skin(kind, 1.5 if chosen else 1.0))
			b.add_theme_stylebox_override("hover", skin(kind, 1.5))
			b.add_theme_stylebox_override("pressed", skin(kind, 0.75))
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new() if kind == "entry" else (tab(Color(1, 1, 1, 0.3)) if kind == "tab" else skin(kind, 1.0, 0.35)))
	b.add_theme_stylebox_override("focus", skin("focus"))
	var word := {"brass": Color("ffdc92"), "tab": Color("ffdc92")}.get(kind, INK) as Color
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, word)
	b.add_theme_color_override("font_disabled_color", Color(word, 0.38))


## The game's small gold diamond, standing in a line.
static func diamond(c: CanvasItem, p: Vector2, r: float, tone := GILT) -> void:
	c.draw_colored_polygon(PackedVector2Array([p - Vector2(0, r), p + Vector2(r, 0), p + Vector2(0, r), p - Vector2(r, 0)]), tone)


## The deep ground of the open page's spell: a hairline that a diamond breaks above and below.
static func ground(c: CanvasItem, r: Rect2) -> void:
	skin("field").draw(c.get_canvas_item(), r)
	for y: float in [r.position.y, r.end.y]:
		var p := Vector2(r.get_center().x, y)
		c.draw_rect(Rect2(p - Vector2(16, 2), Vector2(32, 4)), NIGHT.lerp(Cells.PAPER, 0.5))
		diamond(c, p, 6.5)
		for side: float in [-1.0, 1.0]:
			diamond(c, p + Vector2(side * 15.0, 0), 2.4, LINE)
