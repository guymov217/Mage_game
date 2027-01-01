extends RefCounted
## Things made as the wizards' robes and hats are: fine cells laid onto a soft shape (scripts/fighter/fine_smooth.gd moves their
## corners and says how each is lit), here as one plain mesh that only has the faces one can see. The spellbook is made of it.
##   felt.put(cell, colour)        colour.a: whose colour it is (OWN, or a tone of his ROBE, TRIM, LINING: felt.gdshader)
##   felt.mesh(zero, metres)       zero: the cell corner that becomes the origin
const FineSmooth := preload("res://scripts/fighter/fine_smooth.gd")
const OWN := 1.0
const ROBE := 0.7
const TRIM := 0.45
const LINING := 0.2
const SIDES := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
## The four corners of each side's face, as corner numbers x + 2y + 4z, clockwise seen from outside.
const FACE := [[1, 5, 7, 3], [0, 2, 6, 4], [2, 3, 7, 6], [0, 4, 5, 1], [4, 6, 7, 5], [0, 1, 3, 2]]
static var _shader: Shader
var cells := {}
var outline := {}                                   # cell corner (x, y) -> where a cut edge runs beside it, from there: what is cut out with scissors has a clean edge


static func matter(robe := Color("4a4f63"), trim := Color("8f8a76"), lining := Color("2d3040")) -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://art/shaders/book/felt.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("robe", robe)
	mat.set_shader_parameter("trim", trim)
	mat.set_shader_parameter("lining", lining)
	return mat


static func of(tone: float, whose: float) -> Color:
	return Color(tone, tone, tone, whose)


func put(q: Vector3i, colour: Color) -> void:
	cells[q] = colour


## soft: over how many cells its shape is smoothed; seen_below: false leaves out what lies on the page.
func mesh(zero: Vector3, metres: float, soft := 1, seen_below := true) -> ArrayMesh:
	var at := PackedInt32Array()
	var shown := []
	for q: Vector3i in cells:
		var open := 0
		for s in 6:
			if not cells.has(q + SIDES[s]):
				open |= 1 << s
		if open != 0:
			at.append_array([q.x, q.y, q.z])
			shown.append([q, open])
	if shown.is_empty():
		return ArrayMesh.new()
	var sol := FineSmooth.solid(at)
	var light := FineSmooth.blurred(sol, 2)
	var moved := FineSmooth.corners(at, sol, FineSmooth.blurred(sol, soft), light)
	var field: PackedFloat32Array = light.f
	var sz: int = sol.sz
	var syz: int = int(sol.sy) * sz
	var lo: Vector3i = sol.lo
	var pad: int = sol.pad
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var more := PackedFloat32Array()
	var idx := PackedInt32Array()
	var ways := {}
	for i in shown.size():
		var q: Vector3i = shown[i][0]
		var open: int = shown[i][1]
		var own: Color = cells[q]
		var base := ((q.x - lo.x + pad) * int(sol.sy) + (q.y - lo.y + pad)) * sz + (q.z - lo.z + pad)
		for s in 6:
			if not (open >> s) & 1 or (s == 5 and not seen_below):
				continue
			var first := v.size()
			for k in 4:
				var corner: int = FACE[s][k]
				var o := (i * 8 + corner) * 4
				var there := Vector2i(q.x + (corner & 1), q.y + ((corner >> 1) & 1))
				var by: Vector2 = outline.get(there, Vector2(moved[o], moved[o + 1]))
				var put_at := Vector3(there.x + by.x, there.y + by.y, q.z + (corner >> 2) + moved[o + 2])
				v.append((put_at - zero) * metres)
				var code := moved[o + 3]
				if not ways.has(code):
					ways[code] = FineSmooth.decode(code)
				var way: Vector3 = ways[code]
				var flat := Vector3(SIDES[s])
				n.append(flat if way == Vector3.ZERO else flat.lerp(way, smoothstep(-0.1, 0.1, way.dot(flat))).normalized())
				c.append(own)
				uv.append([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][k])
				uv2.append(Vector2(q.x, q.y))
				var li := base + (corner & 1) * syz + ((corner >> 1) & 1) * sz + (corner >> 2)
				var shut := (field[li] + field[li - syz - sz - 1] + field[li - syz] + field[li - sz - 1]) * 0.25          # (half full: open)
				more.append_array([q.z, 1.0 - 0.9 * clampf(shut - 0.54, 0.0, 0.5)])
			idx.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = more
	a[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out
