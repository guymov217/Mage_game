extends SceneTree
## Bakes the spellbook's cells (scripts/ordan/book/book_cells.gd) in the engine: pictures for the page and meshes for the hand, in
## art/book/. Every thing stands before the same slightly tilted eye in the same light, so that plates and ring belong to the book.
##   <godot> --path . -s tools/bake_book.gd -- [name ...]          (needs a window; then --import)
const Cells := preload("res://scripts/ordan/book/book_cells.gd")
const OUT := "res://art/book/"
const CELL := 6.0                                  # page units
const SHARP := 1.5                                 # pixels per unit
const TILT := 0.28                                 # the eye looks up from the page's foot by this angle: lower faces are seen
var _view: SubViewport
var _eye: Camera3D
var _node: MeshInstance3D


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	_stand()
	var only := OS.get_cmdline_user_args()
	var all := {
		"book": func() -> void: await _shoot("open_book", Cells.book(6), Vector3(124, 70.5, 9), 8, 0.70, 18, 90),
		"desk": func() -> void: await _shoot("desk", Cells.desk(330, 200), Vector3(165, 100, 1), 0, 0.0, 15, 84, 1.0),
		"field": func() -> void: await _shoot("field", Cells.niche(45, 44, 12, 3, true), Vector3(22.5, 22, 6), 3, 0.45, 4),
		"card": func() -> void: await _shoot("card", Cells.niche(15, 15, 4, 1, false, 3), Vector3(7.5, 7.5, 4), 3, 0.35, 3),
		"strip": func() -> void: await _shoot("strip", _strip(), Vector3(12, 5, 1), 3, 0.0, 3),
		"brass": func() -> void: await _shoot("button_brass", _slab(24, 10, Color("57452f"), Cells.GOLD, Cells.GOLD_LIGHT), Vector3(12, 5, 0), 3, 0.5, 4),
		"tab": func() -> void: await _shoot("button_tab", _slab(24, 11, Cells.ENAMEL, Cells.GOLD_DARK, Cells.GOLD), Vector3(12, 5.5, 0), 3, 0.45, 4),
		"slip": func() -> void: await _shoot("button_slip", _slab(24, 10, Color("2b3058"), Color("7d7a98"), Cells.MARBLE), Vector3(12, 5, 0), 3, 0.45, 4),
		"entry": func() -> void: await _shoot("entry", _slab(24, 15, Color("4c3f45"), Cells.GOLD_DARK, Cells.GOLD_LIGHT), Vector3(12, 7.5, 0), 3, 0.40, 3),
		"focus": func() -> void: await _shoot("focus", _frame(24, 12), Vector3(12, 6, 0), 3, 0.5, 3),
		"slit": func() -> void: await _shoot("slit", Cells.slit(13), Vector3(2.5, 6.5, 0), 3, 0.4, 3),
		"hand": _hand,
	}
	for key: String in all:
		if only.is_empty() or key in only:
			await all[key].call()
	quit()


## A slab let into the wall: one cell of edge, a brighter cell in each corner.
func _slab(w: int, h: int, c: Color, edge: Color, stud: Color) -> RefCounted:
	var v: RefCounted = Cells.new(w, h, 3)
	for y in h:
		for x in w:
			var ex := mini(x, w - 1 - x)
			var ey := mini(y, h - 1 - y)
			if ex + ey == 0:
				continue
			var rim := ex == 0 or ey == 0
			for z in 2 if rim else 1:
				v.put(x, y, z, edge if rim else c, 0.0)
			if ex + ey == 1 or ex == 1 and ey == 1:
				v.put(x, y, 1, stud, 0.0)
	return v


## A shallow dark band in the wall.
func _strip() -> RefCounted:
	var v: RefCounted = Cells.new(24, 10, 2)
	for y in 10:
		for x in 24:
			var ex := mini(x, 23 - x)
			var ey := mini(y, 9 - y)
			if ex + ey == 0:
				continue
			v.put(x, y, 0, Cells.DEEP, 0.0)
			if ex == 0 or ey == 0:
				v.put(x, y, 1, Cells.MARBLE_DARK if y == 9 else Cells.JOINT, 0.0)
	return v


func _frame(w: int, h: int) -> RefCounted:
	var v: RefCounted = Cells.new(w, h, 3)
	for y in h:
		for x in w:
			var near := mini(mini(x, w - 1 - x), mini(y, h - 1 - y))
			if near == 0 and mini(x, w - 1 - x) + mini(y, h - 1 - y) > 0:
				v.block(Vector3i(x, y, 0), Vector3i(x, y, 1), Cells.CREAM, 0.0)
	return v


## The three pieces of the book in the hand: left, right, spine. Their zero is the spine's middle, where the leaves lie open.
func _hand() -> void:
	var cut: Dictionary = Cells.CUTS[18]
	var mid := Vector3(0, cut.tall * 0.5, cut.page)
	ResourceSaver.save(Cells.half(18, -1).mesh(Vector3(cut.half, mid.y, mid.z)), OUT + "hand_left.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(Cells.half(18, 1).mesh(mid), OUT + "hand_right.res", ResourceSaver.FLAG_COMPRESS)
	var spine: RefCounted = Cells.new(6, cut.tall, 5)
	for y: int in cut.tall:
		for x in 6:
			var band := posmod(y - 4, 12) < 4
			spine.block(Vector3i(x, y, 0 if band else 1), Vector3i(x, y, 3), (Cells.GOLD if band else Cells.ENAMEL_DARK), 0.05)
			if band and x in [1, 2, 3, 4]:
				spine.put(x, y, 4, Cells.GOLD_LIGHT if posmod(y - 4, 12) == 1 else Cells.GOLD, 0.05)
	ResourceSaver.save(spine.mesh(Vector3(3, mid.y, 4)), OUT + "hand_spine.res", ResourceSaver.FLAG_COMPRESS)
	var leaf: RefCounted = Cells.new(36, 41, 1)
	for y in 41:
		for x in 36:
			leaf.put(x, y, 0, Cells.wall(x, y, Cells.CUTS[18].brick), 0.03)
	ResourceSaver.save(leaf.mesh(Vector3(0, 20.5, 0.5)), OUT + "hand_leaf.res", ResourceSaver.FLAG_COMPRESS)
	for key in ["left", "right", "spine", "leaf"]:
		print("BAKED hand_", key, " ", (load(OUT + "hand_%s.res" % key) as ArrayMesh).surface_get_array_len(0), " corners")


func _stand() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_8X
	_view.positional_shadow_atlas_size = 4096
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("949ccc")          # (night from everywhere, the moon from the upper left; the lamps are painted into the cells)
	env.environment.ambient_light_energy = 0.62
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_view.add_child(env)
	var lamp := DirectionalLight3D.new()
	lamp.light_color = Color("eef0ff")
	lamp.light_energy = 0.95
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.02
	lamp.shadow_normal_bias = 0.4
	lamp.shadow_blur = 0.6
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 400.0
	lamp.look_at_from_position(Vector3(-0.62, 0.72, 1.0), Vector3.ZERO)
	_view.add_child(lamp)
	_eye = Camera3D.new()
	_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	_eye.near = 1.0
	_eye.far = 400.0
	_view.add_child(_eye)
	_node = MeshInstance3D.new()
	_node.material_override = ShaderMaterial.new()
	_node.material_override.shader = load("res://art/shaders/book/cells.gdshader")
	_node.scale = Vector3(1, 1.0 / cos(TILT), 1)          # (the tilt must not make the page lower: what is written on it is laid out flat)
	_view.add_child(_node)


## `middle` is the cell that comes to the picture's middle; `rim` cells are left free all round; fall: how dark its shadow is.
func _shoot(key: String, cells: RefCounted, middle: Vector3, rim: int, fall: float, soft: float, quality := 92, sharp := SHARP) -> void:
	var px := CELL * sharp
	var across := Vector2(maxf(middle.x, cells.size.x - middle.x) * 2.0 + rim * 2, maxf(middle.y, cells.size.y - middle.y) * 2.0 + rim * 2)
	_view.size = Vector2i((across * px).round())
	_eye.size = _view.size.y / px
	_node.mesh = cells.mesh(middle, false)
	var away := Vector3(0, -sin(TILT), cos(TILT))
	_eye.look_at_from_position(away * 150.0, Vector3.ZERO)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := _view.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	if fall > 0.0:
		im = _with_shadow(im, Vector2i(roundi(0.35 * soft * sharp), roundi(0.55 * soft * sharp)), soft * sharp, fall)
	im.save_webp(OUT + key + ".webp", true, quality / 100.0)
	print("BAKED ", key, " ", im.get_size(), " ", FileAccess.get_file_as_bytes(OUT + key + ".webp").size() / 1024, " KB")


## Its shadow on whatever it lies on, under it.
func _with_shadow(im: Image, off: Vector2i, soft: float, fall: float) -> Image:
	var size := im.get_size()
	var dark := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	dark.fill(Color(0.05, 0.02, 0.07, 0.0))
	var black := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	black.fill(Color(0.05, 0.02, 0.07, fall))
	dark.blit_rect_mask(black, im, Rect2i(Vector2i.ZERO, size), off)
	var small := (Vector2(size) / maxf(1.0, soft * 0.5)).ceil()
	dark.resize(int(small.x), int(small.y), Image.INTERPOLATE_BILINEAR)
	dark.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	dark.blend_rect(im, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	return dark
