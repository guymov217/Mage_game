extends Node3D
## The scene behind each Academy Ward. Geometry uses wall-local coordinates,
## +z going outwards. Nothing in the playable area has an invisible blocker:
## the floor is a painting of the physics plane, the rest is outside the Ward.
enum Surface { MASONRY, COPPER, LAMP, GLASS }
const Orchids := preload("res://scripts/ordan/maps/moon_orchids.gd")
const IRON := Color("30313d")
const OAK := Color("674536")
const PATINA := Color("447171")
const COPPER := Color("b26a45")
const GOLD := Color("d19b58")
const CANDLE := Color("f6b572")
const DUSK := Color("56576e")
const CREAM := Color("c4b9a2")
const FERN := Color("477052")
const GLASS := Color("8bc2c6")

var _rng := RandomNumberGenerator.new()
var _frame := Transform3D.IDENTITY
var _batches: Array = [[], [], [], []]


func dress(court: Courtyard, bounds: Rect2, id: String) -> void:
	var room := ["alchemy_lab", "greenhouse", "graveyard"].find(id)
	_light(room)
	_paving(court, bounds, room)
	if id == "greenhouse":
		_rig(court, bounds)
		if court.trial_room:
			_lesson(court)
	for i in 4:
		# Reseed opposite walls together. Variation in a gable or a row of
		# stained glass must never favour one end of a ranked duel.
		_rng.seed = 2633 + i % 2 + room * 97
		var half := bounds.size[i % 2] * 0.5
		var axis := Basis(Vector3.UP, float(i) * PI * 0.5)
		_frame = Transform3D(axis, axis * Vector3(0, 0, bounds.size[1 - i % 2] * 0.5))
		match id:
			"alchemy_lab": _workshop(half, i)
			"greenhouse":
				_conservatory(half, i)
				if court.trial_room:
					_blossom_arch(half, i)
			"graveyard": _necropolis(half, i)
		_flush(i)


func _paving(court: Courtyard, bounds: Rect2, room: int) -> void:
	var mat := _flagstones(bounds, room)
	# Party and team layouts can be assigned later in the same frame.
	_rondels.call_deferred(court, mat)


## Also used by the gallery, where the feed has no spawn markers.
func _flagstones(bounds: Rect2, room: int) -> ShaderMaterial:
	var mesh := PlaneMesh.new()
	mesh.size = bounds.size + Vector2(9, 9)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ordan/maps/garden_stones.gdshader")
	mat.set_shader_parameter("half_span", bounds.size.x * 0.5)
	mat.set_shader_parameter("hall", room)
	mesh.material = mat
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Flagstones"
	floor_mesh.mesh = mesh
	floor_mesh.position.y = -0.002
	floor_mesh.layers |= Fx.GROUND_LAYER
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)
	return mat


func _rondels(court: Courtyard, mat: ShaderMaterial) -> void:
	if not is_instance_valid(court):
		return
	var marks := PackedVector2Array()
	marks.resize(8)
	for i in mini(8, court.spawns.size()):
		var at: Vector3 = court.spawns[i].position
		marks[i] = Vector2(at.x, at.z)
	mat.set_shader_parameter("seats", marks)
	mat.set_shader_parameter("seat_count", mini(8, court.spawns.size()))


func _light(room: int) -> Environment:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var dome := ShaderMaterial.new()
	dome.shader = preload("res://scripts/ordan/maps/env_sky.gdshader")
	dome.set_shader_parameter("horizon", [Color("65617b"), Color("679596"), Color("795d8e")][room])
	dome.set_shader_parameter("moon_side", [Color("706585"), Color("81aeae"), Color("6575ac")][room])
	dome.set_shader_parameter("zenith", [Color("242138"), Color("22455d"), Color("171731")][room])
	dome.set_shader_parameter("cloud_color", [Color("4c4a60"), Color("566a70"), Color("403d60")][room])
	dome.set_shader_parameter("moon_radius_deg", 3.3 if room == 2 else 2.2)
	sky.sky_material = dome
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = [Color("e5c9bc"), Color("cccacc"), Color("acb9ea")][room]
	env.ambient_light_energy = [0.52, 0.60, 0.58][room]
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.52
	env.glow_hdr_threshold = 1.35
	env.fog_enabled = true
	env.fog_light_color = [Color("695366"), Color("788f88"), Color("55648c")][room]
	env.fog_density = [0.007, 0.009, 0.027][room]
	env.fog_sky_affect = 0.0
	if room == 2:
		env.fog_height = 0.42
		env.fog_height_density = 0.17
	world.environment = env
	add_child(world)
	add_child(make_moon(room))
	return env


## A gameplay light too. The headless arena uses exactly the same sky
## as its rendered counterpart without building skies, houses or props.
static func make_moon(room: int) -> DirectionalLight3D:
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation.x = [-0.87, -0.81, -0.56][room]
	moon.light_color = [Color("c6d4ff"), Color("fcdfbf"), Color("aac7ff")][room]
	moon.light_energy = [0.76, 0.88, 0.86][room]
	moon.shadow_enabled = true
	return moon


func _block(p: Vector3, size: Vector3, tint: Color, kind := Surface.MASONRY, axes := Basis.IDENTITY) -> void:
	var tr := _frame * Transform3D(axes.scaled_local(size), p)
	_batches[kind].append([tr, tint.srgb_to_linear()])


func _strut(a: Vector3, b: Vector3, width: float, tint: Color, kind := Surface.MASONRY) -> void:
	var along := a.direction_to(b)
	var lateral := along.cross(Vector3.UP if absf(along.y) < 0.98 else Vector3.FORWARD).normalized()
	var axes := Basis(lateral, along.cross(lateral), along)
	_block((a + b) * 0.5, Vector3(width, width, a.distance_to(b) + 0.018), tint, kind, axes)


## Shared mesh per surface and wall, so a camera looking out from a corner
## can cull the other three elevations. The scenic roof never shadows combat.
func _flush(side: int) -> void:
	for kind in _batches.size():
		var rows: Array = _batches[kind]
		if rows.is_empty():
			continue
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.86
		match kind:
			Surface.COPPER:
				mat.metallic = 0.35
				mat.roughness = 0.38
			Surface.LAMP:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			Surface.GLASS:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color = Color(1, 1, 1, 0.18)
				mat.roughness = 0.12
		var mesh := BoxMesh.new()
		mesh.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = rows.size()
		for i in rows.size():
			mm.set_instance_transform(i, rows[i][0])
			mm.set_instance_color(i, rows[i][1])
		var view := MultiMeshInstance3D.new()
		view.name = "Facade%d_%d" % [side, kind]
		view.multimesh = mm
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
		rows.clear()


## Lamp pairs mounted on opposite sides of each door.
func _lamp(at: Vector3, hue := CANDLE) -> void:
	_block(at, Vector3(0.31, 0.58, 0.31), hue, Surface.LAMP)
	for sign_x: float in [-1.0, 1.0]:
		_block(at + Vector3(0, sign_x * 0.33, 0), Vector3(0.45, 0.09, 0.45), IRON)
		_block(at + Vector3(sign_x * 0.16, 0, -0.16), Vector3(0.04, 0.59, 0.04), IRON)
	_block(at + Vector3.UP * 0.42, Vector3(0.28, 0.11, 0.28), GOLD, Surface.COPPER)
	var light := OmniLight3D.new()
	light.position = _frame * (at + Vector3.FORWARD * 0.42)
	light.light_color = hue
	light.light_energy = 3.4
	light.omni_range = 5.8
	add_child(light)


## Recessed doors and a tall central transom with stepped stone archivolts.
func _door(z: float, stone: Color, panes: Color) -> void:
	_block(Vector3(0, 1.68, z), Vector3(3.4, 3.4, 0.31), IRON)
	for s: float in [-1.0, 1.0]:
		_block(Vector3(s * 0.77, 1.6, z - 0.12), Vector3(1.50, 3.2, 0.12), OAK.darkened(0.21))
		for y: float in [0.5, 2.68]:
			_block(Vector3(s * 0.94, y, z - 0.22), Vector3(1.26, 0.12, 0.10), IRON)
		_block(Vector3(s * 0.23, 1.42, z - 0.22), Vector3(0.09, 0.28, 0.13), GOLD, Surface.COPPER)
		for j in 8:
			_block(Vector3(s * 1.84, j * 0.45 + 0.21, z), Vector3(0.42, 0.43, 0.75), stone.lightened(0.035 * (j % 3)))
		_block(Vector3(s * 1.84, 3.55, z), Vector3(0.61, 0.21, 0.9), stone)
	for j in 7:
		var width := 3.1 - 0.38 * j
		var y := 3.47 + j * 0.21
		_block(Vector3(0, y, z), Vector3(width, 0.215, 0.16), panes, Surface.LAMP)
		for s: float in [-1.0, 1.0]:
			_block(Vector3(s * (width * 0.5 + 0.21), y, z), Vector3(0.45, 0.22, 0.62), stone)
	for j in range(-3, 4):
		var h := 1.54 - absi(j) * 0.41
		_block(Vector3(j * 0.42, 3.32 + h * 0.5, z - 0.14), Vector3(0.065, h, 0.12), IRON)
	_block(Vector3(0, 4.94, z), Vector3(0.92, 0.35, 0.74), stone)


## The alchemists' pressure hall. Broad brick courses behind the duel
## lanes, a working still, valve wheels and a sample bench in each bay.
func _workshop(h: float, side: int) -> void:
	var brick := Color("795550")
	var wall := Color("483e49")
	_block(Vector3(0, 6, 2.80), Vector3(h * 2.0 + 5.5, 12.0, 0.6), wall)
	for j in 16:
		var step := 1.62
		var n := ceili((h + 2.1) / step)
		for i in range(-n, n + 1):
			var at := Vector3((i + 0.5 * (j % 2)) * step, 0.26 + j * 0.54, 2.52)
			var tone := brick.lerp(wall, _rng.randf_range(0.21, 0.56))
			_block(at, Vector3(step - 0.018, 0.524, 0.22), tone)
	for y: float in [0.27, 4.68, 8.63, 10.85]:
		_block(Vector3(0, y, 2.17), Vector3(h * 2 + 5.0, 0.28, 0.50), wall)
		_block(Vector3(0, y + 0.14, 2.10), Vector3(h * 2 + 5.0, 0.07, 0.70), COPPER, Surface.COPPER)
	_door(1.90, DUSK, Color("d9a875"))
	_wheel(Vector3(0, 6.90, 1.87), 1.39, true)
	var bays := maxi(2, roundi((h - 3.4) / 5.0))
	var span := (h - 3.1) / bays
	for s: float in [-1.0, 1.0]:
		for i in bays:
			var edge := 3.1 + float(i) * span
			var x := s * (edge + span * 0.5)
			var vat := (i + side) % 2 == 0
			_block(Vector3(s * edge, 5.52, 1.67), Vector3(0.46, 11.04, 1.24), IRON)
			for y: float in [0.33, 3.83, 4.42, 8.11, 9.36]:
				_block(Vector3(s * edge, y, 1.67), Vector3(0.69, 0.22, 1.54), COPPER, Surface.COPPER)
			_truss_window(x, span)
			if vat:
				_still(x, s)
			else:
				_bench(x, span)
			if i == 0 or i == bays - 1:
				_lamp(Vector3(s * edge, 3.12, 0.59))
		# Paired low pressure feed and high return pipe. The couplings
		# continue uninterrupted through successive buttresses.
		for line in 3:
			var y: float = [4.08, 8.87, 9.57][line]
			var w := 0.16 + line * 0.10
			var stain := COPPER if line != 1 else PATINA
			_block(Vector3(s * (h + 3.52) * 0.5, y, 0.95), Vector3(h - 1.49, w, w), stain, Surface.COPPER)
			for j in range(3, ceili(h), 2):
				_block(Vector3(s * j, y, 0.95), Vector3(0.19, w + 0.12, w + 0.12), GOLD, Surface.COPPER)
		_strut(Vector3(s * 3.1, 8.55, 1.56), Vector3(s * 1.29, 11.0, 1.56), 0.24, OAK)
	# Rafters over the distillery, open at the ridge for a moonlit vent.
	for i in range(-4, 5):
		var x := (h + 1.79) * i / 4.0
		var anchor := Vector3(x, 10.86, 1.86)
		var crown := Vector3(x * 0.22, 15.48, -h * 0.75)
		_strut(anchor, crown, 0.29, IRON)
		if absi(i) == 2:
			_strut(anchor + Vector3.DOWN * 2, anchor.lerp(crown, 0.32), 0.23, OAK)
	for k in range(8):
		var f := k * 0.095
		var d := (h + 2.0) * 0.096
		var width := (h + 2.0) * (1.0 - f)
		var z := 2.0 - d * k
		var y := lerpf(10.86, 15.48, (1.86 - z) / (1.86 + 0.75 * h))
		_block(Vector3(0, y + 0.21, z), Vector3(width * 2, 0.21, d + 0.034), wall)
		_block(Vector3(0, y + 0.10, z), Vector3(width * 2, 0.08, 0.16), COPPER, Surface.COPPER)


func _truss_window(x: float, span: float) -> void:
	var width := (span - 1.09) / 5.0
	for column in range(-2, 3):
		var h := 2.84 - absi(column) * 0.27
		var p := Vector3(x + column * width, 5.09 + h * 0.5, 2.25)
		_block(p, Vector3(width + 0.035, h + 0.24, 0.32), IRON)
		_block(p, Vector3(width - 0.068, h, 0.37), Color("587386") if column % 2 else Color("668193"), Surface.LAMP)
	for j: float in [5.81, 6.58]:
		_block(Vector3(x, j, 2.01), Vector3(span - 1.03, 0.074, 0.11), IRON)


func _still(x: float, side: float) -> void:
	# Broad hammered copper bulb, stepped neck, a water-jacketed gauge.
	var tones := [IRON, PATINA, COPPER, GOLD, COPPER, COPPER, COPPER, GOLD, COPPER, PATINA]
	var widths := [1.91, 2.06, 2.23, 2.32, 2.26, 2.13, 1.72, 1.19, 0.78, 0.53]
	for i in widths.size():
		var w: float = widths[i]
		var at := Vector3(x, 0.19 + i * 0.344, 1.48)
		var color: Color = tones[i]
		_block(at, Vector3(w, 0.347, w * 0.53), color, Surface.COPPER)
		_block(at, Vector3(w * 0.61, 0.35, w * 0.81), color, Surface.COPPER)
	_block(Vector3(x, 3.63, 1.48), Vector3(0.42, 0.62, 0.42), COPPER, Surface.COPPER)
	_block(Vector3(x, 3.92, 1.23), Vector3(0.46, 0.56, 0.92), GOLD, Surface.COPPER)
	_block(Vector3(x, 1.22, 0.52), Vector3(0.89, 1.14, 0.26), IRON)
	for j in 4:
		_block(Vector3(x, 0.91 + 0.20 * j, 0.367), Vector3(0.65, 0.13, 0.079), Color("e89257"), Surface.LAMP)
	var tube := Vector3(x + 1.39 * side, 1.99, 1.5)
	_block(tube, Vector3(0.36, 2.41, 0.34), Color("8bb9ad"), Surface.LAMP)
	for j: float in [-1.0, 1.0]:
		_block(tube + Vector3(-side * 0.3, j * 1.12, 0), Vector3(1.08, 0.26, 0.43), GOLD, Surface.COPPER)
	_wheel(Vector3(x + 0.92 * side, 2.36, 0.46), 0.35, false)


func _wheel(p: Vector3, r: float, instrument: bool) -> void:
	# The octagonal pressure gauge has radial tick marks and a single
	# needle. The smaller valves are open, with brass spokes.
	var n := 24 if instrument else 12
	if instrument:
		_block(p, Vector3(r * 1.83, r * 1.83, 0.32), IRON)
		_block(p, Vector3(r * 1.815, r * 1.815, 0.315), IRON, Surface.MASONRY, Basis(Vector3.BACK, PI / 4.0))
	for i in n:
		var a := TAU * i / n
		var axis := Basis(Vector3.BACK, a)
		var v := axis.y * r
		_block(p + v - Vector3.BACK * 0.19, Vector3(r * 6.5 / n, r * 0.14, r * 0.17), GOLD, Surface.COPPER, axis)
		if instrument:
			var tick := 0.19 if i % 3 == 0 else 0.085
			_block(p + v * 0.79 - Vector3.BACK * 0.19, Vector3(0.074, r * tick, 0.075), CANDLE, Surface.LAMP, axis)
		elif i % 2 == 1:
			_strut(p - Vector3.BACK * 0.19, p + v - Vector3.BACK * 0.19, 0.053, COPPER, Surface.COPPER)
	if instrument:
		_strut(p - Vector3.BACK * 0.25, p + Vector3(-0.62, 0.48, 0) * r - Vector3.BACK * 0.25, 0.085, CANDLE, Surface.LAMP)
	_block(p - Vector3.BACK * 0.24, Vector3.ONE * (0.23 if instrument else 0.13), COPPER, Surface.COPPER)


func _bench(x: float, span: float) -> void:
	var w := span - 1.07
	_block(Vector3(x, 1.94, 1.86), Vector3(w, 3.73, 0.42), IRON)
	_block(Vector3(x, 0.58, 1.41), Vector3(w, 1.16, 1.52), OAK)
	for i in range(5):
		var drawer := Vector3(x + (i - 2) * w * 0.193, 0.57, 0.57)
		_block(drawer, Vector3(w * 0.18, 0.89, 0.18), OAK.lightened(0.084))
		_block(drawer + Vector3(0, 0.29, -0.118), Vector3(0.26, 0.066, 0.084), GOLD, Surface.COPPER)
	var stains := [Color("6a8b83"), Color("bc8765"), Color("bd9c77"), Color("817396")]
	for row in 3:
		var y := 1.19 + row * 0.85
		_block(Vector3(x, y, 1.24), Vector3(w + 0.24, 0.13, 1.59 if row == 0 else 0.86), OAK.lightened(0.16))
		for k in floori(w / 0.43):
			if _rng.randf() < 0.24:
				continue
			var size := _rng.randf_range(0.19, 0.33)
			var at := Vector3(x - 0.5 * w + 0.31 + k * 0.43, y + size * 0.5 + 0.07, 1.11)
			var hue: Color = stains[_rng.randi_range(0, 3)]
			_block(at, Vector3.ONE * size, hue, Surface.COPPER)
			_block(at + Vector3.UP * size * 0.72, Vector3(0.14, size * 0.51, 0.14), CREAM)
			_block(at + Vector3.UP * size, Vector3(0.18, 0.08, 0.18), GOLD)


## Intersecting hoist rails, shared by panes with the same X coordinate.
## Keep the frame, and only the frame, when a glass panel breaks.
func _rig(court: Courtyard, bounds: Rect2) -> void:
	var rails := {}
	for item: Array in court.relics.layout:
		if item[0] != "glass":
			continue
		var tr: Transform3D = item[1]
		var x := snappedf(tr.origin.x, 0.01)
		if not rails.has(x):
			_block(Vector3(x, 11.78, 0), Vector3(0.15, 0.17, bounds.size.y + 3.82), PATINA, Surface.COPPER)
			rails[x] = true
		_block(Vector3(x, 11.78, tr.origin.z), Vector3(0.46, 0.21, 0.53), GOLD, Surface.COPPER)
	for i: float in [-1.0, 0.0, 1.0]:
		_block(Vector3(0, 11.91, i * bounds.size.y * 0.31), Vector3(bounds.size.x + 3.82, 0.22, 0.18), IRON)
	_flush(4)


## The teaching garden gets its own afternoon light through the roof.
## Pollen stays above the beds, never over the encounter's floor clues.
func _lesson(court: Courtyard) -> void:
	var light := SpotLight3D.new()
	light.name = "Sunbreak"
	light.position = Vector3(-3.6,10.9,1.3)
	light.spot_range = 17.0
	light.spot_angle = 36.0
	light.spot_attenuation = 1.35
	light.light_energy = Tuning.f("court.trial_fill_energy") * 2.1
	light.light_color = Color("ffe2ae")
	add_child(light)
	light.look_at(Vector3(-1.4,0,0))
	# Small flowering shoots ride the breakable model. When it chips they
	# disappear with the intact stone, leaving just the physical fragments.
	for i in court.low_walls.size():
		var wall: Breakable = court.low_walls[i]
		if not is_instance_valid(wall.visual):
			continue
		var shoots := Orchids.new()
		wall.visual.add_child(shoots)
		shoots.plant(Vector3.UP*0.92, i, false)
		shoots.scale = Vector3(0.87,0.26,0.52)
	var pollen := BoxMesh.new()
	pollen.size = Vector3.ONE*0.029
	var dust := StandardMaterial3D.new()
	dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.albedo_color = Color("ffe3a0")
	pollen.material = dust
	for side: float in [-1.0, 1.0]:
		var stream := GPUParticles3D.new()
		stream.name = "Pollen"
		stream.position = Vector3(0,2.4,side*8.4)
		var drift := ParticleProcessMaterial.new()
		drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		drift.emission_box_extents = Vector3(9.2,1.3,2.1)
		drift.gravity = Vector3(0.03,0.05,0)
		drift.direction = Vector3(0,1,0)
		drift.spread = 80.0
		drift.initial_velocity_min = 0.03
		drift.initial_velocity_max = 0.23
		drift.scale_min = 0.43
		drift.scale_max = 1.23
		stream.process_material = drift
		stream.draw_pass_1 = pollen
		stream.amount = 78
		stream.lifetime = 6.0
		stream.preprocess = 3.0
		stream.use_fixed_seed = true
		stream.seed = 7883+int(side)
		stream.visibility_aabb = AABB(Vector3(-11,-2,-4),Vector3(23,8,8))
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stream)


## The paired trees climb the doors outside the Ward. Each flowering
## branch bends towards the light and carries hanging wisteria racemes.
func _blossom_arch(h: float, side: int) -> void:
	var bark := Color("694133")
	var jade := Color("286151")
	var flower := Color("ef9a98") if side%2 == 1 else Color("c592cc")
	for sign_x: float in [-1.0,1.0]:
		var base := Vector3(sign_x*3.75,0.0,1.26)
		var bend := base+Vector3(-sign_x*0.53,2.61,0.19)
		var fork := base+Vector3(0.19*sign_x,4.94,0.25)
		_strut(base,bend,0.57,bark)
		_strut(bend,fork,0.42,bark.lightened(0.1))
		for k in 7:
			var t := float(k)/6
			var start := bend.lerp(fork,0.26+t*0.74)
			var crown := Vector3(sign_x*(0.44+t*6.58),5.6+2.1*cos(2.6*t)+0.51*sin(k*2.31),1.30)
			var joint := start.lerp(crown,0.59)+Vector3(0,0.58,-0.23)
			_strut(start,joint,0.255,bark)
			_strut(joint,crown,0.17,bark.lightened(0.09))
			for j in 9:
				var a := float(j)*2.40
				var pos := crown+Vector3(0.74*cos(a),0.24*sin(a*1.8),0.46*sin(a))
				var hue := jade.lerp(Color("83ac51"),_rng.randf_range(0.06,0.8))
				_block(pos,Vector3(0.82,0.57,0.72),hue,Surface.MASONRY,Basis(Vector3.UP,a))
				if j%3 != 0:
					continue
				var length := _rng.randi_range(3,8)
				for bud in length:
					var w := 0.32-0.18*float(bud)/length
					var p := pos+Vector3(0.061*sin(1.7*bud),-0.165*bud,-0.35)
					_block(p,Vector3(w,0.214,w),flower.lerp(CREAM,float(bud)/length*0.78))
				if j == 0:
					_block(pos+Vector3(0,-0.165*length,-0.35),Vector3.ONE*0.128,CANDLE,Surface.LAMP)
		var bed := Orchids.new()
		add_child(bed)
		bed.plant(Vector3.ZERO, side*2+int(sign_x>0), false)
		bed.transform = _frame * Transform3D(Basis(Vector3.UP,PI),Vector3((h-1.65)*sign_x,1.32,1.29))
	# A lit botanical medallion rises above the dark doorway.
	var heart := Vector3(0,5.63,0.95)
	for j in 10:
		var axes := Basis(Vector3.BACK,TAU*j/10)
		var pos := heart + axes.y * 0.67
		_block(pos,Vector3(0.19,0.71,0.094),GOLD,Surface.COPPER,axes)
		_block(pos+Vector3.FORWARD*0.055,Vector3(0.09,0.47,0.035),CANDLE,Surface.LAMP,axes)
		_strut(heart+axes.y,heart+axes.y.rotated(Vector3.BACK,TAU/10),0.085,PATINA,Surface.COPPER)
	_block(heart,Vector3(0.48,0.48,0.22),Color("caffc7"),Surface.LAMP,Basis(Vector3.BACK,PI/4))


## A wrought-iron winter garden. The operable panels lower from the high
## maintenance grid. Sloped clear panes belong to the inaccessible clerestory.
func _conservatory(h: float, side: int) -> void:
	var bars := Color("37595a")
	var wall := Color("816654")
	var petals := [Color("cc9481"), Color("ddaa70"), Color("c58798"), Color("d4c396")]
	var bays := maxi(3, roundi((h - 3.1) / 3.92))
	var span := (h - 3.1) / bays
	_block(Vector3(0, 0.89, 2.48), Vector3(h * 2 + 5.0, 1.8, 0.54), wall)
	_block(Vector3(0, 1.85, 2.32), Vector3(h * 2 + 5.0, 0.25, 0.82), CREAM)
	_block(Vector3(0, 2.22, 2.09), Vector3(5.8, 4.44, 0.53), bars)
	_door(1.68, PATINA, Color("88afab"))
	for y: float in [3.03, 5.62, 8.76, 11.74]:
		_block(Vector3(0, y, 2.16), Vector3(h * 2 + 3.94, 0.145, 0.24), bars)
	_block(Vector3(0, 6.78, 2.32), Vector3(h * 2 + 4.12, 9.76, 0.038), GLASS, Surface.GLASS)
	_block(Vector3(0, 8.2, 2.12), Vector3(0.1, 7.08, 0.14), bars)
	# Interleaved bands of foliage outside the glass.
	_block(Vector3(0, 0.7, 6.32), Vector3(h * 2 + 7.0, 1.7, 5.19), Color("253f40"))
	for i in ceili(h * 1.55):
		var start := Vector3(_rng.randf_range(-h, h), 0, _rng.randf_range(6.0, 13.5))
		var height := _rng.randf_range(5.5, 11.14)
		_block(start + Vector3.UP * height * 0.5, Vector3(0.69, height, 0.69), OAK.darkened(0.49))
		for j in 4:
			var p := start + Vector3(_rng.randf_range(-1, 1), height + 0.89 * j, _rng.randf_range(-1, 1))
			var w := 4.88 - absf(j - 1.0)
			_block(p, Vector3(w, 1.25, w), FERN.darkened(0.54 - 0.06 * j))
	for s: float in [-1.0, 1.0]:
		for k in bays + 1:
			var x := s * (3.1 + span * k)
			_block(Vector3(x, 5.90, 1.86), Vector3(0.25, 11.80, 0.42), bars)
			for y: float in [0.33, 1.89, 8.82, 11.72]:
				_block(Vector3(x, y, 1.86), Vector3(0.44, 0.24, 0.54), GOLD, Surface.COPPER)
			if k >= bays:
				continue
			if k == 0 or k == bays - 1:
				_lamp(Vector3(x, 3.36, 1.46))
			var next := x + s * span
			var middle := (x + next) * 0.5
			_block(Vector3(middle, 6.85, 2.14), Vector3(0.088, 9.7, 0.14), bars)
			_strut(Vector3(x, 7.25, 1.87), Vector3(middle, 8.74, 1.87), 0.095, bars)
			_strut(Vector3(next, 7.25, 1.87), Vector3(middle, 8.74, 1.87), 0.095, bars)
			var color: Color = petals[(k + side * 2) % 4]
			_planter(Vector3(middle, 0, 1.39), span * 0.85, color)
			_basket(middle, 1.48, 4.54 + 0.92 * (k % 2), color)
			_ivy(x, 1.52, 8.85, 7 + _rng.randi_range(0, 11))
		_strut(Vector3(s * 3.1, 8.63, 1.77), Vector3(0, 11.74, 1.77), 0.16, bars)
	# The four inclined faces narrow towards a small square ridge opening.
	var outer := h + 1.86
	var pitch := 0.35
	for j in 10:
		var z := outer * (0.95 - 0.10 * j)
		var y := 11.72 + (outer - z) * pitch
		var size := Vector3(1.99 * z, 0.04, outer * 0.106)
		_block(Vector3(0, y, z - h), size, GLASS, Surface.GLASS, Basis(Vector3.RIGHT, atan(pitch)))
		_block(Vector3(0, y + 0.05 * outer * pitch, z - h - outer * 0.05), Vector3(z * 2.0, 0.11, 0.14), bars)
	for i in range(-5, 5):
		var foot := Vector3(outer * i / 5.0, 11.72, 1.86)
		var crown := Vector3(0, 11.72 + pitch * outer, -h)
		_strut(foot, crown, 0.17, bars)


func _planter(p: Vector3, width: float, bloom: Color) -> void:
	_block(p + Vector3.UP * 0.63, Vector3(width, 1.22, 1.02), Color("9d6047"))
	_block(p + Vector3.UP * 1.17, Vector3(width + 0.16, 0.21, 1.18), Color("c18b67"))
	_block(p + Vector3.UP * 1.29, Vector3(width - 0.14, 0.11, 0.85), OAK.darkened(0.5))
	for j in range(-1, 2):
		var stem := p + Vector3(j * width * 0.31, 1.19, 0.10)
		# Splayed fronds in little stacks, with the tall flower spikes
		# separated from them by visible stems.
		var h := _rng.randf_range(0.85, 1.79)
		_block(stem + Vector3.UP * (h * 0.5), Vector3(0.075, h, 0.075), FERN)
		for k in 5:
			var angle := k * TAU / 5.0
			var axis := Basis(Vector3.UP, angle)
			var root := stem + Vector3.UP * _rng.randf_range(0.06, 0.31)
			for n in 3:
				var pos := root + axis * Vector3(0, n * 0.20, 0.18 + n * 0.18)
				var col := FERN.lerp(Color("89a254"), 0.18 * n + 0.18 * (k % 2))
				_block(pos, Vector3(0.18 if n == 2 else 0.29, 0.27, 0.32), col, Surface.MASONRY, axis)
		for k in 3:
			var p_flower := stem + Vector3(0.096 * (-1.0 if k % 2 else 1.0), h - 0.16 * k, -0.064 * k)
			_block(p_flower, Vector3(0.27, 0.19, 0.30), bloom.darkened(0.09 * k))
			_block(p_flower + Vector3.UP * 0.092, Vector3(0.13, 0.06, 0.14), GOLD)


func _basket(x: float, z: float, y: float, hue: Color) -> void:
	var p := Vector3(x, y, z)
	for s: float in [-1.0, 1.0]:
		_strut(p + Vector3(s * 0.39, 0, 0), Vector3(x, 8.85, 2.1), 0.034, IRON)
	_block(p, Vector3(0.78, 0.56, 0.65), OAK)
	_block(p + Vector3.UP * 0.25, Vector3(0.99, 0.18, 0.86), COPPER, Surface.COPPER)
	for i in range(-2, 3):
		var leaf := p + Vector3(i * 0.31, 0.38 + 0.23 * (i % 2), 0)
		_block(leaf, Vector3(0.48, 0.43, 0.86), FERN.lightened(0.09 * absi(i)))
		_block(leaf + Vector3(0, 0.14, -0.42), Vector3(0.16, 0.15, 0.15), hue)
		if absi(i) == 2:
			_ivy(leaf.x, leaf.z - 0.29, leaf.y, _rng.randi_range(3, 10))


func _ivy(x: float, z: float, y: float, n: int) -> void:
	for i in n:
		x += _rng.randf_range(-0.14, 0.14)
		var tone := FERN.lerp(Color("92a167"), _rng.randf() * 0.48)
		_block(Vector3(x, y - i * 0.178, z), Vector3(0.26, 0.23, 0.27), tone)


## Founders' cemetery. The distant chapel is partly lost in the mist.
## The two shorter facades contain crypts and the memorial votive tables.
func _necropolis(h: float, side: int) -> void:
	var slate := Color("4c4d61")
	var mass := Color("333648")
	var capping := Color("7d8192")
	_block(Vector3(0, -0.37, 11), Vector3(2 * h + 30, 0.68, 22), Color("394a46"))
	_block(Vector3(0, 0.38, 1.62), Vector3(2 * h + 3, 0.72, 1.74), mass)
	_block(Vector3(0, 0.77, 1.62), Vector3(2 * h + 3, 0.15, 2.06), capping)
	_block(Vector3(0, 2.54, 3.88), Vector3(7.46, 5.14, 4.01), slate)
	_block(Vector3(0, 5.19, 3.88), Vector3(8.33, 0.23, 5.58), capping)
	_door(1.57, capping, Color("b2937b"))
	# Front pediment in weathered, progressively shorter slabs.
	for j in 10:
		var w := 8.14 - j * 0.82
		_block(Vector3(0, 5.42 + j * 0.24, 3.95), Vector3(w, 0.243, 5.51), DUSK)
		for s: float in [-1.0, 1.0]:
			_block(Vector3(s * w * 0.5, 5.59 + j * 0.24, 3.95), Vector3(0.54, 0.186, 5.81), capping)
	# A cemetery rondel set in a cold stone tympanum.
	for j in 12:
		var axis := Basis(Vector3.BACK, TAU * j / 12.0)
		_block(Vector3(0, 6.15, 1.12) + axis.y * 0.53, Vector3(0.26, 0.11, 0.18), CREAM, Surface.MASONRY, axis)
	_block(Vector3(0, 6.56, 1.07), Vector3(0.10, 0.82, 0.19), CREAM)
	_block(Vector3(0, 7.05, 1.07), Vector3.ONE * 0.20, CREAM, Surface.MASONRY, Basis(Vector3.BACK, PI / 4.0))
	if side % 2 == 0:
		_belfry(Vector3(0, 0, 8.3))
	for s: float in [-1.0, 1.0]:
		var pier := Vector3(s * 3.12, 0, 1.28)
		_block(pier + Vector3.UP * 2.65, Vector3(0.65, 4.91, 0.68), mass)
		for y: float in [1.01, 3.17, 4.81]:
			_block(pier + Vector3.UP * y, Vector3(0.89, 0.27, 0.99), capping)
		_lamp(pier + Vector3(0, 2.69, -0.56))
		_ivy(pier.x, 0.90, 5.25, 9)
		var bays := maxi(2, roundi((h - 4.0) / 4))
		var span := (h - 3.96) / bays
		for i in bays:
			var x := (3.96 + span * i) * s
			var centre := x + 0.5 * span * s
			_block(Vector3(x, 1.92, 1.84), Vector3(0.69, 2.69, 0.74), slate)
			_block(Vector3(x, 3.25, 1.84), Vector3(0.88, 0.18, 0.93), capping)
			_block(Vector3(x, 3.48, 1.84), Vector3(0.56, 0.32, 0.57), DUSK)
			if i == bays - 1:
				_lamp(Vector3(x, 3.98, 1.84), Color("c8b397"))
			for y: float in [1.21, 2.39]:
				_block(Vector3(centre, y, 1.83), Vector3(span, 0.082, 0.11), IRON, Surface.COPPER)
			var n := maxi(5, floori(span / 0.31))
			for j in range(1, n):
				var at := Vector3(x + s * j * span / n, 0.82, 1.83)
				var rise := 1.86 + 0.46 * pow(2.0 * j / n - 1.0, 2.0)
				_block(at + Vector3.UP * (rise * 0.5), Vector3(0.058, rise, 0.058), IRON)
				_block(at + Vector3.UP * rise, Vector3(0.105, 0.105, 0.09), IRON, Surface.MASONRY, Basis(Vector3.BACK, 0.785))
			_cypress(Vector3(centre, 0, 4.97), _rng.randf_range(5.1, 9.6))
			_cypress(Vector3(centre + s * 0.88, 0, 7.61), _rng.randf_range(7.8, 11.14))
			if i % 2 == 0:
				_memorial(Vector3(centre, 0.835, 1.12), int(s > 0.0) == side % 2)
			else:
				_ivy(x, 1.37, 3.3, 10)
			_bare_oak(Vector3(centre + 1.3 * s, 0, 11.2))


func _memorial(p: Vector3, scribe: bool) -> void:
	_block(p + Vector3.UP * 0.34, Vector3(1.05, 0.67, 0.79), DUSK)
	_block(p + Vector3.UP * 0.70, Vector3(1.36, 0.135, 1.03), CREAM)
	var statue := VoxelArt.make("env_statue_scribe" if scribe else "env_statue_carto")
	if statue != null:
		add_child(statue)
		statue.transform = _frame * Transform3D(Basis(Vector3.UP, PI), p + Vector3.UP * 0.76)
	for s: float in [-1.0, 1.0]:
		for i in range(3):
			var h := 0.18 + 0.10 * i
			var at := p + Vector3(s * (0.63 + i * 0.15), 0, 0.13 * (i % 2))
			_block(at + Vector3.UP * h * 0.5, Vector3(0.103, h, 0.103), CREAM)
			_block(at + Vector3.UP * (h + 0.042), Vector3(0.063, 0.098, 0.063), CANDLE, Surface.LAMP)


func _belfry(p: Vector3) -> void:
	var slate := Color("394056")
	_block(p + Vector3.UP * 5.0, Vector3(4.4, 10.0, 4.2), DUSK)
	_block(p + Vector3.UP * 9.0, Vector3(4.67, 0.36, 4.68), CREAM)
	for x: float in [-1.0, 0.0, 1.0]:
		_block(p + Vector3(x, 10.76, 0), Vector3(0.74, 2.98, 4.02), Color("a7927c"), Surface.LAMP)
	for x: float in [-1.0, 1.0]:
		_block(p + Vector3(x * 1.94, 10.46, 0), Vector3(0.63, 3.88, 4.28), DUSK)
	_block(p + Vector3.UP * 12.24, Vector3(4.86, 0.46, 4.84), CREAM)
	for i in 14:
		var width := 0.22 + 4.74 * pow(1.0 - i / 14.0, 1.52)
		_block(p + Vector3.UP * (12.73 + 0.58 * i), Vector3(width, 0.61, width), slate)
	_block(p + Vector3.UP * 20.77, Vector3(0.36, 0.56, 0.36), GOLD)


func _cypress(p: Vector3, height: float) -> void:
	var dark := Color("22323b")
	var green := Color("405556")
	_block(p + Vector3.UP * 1.26, Vector3(0.34, 2.52, 0.35), IRON)
	for j in 10:
		var h := height * (0.19 + 0.085 * j)
		var radius := height * (0.33 - 0.035 * absf(2.0 - j))
		var hue := dark.lerp(green, j * 0.09 + _rng.randf_range(0.0, 0.17))
		var centre := p + Vector3(_rng.randf_range(-0.15, 0.15), h, 0)
		_block(centre, Vector3(0.83 * radius, height * 0.092, radius), hue)
		_block(centre, Vector3(radius, height * 0.095, 0.57 * radius), hue.darkened(0.066))


func _bare_oak(p: Vector3) -> void:
	var wood := Color("352f41")
	for i in range(7):
		var fork := p + Vector3(_rng.randf_range(-0.73, 0.76), 1.56, 0)
		_strut(p, fork, 0.91 - 0.092 * i, wood)
		if i > 1 and i % 2 == 0:
			for s: float in [-1.0, 1.0]:
				var stem := p
				for j in range(4):
					var tip := stem + Vector3(s * _rng.randf_range(0.89, 1.96), _rng.randf_range(0.56, 1.67), 0.65)
					_strut(stem, tip, 0.40 - 0.093 * j, wood)
					_strut(tip, tip + Vector3(s * 0.63, 2.16, 0), 0.121, wood)
					stem = tip
		p = fork
