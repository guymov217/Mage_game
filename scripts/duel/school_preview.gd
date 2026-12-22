extends SubViewport
## One tiny, isolated stage for both F2 title medallions. The picker owns
## the clock, including during pause. No hit tests, lighting or match state.
const Art := preload("res://scripts/duel/school_fx.gd")
var stage := Node3D.new()
var _cards: Array[TextureRect] = []
var models: Array[VoxelShape] = []
var impact: Node3D
var elapsed := 0.0
var sample := -1
var selected := []


func install(page: Control) -> void:
	size = Vector2i(512, 192)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	page.add_child(self)
	add_child(stage)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = 5.34
	cam.position = Vector3(0, 3, 9)
	cam.look_at(Vector3.ZERO)
	cam.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.94
	cam.environment = env
	for i in 2:
		var region := AtlasTexture.new()
		region.atlas = get_texture()
		region.region = Rect2(256 * i, 0, 256, 192)
		var card := TextureRect.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.texture = region
		card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card.size = Vector2(128, 96)
		card.position = Vector2(234 + i * 1004, 7)
		page.add_child(card)
		_cards.append(card)


# The lesson button takes the old right medallion's place. Keep both the
# projectile and impact visible, in order, on the other side of the title.
func compact_header(compact: bool) -> void:
	for i in _cards.size():
		_cards[i].position.x = 134 + i * 200 if compact else 234 + i * 1004


func choose(choices: Array) -> void:
	if choices == selected:
		return
	selected = choices.duplicate()
	for model in models:
		model.free()
	models.clear()
	if is_instance_valid(impact):
		impact.free()
	var ids := []
	for symbol: String in choices:
		var id := GlyphBank.school_of(symbol)
		ids.append(id)
		var model := Art.Missile._form(id).make()
		stage.add_child(model)
		models.append(model)
	impact = Art.Impact.play(stage, Vector3(1.335, -0.23, 0), ids[0], ids[1] if ids.size() == 2 else "", 1.0, 0.94)
	impact.set_process(false)
	sample = -1
	elapsed = 0.0
	advance(0.0)


func advance(delta: float) -> void:
	elapsed += delta
	if sample == int(elapsed * 24.0):
		return
	sample = int(elapsed * 24.0)
	for i in models.size():
		var x := 0.0 if models.size() == 1 else (-0.46 if i == 0 else 0.55)
		models[i].position = Vector3(-1.335 + x, sin(elapsed * 3.1 + i * PI) * 0.075, 0)
		models[i].rotation.y = sin(elapsed * 1.9 + i) * 0.47
		models[i].scale = Vector3.ONE * (0.143 if models.size() == 1 else (0.111 if i == 0 else 0.089))
	impact.render(0.43 - 0.17 * cos(elapsed * 3.1))
	render_target_update_mode = SubViewport.UPDATE_ONCE
