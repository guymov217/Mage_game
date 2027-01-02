extends Node3D
## The open spellbook: no panel but the book itself (book_model.gd), standing on its rest where the reader stands, lit by that hall.
## page_view.gd says what the pages hold; here it is cut from cells and laid on the leaves, and its letters lie on the paper (or on the
## board they belong to) as a picture that the hall's light falls on. The pointer is found on the page and handed to the view.
##   var s := Stage.new(); hall.add_child(s); s.global_transform = ..; s.open(view)          eye()  where a reader's eye is
const Model := preload("res://scripts/ordan/book/book_model.gd")
const Relief := Model.Relief
const Paint := Model.Paint
const Cloth := Model.Cloth
const View := preload("res://scripts/ordan/book/page_view.gd")
const U := 0.00056                                 # metres a page unit
const MID := [Vector2(358, 393), Vector2(1080, 393)]          # the middle of each leaf, on the sheet
const LEAF := 0.1915                               # .. and how far that is from the spine
const FINE := 0.00125
const TINY := Relief.CELL / 3.0
signal landed(piece: int)
const WALNUT := Color("6a4630")
const TILT := 28.0
const ASIDE := 0.13                                # (the eye stands a little to the right: one sees how thick the leaves are)
const FLAT := 0.055
const Z0 := -0.0005
var book := Model.new()
var view: View
var port := SubViewport.new()
var eye := Camera3D.new()
var _pieces: Array[Node3D] = []
var _boards: Array[Dictionary] = []                # {node, button, down}: what moves when it is pressed
var _ink: StandardMaterial3D
var _big: Cloth                                    # the open spell's cloth ..
var _big_rect := Rect2()
var _shown := ""                                   # .. and which one that was (a page that is only written anew lies still)
var _hop := 0.0
var _rest: Node3D
var _pointed := false
var _still := false
static var _cut := {}


func _ready() -> void:
	name = "BookStage"
	process_mode = Node.PROCESS_MODE_ALWAYS
	book.rotation_degrees.x = -TILT
	add_child(book)
	book.position = Vector3(0, 0.24, 0)
	book.left.rotation.y = FLAT
	book.right.rotation.y = -FLAT
	var art := VoxelArt.make(Model.ART)
	_rest = Node3D.new()
	add_child(_rest)
	Model._take(art, "rest", _rest)
	art.free()
	_still = book._still
	eye.fov = 46.0
	add_child(eye)


func open(pages: View) -> void:
	view = pages
	port.transparent_bg = true
	port.disable_3d = true
	port.gui_embed_subwindows = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var high: float = get_viewport().get_visible_rect().size.y
	view.sharp = clampf(high / 1080.0 * 1.25, 1.0, 2.5)
	port.size = Vector2i((Vector2(1440, 800 + View.HEAD) * view.sharp).ceil())
	add_child(port)
	for side in 2:
		_hinge(side).add_child(_shade(side))
	view.filled.connect(_build)
	port.add_child(view)
	_ink = StandardMaterial3D.new()
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.albedo_texture = port.get_texture()
	_ink.roughness = 1.0
	_ink.metallic_specular = 0.0
	_ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR


## The book opened for a reader, as the session asks for it: on the academy's lectern when he stands there, else held up before his
## eyes wherever he is, with the light of his wand on it. Returns the view; when that goes, the book goes with it.
static func read(place: Node, in_course: bool) -> View:
	var pages := View.new()
	pages.in_course = in_course
	var s := new()
	var was := place.get_viewport().get_camera_3d()
	place.add_child(s)
	s.open(pages)
	var hub := place as AcademyHub
	if hub != null and hub.book_open:
		s.global_transform = hub.lectern_rest()
		hub.lying_book.hide()
		pages.tree_exiting.connect(hub.lying_book.show)
	else:
		s._rest.hide()
		if was != null:
			s.global_transform = was.global_transform.orthonormalized() * (s.global_transform.affine_inverse() * s.look()).affine_inverse()
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.80, 0.58)
		lamp.light_energy = 0.55
		lamp.omni_range = 1.6
		lamp.position = Vector3(0.25, 0.62, 0.55)
		s.add_child(lamp)
	s.eye.global_transform = s.look()
	if was != null:
		pages.tree_exiting.connect(func() -> void:
			if is_instance_valid(was):
				was.current = true)
		if hub != null and hub.book_open and not s._still:
			var goal := s.eye.global_transform
			s.eye.global_transform = was.global_transform
			var tw := s.create_tween()
			tw.tween_property(s.eye, "global_transform", goal, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	s.eye.current = true
	pages.tree_exiting.connect(s.queue_free)
	return pages


## Where the reader's eye is, looking square at the pages: the book takes `share` of the picture's height.
func look(share := 0.80, aside := ASIDE) -> Transform3D:
	var n := book.global_basis.z.normalized()
	var mid := book.global_position - book.global_basis.y * 0.004 - book.global_basis.x * 0.022
	var far := 0.48 / share * 0.5 / tan(deg_to_rad(eye.fov * 0.5))
	var from := mid + (n - Vector3.UP * 0.06).normalized() * far + book.global_basis.x * aside
	return Transform3D(Basis.looking_at(mid - from, Vector3.UP), from)


# ------------------------------------------------------------------------------------------------ cutting the page

static func side_of(r: Rect2) -> int:
	return 0 if r.get_center().x < 720.0 else 1


## A point of the sheet on its leaf, in the hinge's space.
static func spot(p: Vector2, side: int) -> Vector3:
	return Vector3((p.x - MID[side].x) * U + (LEAF if side == 1 else -LEAF), (MID[side].y - p.y) * U, 0)


## The light on a leaf: it falls off toward the spine in steps, and the outer upper corner is the warmest place.
static func _shade(side: int) -> MeshInstance3D:
	var size_ := Vector2(0.335, Model.PAGE.y - 0.010)
	var cells := Vector2i((size_ / 0.005).round())
	var im := Image.create(cells.x, cells.y, false, Image.FORMAT_RGBA8)
	for y in cells.y:
		for x in cells.x:
			var far := (x + 0.5) / cells.x if side == 1 else 1.0 - (x + 0.5) / cells.x          # from the spine
			var grain := (fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0) - 0.5) * 0.05
			var dark := 0.34 * pow(clampf(1.0 - far / 0.55, 0.0, 1.0), 1.7) + 0.10 * pow((y + 0.5) / cells.y, 3.0)
			var warm := 0.30 * clampf(1.0 - Vector2((1.0 - far) * 0.9, (y + 0.5) / cells.y).length() / 0.8, 0.0, 1.0)
			dark = snappedf(clampf(dark + grain, 0.0, 1.0), 0.025)
			im.set_pixel(x, y, Color(Color("5a2c14"), dark) if dark > warm else Color(Color("fff0c4"), snappedf(maxf(warm + grain, 0.0), 0.025)))
	var quad := QuadMesh.new()
	quad.size = size_
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = ImageTexture.create_from_image(im)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.render_priority = -1
	var node := MeshInstance3D.new()
	node.name = "Light"
	node.mesh = quad
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(0.1805 * (1.0 if side == 1 else -1.0), 0, 0.0003)
	return node


func _hinge(side: int) -> Node3D:
	return book.left if side == 0 else book.right


func _build() -> void:
	for p in _pieces:
		p.queue_free()
	_pieces.clear()
	_boards.clear()
	_big = null
	var lying := [[], []]                          # the letters on the paper, leaf by leaf: [rect, height]
	var high := []                                 # [rect, height] of every board
	var owned := {}
	for s: Dictionary in view.solids:
		if s.kind == "sign":
			_warm(s.cloths, s.rect.size, s.small)
	for s: Dictionary in view.solids:
		var side := side_of(s.rect)
		if s.kind in ["row", "tab"]:
			side = side_of(s.rect)
		var node := Node3D.new()
		_hinge(side).add_child(node)
		_pieces.append(node)
		var up := _cut_out(s, node, side)
		high.append([s.rect, up, node])
		if s.has("node"):
			var b: Button = s.node
			owned[b] = true
			_boards.append({"node": node, "button": b, "up": 0.0})
			if b.text.strip_edges() != "":
				node.add_child(_words([[Rect2(b.position, b.size).grow(4), up]], side))
	for c in view.sheet.get_children():
		if not c is Control or not (c as Control).visible or owned.has(c) or c.is_queued_for_deletion():
			continue
		var r := Rect2((c as Control).position, (c as Control).size)
		var z := 0.0
		var rides: Node3D = null
		for i in high.size():
			var row: Array = high[i]
			if (row[0] as Rect2).has_point(r.get_center()):
				z = maxf(z, row[1])
				if view.solids[i].has("part"):
					rides = row[2]
		if rides != null:
			rides.add_child(_words([[r.grow(3), z]], side_of(r)))
			continue
		lying[side_of(r)].append([r.grow(3), z])
	for r in view.flats:
		lying[side_of(r)].append([r, 0.0])
	for side in 2:
		if not lying[side].is_empty():
			var q := _words(lying[side], side)
			_hinge(side).add_child(q)
			_pieces.append(q)


	for near: Array in view.near():
		_warm(near[0], near[1], near[2])


static func _warm(all: Array, size_: Vector2, small: bool) -> void:
	var cell := View.SMALL_CELL if small else FINE
	Cloth.warm(all, "list" if small else "page", -1, View.cells(size_, cell), {"cell": cell})


## Pieces of the view's picture, each at the height of what it is written on.
func _words(rows: Array, side: int) -> MeshInstance3D:
	var whole := Vector2(1440, 800 + View.HEAD)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: Array in rows:
		var r: Rect2 = row[0]
		for k in [0, 1, 2, 0, 2, 3]:
			var p := r.position + r.size * ([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][k] as Vector2)
			st.set_normal(Vector3.BACK)
			st.set_uv((p + Vector2(0, View.HEAD)) / whole)
			st.add_vertex(spot(p, side) + Vector3(0, 0, row[1] + 0.0006))
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _ink
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Cuts one thing out and lays it on its leaf. Returns how high its face lies over the paper.
func _cut_out(s: Dictionary, to: Node3D, side: int) -> float:
	var r: Rect2 = s.rect
	var cell := FINE
	var stuff := "wood"
	var key := "%s %s" % [s.kind, r.size]
	var off: bool = s.has("node") and (s.node as Button).disabled
	match s.kind:
		"sign": return _cloth(s, spot(r.position, side), to)
		"row": key += " %s" % s.chosen
		"tag", "post", "cloth": key += " " + (s.tone as Color).to_html()
		"tab": key += " " + s.dye
		"ribbon": return _hang(s, to)
		"loose":
			cell = 0.00066
			stuff = "cloth"
			key += " %s" % [s.cloths]
	key += " %s" % off
	var w := roundi(r.size.x * U / cell)
	var h := roundi(r.size.y * U / cell)
	var at := spot(r.position, side)
	at = (at / cell).round() * cell
	if not _cut.has(key):
		_cut[key] = _carve(s, w, h, off)
	var made: Array = _cut[key]
	if made[0] != null:
		var node := MeshInstance3D.new()
		node.mesh = made[0]
		node.material_override = VoxelArt.material("%s@%s" % [stuff, cell * 100.0])
		if s.kind == "loose":
			at = spot(r.position + Vector2(r.size.x - 3.0, 38.0), side)
		node.position = at + Vector3(0, 0, Z0 + (3.0 * FINE if s.get("raised", false) else 0.0))
		to.add_child(node)
	return made[1] * cell


## The spell itself: the large one is made of things that stand up, the small ones in the list are one still piece.
func _cloth(s: Dictionary, at: Vector3, to: Node3D) -> float:
	var cell := View.SMALL_CELL if s.small else FINE
	var cloth := Cloth.new()
	to.add_child(cloth)
	cloth.position = at + Vector3(0, 0, Z0 + (3.0 * FINE if s.get("raised", false) else 0.0))
	cloth.dress(s.cloths, "list" if s.small else "page", -1, View.cells(s.rect.size, cell), {"cell": cell})
	if not s.small and s.get("moves", true):
		_big = cloth
		_big_rect = s.rect
		var key := "%s" % [s.cloths.map(func(c: Dictionary) -> String: return c.key)]
		if key != _shown and not _still:
			cloth.begin()
		_shown = key
	return 2.0 * cell


## [mesh, how many cells high its face is].
func _carve(s: Dictionary, w: int, h: int, off: bool) -> Array:
	var r := Relief.new(w, h, FINE)
	match s.kind:
		"row":
			if not s.chosen:
				for x in range(6, w - 6):
					if x % 8 < 5:
						r.rect(x, h - 1, 1, 1, 1, Color("c99e69"), 0.05)
				return [r.mesh(), 0]
			_board(r, Color("e6bf82"), Paint.FRAME, 3, 2, 0.05)
			return [r.mesh(), 3]
		"board":
			_board(r, Color("dcc294") if off else WALNUT, Color("c9a878") if off else Paint.DARK, 2 if off else 5, 2)
			return [r.mesh(), 2 if off else 5]
		"main":
			_board(r, Paint.ARROW, Color("8a4a30"), 6, 3, 0.04)
			for x in [8, w - 12]:
				r.rect(x, h / 2 - 2, 4, 4, 7, Paint.DARK, 0.03)
			return [r.mesh(), 6]
		"tag":
			_board(r, s.tone, Paint.DARK, 4, 2, 0.035)
			return [r.mesh(), 4]
		"cloth":
			_board(r, s.tone, Paint.FRAME, 3, 2, 0.05)
			return [r.mesh(), 3]
		"post":
			_board(r, s.tone, Paint.DARK, 4, 2, 0.035)
			for y in h:          # (sawn to a point, as on a signpost)
				var cut := roundi(absf(y + 0.5 - h * 0.5) / (h * 0.5) * 17.0)
				for x in range(w - cut, w):
					r.high[x + w * y] = 0
				for x in range(maxi(0, w - cut - 3), w - cut):
					r.put(x, y, 3, Paint.DARK)
			return [r.mesh(), 4]
		"title":          # (a row of stitches under the name: here one can write)
			for x in range(w / 2 - 56, w / 2 + 56):
				if posmod(x, 8) < 5:
					r.rect(x, h - 4, 1, 1, 1, Color("c99e69"), 0.05)
			return [r.mesh(), 0]
		"tab":
			var dye := Color(s.dye)
			r.rect(0, 0, w, h, 3, dye, 0.07)
			for x in range(3, w - 3):
				if x % 8 < 5:
					r.rect(x, 4, 1, 2, 4, Paint.TRIM, 0.04)
					r.rect(x, h - 6, 1, 2, 4, Paint.TRIM, 0.04)
			if s.get("tail", false):
				for y in h:
					var deep := 14 - absi(y * 2 - (h - 1)) * 14 / h
					for x in range(w - maxi(deep, 0), w):
						r.high[x + w * y] = 0
			return [r.mesh(), 3]
		"write":
			r.rect(0, 0, w, h, 1, Color("e8cf9f"), 0.03)
			r.rect(0, h - 3, w, 3, 3, Color("84442f"), 0.05)
			return [r.mesh(), 1]
		"loose":
			return [Model.ribbon(s.cloths, 116, 0.00066, Vector2i(116, 50)), 3]
	return [null, 0]


## A painted board with its frame.
static func _board(r: Relief, paint: Color, edge: Color, level: int, thick: int, mix := 0.06) -> void:
	r.rect(0, 0, r.w, r.h, level - 1, edge, mix, Vector2i(11, 2))
	r.rect(thick, thick, r.w - thick * 2, r.h - thick * 2, level, paint, mix, Vector2i(14, 4))


## A place for a ribbon at the leaf's edge, and the ribbon in it.
func _hang(s: Dictionary, to: Node3D) -> float:
	var y := spot(s.rect.get_center(), 0).y
	if s.cloths.is_empty():
		if not _cut.has("slit"):
			var r := Relief.new(8, 20)
			r.rect(0, 0, 8, 20, 4, Paint.FRAME, 0.06)
			r.rect(3, 3, 2, 14, 1, Paint.INK, 0.03)
			_cut["slit"] = r.mesh(Vector3(-4, 10, 0) * Relief.CELL)
		var node := MeshInstance3D.new()
		node.mesh = _cut["slit"]
		node.material_override = VoxelArt.material("wood@0.25")
		node.position = Vector3(-0.380, y, -0.0305)
		to.add_child(node)
		return 0.0
	var key := "hung %s" % [s.cloths]
	if not _cut.has(key):
		_cut[key] = Model.ribbon(s.cloths, 24, 0.001, Vector2i(126, 54), {"hidden": 12}, 8, 13.0)
	var node := MeshInstance3D.new()
	node.mesh = _cut[key]
	node.material_override = VoxelArt.material("cloth@0.1")
	node.position = Vector3(-0.358 if s.out else -0.346, y, -0.012)
	to.add_child(node)
	return 0.0


# ------------------------------------------------------------------------------------------------ living

func _process(dt: float) -> void:
	for row in _boards:          # (a board one points at comes up, one that is pressed goes in)
		var b: Button = row.button
		if not is_instance_valid(b) or b.disabled:
			continue
		var goal := -0.0035 if b.button_pressed or b.is_pressed() else (0.003 if b.is_hovered() else 0.0)
		row.up = goal if _still else move_toward(row.up, goal, dt * 0.05)
		(row.node as Node3D).position.z = row.up
	_lay(dt)


## The signs stand up in the order of the hand; when the last of them drops, everything on the leaf jumps one cell.
func _lay(dt: float) -> void:
	if not is_instance_valid(_big):
		return
	for piece: int in _big.tick(dt):
		landed.emit(piece)
		if not _big.moving():
			_hop = 1.0
	if _hop > 0.0:
		_hop = maxf(0.0, _hop - dt / 0.09)
		book.right.position.z = FINE * sin(_hop * PI)


func show_again() -> void:
	if is_instance_valid(_big) and not _still and not _big.moving():
		_big.begin()


func _input(e: InputEvent) -> void:
	if view == null or not is_instance_valid(view):
		return
	if e is InputEventMouse:
		var p := find(e.position)
		var there: bool = is_instance_valid(_big) and _big_rect.has_point(p)
		if there and not _pointed:
			show_again()
		_pointed = there
		if p == Vector2.INF:
			p = Vector2(-50, -50)
		var copy := e.duplicate() as InputEventMouse
		copy.position = (p + Vector2(0, View.HEAD)) * view.sharp
		copy.global_position = copy.position
		port.push_input(copy, true)
		get_viewport().set_input_as_handled()
	elif e is InputEventKey:
		port.push_input(e, true)
	elif e is InputEventJoypadButton:
		if e.pressed and view.has_method("take_pad"):
			view.take_pad()
		port.push_input(e, true)


## The point of the sheet under a point of the screen.
func find(at: Vector2) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2.INF
	for side in 2:
		var hinge := _hinge(side)
		var q: Variant = Plane(hinge.global_basis.z.normalized(), hinge.global_position + hinge.global_basis.z * 0.004).intersects_ray(
			cam.project_ray_origin(at), cam.project_ray_normal(at))
		if q == null:
			continue
		var l := hinge.to_local(q)
		if (side == 0 and l.x <= 0.0 and l.x > -0.52) or (side == 1 and l.x >= 0.0 and l.x < 0.52):
			return Vector2((l.x + (LEAF if side == 0 else -LEAF)) / U, -l.y / U) + MID[side]
	return Vector2.INF
