extends SubViewport
## One tiny, isolated stage for both F2 title medallions. The picker owns
## the clock, including during pause. No hit tests, lighting or match state.
const Art := preload("res://scripts/duel/school_fx.gd")
const Spring := preload("res://scripts/duel/spring_pair.gd")
const SpringArt := preload("res://scripts/duel/spring_pair_art.gd")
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
	if ids == ["alchemy", "levitation"] or ids == ["levitation", "alchemy"]:
		impact = spring_sample(stage, ids[0] == "levitation")
	else:
		impact = Art.Impact.play(stage, Vector3(1.335, -0.23, 0), ids[0], ids[1] if ids.size() == 2 else "", 1.0, 0.94)
		impact.set_process(false)
	sample = -1
	elapsed = 0.0
	advance(0.0)


# Show the actual armed device as a still. Keep its direction cues
# inside the second card, away from the pen's flick.
static func spring_sample(parent: Node3D, hanging: bool) -> SpringArt:
	var model := SpringArt.new()
	parent.add_child(model)
	var cell := float(Tuning.value("lab.alchemy_floor").cell_m)
	var anchor := Vector3(1.335, 0.0 if hanging else -0.12, 0.0)
	model.setup(anchor, hanging, Vector3(0.68, 0, -0.74).normalized(), Spring.RADIUS, cell, true)
	if hanging:
		model.scale = Vector3.ONE * 0.94
	else:
		var radius := Tuning.f("alchemy.disc_m")
		var n := ceili(radius / cell)
		var tiles := PackedVector3Array()
		for x in range(-n, n + 1):
			for z in range(-n, n + 1):
				var offset := Vector3(x, 0, z) * cell
				if offset.length_squared() <= radius * radius:
					tiles.append(anchor + offset)
		model.show_tiles(tiles)
		model.rotation.x = deg_to_rad(9.0)
		model.scale = Vector3(0.67, 1.32, 0.67)
	model.wind(1.0)
	return model


func advance(delta: float) -> void:
	if impact is SpringArt and sample >= 0:
		return
	elapsed += delta
	if sample == int(elapsed * 24.0):
		return
	sample = int(elapsed * 24.0)
	for i in models.size():
		var x := 0.0 if models.size() == 1 else (-0.46 if i == 0 else 0.55)
		models[i].position = Vector3(-1.335 + x, sin(elapsed * 3.1 + i * PI) * 0.075, 0)
		models[i].rotation.y = sin(elapsed * 1.9 + i) * 0.47
		models[i].scale = Vector3.ONE * (0.143 if models.size() == 1 else (0.111 if i == 0 else 0.089))
	if not impact is SpringArt:
		impact.render(0.43 - 0.17 * cos(elapsed * 3.1))
	render_target_update_mode = SubViewport.UPDATE_ONCE
