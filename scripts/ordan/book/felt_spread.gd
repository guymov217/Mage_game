extends Node3D
## The book lying open to be read: the very book of the hand (book_model.gd), on a lectern or before the reader's eyes, in the light
## of the place. The page that book_view.gd lays out (1440 x 800 units) is printed on its leaves; what is pressed, drawn or put in
## is a piece of felt that lies on them.
##   print_on(texture, scale)     the letters           point(camera, pixel) -> where on the page the mouse is, INF beside it
##   patch(rect, kind)            felt under a button; kinds: KINDS
##   sew(parts, hues, room, ...)  a spell's line, its middle in the middle of `room`; -> {"node", "parts", "felt"}
##   clear()                      takes everything off the leaves but the ribbons
const Model := preload("res://scripts/ordan/book/book_model.gd")
const Recipe := preload("res://scripts/ordan/book/felt_book.gd")
const Felt := preload("res://scripts/ordan/book/felt.gd")
const Ink := Recipe.Ink
const Line := Recipe.Line
const CELL := Recipe.CELL
const UNITS := 8.6                                 # page units in a cell of the book
const MIDDLES := [358.0, 1080.0]                   # the leaves' middles on the page, and both of them in cells from the spine
const LEVEL := 384.0
const ASIDE := 38.0
const HEAD := 70.0                                 # room above the page, for the tabs
const FINE := 0.6                                  # what lies on the page is of finer felt, its cells this much smaller
const PRINT := 2.5                                 # the letters lie on top of the patches, in cells over the page
# its cloth, its rim's, how round it is, how thick
const KINDS := {
	"entry": ["e0c48f", "c49f66", 5.0, 2],
	"slip": ["dcc190", "b28c5a", 5.0, 2],
	"brass": ["d89a38", "95591f", 6.0, 3],
	"tab": ["", "", 5.0, 2],
}
var book := Model.new()
var _leaves := []                                   # (two)
var _pieces: Array[Node3D] = []
var _ink: StandardMaterial3D
static var _known := {}


func _init() -> void:
	name = "OpenBook"
	add_child(book)
	_leaves = [book.left, book.right]
	for l: Label3D in book._names + [book._hold]:
		l.visible = false


func print_on(page: Texture2D) -> void:
	_ink = StandardMaterial3D.new()
	_ink.albedo_texture = page
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA
	_ink.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_ink.roughness = 1.0
	_ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_ink.texture_repeat = false
	for i in 2:
		var a := spot(Vector2(720.0 * i, -HEAD), i)
		var b := spot(Vector2(720.0 * (i + 1), 800.0), i)
		var q := QuadMesh.new()
		q.size = Vector2(b.x - a.x, a.y - b.y)
		var mat := _ink.duplicate() as StandardMaterial3D
		mat.uv1_scale = Vector3(0.5, 1, 1)
		mat.uv1_offset = Vector3(0.5 * i, 0, 0)
		var sheet := MeshInstance3D.new()
		sheet.name = "Print"
		sheet.mesh = q
		sheet.material_override = mat
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.position = Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, PRINT * CELL)
		_leaves[i].add_child(sheet)


## A point of the page on its leaf, in metres.
static func spot(p: Vector2, leaf: int) -> Vector2:
	return Vector2((ASIDE * (leaf * 2 - 1) + (p.x - MIDDLES[leaf]) / UNITS), (LEVEL - p.y) / UNITS) * CELL


func point(eye: Camera3D, pixel: Vector2) -> Vector2:
	var from := eye.project_ray_origin(pixel)
	var way := eye.project_ray_normal(pixel)
	for i in 2:
		var to: Transform3D = (_leaves[i] as Node3D).global_transform.affine_inverse()
		var a := to * from
		var d := to.basis * way
		if d.z >= -0.0001:
			continue
		var at := a + d * ((PRINT * CELL - a.z) / d.z)
		var x := (at.x / CELL - ASIDE * (i * 2 - 1)) * UNITS + float(MIDDLES[i])
		if (i == 0) == (x < 720.0):
			return Vector2(x, LEVEL - at.y / CELL * UNITS)
	return Vector2.INF


func clear() -> void:
	for n in _pieces:
		if is_instance_valid(n):
			n.queue_free()
	_pieces.clear()


## Lay a mesh of fine cells on the page, its zero at `p`.
func lay(mesh: Mesh, p: Vector2, scale_by := FINE, over := 0.0, stays := false) -> MeshInstance3D:
	var leaf := 0 if p.x < 720.0 else 1
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = book._cloth.duplicate()
	n.scale = Vector3.ONE * scale_by
	var at := spot(p, leaf)
	n.position = Vector3(at.x, at.y, over * CELL)
	_leaves[leaf].add_child(n)
	if not stays:
		_pieces.append(n)
	return n


static func _cells_of(units: float, scale_by := FINE) -> float:
	return units / UNITS / scale_by


func patch(rect: Rect2, kind: String, cloth := Color(0, 0, 0, 0)) -> MeshInstance3D:
	var size := Vector2i(roundi(_cells_of(rect.size.x)), roundi(_cells_of(rect.size.y)))
	var key := [kind, size, cloth]
	if not _known.has(key):
		var f := Felt.new()
		var row: Array = KINDS[kind]
		var robe := kind == "tab"
		var tone := Felt.of(1.25, Felt.ROBE) if robe else Color(String(row[0]))
		var rim := Felt.of(1.35, Felt.TRIM) if robe else Color(String(row[1]))
		for x in size.x:
			for y in size.y:
				var dx := minf(x + 0.5, size.x - x - 0.5)
				var dy := minf(y + 0.5, size.y - y - 0.5)
				var d := minf(dx, dy)
				if dx < row[2] and dy < row[2]:
					d = row[2] - Vector2(row[2] - dx, row[2] - dy).length()
				if d <= 0.0:
					continue
				var c := tone
				if (robe and d < 2.0) or (not robe and absf(d - 2.6) < 0.5 and posmod(x + y, 7) < 4):
					c = rim
				for z in int(row[3]) - (1 if d < 1.2 else 0):
					f.put(Vector3i(x, y, z), c)
		_known[key] = f.mesh(Vector3(size.x * 0.5, size.y * 0.5, 0.0), CELL, 1, false)
	return lay(_known[key], rect.get_center())


## A row of stitches from `p` to the right.
func stitches(p: Vector2, long: float) -> MeshInstance3D:
	var n := roundi(_cells_of(long))
	var key := ["stitches", n]
	if not _known.has(key):
		var f := Felt.new()
		for x in n:
			if x % 8 < 5:
				f.put(Vector3i(x, 0, 0), Recipe.PAGE_DARK)
		_known[key] = f.mesh(Vector3(0, 0.5, 0.3), CELL, 1, false)
	return lay(_known[key], p)


## pen: how wide the strip is, in fine cells; fine: how large those are.
func sew(parts: Array, hues: Array, room: Rect2, pen := 8.0, fine := FINE, opts := {}, most := INF) -> Dictionary:
	var k := 1.0 / UNITS / fine
	var box := Rect2(-room.size * 0.5 * k, room.size * k)
	var laid: Array = Ink.laid(Ink.apart(parts), box, pen, most * k)
	var key := ["line", parts.map(func(p: Dictionary) -> String: return p.school + p.form + str(p.points[-1])), box.size.round(), pen, opts]
	if not _known.has(key):
		_known[key] = Recipe.applique(laid, hues, pen, opts).mesh(Vector3(0, 0, 0.3), CELL, 1, false)
	return {"node": lay(_known[key], room.get_center(), fine), "parts": laid, "room": room, "fine": fine}


## A ribbon whose root is at `p`; it runs to the left, out of the book or over the page.
func ribbon(schools: Array, p: Vector2, long: float, tall: float, tone: Color, free: bool, stays := false) -> MeshInstance3D:
	var size := Vector2i(roundi(_cells_of(long)), roundi(_cells_of(tall)))
	var key := ["ribbon", schools, size, tone]
	if not _known.has(key):
		_known[key] = Recipe.ribbon(schools, size.x, size.y, tone).mesh(Vector3.ZERO, CELL)
	var n := lay(_known[key], p, FINE, -1.5 if free else 0.0, stays)
	if free:
		var mat := n.material_override as ShaderMaterial
		mat.set_shader_parameter("reach", size.x * CELL)
		mat.set_shader_parameter("hang", 0.02)
		mat.set_shader_parameter("sway", 0.0 if book._still else 0.012)
		mat.set_shader_parameter("phase", p.y)
	return n


## The needle that shows the way: where on the line it is, `up` 0 .. 1 how far lifted.
func needle(line: Dictionary, n: MeshInstance3D, way: float, up: float) -> void:
	var p: Vector2 = Ink.spot(line.parts, way) * UNITS * float(line.fine)
	var leaf := 0 if (line.room as Rect2).get_center().x < 720.0 else 1
	var at := spot((line.room as Rect2).get_center() + p, leaf)
	n.position = Vector3(at.x, at.y, (2.6 + up * 3.0) * CELL)
