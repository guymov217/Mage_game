extends Courtyard
## A through-layer of individual floes. Changing a cell removes its collision
## and its rendered instance together, leaving the shallow, solid lake bed.
const Scenery = preload("res://scripts/ordan/maps/lake_shore.gd")
var ice: Variant
var bounds: Rect2
var pitch: float
var surface: MultiMesh
var plates := {}
var _slots := {}
var _thickness: float
var _pool: MultiMesh
var _banks: Node3D


func build(headless_: bool) -> void:
	_stage_duel(headless_)
	name = "FrozenLake"
	var size := Vector2(Tuning.f("lake.width_m"), Tuning.f("lake.depth_m"))
	bounds = Rect2(-0.5 * size, size)
	pitch = Tuning.f("lake.pitch_m")
	var bed := Tuning.f("lake.bed_y_m")
	_thickness = -bed
	floor_body = FloorLayer.build(self, bounds.grow(1.0), bed, false)
	structure = Structure.attach(self, not headless)
	var edge := {"x0": bounds.position.x, "x1": bounds.end.x, "z0": bounds.position.y,
		"z1": bounds.end.y, "floor_y": bed}
	ward = AcademyWard.build(self, edge, not headless)
	_water_source()
	_lake_cover()
	structure.finalize()
	_spawns()
	ice = load("res://scripts/ordan/maps/lake_ice.gd").new()
	ice.name = "LakeIce"
	add_child(ice)
	var fixed := _plates()
	ice.bind(self, bounds, pitch, 0.0, fixed)
	ice.changed.connect(_changed)
	cam = Camera3D.new()
	add_child(cam)
	cam.position = Vector3(-8.2, 4.5, 8.2)
	cam.look_at(Vector3(0, 0.8, 0))
	cam.current = true
	if not headless:
		_banks = Scenery.new()
		_banks.name = "Shore"
		add_child(_banks)
		_banks.call("dress", self, bounds)
	sound = SoundDirector.attach(self)


func _water_source() -> void:
	water = Area3D.new()
	water.name = "GlacialWater"
	water.add_to_group("water_source")
	water.collision_layer = 0
	water.collision_mask = 0
	var cs := CollisionShape3D.new()
	var h := Tuning.f("lake.water_y_m") - Tuning.f("lake.bed_y_m")
	cs.shape = _box(Vector3(bounds.size.x, h, bounds.size.y))
	cs.position.y = Tuning.f("lake.bed_y_m") + 0.5 * h
	water.add_child(cs)
	add_child(water)


func _lake_cover() -> void:
	# A free central lane, paired shelter on alternating banks, four
	# toppleable posts and a short return route behind each parapet.
	for sign_x in [-1, 1]:
		for sign_z in [-1, 1]:
			var at := Vector3(2.5 * sign_x, 0.0, 4.5 * sign_z)
			var post := Breakable.make(self, "ac_column", "marble", at, 0.0, _cyl(0.32, 4.5),
				Vector3(0, 2.25, 0), [], {}, not headless, Tuning.f("cover.column_hp_mul"))
			post.name = "Beacon"
			post.topples = true
			post.solid_rubble = true
			columns.append(post)
		var at := Vector3(4.5 * sign_x, 0, -2.5 * sign_x)
		var cover := Breakable.make(self, "ac_low_wall", "stone", at, PI * 0.5,
			_box(Vector3(3.1, 0.92, 0.6)), Vector3(0, 0.46, 0), [], {}, not headless,
			Tuning.f("cover.wall_hp_mul"))
		cover.name = "Parapet"
		cover.solid_rubble = true
		low_walls.append(cover)
	for model in ["ac_column", "ac_low_wall"]:
		Breakable.warm(model, true)


func _cell_frame(cell: Vector2i) -> Transform3D:
	var centre := bounds.position + (Vector2(cell) + Vector2.ONE * 0.5) * pitch
	return Transform3D(Basis.IDENTITY, Vector3(centre.x, -_thickness * 0.5, centre.y))


func _sheet(shader: String, cells: int, height: float) -> MultiMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(pitch, height, pitch)
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = cells
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	instance.layers |= Fx.GROUND_LAYER
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(bounds.position.x, -1.0, bounds.position.y), Vector3(bounds.size.x, 2.0, bounds.size.y))
	add_child(instance)
	return mm


func _plates() -> Array:
	var locked := []
	var count := Vector2i((bounds.size / pitch).round())
	if not headless:
		surface = _sheet("res://scripts/ordan/maps/lake_sheet.gdshader", count.x * count.y, _thickness)
		_pool = _sheet("res://scripts/ordan/maps/lake_pool.gdshader", count.x * count.y, 0.025)
	var shape := _box(Vector3(pitch, _thickness, pitch))
	for z in count.y:
		for x in count.x:
			var cell := Vector2i(x, z)
			var frame := _cell_frame(cell)
			var plate := StaticBody3D.new()
			plate.collision_layer = VoxelPart.LAYER_WORLD
			plate.collision_mask = 0
			plate.set_meta("lake_ice_cell", cell)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			plate.add_child(cs)
			plate.transform = frame
			add_child(plate)
			plates[cell] = plate
			_slots[cell] = z * count.x + x
			# Fixed shore rock directly below the six heavy masonry footings.
			for b: Breakable in columns + low_walls:
				var delta := frame.origin - b.position
				if absf(delta.x) < pitch * 0.5 and absf(delta.z) < (0.5 if b.topples else 1.55):
					locked.append(cell)
					break
			_visual(cell, true)
	return locked


func _changed(cell: Vector2i, frozen: bool) -> void:
	var plate: StaticBody3D = plates[cell]
	plate.collision_layer = VoxelPart.LAYER_WORLD if frozen else 0
	_visual(cell, frozen)


func _visual(cell: Vector2i, frozen: bool) -> void:
	if headless:
		return
	var frame := _cell_frame(cell)
	var hidden := Transform3D(Basis.IDENTITY, Vector3(0, -100.0, 0))
	surface.set_instance_transform(_slots[cell], frame if frozen else hidden)
	frame.origin.y = Tuning.f("lake.water_y_m") - 0.0125
	_pool.set_instance_transform(_slots[cell], hidden if frozen else frame)
