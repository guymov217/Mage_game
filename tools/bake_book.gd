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
		"book": func() -> void: await _shoot("open_book", Cells.book(6), Vector3(124, 70.5, 9), 8, 0.62, 15, 90),
		"desk": func() -> void: await _shoot("desk", Cells.desk(330, 200), Vector3(165, 100, 1), 0, 0.0, 15, 84, 1.0),
		"ring": func() -> void: await _shoot("ring", Cells.ring(22), Vector3(27.5, 27.5, 0), 4, 0.40, 4),
		"field": func() -> void:
			var v: RefCounted = Cells.plate(26, 26, 1, Color("fdf1d3"), Cells.GOLD_DARK, Cells.PAPER_LINE, 0, 1, 2)
			for x: int in [0, 25]:          # (brass at its corners)
				for y: int in [0, 25]:
					for k in 4:
						v.block(Vector3i(absi(x - k), y, 0), Vector3i(absi(x - k), y, 1), Cells.GOLD, 0.03)
						v.block(Vector3i(x, absi(y - k), 0), Vector3i(x, absi(y - k), 1), Cells.GOLD, 0.03)
					v.put(x, y, 2, Cells.GOLD_LIGHT, 0.0)
			await _shoot("field", v, Vector3(13, 13, 0), 3, 0.30, 4),
		"card": func() -> void: await _shoot("card", Cells.plate(18, 14, 1, Color("fdf1d3"), Cells.PAPER_LINE), Vector3(9, 7, 0), 3, 0.30, 4),
		"brass": func() -> void: await _shoot("button_brass", _brass(), Vector3(12, 5, 0), 3, 0.5, 4),
		"tab": func() -> void: await _shoot("button_tab", Cells.plate(24, 11, 2, Cells.TEAL, Cells.TEAL_DARK, Cells.GOLD, 3, 1, 1), Vector3(12, 5.5, 0), 3, 0.45, 4),
		"slip": func() -> void: await _shoot("button_slip", Cells.plate(24, 10, 2, Cells.CREAM, Color("b98a5c")), Vector3(12, 5, 0), 3, 0.45, 4),
		"entry": func() -> void: await _shoot("entry", Cells.plate(24, 15, 1, Color("f8dca0"), Color("e3b56c"), Color(0, 0, 0, 0), 0, 2), Vector3(12, 7.5, 0), 3, 0.30, 3),
		"focus": func() -> void: await _shoot("focus", _frame(24, 12), Vector3(12, 6, 0), 3, 0.5, 3),
		"slit": func() -> void: await _shoot("slit", Cells.slit(13), Vector3(2.5, 6.5, 0), 3, 0.4, 3),
		"hand": _hand,
	}
	for key: String in all:
		if only.is_empty() or key in only:
			await all[key].call()
	quit()


func _brass() -> RefCounted:
	var v := Cells.plate(24, 10, 3, Cells.GOLD, Cells.GOLD_DARK)
	for x: int in [2, 21]:
		for y: int in [4, 5]:
			v.put(x, y, 3, Cells.GOLD_LIGHT, 0.0)
	for x in range(1, 23):
		v.put(x, 1, 2, Cells.GOLD_LIGHT, 0.0)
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
	var spine: RefCounted = Cells.new(6, cut.tall, 3)
	for y: int in cut.tall:
		for x in 6:
			var band := y in [1, 2, 12, 23, 34, 44, 45]
			spine.block(Vector3i(x, y, 0 if band else 1), Vector3i(x, y, 2), (Cells.GOLD_DARK if band else Cells.COVER_DARK), 0.05)
	ResourceSaver.save(spine.mesh(Vector3(3, mid.y, 3)), OUT + "hand_spine.res", ResourceSaver.FLAG_COMPRESS)
	var leaf: RefCounted = Cells.new(36, 41, 1)
	leaf.block(Vector3i.ZERO, Vector3i(35, 40, 0), Cells.PAPER, 0.012)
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
	env.environment.ambient_light_color = Color("8f98c0")          # (night from everywhere, a warm lamp from the upper left)
	env.environment.ambient_light_energy = 0.62
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_view.add_child(env)
	var lamp := DirectionalLight3D.new()
	lamp.light_color = Color("fff3dc")
	lamp.light_energy = 1.10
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
