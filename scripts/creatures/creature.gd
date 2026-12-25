class_name Creature
extends Fighter
## Physical actor for the Academy trials. The director owns time, decisions and
## attacks. A body always stays in Jolt, including while hovering or refolding.
const Rig := preload("res://scripts/creatures/creature_rig.gd")
const Art := preload("res://scripts/creatures/creature_visual.gd")
const BossDeath := preload("res://scripts/creatures/boss_death.gd")
const CATALOG := "res://art/creatures/catalog.json"

# Solver and local debris limits (data/creatures/body.json). World distances in metres, impulses in N s.
const BODY := "res://data/creatures/body.json"
static var _body: Dictionary = _read_body()
static var DRIVE_RESPONSE: float = _body.drive_response
static var BRAKE_DISTANCE_RATE: float = _body.brake_distance_rate
static var MAX_ACCELERATION: float = _body.max_acceleration
static var MAX_VELOCITY: float = _body.max_velocity
static var MAX_HIT_SPEED: float = _body.max_hit_speed
static var TURN_RATE: float = _body.turn_rate
static var STANDARD_BLOW: float = _body.standard_blow
static var PIECE_CAP: int = int(_body.piece_cap)
static var PIECE_SECONDS: float = _body.piece_seconds
const CHIP_GROUP := &"academy_creature_chips"

static var _catalog: Dictionary = {}


static func _read_body() -> Dictionary:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BODY))
	var out := {}
	for key in raw:
		if raw[key] is Dictionary:
			out[key] = raw[key].value
	return out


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
var still := false      # the room stands still for a reader (TrialGuide): it breathes and does nothing else
var idle_s := 0.0       # how long it has stood still so far, for its breathing only (never its age: nothing expires meanwhile)
var _last_removed: Array = []
var _collapsed := false
var _whole_cells := 0
var _chip_seed := 0
var rig := Rig.new()
var bodies := {} # primary section name -> VoxelPart
var centers := {} # body origins in model coordinates
var _layout := {}
var _grid := Vector3i.ONE
var _kilograms := 0.0
var _stock := {} # initial cell counts by GLB name
var _remaining := {}
var _counts := {}
var _severed: Array = []
var last_part := ""
var last_spell_id := 0
var last_cells: Array = []
var death_age := 0.0
# The shared framework (docs/bestiary/FRAMEWORK.md): its answer to spells (CreatureReact, made on first use), its moves
# (CreatureMoves), its state machine (CreatureBrain) and its animation (CreatureAnimator). A creature with none of the last three
# keeps the trial's own AI (CreatureDirector._ai); every creature has the first.
var rx: CreatureReact = null
var moves: CreatureMoves = null
var brain: CreatureBrain = null
var anim: CreatureAnimator = null
var def: Dictionary = {}           # data/creatures/bestiary/<id>.json (CreatureDef.load), when it has one
var last_knock: Dictionary = {}    # the last push it took (CreatureKnock.receive)
var pending_hit: Dictionary = {}   # what the next apply_hit must know that SpellHits' hit dict cannot carry: {section, guarded, chip_share, axis}
var _row: Dictionary = {}
var _joint_play := 0.6             # how far a hinge may have carried a part beyond the bones' own bend (metres)
const QUEST_PARTS := ["bookmark", "left_binding", "right_binding", "spine", "roots", "heart", "glass_pot", "lantern", "whale", "vortex", "prism", "slate"]

# Use the same indexed voxels as the drawing, without allocating a second
# visible body. A small compound collider follows the occupancy as cells fall
# out. The finer grid still decides exactly which cells a blow has taken.
class Core extends VoxelPart:
	const BINS := 10
	var low := Vector3i.ZERO
	var primary := ""
	var strikes := 0
	var anchor_cells := {}
	var material_kg := 0.0

	func grid_key(index: int) -> Vector3i:
		return low + Vector3i(fx[index], fy[index], fz[index])
	var bins := Vector3i.ONE
	var counts := PackedInt32Array()
	var speed_limit := 0.0
	var bone_of_bin := PackedInt32Array()   # (a body that bends: which bone carries each bin)
	var box_bone := PackedInt32Array()
	var box_rest := []
	var _turn := 0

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
		nominal_mass = maxf(0.001, kg)
		mass = nominal_mass
		strikes = 0
		anchor_cells.clear()
		var voxel := BoxMesh.new()
		voxel.size = Vector3.ONE * unit
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		# The palettes are sRGB (as on every VoxelPart): read as linear, a piece that broke off
		# came out pale, and burnt paper fell as cream strips instead of char and ash.
		material.vertex_color_is_srgb = true
		voxel.material = material
		mm = MultiMesh.new()
		mm.mesh = voxel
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
		var skel: CreatureBones = (actor as Creature).visual.bones if actor is Creature and (actor as Creature).visual != null else null
		bone_of_bin.clear()
		var votes := {}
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
			if skel != null:
				var vote := Vector2i(_bin(key),skel.bone_of(low+key))
				votes[vote] = int(votes.get(vote,0))+1
			i += 1
		if skel != null:
			bone_of_bin.resize(counts.size())
			var most := PackedInt32Array()
			most.resize(counts.size())
			for vote: Vector2i in votes:
				if votes[vote] > most[vote.x]:
					most[vote.x] = votes[vote]
					bone_of_bin[vote.x] = vote.y
		_lpos.clear()
		_single = 1
		_index_cells()
		cellmap = cell_map()
		fit_collider()

	# The cell spacing and model coordinates stay in rest space. The physics
	# grid, mass distribution and chips all use the same growth factor.
	func resize(factor: float) -> void:
		part_scale = factor
		half_ext = Vector3(grid) * vf * factor * 0.5
		var sq := half_ext * half_ext
		inertia = Vector3(sq.y + sq.z, sq.x + sq.z, sq.x + sq.y) * mass / 3.0
		mm.mesh = mm.mesh.duplicate()
		(mm.mesh as BoxMesh).size = Vector3.ONE * vf * factor
		fit_collider()

	func _bin(key: Vector3i) -> int:
		var index := Vector3i((Vector3(key) + Vector3.ONE * 0.5) * Vector3(bins) / Vector3(grid))
		return index.x + bins.x * (index.y + bins.y * index.z)

	## A bending body's boxes each belong to one bone, and stand where it has carried them (Creature.follow_bones).
	func _fit_bones() -> void:
		var step := (half_ext * 2.0) / Vector3(bins)
		var slabs := []
		box_bone.clear()
		var kinds_ := {}
		for i in counts.size():
			if counts[i] > 0:
				if not kinds_.has(bone_of_bin[i]):
					var mask := PackedByteArray()
					mask.resize(counts.size())
					kinds_[bone_of_bin[i]] = mask
				kinds_[bone_of_bin[i]][i] = 1
		for id: int in kinds_:
			for b: Array in Greedy.boxes(bins.x, bins.y, bins.z, kinds_[id]):
				var corner := Vector3(b[0], b[1], b[2])
				var end := Vector3(b[3], b[4], b[5]) + Vector3.ONE
				slabs.append(AABB(corner * step - half_ext, (end - corner) * step))
				box_bone.append(id)
		box_rest = slabs
		for cs: CollisionShape3D in boxes:
			cs.basis = Basis.IDENTITY
		_set_boxes(slabs)

	## The engine rebuilds the body's whole shape for every box that moves, so they take turns: `most` boxes a step, and only
	## those that have really gone somewhere. `most` 0: all of them, now.
	func follow_bones(skel: CreatureBones, middle: Vector3, most := 0) -> void:
		var k := part_scale
		var n := mini(boxes.size(),box_bone.size())
		var moved := 0
		for look in (n if most == 0 else mini(n,most*4)):
			_turn = (_turn+1)%n
			var t: Transform3D = skel.now[box_bone[_turn]]
			var c := (box_rest[_turn] as AABB).get_center()
			var to := Transform3D(t.basis.orthonormalized(),(t*(c/k+middle)-middle)*k)
			var cs := boxes[_turn] as CollisionShape3D
			var was := cs.transform
			if was.origin.distance_squared_to(to.origin) < 0.0002*k*k and was.basis.x.dot(to.basis.x) > 0.9992 and was.basis.y.dot(to.basis.y) > 0.9992:
				continue
			cs.transform = to
			moved += 1
			if moved == most:
				return

	func fit_collider() -> void:
		if not bone_of_bin.is_empty():
			_fit_bones()
			return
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
			var local_key := k - low
			var id := _cell(local_key.x, local_key.y, local_key.z)
			if id < 0 or not alive[id]:
				continue
			alive[id] = 0
			alive_count -= 1
			_cell_out(id)
			indices.append(id)
			var bin_id := _bin(local_key)
			counts[bin_id] -= 1
			if counts[bin_id] == 0:
				rebuild = true
		if rebuild:
			fit_collider()
		return indices

	## HitChips takes its voxels through here (REACTIONS.md 2.4): the cells leave the creature's drawing and its colliders through
	## Creature.erase_cells (no scatter: HitChips makes the pieces), and a boss's puzzle part keeps its guarded floor (only its own
	## solution breaks it open). Returns VoxelPart.remove_voxels' records.
	func remove_voxels(indices: Array, _smear := true, _notify := true) -> Array:
		var a := fighter as Creature
		if a == null or not is_instance_valid(a):
			return super.remove_voxels(indices, _smear, _notify)
		var out := []
		var keys := []
		var lps := local_positions()
		var gt := global_transform
		var keep := a.quest_floor()
		for i in indices:
			if i < 0 or i >= fx.size() or alive[i] == 0:
				continue
			var k := grid_key(i)
			if not a.visual.cells.has(k):
				continue
			var sec := a._section(k)
			if keep.has(sec):
				if int(keep[sec]) <= 0:
					continue
				keep[sec] = int(keep[sec]) - 1
			keys.append(k)
			out.append({"p": gt * lps[i], "color": colors[i], "kind": kinds[i], "veil": false, "i": i})
		if not keys.is_empty():
			a.erase_cells(keys, false)
		return out

	func _integrate_forces(body_state: PhysicsDirectBodyState3D) -> void:
		# Contacts go to Combat and a severed piece lies down, as on any VoxelPart.
		super._integrate_forces(body_state)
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
		_chapter_kg.sheet = float(weights[0])
		_chapter_kg.knot = float(weights[1])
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
	torso = _make_part(true)
	torso.global_position = spawn_at
	visual = Art.new()
	torso.add_child(visual)
	change_model(model_key if model_key != "" else key)
	torso.reset_physics_interpolation()



func _make_part(is_root: bool) -> Core:
	var body := Core.new()
	body.speed_limit = MAX_VELOCITY
	body.name = "torso" if is_root else "Section"
	body.collision_layer = VoxelPart.LAYER_BODY
	body.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON
	body.axis_lock_angular_x = is_root
	body.axis_lock_angular_z = is_root
	body.linear_damp = _body.linear_damp
	body.angular_damp = _body.angular_damp
	body.can_sleep = false
	body.continuous_cd = true
	# As every VoxelPart (VoxelPart.configure): its contacts reach Combat.report.
	body.contact_monitor = true
	body.max_contacts_reported = int(_body.contacts)
	var material := PhysicsMaterial.new()
	material.friction = _body.friction
	body.physics_material_override = material
	add_child(body)
	return body


func change_model(key: String) -> void:
	if _catalog.is_empty():
		var data: Array = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		for description: Dictionary in data:
			_catalog[description.id] = description
	if not _catalog.has(key):
		push_error("Missing creature model " + key)
		return
	model_id = key
	_row = {}
	var model: Dictionary = _catalog[key]
	var dim: Array = model.dimensions
	var grid_size := Vector3i(int(dim[0]), int(dim[1]), int(dim[2]))
	extent = Vector3(grid_size) * float(model.voxel_m)
	display_name = str(model.en)
	visual.load_art(model_id, extent)
	_grid = grid_size
	_whole_cells = int(model.cell_count)
	_kilograms = float(cfg.mass)
	if key == "great_ink_drop":
		_kilograms *= float(_whole_cells) / float(_catalog.ink_drop.cell_count)
	_layout = Rig.layout(model_id, visual._names)
	_stock.clear()
	for index in visual._ids:
		var section: String = visual._names[index]
		_stock[section] = _stock.get(section, 0) + 1
	_build_parts()


func _build_parts() -> void:
	rig.clear()
	var velocity := torso.linear_velocity
	var angular := torso.angular_velocity
	for prev in parts:
		if prev != torso and is_instance_valid(prev):
			prev.free()
	parts = [torso]
	by_name = {"torso": torso}
	bodies.clear()
	centers.clear()
	_remaining.clear()
	_counts.clear()
	var groups := {}
	var bounds := {}
	for key: Vector3i in visual.cells:
		var section := _section(key)
		var primary: String = _layout[section]
		_remaining[section] = _remaining.get(section, 0) + 1
		if not groups.has(primary):
			groups[primary] = []
			bounds[primary] = [key, key]
		groups[primary].append(key)
		var box: Array = bounds[primary]
		box[0] = (box[0] as Vector3i).min(key)
		box[1] = (box[1] as Vector3i).max(key)
	var main := Rig.root(model_id)
	if not groups.has(main):
		var largest := 0
		for name_: String in groups:
			if groups[name_].size() > largest:
				main = name_
				largest = groups[name_].size()
	if groups.is_empty():
		torso.collision_layer = 0
		return
	for primary: String in groups:
		var root_part := primary == main
		var part: Core = torso as Core if root_part else _make_part(false)
		var lo: Vector3i = Vector3i.ZERO if root_part else bounds[primary][0]
		var size: Vector3i = _grid if root_part else (bounds[primary][1] as Vector3i) - lo + Vector3i.ONE
		var center := (Vector3(lo) + Vector3(size - _grid) * 0.5) * float(visual.voxel_m)
		centers[primary] = center
		bodies[primary] = part
		if not root_part:
			parts.append(part)
			part.name = primary
			part.global_transform = torso.global_transform.translated_local(center)
		var local := {}
		for key: Vector3i in groups[primary]:
			local[key - lo] = visual.cells[key]
		_counts[primary] = local.size()
		part.low = lo
		part.primary = primary
		var paper := model_id.begins_with("foldling_")
		var kg: float = (_chapter_kg.sheet if paper else _kilograms) * local.size() / float(_whole_cells)
		if paper and root_part:
			kg += float(_chapter_kg.knot) * (1.0 - float(visual.knot_loss()))
		part.configure(self, local, size, visual.voxel_m, kg)
		part.material_kg = part.mass
		part.part_name = "torso" if root_part else primary
		part.def.name = part.part_name
		by_name[primary] = part
		part.collision_layer = VoxelPart.LAYER_BODY
		part.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON
		part.linear_velocity = velocity + angular.cross(torso.global_basis * center)
		part.angular_velocity = angular
		part.gravity_scale = 0.0 if float(cfg.lift) > 0.0 else 1.0
		part.reset_physics_interpolation()
	body_mass = total_mass()
	rig.build(self, bodies, centers)


func resize_ink(units: int, available_kg := -1.0) -> void:
	var ink := torso as Core
	var capacity := int(memory.spec.body.max_units)
	_kilograms = units * float(memory.spec.body.unit_mass_kg)
	if available_kg >= 0.0:
		# Some ink may already have splashed onto the wall. Resampling a
		# wounded drop must not turn that stain back into live material.
		_kilograms = available_kg * _whole_cells / maxf(1.0,ink.alive_count)
	ink.material_kg = _kilograms * float(ink.alive_count) / float(_whole_cells)
	ink.mass = maxf(0.001, ink.material_kg + float(memory.get("load_kg", 0.0)))
	var previous_scale := ink.part_scale
	ink.resize(pow(float(units)/capacity, 1.0/3.0) if units > 1 else 1.0)
	# A lodged stone can bind before the next animation pass. Resize the
	# current pose with the collider, keeping any squash already in it.
	visual.transform = visual.transform.scaled(Vector3.ONE * (ink.part_scale / previous_scale))
	body_mass = ink.mass


func drive_joints(dt: float) -> void:
	if not _collapsed:
		rig.drive(self, dt)


## The colliders go where the bones have carried what they stand for.
func follow_bones(most := 0) -> void:
	if visual.bones == null or _collapsed:
		return
	var each := ceili(float(most)/bodies.size())      # (`most` boxes a step for the whole creature; 0: all of them)
	for primary: String in bodies:
		var part: Core = bodies[primary]
		if is_instance_valid(part) and part.alive_count > 0:
			part.follow_bones(visual.bones,centers[primary],each)


func set_pose(pose: Transform3D) -> void:
	var delta := pose * torso.global_transform.affine_inverse()
	for part: VoxelPart in parts:
		part.global_transform = delta * part.global_transform
		part.reset_physics_interpolation()


func total_mass() -> float:
	var kg := 0.0
	for part: VoxelPart in parts:
		if part.alive_count > 0:
			kg += part.mass
	return kg


func _section(key: Vector3i) -> String:
	return visual._names[visual._ids[visual._slots[key]]]


func active_part(section: String) -> bool:
	return int(_remaining.get(section, 0)) > 0


func body_for(section: String) -> VoxelPart:
	return bodies.get(_layout.get(section, section), torso)


func missing_keys() -> Array[Vector3i]:
	var missing: Array[Vector3i] = []
	for key: Vector3i in visual._slots:
		if not visual.cells.has(key):
			missing.append(key)
	return missing


func keep_only(names: Array) -> void:
	var lost := []
	for key: Vector3i in visual.cells:
		if _section(key) not in names:
			lost.append(key)
	visual.remove_keys(lost)
	_build_parts()


func _frames() -> Array[Transform3D]:
	var frames: Array[Transform3D] = []
	for i in visual._names.size():
		var node: MeshInstance3D = visual._parts[i]
		frames.append(node.global_transform.translated_local(-visual._rest[i] - extent * 0.5 + Vector3.ONE * float(visual.voxel_m) * 0.5))
	return frames


## A cell's centre in the world, wherever its part is (posed, folding or lying in remains).
func cell_world(key: Vector3i, frames: Array[Transform3D] = []) -> Vector3:
	if _moving_paper():
		return torso.to_global(visual.posed_point(key))
	if frames.is_empty():
		frames = _frames()
	return frames[visual._ids[visual._slots[key]]] * _place(key)


## Cell `key` in its part's own grid (metres), bent as the body is.
func _place(key: Vector3i) -> Vector3:
	var unit: float = visual.voxel_m
	if visual.bones == null:
		return Vector3(key)*unit
	return visual.bones.cell(key)+extent*0.5-Vector3.ONE*unit*0.5


## The cells worth looking at for something within `r` of `p`: all of them, or of a body that bends only those near it.
func _around(p: Vector3, r: float) -> Array:
	if visual.bones == null:
		return visual.cells.keys()
	return visual.bones.near(visual.global_transform.affine_inverse()*p,r/maxf(0.01,visual.global_basis.get_scale().x)+_joint_play,visual.cells)


func _moving_paper() -> bool:
	return model_id.begins_with("foldling_") and not visual._paper.positions.is_empty()


func _nearest(at: Vector3, section: String = "") -> Vector3i:
	var best := INF
	var closest := Vector3i(-1,-1,-1)
	var frames := _frames()
	var unit: float = visual.voxel_m
	var ids: PackedByteArray = visual._ids
	var slots: Dictionary = visual._slots
	var filter: int = visual._names.find(section)
	var moving := _moving_paper()
	var among: Array = []
	if visual.bones != null:
		for r: float in [0.3,1.2,4.0]:
			among = _around(at,r)
			if filter >= 0:
				among = among.filter(func(k: Vector3i) -> bool: return ids[slots[k]] == filter)
			if not among.is_empty():
				break
	if among.is_empty():
		among = visual.cells.keys()
	for k: Vector3i in among:
		var i := ids[slots[k]]
		if filter >= 0 and i != filter:
			continue
		var spot := torso.to_global(visual.posed_point(k)) if moving else frames[i] * (_place(k) if visual.bones else Vector3(k) * unit)
		var ds := at.distance_squared_to(spot)
		if ds < best:
			closest = k
			best = ds
	return closest


func part_at(at: Vector3) -> String:
	var k := _nearest(at)
	return _section(k) if k.x >= 0 else ""


func part_target(section: String) -> Vector3:
	if section == "knot" and model_id.begins_with("foldling_"):
		return torso.to_global(visual.knot_center())
	var i: int = visual._names.find(section)
	if i < 0 or not active_part(section):
		return pos()
	var point: Vector3 = visual._parts[i].global_position
	var k := _nearest(point, section)
	return torso.to_global(visual.posed_point(k)) if k.x >= 0 else point


func pos() -> Vector3:
	return torso.global_position if is_instance_valid(torso) else home


func seek(goal: Vector3, speed: float, dt: float) -> void:
	if not alive or dt <= 0.0 or (rx != null and rx.busy()):
		return   # (staggered, down, rising or gripped: its drive is off, CreatureReact)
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
	for part: VoxelPart in parts:
		part.gravity_scale = torso.gravity_scale
		part.apply_central_impulse(accel * part.mass * dt)


func face(at: Vector3, dt: float) -> void:
	var offset := at - pos()
	if rx != null and rx.busy():
		return
	if dt <= 0.0 or offset.x * offset.x + offset.z * offset.z < 0.00001:
		return
	yaw = torso.global_rotation.y
	var turn := angle_difference(yaw, atan2(offset.x, offset.z))
	torso.angular_velocity = Vector3.UP * clampf(turn / dt, -TURN_RATE, TURN_RATE)


func kick(impulse: Vector3) -> void:
	if alive and impulse.is_finite():
		var dv := (impulse / maxf(0.001, total_mass())).limit_length(MAX_VELOCITY)
		for part: VoxelPart in parts:
			part.apply_central_impulse(dv * part.mass)


func lost_fraction() -> float:
	return 1.0 - float(visual.cell_count()) / maxf(1.0, _whole_cells)


func _release(part: Core, voxels: Array, axis: Vector3, kg: float) -> void:
	if voxels.is_empty():
		return
	if BossDeath.has(self):
		# What a blow takes off a boss comes down in lumps: one slab of it would hide the fight and lie on the winner.
		var lumps := BossDeath.lumps(voxels)
		if lumps.size() > 1:
			for lump: Array in lumps:
				_release(part, lump, axis, kg * lump.size() / voxels.size())
			return
	var live := get_tree().get_nodes_in_group(CHIP_GROUP)
	if live.size() >= PIECE_CAP:
		live[0].remove_from_group(CHIP_GROUP)
		live[0].queue_free()
	_chip_seed += 1
	var spin := Vector3(sin(_chip_seed), cos(_chip_seed * 1.7), sin(_chip_seed * 0.8)) * 5.0
	var piece := Chunk.spawn(part, voxels, axis, null, Vector3.ZERO, 2.0, spin)
	if piece != null:
		piece.add_to_group(CHIP_GROUP)
		piece.set_meta("cells_m3", voxels.size() * pow(part.vf * part.part_scale, 3.0))
		piece.mass = maxf(0.001, kg)


func erase_cells(keys: Array, scatter: bool = false, axis := Vector3.DOWN, school := "") -> int:
	var buckets := {}
	for key: Vector3i in keys:
		if not visual.cells.has(key):
			continue
		var section := _section(key)
		var id: String = _layout[section]
		if not buckets.has(id):
			buckets[id] = []
		buckets[id].append(key)
	if buckets.is_empty():
		return 0
	var removed_count := 0
	var frames := _frames()
	var all_keys: Array = []
	var moving := _moving_paper()
	for id: String in buckets:
		var part: Core = bodies[id]
		var indices := part.take(buckets[id])
		if indices.is_empty():
			continue
		var voxels := []
		for index: int in indices:
			var k := part.grid_key(index)
			var section := _section(k)
			_remaining[section] -= 1
			all_keys.append(k)
			if not scatter:
				continue
			var tint: Color = part.colors[index]
			if school == "fire" and model_id.begins_with("foldling_"):
				# Burnt paper crumbles to char and ash flakes (DESIGN palette), never clean paper.
				tint = Art.FoldlingSurface.ASH if index % 3 else Art.FoldlingSurface.INKS.burn
			elif school == "fire":
				tint = tint.darkened(0.56)
			elif school == "ice":
				tint = tint.lerp(Color("b2f1ff"), 0.5)
			tint = BossDeath.tone(self, tint)
			var frame: Transform3D = frames[visual._ids[visual._slots[k]]]
			var point := torso.to_global(visual.posed_point(k)) if moving else frame * _place(k)
			voxels.append({"p": point, "color": tint, "i": index})
		var unit_kg := float(_chapter_kg.sheet if model_id.begins_with("foldling_") else _kilograms) / _whole_cells
		var kg := minf(part.material_kg, unit_kg * indices.size())
		part.mass = maxf(0.001, part.mass - kg)
		part.material_kg = maxf(0.0, part.material_kg - kg)
		if scatter:
			var liquid: bool = cid == "ink_drops" and memory.has("spec") and memory.state not in ["dried","frozen"]
			if liquid:
				var point: Vector3 = voxels[0].p
				var ray := PhysicsRayQueryParameters3D.create(point,point+axis*0.4+Vector3.DOWN*12.0,VoxelPart.LAYER_WORLD)
				var mark := get_world_3d().direct_space_state.intersect_ray(ray)
				if not mark.is_empty():
					visual.stain(mark.position,mark.normal,part.vf*pow(voxels.size(),1.0/3.0))
			else:
				_release(part, voxels, axis, kg)
			_last_removed.append({"part": part, "indices": indices, "voxels": voxels, "chunk": not liquid})
			voxels_lost.emit(self, parts.find(part), indices, voxels)
		removed_count += indices.size()
		if part.alive_count == 0:
			if part != torso:
				rig.detach(id)
				part.severed = true
				part.freeze = true
				_severed.append(part)
			part.collision_layer = 0
			part.collision_mask = 0
	visual.remove_keys(all_keys)
	body_ver += 1
	return removed_count


func sever_piece(section: String) -> void:
	var keys := []
	for k: Vector3i in visual.cells:
		if _section(k) == section:
			keys.append(k)
	erase_cells(keys, true)


## A copied lesson is still a real blow, but its caster has to remain
## legible. Use the same anchors for chips and loose pieces on that
## cast only. The next ordinary hit can still knock the cap off.
func _quest_parts() -> Array:
	if memory.has("copy_anchors") and last_spell_id>0 and memory.copy_ids.has(director.projectiles.event_for(last_spell_id)):
		return memory.copy_anchors
	return QUEST_PARTS


func _separate(part: Core, axis: Vector3, school: String) -> void:
	if part.alive_count == 0:
		return
	var anchors := _quest_parts()
	# Same face-connected flood as a wounded wizard. Runes, orbiting specks
	# and other pieces that floated before the cut keep their own anchors.
	for loose in part.loose_lumps():
		var lump := []
		var attached := false
		for idx: int in loose:
			var k := part.grid_key(idx)
			if part.anchor_cells.has(idx) or (boss and _section(k) in anchors):
				attached = true
				break
			lump.append(k)
		if not attached:
			erase_cells(lump, true, axis, school)
	if part == torso or part.alive_count == 0 or part.strikes < 2:
		return
	if part.alive_count * 2 > int(_counts[part.primary]):
		return
	# A torn outer page can share a rigid body with a guarded cover or
	# the glass around a heart. Do not detach the puzzle along with it.
	if boss and not _collapsed:
		for section: String in anchors:
			if active_part(section) and body_for(section) == part:
				return
	var rest := []
	for i in part.alive.size():
		if part.alive[i]:
			rest.append(part.grid_key(i))
	erase_cells(rest, true, axis, school)


func chip(at: Vector3, direction: Vector3, impulse: float, school: String, section := "", cut_normal := Vector3.ZERO, pointed := false, guarded := false, push := true) -> int:
	_last_removed = []
	last_cells = []
	_severed.clear()
	if impulse <= 0.0 or visual.cells.is_empty():
		return 0
	var axis := direction.normalized()
	if axis.is_zero_approx():
		axis = Vector3.UP
	last_part = part_at(at) if section == "" else section
	if visual.bones != null and not _collapsed:
		visual.bones.strike(torso.to_local(at),torso.global_basis.inverse()*axis,clampf(impulse/maxf(1.0,total_mass()),0.4,3.0)*float(_body.get("bone_throw",2.6)))
	var struck := body_for(last_part) as Core
	if not is_instance_valid(struck):
		return 0
	var j := minf(impulse, total_mass() * MAX_HIT_SPEED)
	if not push:
		pass   # (a spell's blow: its push is Knockback's alone, CreatureKnock; REACTIONS.md 2.0)
	elif _collapsed:
		struck.apply_impulse(axis * minf(j, struck.mass * MAX_HIT_SPEED), at - struck.global_position)
	else:
		# A strike accelerates the whole assembly and twists the actual limb.
		kick(axis * j)
		var torque := (at - struck.global_position).cross(axis * j)
		struck.apply_torque_impulse(torque.limit_length(struck.inertia.length() * float(_body.twist_cap)))
	var widths: Dictionary = _body.crater_width
	var width := float(widths.get(school, widths.other))
	var scales: Array = _body.crater_scale
	var volume_radius := pow(float(_whole_cells), 1.0/3.0) * struck.vf * struck.part_scale
	var radius := maxf(struck.vf * struck.part_scale, volume_radius * width * clampf(pow(impulse / STANDARD_BLOW, 1.0/3.0), float(scales[0]), float(scales[1])))
	if model_id.begins_with("foldling_") and age < float(memory.get("wet", 0.0)):
		radius *= pow(float(memory.spec.damage.wet_tear_mult), 1.0/3.0)
	var center := _nearest(at, last_part)
	if center.x < 0:
		return 0
	var frames := _frames()
	var ids: PackedByteArray = visual._ids
	var slots: Dictionary = visual._slots
	var moving := _moving_paper()
	var unit: float = visual.voxel_m
	var near := torso.to_global(visual.posed_point(center))
	# As with Fighter.apply_hit, a blade cuts in the plane of its edge
	# and velocity. A point or ordinary bolt makes a local cavity instead.
	var plane := cut_normal.normalized()
	var slice := not plane.is_zero_approx()
	var limit := radius * radius * (4.0 if slice else 1.0)
	var thickness := unit * struck.part_scale * float(_body.slice_thickness)
	var affected := {}
	# A boss's puzzle parts lose surface cells to any blow but keep a guarded floor (their
	# puzzle stays readable and solvable) unless this blow is the solution that strikes them.
	var floor_share := float(CreatureDirector._balance.get("guarded_floor", 1.0))
	var spare := {}
	if boss and not _collapsed:
		for quest: String in _quest_parts():
			if _stock.has(quest) and (guarded or quest != last_part or quest not in QUEST_PARTS):
				spare[quest] = int(_remaining.get(quest, 0)) - ceili(float(_stock[quest]) * floor_share)
	var reach := radius * (2.0 if slice else 1.0) + (radius * 2.0 if pointed else 0.0)
	for key: Vector3i in _around(near, reach):
		var point := torso.to_global(visual.posed_point(key)) if moving else frames[ids[slots[key]]] * (_place(key) if visual.bones else Vector3(key) * unit)
		var delta := point - near
		if pointed:
			# Ice and metal pierce along the incoming velocity.
			var depth := delta.dot(axis)
			if depth < -thickness or depth > radius * 2.0 or delta.slide(axis).length_squared() > limit * 0.42:
				continue
		elif delta.length_squared() > limit or (slice and absf(plane.dot(delta)) > thickness):
			continue
		var name_ := _section(key)
		if spare.has(name_):
			if int(spare[name_]) <= 0:
				continue
			spare[name_] = int(spare[name_]) - 1
		var part := body_for(name_) as Core
		affected[part] = true
		last_cells.append(key)
	for part: Core in affected:
		if part.strikes == 0:
			for loose in part.loose_lumps():
				if not loose.is_empty():
					part.anchor_cells[loose[0]] = true
		part.strikes += 1
	var count: int = visual.cell_count()
	erase_cells(last_cells, true, axis, school)
	for part: Core in affected:
		_separate(part, axis, school)
	return count - int(visual.cell_count())


func apply_hit(part: VoxelPart, hit: Dictionary) -> Dictionary:
	var result := {"removed": [], "severed": [], "dmg": 0.0}
	if not parts.has(part) or untouchable:
		return result
	# A spell's blow (SpellHits.apply: it carries "chip") reads what the director or executor knew of it (pending_hit), pushes
	# nothing itself (Knockback did) and hands HitChips its damage: J x chip_dmg_per_Ns x the matter's resistance, so HitChips
	# takes the element's own shape on top of the crater, at most creature_max_share of its cells (REACTIONS.md 2.4).
	var spell := hit.has("chip")
	if spell and not pending_hit.is_empty():
		hit = hit.duplicate()
		for key in pending_hit:
			hit[key] = pending_hit[key]
		pending_hit = {}
	if spell and not hit.has("school"):
		hit = hit.duplicate()
		hit.school = str((hit.chip as Dictionary).get("school", ""))
		hit.kind = str((hit.chip as Dictionary).get("kind", ""))
	var velocity: Vector3 = hit.get("dir", Vector3.UP)
	var plane := Vector3.ZERO
	if hit.get("type") == "edge" or hit.get("kind") == "cut":
		var edge: Vector3 = hit.get("axis", Vector3.RIGHT)
		plane = edge.cross(velocity)
		if plane.is_zero_approx():
			plane = Vector3.UP.cross(velocity)
	result.dmg = float(chip(hit.get("point", part.global_position), velocity,
		float(hit.get("impulse", 0.0)), str(hit.get("school", "")), str(hit.get("section", "")), plane, hit.get("type") == "point",
		bool(hit.get("guarded", false)), not spell))
	if spell:
		var row := react_row()
		var school := str(hit.get("school", ""))
		var matter := CreatureReactData.matter_of(row, last_part)
		var resist := float(((CreatureReactData.shared().matter_resist as Dictionary).get(matter, {}) as Dictionary).get(school, 1.0))
		var shares: Array = CreatureReactData.arr("creature_max_share")
		var cap := float(shares[1] if str(hit.get("section", last_part)) in (row.get("sever", {}) as Dictionary) else shares[0]) * float(_whole_cells) / 0.8
		var dmg := float(hit.get("impulse", 0.0)) * CreatureReactData.f("chip_dmg_per_Ns") * resist * float(hit.get("chip_share", 1.0))
		result.dmg = maxf(float(result.dmg), minf(dmg, cap))
		_sever_by_damage(part, hit, result)
	result.removed = _last_removed
	result.severed = _severed.duplicate()
	return result


func collapse() -> void:
	if _collapsed or not is_instance_valid(torso):
		return
	if model_id.begins_with("foldling_"):
		if model_id != "foldling_sheet" and not memory.get("crumpled", false):
			change_model("foldling_sheet")
		visual.fade_knot()
	if cid == "ink_drops" and memory.has("spec"):
		var ink_state: String = memory.state
		if ink_state in ["frozen", "dried"]:
			_crumble_ink(ink_state)
		visual.spill(float(memory.spec.attacks.leap_splash.splash_radius_m[int(memory.units > 1)]))
	_collapsed = true
	state = "dead"
	rig.clear()
	for part: Core in parts:
		part.axis_lock_angular_x = false
		part.axis_lock_angular_z = false
		part.gravity_scale = 1.0
		part.can_sleep = true
		part.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS
		part.collision_layer = VoxelPart.LAYER_DEBRIS if part.alive_count > 0 else 0
		part.severed = part != torso
		if part.alive_count > 0:
			# It dies the way the last blow pushed it (its speed and way; a spin about the axis square to it), else it slumps.
			var v: Vector3 = last_knock.get("v", Vector3.ZERO)
			var spread := (part.global_position - pos()).normalized()
			if v.length() > 0.05:
				part.apply_central_impulse(v * part.mass)
				var axis := Vector3.UP.cross(Vector3(v.x, 0.0, v.z).normalized()) if Vector3(v.x, 0.0, v.z).length() > 0.05 else Vector3.RIGHT
				part.angular_velocity += axis * v.length() * CreatureReactData.f("anim.death_spin_k") * (1 + parts.find(part) % 3)
			else:
				part.apply_central_impulse((spread + Vector3.UP * 0.4) * part.mass)
				part.angular_velocity += Vector3(0.35, -0.7, 0.6) * (1 + parts.find(part) % 3)
	if BossDeath.has(self) and director is CreatureDirector:   # (a body alone, with no fight round it, just falls apart)
		memory.fall = BossDeath.new(self)   # (a boss gives way in a manner of its own: boss_death.gd)
	_sync_remains()
	died.emit(self, "creature")


func _crumble_ink(ink_state: String) -> void:
	var limits: Array = memory.spec.death.crumbs
	var n := int(limits[0]) + serial % (int(limits[1]) - int(limits[0]) + 1)
	n = mini(n * int(memory.units), visual.cells.size())
	if n <= 0:
		return
	# Partition the actual remaining material, preserving each cell once.
	var keys: Array = visual.cells.keys()
	for i in n:
		var arc := Vector3(0.65, 0.75, 0.0).rotated(Vector3.UP, TAU * i / n)
		erase_cells(keys.slice(i * keys.size() / n, (i+1) * keys.size() / n),
			true, arc, "ice" if ink_state == "frozen" else "fire")


func _sync_remains() -> void:
	visual.transform = Transform3D.IDENTITY
	for i in visual._names.size():
		var section: String = visual._names[i]
		var primary: String = _layout[section]
		if not bodies.has(primary):
			continue
		var part: Core = bodies[primary]
		var mesh: MeshInstance3D = visual._parts[i]
		if memory.has("fall") and memory.fall.held.has(section):
			mesh.global_transform = memory.fall.held[section]
			continue
		var frame := part.global_transform.scaled_local(Vector3.ONE * part.part_scale)
		mesh.global_transform = frame.translated_local(visual._rest[i] - centers[primary])


func _physics_process(dt: float) -> void:
	if _collapsed:
		death_age += dt
		if memory.has("fall"):
			memory.fall.step(dt)
		if visual.motion != null:
			visual.motion.fall(visual,dt)
		_sync_remains()
		return
	if still:
		return
	if rx != null:
		rx.tick(dt)
	if moves != null and alive:
		moves.tick(dt)


# ------------------------------------------------------------------------------------------------ the shared framework's side

## Its answer to spells (CreatureReact), made on first use.
func reactor() -> CreatureReact:
	if rx == null:
		rx = CreatureReact.new(self)
	return rx


## Its row in data/creatures/react.json (by cid, then model; a creature with no row reacts by its mass: CreatureReactData.of).
func react_row() -> Dictionary:
	if _row.is_empty():
		_row = CreatureReactData.of(cid, model_id, total_mass())
	return _row


## The mass the push is reckoned on: its row's design mass (react.json M), or its bodies' when it has no row.
func react_mass() -> float:
	var row := react_row()
	return total_mass() if row.has("_default") else float(row.M)


## Knocked down or thrown: its upright lock lets go (the torso tips over, CreatureKnock).
func unlock_upright() -> void:
	if is_instance_valid(torso):
		torso.axis_lock_angular_x = false
		torso.axis_lock_angular_z = false


## Its get-up (CreatureReact, over getup_s): the torso turned back upright about its own yaw in `left` s; `done`: set upright, the
## lock back on, the whole assembly moved with it (set_pose keeps its joints' shape).
func right_itself(left: float, done: bool) -> void:
	if not is_instance_valid(torso):
		return
	var fwd := torso.global_basis.z
	var yaw_now := atan2(fwd.x, fwd.z) if Vector2(fwd.x, fwd.z).length() > 0.05 else torso.global_rotation.y
	var goal := Basis(Vector3.UP, yaw_now)
	if done:
		var p := torso.global_position
		p.y = maxf(p.y, home.y)
		set_pose(Transform3D(goal, p))
		torso.angular_velocity = Vector3.ZERO
		torso.axis_lock_angular_x = true
		torso.axis_lock_angular_z = true
		return
	var q := (goal * torso.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	var ang := q.get_angle()
	if ang > 0.001:
		torso.angular_velocity = q.get_axis().normalized() * ang / maxf(left, 0.05)


## What its puzzle parts may still lose (section -> cells above the guarded floor) when it is a boss; {} otherwise.
func quest_floor() -> Dictionary:
	var keep := {}
	if not boss or _collapsed:
		return keep
	var floor_share := float(CreatureDirector._balance.get("guarded_floor", 1.0))
	for quest: String in _quest_parts():
		if _stock.has(quest) and (quest not in QUEST_PARTS or not bool(pending_hit.get("solution", false))):
			keep[quest] = int(_remaining.get(quest, 0)) - ceili(float(_stock[quest]) * floor_share)
	return keep


## Sever by damage (REACTIONS.md 2.10): a section its row lets come off (row.sever: stages) takes a deep blow first (its first stage:
## the J past sever_Ns_per_kg23[0] x m^(2/3), x sever_blunt_k for a blunt blow) and comes off on a later spell past [1]; one part a
## spell (SpellHits' "nosever" once a spell severed), never a puzzle part, never on a no_sever body.
func _sever_by_damage(part: VoxelPart, hit: Dictionary, result: Dictionary) -> void:
	var row := react_row()
	if bool(row.get("no_sever", false)) or bool(hit.get("nosever", false)) or not alive:
		return
	var sec := str(hit.get("section", last_part))
	var sv: Dictionary = row.get("sever", {})
	if not sv.has(sec) or sec in _quest_parts() or not active_part(sec):
		return
	var body := body_for(sec)
	if body == torso:
		return
	var th: Array = CreatureReactData.arr("sever_Ns_per_kg23")
	var J := float(hit.get("impulse", 0.0))
	var edge := str(hit.get("type", "")) in ["edge", "point"] or str(hit.get("kind", "")) == "cut"
	var need_k := 1.0 if edge else CreatureReactData.f("sever_blunt_k")
	var m23 := pow(maxf(0.001, body.mass), 2.0 / 3.0)
	var dmgs: Dictionary = memory.get("sever_dmg", {})
	var d := float(dmgs.get(sec, 0.0)) + J / (m23 * need_k)
	dmgs[sec] = d
	memory["sever_dmg"] = dmgs
	var stages: Dictionary = memory.get("sever_stage", {})
	var stage := int(stages.get(sec, 0))
	var spell_id := int(hit.get("spell", last_spell_id))
	var one := int(sv[sec]) <= 1
	var off := false
	if stage == 0 and d >= float(th[0]):
		if one:
			off = true
		else:
			stages[sec] = 1   # (deep-cut or cracked: the first stage)
			memory["sever_spell"] = spell_id
	elif stage == 1 and d >= float(th[1]) and (spell_id == 0 or spell_id != int(memory.get("sever_spell", -1))):
		off = true
	memory["sever_stage"] = stages
	if off:
		var n: int = visual.cell_count()
		sever_piece(sec)
		stages[sec] = 2
		if visual.cell_count() < n:
			result.severed = [body]


func paper_knot_damage(local_at: Vector3, radius: float) -> int:
	var whole := Art.FoldlingSurface.KNOT_COUNT
	var count: int = visual.damage_knot(local_at, radius)
	if count > 0:
		var kg: float = float(_chapter_kg.knot) * float(count) / float(whole)
		torso.mass = maxf(0.001, torso.mass - kg)
		(torso as Core).material_kg = maxf(0.0, (torso as Core).material_kg - kg)
	return count
