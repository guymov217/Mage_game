extends Node3D
## A snowy bank, firs, glacial ridges and the distant academy beyond the
## shimmer line. Scenic silhouettes never add a hidden blocker to the arena.
var _blocks := []
var _rng := RandomNumberGenerator.new()


func dress(c: Courtyard, bounds: Rect2) -> void:
	_rng.seed = 4411
	_light()
	_range(bounds)
	_firs()
	_academy()
	_batch()
	_flurries()
	for post: Breakable in c.columns:
		_lantern(post)


func _light() -> void:
	var env_node := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/ordan/maps/lake_sky.gdshader")
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("abc3f5")
	e.ambient_light_energy = 0.52
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.03
	e.glow_enabled = true
	e.glow_intensity = 0.60
	e.glow_hdr_threshold = 1.35
	e.fog_enabled = true
	e.fog_light_color = Color("6498bb")
	e.fog_density = 0.010
	e.fog_sky_affect = 0.0
	env_node.environment = e
	add_child(env_node)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color("c2d9ff")
	moon.light_energy = 0.84
	moon.rotation = Vector3(-0.72, 1.15, 0)
	moon.shadow_enabled = true
	add_child(moon)


func _box(centre: Vector3, size: Vector3, col: Color, angle := 0.0) -> void:
	var axes := Basis(Vector3.UP, angle).scaled_local(size)
	_blocks.append([Transform3D(axes, centre), col])


func _range(bounds: Rect2) -> void:
	var step := 0.43
	var snow := Color("d3e8f4")
	_box(Vector3(0, -0.7, 0), Vector3(154, 0.5, 154), Color("99bfd2"))
	for s in [-1, 1]:
		for side in [0, 1]:
			var edge: float = bounds.size[side] / 2.0
			for i in range(-29, 30):
				var height := step * _rng.randi_range(1, 3)
				var at := Vector3.ZERO
				at[side*2] = (edge+1.75) * s
				at[2-side*2] = step*i
				var size := Vector3(step, height, step)
				size[side*2] = 3.5
				_box(at + Vector3.UP * (height * 0.5 - 0.62), size, Color("4e6985"))
				size.y = 0.19
				_box(at + Vector3.UP * (height - 0.55), size, snow)
	# Overlapping steps are drawn together in one instanced mesh.
	for i in 42:
		var a := TAU*i/42.0
		var base := Vector3(sin(a), 0, cos(a)) * _rng.randf_range(41.0, 56.0)
		var n := _rng.randi_range(9, 22)
		for j in n:
			var r := 0.86 * (n - j) + 1.7
			var col := Color("374c70") if j < n * 0.73 else Color("9db7d7")
			_box(base + Vector3.UP*(j - 0.45), Vector3(r * 1.38, 1.08, r), col, a + 0.25)
			base.x += _rng.randf_range(-0.46, 0.46)


func _firs() -> void:
	for i in 155:
		var a := TAU*i/155.0
		var v := Vector3(sin(a), 0, cos(a))
		var at := v * (_rng.randf_range(10.7, 22.0) / maxf(absf(v.x), absf(v.z)))
		if absf(at.z) < 2.3 or absf(at.x) < 1.8:
			continue
		var unit := _rng.randf_range(0.26, 0.74)
		_box(at + Vector3.UP * 0.54, Vector3(0.33, 2.0, 0.33), Color("423d49"))
		for tier in 6:
			var r := (3.6 - tier * 0.59) * unit
			var pos := at + Vector3.UP * ((1.8 + tier * 1.45) * unit)
			_box(pos, Vector3(2.1*r, 1.19*unit, 1.12*r), Color("10394a"), a)
			_box(pos, Vector3(1.14*r, 1.20*unit, 2.1*r), Color("194353"), a)
			_box(pos + Vector3.UP*unit*0.74, Vector3(1.84*r, unit*0.44, 1.80*r), Color("b1ccd9"), a)
		_box(at+Vector3.UP*unit*10.45, Vector3(unit, 1.3*unit, unit), Color("cfe5ef"))


func _academy() -> void:
	for s in [-1, 1]:
		for spec in [["ac_tower", Vector3(19.0, 0, -4.5)], ["ac_hall", Vector3(23.0, 0, 0.5)],
				["ac_tower", Vector3(24, 0, 4.5)], ["ac_hall", Vector3(2, 0, 16.0)]]:
			var building := VoxelArt.make(spec[0])
			if building != null:
				add_child(building)
				building.position = spec[1] * s
				building.rotation.y = -s * PI * 0.5 if absf(building.position.x) > 10 else PI * int(s > 0)


func _batch() -> void:
	var mesh := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.89
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = _blocks.size()
	for i in _blocks.size():
		mm.set_instance_transform(i, _blocks[i][0])
		mm.set_instance_color(i, _blocks[i][1].srgb_to_linear())
	var pines := MultiMeshInstance3D.new()
	pines.multimesh = mm
	pines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pines)
	_blocks.clear()


func _lantern(post: Breakable) -> void:
	var fixture := Node3D.new()
	post.add_child(fixture)
	fixture.position.y = 4.55
	for i in 3:
		var m := BoxMesh.new()
		m.size = [Vector3(0.53,0.09,0.53), Vector3(0.30,0.42,0.30), Vector3(0.50,0.13,0.50)][i]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("3e4058")
		if i == 1:
			mat.emission_enabled = true
			mat.emission = Color("ffa348")
			mat.emission_energy_multiplier = 5.5
		m.material = mat
		var part := MeshInstance3D.new()
		part.mesh = m
		part.position.y = [0.0,0.25,0.52][i]
		fixture.add_child(part)
	var key := OmniLight3D.new()
	key.light_color = Color("ffa863")
	key.light_energy = 3.6
	key.omni_range = 6.4
	key.position.y = 0.21
	fixture.add_child(key)


func _flurries() -> void:
	var snow := GPUParticles3D.new()
	var flow := ParticleProcessMaterial.new()
	flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	flow.emission_box_extents = Vector3(15, 2.0, 13)
	flow.direction = Vector3(0.25,-1.0,0.08)
	flow.spread = 20.0
	flow.initial_velocity_min = 0.8
	flow.initial_velocity_max = 1.9
	flow.gravity = Vector3(0.02,-0.08,0.02)
	flow.scale_min = 0.55
	flow.scale_max = 1.4
	snow.process_material = flow
	var flake := BoxMesh.new()
	flake.size = Vector3.ONE * 0.017
	snow.draw_pass_1 = flake
	snow.position.y = 7.5
	snow.amount = 880
	snow.lifetime = 8.0
	snow.preprocess = 5.5
	snow.visibility_aabb = AABB(Vector3(-22,-18,-20),Vector3(44,22,40))
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snow)
