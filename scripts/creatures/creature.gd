class_name Creature
extends Fighter
## Physical actor for the Academy trials. The director owns time, decisions and
## attacks. A body always stays in Jolt, including while hovering or refolding.
const Art := preload("res://scripts/creatures/creature_visual.gd")
const CATALOG := "res://art/creatures/catalog.json"

# Solver and local debris limits. World distances in metres, impulses in N s.
const DRIVE_RESPONSE := 12.0
const BRAKE_DISTANCE_RATE := 4.8
const MAX_ACCELERATION := 32.0
const MAX_VELOCITY := 14.0
const MAX_HIT_SPEED := 6.0
const TURN_RATE := 8.0
const STANDARD_BLOW := 12.0
const PIECE_CAP := 72
const PIECE_SECONDS := 5.0
const CHIP_GROUP := &"academy_creature_chips"

static var _catalog: Dictionary = {}
static var _chapter_kg: Dictionary = {}
var director
var cid: String
var serial: int
var cfg: Dictionary
var home: Vector3
var age := 0.0
var memory: Dictionary = {}
var model_id := ""
var visual: Node3D
var extent := Vector3.ONE
var telegraph := 0.0
var next_attack := 0.0
var _last_removed: Array = []
var _collapsed := false
var _whole_cells := 0
var _chip_seed := 0

# Use the same indexed voxels as the drawing, without allocating a second
# visible body. A small compound collider follows the occupancy as cells fall
# out. The finer grid still decides exactly which cells a blow has taken.
class Core extends VoxelPart:
	const BINS := 7
	var bins := Vector3i.ONE
	var counts := PackedInt32Array()
	var speed_limit := 0.0

	func configure(actor: Fighter, cells: Dictionary, size: Vector3i, unit: float, kg: float) -> void:
		fighter = actor
		_man = actor
		part_name = "torso"
		label = actor.display_name
		grid = size
		dims = Vector3i((Vector3(size) / Data.body_res).ceil())
		def = {"name": part_name, "label": label, "grid": [grid.x, grid.y, grid.z],
			"dims": [dims.x, dims.y, dims.z]}
		vf = unit
		part_scale = 1.0
		half_ext = Vector3(grid) * unit * 0.5
		nominal_mass = maxf(0.05, kg)
		mass = nominal_mass
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = Vector3.ZERO
		var sq := half_ext * half_ext
		inertia = Vector3(sq.y + sq.z, sq.x + sq.z, sq.x + sq.y) * mass / 3.0
		if main_shape == null:
			main_shape = CollisionShape3D.new()
			main_shape.shape = BoxShape3D.new()
			add_child(main_shape)
		(main_shape.shape as BoxShape3D).size = half_ext * 2.0
		bins = size.min(Vector3i.ONE * BINS)
		counts.resize(bins.x * bins.y * bins.z)
		counts.fill(0)
		var n := cells.size()
		fx.resize(n)
		fy.resize(n)
		fz.resize(n)
		colors.resize(n)
		for values: PackedByteArray in [alive, bone, kinds, organ]:
			values.resize(n)
			values.fill(0)
		alive.fill(1)
		kinds.fill(2)
		alive_count = n
		var i := 0
		for key: Vector3i in cells:
			fx[i] = key.x
			fy[i] = key.y
			fz[i] = key.z
			colors[i] = cells[key]
			counts[_bin(key)] += 1
			i += 1
		_lpos.clear()
		_single = 1
		_index_cells()
		cellmap = cell_map()
		fit_collider()

	func _bin(key: Vector3i) -> int:
		var index := Vector3i((Vector3(key) + Vector3.ONE * 0.5) * Vector3(bins) / Vector3(grid))
		return index.x + bins.x * (index.y + bins.y * index.z)

	func fit_collider() -> void:
		var solid := PackedByteArray()
		solid.resize(counts.size())
		for i in counts.size():
			solid[i] = int(counts[i] > 0)
		var step := (half_ext * 2.0) / Vector3(bins)
		var slabs := []
		for b: Array in Greedy.boxes(bins.x, bins.y, bins.z, solid):
			var corner := Vector3(b[0], b[1], b[2])
			var end := Vector3(b[3], b[4], b[5]) + Vector3.ONE
			slabs.append(AABB(corner * step - half_ext, (end - corner) * step))
		_set_boxes(slabs)

	func take(keys: Array) -> Array:
		var indices := []
		var rebuild := false
		for k: Vector3i in keys:
			var id := _cell(k.x, k.y, k.z)
			if id < 0 or not alive[id]:
				continue
			alive[id] = 0
			alive_count -= 1
			_cell_out(id)
			indices.append(id)
			var bin_id := _bin(k)
			counts[bin_id] -= 1
			if counts[bin_id] == 0:
				rebuild = true
		if rebuild and alive_count > 0:
			fit_collider()
		return indices

	func _integrate_forces(body_state: PhysicsDirectBodyState3D) -> void:
		if body_state.linear_velocity.length_squared() > speed_limit * speed_limit:
			body_state.linear_velocity = body_state.linear_velocity.limit_length(speed_limit)


func setup(d, key: String, n: int, stats: Dictionary, spawn_at: Vector3, model_key: String) -> void:
	set_process(false)  # Fighter's biped pose pass does not apply.
	director = d
	cid = key
	serial = n
	cfg = stats.duplicate(true)
	# Merges and paper form changes use the same physical mass definitions
	# as the detailed chapter rules, including for individually spawned forms.
	if _chapter_kg.is_empty():
		var ink: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/ink_drops.json"))
		var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/folding.json"))
		var weights: Array = sheet.body.mass_kg.value
		_chapter_kg["ink_drops"] = float(ink.body.unit_mass_kg.value)
		_chapter_kg["foldling_crane"] = float(weights[0]) + float(weights[1])
	if _chapter_kg.has(cid):
		cfg.mass = _chapter_kg[cid]
	home = spawn_at
	next_attack = float(cfg.interval)
	kind = "creature"
	boss = bool(cfg.boss)
	is_bot = true
	team = 1
	_chip_seed = n
	var body := Core.new()
	body.speed_limit = MAX_VELOCITY
	body.name = "torso"
	body.collision_layer = VoxelPart.LAYER_BODY
	body.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON
	body.axis_lock_angular_x = true
	body.axis_lock_angular_z = true
	body.linear_damp = 0.25
	body.angular_damp = 3.0
	body.can_sleep = false
	body.continuous_cd = true
	var material := PhysicsMaterial.new()
	material.friction = 0.45
	body.physics_material_override = material
	torso = body
	parts = [torso]
	by_name = {"torso": torso}
	add_child(torso)
	torso.global_position = spawn_at
	visual = Art.new()
	torso.add_child(visual)
	change_model(model_key if model_key != "" else key)
	torso.reset_physics_interpolation()


func change_model(key: String) -> void:
	if _catalog.is_empty():
		var data: Array = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		for description: Dictionary in data:
			_catalog[description.id] = description
	if not _catalog.has(key):
		push_error("Missing creature model " + key)
		return
	model_id = key
	var model: Dictionary = _catalog[key]
	var dim: Array = model.dimensions
	var grid_size := Vector3i(int(dim[0]), int(dim[1]), int(dim[2]))
	extent = Vector3(grid_size) * float(model.voxel_m)
	display_name = str(model.en)
	visual.load_art(model_id, extent)
	var velocity := torso.linear_velocity
	# Each Foldling shape uses the whole sheet as its denominator, even
	# when the new pose was built with damaged paper already missing.
	_whole_cells = int(model.cell_count)
	var kg := float(cfg.mass)
	if key == "great_ink_drop":
		# The full-size sculpt contains six drops. Chapter AI can then
		# reweigh a partially merged drop by its actual number of units.
		kg *= float(_whole_cells) / float(_catalog.ink_drop.cell_count)
	(torso as Core).configure(self, visual.cells, grid_size, float(model.voxel_m), kg)
	torso.linear_velocity = velocity
	torso.gravity_scale = 0.0 if float(cfg.lift) > 0.0 else 1.0


func pos() -> Vector3:
	return torso.global_position if is_instance_valid(torso) else home


func seek(goal: Vector3, speed: float, dt: float) -> void:
	if not alive or dt <= 0.0:
		return
	var offset := goal - pos()
	var desired := (offset * BRAKE_DISTANCE_RATE).limit_length(maxf(speed, 0.0))
	var dv := desired - torso.linear_velocity
	if goal.y <= 0.0:
		torso.gravity_scale = 1.0
		# Horizontal steering leaves jump impulses and free fall untouched.
		offset.y = 0.0
		dv = (offset * BRAKE_DISTANCE_RATE).limit_length(maxf(speed, 0.0)) - torso.linear_velocity
		dv.y = 0.0
	else:
		torso.gravity_scale = 0.0
	var accel := (dv * DRIVE_RESPONSE).limit_length(MAX_ACCELERATION)
	torso.apply_central_impulse(accel * torso.mass * dt)


func face(at: Vector3, dt: float) -> void:
	var offset := at - pos()
	if dt <= 0.0 or offset.x * offset.x + offset.z * offset.z < 0.00001:
		return
	yaw = torso.global_rotation.y
	var turn := angle_difference(yaw, atan2(offset.x, offset.z))
	torso.angular_velocity = Vector3.UP * clampf(turn / dt, -TURN_RATE, TURN_RATE)


func kick(impulse: Vector3) -> void:
	if alive and impulse.is_finite():
		torso.apply_central_impulse(impulse.limit_length(MAX_VELOCITY * torso.mass))


func lost_fraction() -> float:
	if not is_instance_valid(torso) or _whole_cells <= 0:
		return 0.0
	return 1.0 - float(torso.alive_count) / float(_whole_cells)


func chip(at: Vector3, direction: Vector3, impulse: float, school: String) -> int:
	_last_removed = []
	if not alive or impulse <= 0.0:
		return 0
	var axis := direction.normalized()
	if axis.is_zero_approx():
		axis = (pos() - at).normalized()
	if axis.is_zero_approx():
		axis = Vector3.UP
	kick(axis * minf(impulse, torso.mass * MAX_HIT_SPEED))
	var impact := torso.to_local(at)
	var width := 0.36 if school == "fire" else 0.32 if school in ["ice", "earth"] else 0.27
	var volume_radius := pow(float(torso.fx.size()), 1.0 / 3.0) * torso.vf
	var radius := maxf(torso.vf, volume_radius * width * clampf(pow(impulse / STANDARD_BLOW, 1.0/3.0), 0.45, 1.7))
	if visual.carve(impact, radius) <= 0:
		return 0
	var indices: Array = (torso as Core).take(visual.removed)
	if indices.is_empty():
		return 0
	var removed := []
	for i: int in indices:
		var tint: Color = torso.colors[i]
		if school == "fire":
			tint = tint.darkened(0.56)
		elif school == "ice":
			tint = tint.lerp(Color("b2f1ff"), 0.5)
		removed.append({"p": torso.world_of(i), "color": tint, "i": i})
	_last_removed = [{"part": torso, "indices": indices, "voxels": removed, "chunk": true}]
	voxels_lost.emit(self, 0, indices, removed)
	_drop(removed, axis)
	return indices.size()


func apply_hit(part: VoxelPart, hit: Dictionary) -> Dictionary:
	var result := {"removed": [], "severed": [], "dmg": 0.0}
	if part != torso or untouchable or not alive:
		return result
	result.dmg = float(chip(hit.get("point", pos()), hit.get("dir", Vector3.UP),
		float(hit.get("impulse", 0.0)), str(hit.get("school", ""))))
	result.removed = _last_removed
	return result


func collapse() -> void:
	if _collapsed or not is_instance_valid(torso):
		return
	_collapsed = true
	state = "dead"
	torso.collision_layer = 0
	torso.collision_mask = 0
	visual.hide()
	# Scatter pieces from the actual body. Cap the amount of cosmetic geometry
	# on a large boss while keeping the silhouette and palette of its remains.
	var fragments := [[], [], [], [], [], [], [], []]
	var stride := maxi(1, ceili(float(torso.fx.size()) / 3000.0))
	for i in range(0, torso.fx.size(), stride):
		if not torso.alive[i]:
			continue
		var local := torso.local_of(i)
		var bit := int(local.x > 0.0) + 2 * int(local.y > 0.0) + 4 * int(local.z > 0.0)
		fragments[bit].append({"p": torso.to_global(local), "color": torso.colors[i]})
	for group: Array in fragments:
		if not group.is_empty():
			var outward: Vector3 = group[0].p - pos()
			_drop(group, outward.normalized(), pow(float(stride), 1.0/3.0))


func _drop(points: Array, axis: Vector3, enlarge := 1.0) -> void:
	# A single free, sleeping rigid piece per group. Keep them local to the
	# encounter so leaving the trial removes both bodies and timers.
	var host := get_parent()
	if host == null or not is_inside_tree() or points.is_empty():
		return
	var live := get_tree().get_nodes_in_group(CHIP_GROUP)
	if live.size() >= PIECE_CAP:
		live[0].remove_from_group(CHIP_GROUP)
		live[0].queue_free()
	var centre := Vector3.ZERO
	for v: Dictionary in points:
		centre += v.p
	centre /= float(points.size())
	var unit := torso.vf * enlarge
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * unit
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	cube.material = material
	var sprites := MultiMesh.new()
	sprites.transform_format = MultiMesh.TRANSFORM_3D
	sprites.use_colors = true
	sprites.mesh = cube
	sprites.instance_count = points.size()
	var bounds := Vector3.ZERO
	for i in points.size():
		var relative: Vector3 = points[i].p - centre
		bounds = bounds.max(relative.abs())
		sprites.set_instance_transform(i, Transform3D(torso.global_basis, relative))
		sprites.set_instance_color(i, points[i].color)
	var mesh_node := MultiMeshInstance3D.new()
	mesh_node.multimesh = sprites
	var body := RigidBody3D.new()
	body.name = "CreatureChip"
	body.collision_layer = 0
	body.collision_mask = VoxelPart.LAYER_WORLD
	body.mass = maxf(0.025, torso.mass * float(points.size()) / maxf(1.0, torso.fx.size()))
	body.angular_damp = 0.9
	body.add_child(mesh_node)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (bounds * 2.0 + Vector3.ONE * unit).max(Vector3.ONE * 0.02)
	collider.shape = box
	body.add_child(collider)
	host.add_child(body)
	body.add_to_group(CHIP_GROUP)
	body.global_position = centre
	body.reset_physics_interpolation()
	_chip_seed += 1
	var turn := Vector3(sin(_chip_seed), cos(_chip_seed * 1.7), sin(_chip_seed * 0.8))
	body.angular_velocity = turn * 5.0
	body.linear_velocity = torso.linear_velocity * 0.35 + axis * 1.5 + turn + Vector3.UP * 1.3
	get_tree().create_timer(PIECE_SECONDS, false, true).timeout.connect(body.queue_free)
