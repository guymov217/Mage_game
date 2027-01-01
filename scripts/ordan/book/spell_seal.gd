extends RefCounted
## The ground a spell's line shines on, in both books: a piece of night burnt into the parchment, a hair of gold leaf inside its edge,
## and round it the band of the floor sigils (docs/style/rune_sigils.md): broken cuts and script made of cells of light, in the colours
## of the spell's own schools. art/shaders/book/seal_ground.gdshaderinc draws it; here are the two small pictures it needs.
##   page(room, parts, hues, opts) -> ColorRect on the page     world(room, parts, hues, opts) -> MeshInstance3D on a leaf, in its units
##   opts: k (a page unit here, 1), cell (4.4), script (on), halo (1.0), band (0.72)
const Ink := preload("res://scripts/ordan/book/ink_line.gd")
const AROUND := 34.0                               # page units that are singed round it
static var _bands := {}


static func page(room: Rect2, parts: Array, hues: Array, opts := {}) -> ColorRect:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/seal_page.gdshader")
	_dress(mat, room, parts, hues, opts)
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var out := room.grow(AROUND * float(opts.get("k", 1.0)))
	r.position = out.position
	r.size = out.size
	r.material = mat
	return r


## (A leaf's y goes up; room and parts have theirs down.)
static func world(room: Rect2, parts: Array, hues: Array, opts := {}) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/seal_world.gdshader")
	_dress(mat, room, parts, hues, opts)
	var out := room.grow(AROUND * float(opts.get("k", 1.0)))
	var quad := QuadMesh.new()
	quad.size = out.size
	var m := MeshInstance3D.new()
	m.mesh = quad
	m.material_override = mat
	m.position = Vector3(out.get_center().x, -out.get_center().y, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func _dress(mat: ShaderMaterial, room: Rect2, parts: Array, hues: Array, opts: Dictionary) -> void:
	var cell: float = opts.get("cell", 4.4)
	var grid := Vector2i((room.size / cell).round())
	mat.set_shader_parameter("room", room.size)
	mat.set_shader_parameter("around", AROUND * float(opts.get("k", 1.0)))
	mat.set_shader_parameter("k", opts.get("k", 1.0))
	mat.set_shader_parameter("cell", cell)
	mat.set_shader_parameter("grid", Vector2(grid))
	mat.set_shader_parameter("band", band(grid, opts.get("script", true)))
	mat.set_shader_parameter("band_light", opts.get("band", 0.72))
	mat.set_shader_parameter("halo_light", opts.get("halo", 1.0))
	mat.set_shader_parameter("breath", 0.0 if opts.get("still", false) else 1.0)
	var signs := parts.filter(func(part: Dictionary) -> bool: return part.role != "ending")
	var a: Color = hues[0] if signs.is_empty() or signs[0].role == "first" else hues[1]
	var b: Color = a if signs.is_empty() or signs[-1].role == "first" else hues[1]
	mat.set_shader_parameter("first", Vector3(a.r, a.g, a.b))
	mat.set_shader_parameter("second", Vector3(b.r, b.g, b.b))
	mat.set_shader_parameter("halo", _halo(room, parts, hues))


## The line's own light: its points on a small picture, each in its part's colour; the mipmaps are the blur.
static func _halo(room: Rect2, parts: Array, hues: Array) -> ImageTexture:
	var wide := 128 if room.size.x > room.size.y * 1.45 else 64
	var im := Image.create(wide, 64, false, Image.FORMAT_RGBAH)
	im.fill(Color(0, 0, 0, 1))
	var k := Vector2(wide, 64) / room.size
	for i in range(parts.size() - 1, -1, -1):
		var part: Dictionary = parts[i]
		var c: Color = Ink.GOLD if part.role == "ending" else hues[["first", "second"].find(part.role)]
		var points: PackedVector2Array = part.points
		for j in range(1, points.size()):
			var a := (points[j - 1] - room.position) * k
			var b := (points[j] - room.position) * k
			for n in ceili(a.distance_to(b) / 0.7) + 1:
				var q := Vector2i(a.lerp(b, minf(1.0, n * 0.7 / maxf(a.distance_to(b), 0.01))))
				if q.x > 0 and q.y > 0 and q.x < wide - 1 and q.y < 63:
					im.set_pixelv(q, c)
	for end: Array in [[parts[0].points[0], 2.0], [parts[-1].points[-1], 2.6]] if not parts.is_empty() else []:
		var q := Vector2i((end[0] - room.position) * k)
		for d: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if Rect2i(1, 1, wide - 2, 62).has_point(q + d):
				im.set_pixelv(q + d, Ink.GOLD * end[1])
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## The band, one pixel a cell: an outer cut in dashes, script of three cells, and a point inward in the middle of three sides.
static func band(grid: Vector2i, script := true) -> ImageTexture:
	var key := Vector3i(grid.x, grid.y, int(script))
	if _bands.has(key):
		return _bands[key]
	var im := Image.create(grid.x, grid.y, false, Image.FORMAT_RGB8)
	var half := Vector2(grid) * 0.5
	var round_ := minf(grid.x, grid.y) * 0.17
	var box := half - Vector2(round_, round_)
	var arc := round_ * PI * 0.5
	var whole := (box.x + box.y) * 4.0 + arc * 4.0
	var cut := 3 if script else 2                                # (cells from the edge to the outer cut)
	var dash := whole / roundf(whole / (17.0 if script else 7.0))
	for y in grid.y:
		for x in grid.x:
			var p := Vector2(x + 0.5, y + 0.5) - half
			var q := p.abs() - box
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - round_
			var deep := floori(-d)
			if deep < cut or deep > cut + 9:
				continue
			var s := _way_round(p, box, round_, arc)
			var on := 0.0
			var tick := fposmod(s, dash) / dash
			if deep == cut and tick < 0.80 or script and deep == cut + 1 and tick > 0.68 and tick < 0.80:
				on = 0.85
			elif script and deep >= cut + 3 and deep <= cut + 5:          # (letters, three cells by three)
				var letter := floori(s / 4.0)
				var col := floori(s - letter * 4.0)
				if col < 3 and _chance(letter, 99) > 0.22 and _chance(letter * 7 + col, deep) < 0.52:
					on = 0.55
			# the points: open wedges, as the floor sigils have them
			for side: Array in [[absf(p.x), half.y + p.y], [absf(p.y), half.x - absf(p.x)]]:          # (none below: the words stand there)
				var v := floori(side[1]) - (cut + (7 if script else 2))
				if side[0] < 5.0 and deep > cut and v >= -1 and v < (4 if script else 2):
					on = 0.0
					var w := floori(side[0])
					if v >= 0 and (w == 3 - v or v == 0 and w < 4 and script):
						on = 1.0
			if on > 0.0:
				im.set_pixel(x, y, Color(on, s / whole, _chance(x, y)))
	_bands[key] = ImageTexture.create_from_image(im)
	return _bands[key]


## The way round the edge, clockwise from the middle of the upper side, in cells.
static func _way_round(p: Vector2, box: Vector2, round_: float, arc: float) -> float:
	var quarter := box.x + box.y + arc
	var turn := 0
	var q := p          # (turned into the upper right quarter; the quarters alternate between box.x first and box.y first)
	if p.x >= 0.0 and p.y < 0.0: turn = 0
	elif p.x >= 0.0: turn = 1
	elif p.y >= 0.0: turn = 2
	else: turn = 3
	q = p.abs()
	var out := q - box
	var s := 0.0          # (from the upper or lower side's middle to the side's middle)
	if out.x > 0.0 and out.y > 0.0:
		s = box.x + atan2(out.x, out.y) / (PI * 0.5) * arc
	elif out.y >= out.x:
		s = q.x
	else:
		s = box.x + arc + box.y - q.y
	return turn * quarter + (s if turn % 2 == 0 else quarter - s)


static func _chance(a: int, b: int) -> float:
	return float(hash(Vector2i(a, b)) & 0xffff) / 65535.0
