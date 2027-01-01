extends RefCounted
## The one look of the spellbook, for the big book at the lectern and for the small one in the hand: old parchment by candle light,
## bound in night blue and gold, of the family of the stage's end page and the academy's map. Magic is light in the dark here as
## everywhere: every spell shines on a ground of night that is burnt into the leaf (spell_seal.gd) in a line as crisp as the letters
## (spell_line.gd, ink_line.gd). The binding, the corners and the ribbons are made of cells (book_cells.gd); tools/bake_book.gd
## bakes the binding and the leaves into art/book/.
##   spell()   a spell on its ground: line, band, light      silk()   the ribbon's material (silk_ribbon.gd is the one that moves)
##   skin()   wax bar, night plate, paper tag, list entry, as a style box          dress()  a button in one of them
const Cells := preload("res://scripts/ordan/book/book_cells.gd")
const Seal := preload("res://scripts/ordan/book/spell_seal.gd")
const CELL := 6.0                                  # page units
const PLATE := Rect2(-108, -71, 1656, 942)         # the open book's picture on the 1440 x 800 sheet
const LEFT := Rect2(20, 14, 700, 776)              # and its two leaves
const RIGHT := Rect2(720, 14, 700, 776)
const DESK := Vector2(1980, 1200)
const INK := Color("22120d")
const SEPIA := Color("5a2f16")
const LINE := Color("6b4220")
const NIGHT := Color("121630")
const GOLD := Color("e9b65c")
const GILT := Color("ffe6ac")
const THREAD := Cells.CREAM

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


## A school's colour as dyed silk: the sign must shine on it.
static func dye(school: Color) -> Color:
	var c := school.lerp(Color("141430"), 0.42)
	var l := luma(c)
	var k := clampf(l, 0.13, 0.19) / maxf(l, 0.01)
	return Color(minf(c.r * k, 0.9), minf(c.g * k, 0.9), minf(c.b * k, 0.9))


# ------------------------------------------------------------------------------------------------ lines

const Line := preload("res://scripts/ordan/book/spell_line.gd")
const Ink := preload("res://scripts/ordan/book/ink_line.gd")


## A spell on its ground. room: the ground; inside: where the line may lie (else: a part of the room). Returns [ground, line]; the
## line's parts, as laid out, are its meta "parts". opts: those of Ink.spell and of Seal.page; most: no larger than this.
static func spell(parts: Array, room: Rect2, inside: Rect2, width: float, colours: Array, opts := {}, most := INF) -> Array:
	var there: Array = Ink.laid(Ink.apart(parts), inside, width, most) if not parts.is_empty() else []
	var ground := Seal.page(room, there, colours, opts.merged({"still": still()}))
	if there.is_empty():
		return [ground, null]
	var ink := Ink.new(width)
	ink.spell(there, colours, opts)
	var node := line(ink)
	node.set_meta("parts", there)
	return [ground, node]


static func line(ink: Ink) -> MeshInstance2D:
	var node := MeshInstance2D.new()
	node.mesh = ink.mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/line_page.gdshader")
	mat.set_shader_parameter("trail", maxf(40.0, ink.length * 0.22))
	mat.set_shader_parameter("half_", ink.wide * 0.5)
	mat.set_shader_parameter("flow", 0.0 if still() else 0.55)
	node.material = mat
	return node


## The colours of a spell's three parts (first sign, second sign, ending).
static func hues(subject: String, payload: String) -> Array:
	return Ink.colours(subject, payload)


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


## One or two signs in threads of light, `high` units high, for a ribbon `cloth` units large that runs to the left from x = 0.
static func threads(schools: Array, cloth: Vector2, high: float, width: float, loose: bool, on_page := true) -> Ink:
	var ink := Ink.new(width, on_page)
	var ids := schools.filter(func(id: String) -> bool: return id != "")
	var signs := ids.map(func(id: String) -> PackedVector2Array: return Line.sign_of(id))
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
		ink.stroke(out, Color(0.02, 0.02, 0.06, 0.5), Ink.UNLIT, width * 1.9)
		ink.stroke(out, Ink.tone_of(ids[i]), Ink.UNLIT)
		x += box.size.x * k + width + gap
	return ink


# ------------------------------------------------------------------------------------------------ what can be pressed

## A plate with cut corners and a hair of gold, drawn and not stretched: the family of the victory panel and of the map's buttons.
class Plate extends StyleBox:
	var fill := NIGHT
	var deep := NIGHT                              # its lower edge
	var hair := GOLD
	var inset := 5.0                               # of the hairline from the edge; below 0: no second line
	var cut := 7.0
	var gem := 0                                   # 1: a diamond at either end, 2: one in the middle of the upper edge
	var shade := 0.5
	var shift := Vector2.ZERO
	var grow := 0.0

	func _draw(to: RID, rect: Rect2) -> void:
		var r := rect.grow(grow)
		r.position += shift
		if shade > 0.0:
			for i in 3:
				_poly(to, _corners(Rect2(r.position + Vector2(2, 5), r.size).grow(3.0 - i * 2.0), cut), Color(0.05, 0.02, 0.03, shade * 0.33), Color(0.05, 0.02, 0.03, shade * 0.33))
		if fill.a > 0.0:
			_poly(to, _corners(r, cut), fill, deep)
		var l := r.grow(-inset) if inset >= 0.0 else r
		var line_ := _corners(l, maxf(cut - 2.0, 2.0))
		line_.append(line_[0])
		RenderingServer.canvas_item_add_polyline(to, line_, PackedColorArray([hair]), 1.6, true)
		if inset >= 0.0 and fill.a > 0.5:
			var rim := _corners(r, cut)
			rim.append(rim[0])
			RenderingServer.canvas_item_add_polyline(to, rim, PackedColorArray([Color(hair.darkened(0.55), hair.a)]), 1.6, true)
		if gem == 1:
			for x: float in [l.position.x, l.end.x]:
				_gem(to, Vector2(x, l.get_center().y), 5.5)
		elif gem == 2:
			_gem(to, Vector2(l.get_center().x, l.position.y), 6.0)

	func _gem(to: RID, p: Vector2, size: float) -> void:
		for g: Array in [[size + 2.5, fill if fill.a > 0.5 else Color(0.25, 0.13, 0.06, 1)], [size, Color(hair, 1.0)], [size * 0.45, GILT]]:
			var n: float = g[0]
			RenderingServer.canvas_item_add_polygon(to, PackedVector2Array([p + Vector2(0, -n), p + Vector2(n, 0), p + Vector2(0, n), p + Vector2(-n, 0)]), PackedColorArray([g[1]]))

	func _corners(r: Rect2, c: float) -> PackedVector2Array:
		var a := r.position
		var b := r.end
		return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y), Vector2(a.x + c, b.y),
			Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])

	func _poly(to: RID, points: PackedVector2Array, above: Color, under: Color) -> void:
		var colours := PackedColorArray()
		for i in points.size():
			colours.append(above if i in [0, 1, 2, 7] else under)
		RenderingServer.canvas_item_add_polygon(to, points, colours)


## kind: brass (a bar of wax red: what the page wants you to do), tab (a plate of night), slip (ink on the parchment), entry (the chosen
## line), focus.   light: 1 is as it lies, more under the pointer.
static func skin(kind: String, light := 1.0, shift := Vector2.ZERO) -> Plate:
	var s := Plate.new()
	match kind:
		"brass":
			s.fill = Color("8a2c1c") * light
			s.deep = Color("5c1712") * light
			s.gem = 1
		"tab":
			s.fill = Color("1d2347") * light
			s.deep = Color("10132b") * light
			s.gem = 2
		"slip":
			s.fill = Color(0.26, 0.13, 0.05, 0.16) if light <= 1.0 else Color(1.0, 0.84, 0.52, 0.34)
			s.deep = Color(0.20, 0.09, 0.03, 0.26) if light <= 1.0 else Color(1.0, 0.80, 0.46, 0.22)
			s.hair = Color(SEPIA, 0.95)
			s.inset = -1.0
			s.shade = 0.0
		"entry":
			s.fill = Color(1.0, 0.82, 0.48, 0.36 * light)
			s.deep = Color(0.95, 0.66, 0.30, 0.26 * light)
			s.hair = Color(0.48, 0.25, 0.08, 0.95 * light)
			s.inset = 2.0
			s.gem = 1 if light >= 1.0 else 0
			s.shade = 0.0
		"focus":
			s.fill = Color(0, 0, 0, 0)
			s.hair = Color("fff0c0")
			s.inset = -1.0
			s.shade = 0.0
			s.grow = 4.0
	for c: String in ["fill", "deep"]:
		if kind in ["brass", "tab"]:
			s.set(c, Color(s.get(c), 1.0))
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
			b.add_theme_stylebox_override("hover", skin("entry", 1.15 if chosen else 0.5))
			b.add_theme_stylebox_override("pressed", skin("entry", 0.8, Vector2(0, 1.5)))
		_:
			b.add_theme_stylebox_override("normal", skin(kind, 1.5 if chosen else 1.0))
			b.add_theme_stylebox_override("hover", skin(kind, 1.3, Vector2(0, -1.5)))
			b.add_theme_stylebox_override("pressed", skin(kind, 0.85, Vector2(0, 2.0)))
	var gone: StyleBox = StyleBoxEmpty.new()
	if kind != "entry":
		gone = skin(kind)
		(gone as Plate).fill = Color(0.26, 0.13, 0.05, 0.05)
		(gone as Plate).deep = Color(0.26, 0.13, 0.05, 0.05)
		(gone as Plate).hair = Color(SEPIA, 0.35)
		(gone as Plate).shade = 0.0
		(gone as Plate).gem = 0
	b.add_theme_stylebox_override("disabled", gone)
	b.add_theme_stylebox_override("focus", skin("focus"))
	var word := {"brass": GILT, "tab": GILT}.get(kind, INK) as Color
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, word)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.45))
	if kind in ["brass", "tab"]:
		b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		b.add_theme_constant_override("shadow_offset_x", 0)
		b.add_theme_constant_override("shadow_offset_y", 2)
