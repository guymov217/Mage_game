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
var last_wear := 0.0               # what the last blow was worth in cells (it breaks out fewer: body.json break_share)
var _unseen := 0.0                 # wear that has broken nothing out, as a share of the whole
var _worn := {}                    # the same in cells, by part (a puzzle part's floor counts it)
var _tired := {}                   # the cells a blow has worn and left standing: they are worn once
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
			if skel.ids[box_bone[_turn]] in CreatureBones.SPILT:
				continue   # (the whale's ink stays on the stone as it leaps: its box down there stood the whale on a pillar)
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
			if not a.model_id.begins_with("foldling_") and a.cid != "ink_drops":
				var more := 1.0 / float(a._body.break_share) - 1.0
				a._unseen += keys.size() * more / maxf(1.0, a._whole_cells)
				var by := {}
				for k: Vector3i in keys:
					by[a._section(k)] = int(by.get(a._section(k), 0)) + 1
				for sec: String in by:
					a._worn[sec] = int(a._worn.get(sec, 0)) + roundi(by[sec] * more)
			a.erase_cells(keys, false)
			if strikes > 0:
				a.drop_cut([self], Vector3.DOWN, "")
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
	if visual.cells.size() == _whole_cells:
		_links_of()          # (while it is whole, and before anyone fights it)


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


## Its parts, those that stand on one frame together: [[the frame (a part's own grid, metres, to the world), {part ids}], ...].
func _groups(frames: Array[Transform3D]) -> Array:
	var out := []
	for id in frames.size():
		var mine := []
		for g: Array in out:
			if (g[0] as Transform3D).is_equal_approx(frames[id]):
				mine = g
				break
		if mine.is_empty():
			mine = [frames[id], {}]
			out.append(mine)
		mine[1][id] = true
	return out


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
	if _moving_paper():
		for k: Vector3i in visual.cells:
			if filter >= 0 and ids[slots[k]] != filter:
				continue
			var ds := at.distance_squared_to(torso.to_global(visual.posed_point(k)))
			if ds < best:
				closest = k
				best = ds
		return closest
	var groups := _groups(frames)
	# (What does not bend is looked for close by first, in every part; only where there is none of it, one cell after another.)
	var tries := groups if visual.bones != null else groups+groups
	for turn in tries.size():
		var g: Array = tries[turn]
		var only: Dictionary = g[1]
		if filter >= 0:
			if not only.has(filter):
				continue
			only = {filter: true}
		var all_ := turn >= groups.size()
		if all_ and best < pow(8.0*unit*float(visual.global_basis.get_scale().x),2.0):
			break
		var f: Transform3D = g[0]
		if absf(f.basis.determinant()) < 1.0e-10:
			continue
		var p := f.affine_inverse()*at
		var scale := f.basis.get_scale().abs().x
		var found := []
		if visual.bones != null:
			found = visual.bones.nearest(p-extent*0.5+Vector3.ONE*unit*0.5,visual.cells,ids,slots,only,sqrt(best)/scale)
		else:
			found = _nearest_still(p/unit,only,sqrt(best)/scale/unit,all_)
		if not found.is_empty():
			closest = found[0]
			best = pow(float(found[1])*scale*(1.0 if visual.bones != null else unit),2.0)
	return closest


## The live cell of the parts `only` nearest to `c` (in cells): [cell, distance], or nothing nearer than `most`: ring by ring
## outward through 8 of them, or (`all_`) one by one.
func _nearest_still(c: Vector3, only: Dictionary, most: float, all_: bool) -> Array:
	var ids: PackedByteArray = visual._ids
	var slots: Dictionary = visual._slots
	var cells: Dictionary = visual.cells
	var best := most
	var out := []
	var mid := Vector3i(c.round())
	if not all_:
		if not AABB(-Vector3.ONE*9.0,Vector3(_grid)+Vector3.ONE*18.0).has_point(c):
			return out
		for r in 9:
			if r-0.87 > best:
				return out
			for x in range(-r,r+1):
				for y in range(-r,r+1):
					var step := 1 if absi(x) == r or absi(y) == r or r == 0 else 2*r
					for z in range(-r,r+1,step):
						var k := mid+Vector3i(x,y,z)
						if cells.has(k) and only.has(ids[slots[k]]):
							var d := c.distance_to(k)
							if d < best:
								best = d
								out = [k,d]
		return out
	for k: Vector3i in cells:
		if only.has(ids[slots[k]]):
			var d := c.distance_to(k)
			if d < best:
				best = d
				out = [k,d]
	return out


## The live cells within `reach` (metres) of cell `center`, each with how far it lies from it in the world. What bends is measured
## along its flesh, as it was built.
func _about(center: Vector3i, near: Vector3, reach: float) -> Array:
	var out := []
	if _moving_paper():
		for k: Vector3i in visual.cells:
			var d := torso.to_global(visual.posed_point(k))-near
			if d.length_squared() <= reach*reach:
				out.append([k,d])
		return out
	var unit: float = visual.voxel_m
	var ids: PackedByteArray = visual._ids
	var slots: Dictionary = visual._slots
	var cells: Dictionary = visual.cells
	for g: Array in _groups(_frames()):
		var f: Transform3D = g[0]
		if absf(f.basis.determinant()) < 1.0e-10:
			continue
		var c := Vector3(center)
		var turn := f.basis*unit
		if visual.bones != null:
			turn = f.basis*visual.bones.frame_at(visual._center(center)).basis*unit
		else:
			c = f.affine_inverse()*near/unit
		var r := reach/maxf(0.0001,turn.get_scale().abs()[turn.get_scale().abs().min_axis_index()])
		var lo := Vector3i((c-Vector3.ONE*r).ceil()).clamp(Vector3i.ZERO,_grid)
		var hi := Vector3i((c+Vector3.ONE*r).floor()).clamp(-Vector3i.ONE,_grid-Vector3i.ONE)
		for x in range(lo.x,hi.x+1):
			for y in range(lo.y,hi.y+1):
				var flat := r*r-(x-c.x)*(x-c.x)-(y-c.y)*(y-c.y)
				if flat < 0.0:
					continue
				var deep := sqrt(flat)
				for z in range(maxi(lo.z,ceili(c.z-deep)),mini(hi.z,floori(c.z+deep))+1):
					var k := Vector3i(x,y,z)
					if cells.has(k) and g[1].has(ids[slots[k]]):
						out.append([k,turn*(Vector3(k)-c)])
	return out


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


## A place on the body as it was modelled (in the torso's own frame), where its flesh is now, in the world. Every aim, mark and
## string that lies on a creature asks here; `torso.to_global` is only where it would be if the body never bent.
func flesh_at(p: Vector3) -> Vector3:
	if visual == null or visual.bones == null:
		return torso.to_global(p)
	var tr: Transform3D = visual.transform
	var q := tr.affine_inverse()*p
	return torso.global_transform*(tr*(visual.bones.flesh(q)*q))


## The same, with how the flesh has turned there: a frame to paint in.
func flesh_frame(p: Vector3) -> Transform3D:
	if visual == null or visual.bones == null:
		return torso.global_transform.translated_local(p)
	return Transform3D(torso.global_basis*visual.bones.flesh(visual.transform.affine_inverse()*p).basis,flesh_at(p))


func pos() -> Vector3:
	return torso.global_position if is_instance_valid(torso) else home


# Some size effects change voluntary pace. A Creature steers through
# seek(), not Fighter's walking timer. Keep impulses and gravity alone.
func _measured_speed(speed: float) -> float:
	if not has_meta(&"measure_owner"):
		return speed
	var owner_id := int(get_meta(&"measure_owner"))
	var spell: Object = instance_from_id(owner_id) if is_instance_id_valid(owner_id) else null
	if is_instance_valid(spell) and spell.has_method("measured_stride"):
		return speed * clampf(float(spell.call("measured_stride", self)), 0.0, 1.0)
	return speed


func seek(goal: Vector3, speed: float, dt: float) -> void:
	if not alive or dt <= 0.0 or (rx != null and rx.busy()):
		return   # (staggered, down, rising or gripped: its drive is off, CreatureReact)
	var offset := goal - pos()
	if has_meta(&"psychic_step"):
		offset = get_meta(&"psychic_step").drive(offset)
	if has_meta(&"winded_gasp"):
		# Limit a voluntary rush to the ordinary walking pace.
		# Preserve knockback, gravity, grabs and scripted attacks.
		speed = minf(speed, float(get_meta(&"winded_gasp").pace))
	# Wring limits only an active creature's intended walking pace.
	if has_meta(&"wrung_wound"):
		speed *= clampf(float(get_meta(&"wrung_wound")), 0.56, 1.0)
	if has_meta(&"hour_grip"):
		speed *= float(get_meta(&"hour_grip").speed(self))
	speed = _measured_speed(speed)
	if goal.y <= 0.0:
		torso.gravity_scale = 1.0
		offset.y = 0.0
	else:
		torso.gravity_scale = 0.0
	if has_meta(&"ord_rawhide_joint"):
		var shrink: Variant = get_meta(&"ord_rawhide_joint")
		if is_instance_valid(shrink):
			speed *= float(shrink.stride_factor(self))
	var desired := (offset * BRAKE_DISTANCE_RATE).limit_length(maxf(speed, 0.0))
	if has_meta(&"ord_drag_root"):
		desired *= Tuning.f("combo.anchored.move_mult")
	if has_meta(&"ord_bark_joint"):
		var bark_limitation: Variant = get_meta(&"ord_bark_joint")
		if is_instance_valid(bark_limitation):
			desired *= float(bark_limitation.stride_rate(self))
	if has_meta(&"ord_sunfed"):
		desired *= clampf(float(get_meta(&"ord_sunfed")),0.0,1.0)
	if has_meta(&"ord_frenzy"):
		var blood_chase := get_meta(&"ord_frenzy") as Node
		if is_instance_valid(blood_chase):
			desired = blood_chase.approach(self,desired)
	if has_meta(&"ord_brace_joint"):
		var force_limitation: Variant = get_meta(&"ord_brace_joint")
		if is_instance_valid(force_limitation):
			desired *= float(force_limitation.stride_rate(self))
	if has_meta(&"ord_lit_half"):
		var lamp_side: Variant = get_meta(&"ord_lit_half")
		if is_instance_valid(lamp_side):
			desired = lamp_side.walk_curve(self,desired)
	if has_meta(&"ord_warp_weft"):
		desired = _warp_stride(desired)
	var dv := desired - torso.linear_velocity
	if goal.y <= 0.0:
		# Horizontal steering leaves jump impulses and free fall untouched.
		dv.y = 0.0
	var accel := (dv * DRIVE_RESPONSE).limit_length(MAX_ACCELERATION)
	for part: VoxelPart in parts:
		part.gravity_scale = torso.gravity_scale
		part.apply_central_impulse(accel * part.mass * dt)


# A portal changes only the velocity along its radius, including
# while braking. Flight altitude and tangential steering remain free.
func _warp_stride(desired: Vector3) -> Vector3:
	var weave: Variant = get_meta(&"ord_warp_weft", false)
	if weave is Object and is_instance_valid(weave):
		return weave.stride(self, desired)
	return desired


func face(at: Vector3, dt: float) -> void:
	var offset := at - pos()
	if rx != null and rx.busy():
		return
	if dt <= 0.0 or offset.x * offset.x + offset.z * offset.z < 0.00001:
		return
	yaw = torso.global_rotation.y
	var turn := angle_difference(yaw, atan2(offset.x, offset.z))
	var turn_rate := TURN_RATE
	if has_meta(&"ord_poppy") and not has_meta(&"ord_clear_mind"):
		turn_rate *= Tuning.f("combo.poppy.slow_mult")
	if has_meta(&"frost_turn_rps"):
		turn_rate = minf(turn_rate,float(get_meta(&"frost_turn_rps")))
	torso.angular_velocity = Vector3.UP * clampf(turn / dt, -turn_rate, turn_rate)


func kick(impulse: Vector3) -> void:
	if alive and impulse.is_finite():
		var dv := (impulse / maxf(0.001, total_mass())).limit_length(MAX_VELOCITY)
		for part: VoxelPart in parts:
			part.apply_central_impulse(dv * part.mass)


## How far it is worn down: what it has lost, and what the blows were worth beyond what they broke out.
func lost_fraction() -> float:
	return minf(1.0, 1.0 - float(visual.cell_count()) / maxf(1.0, _whole_cells) + _unseen)


## What is left of a part, in cells, as the rules count it: the wear that broke nothing out is gone too.
func part_left(section: String) -> int:
	return maxi(0, int(_remaining.get(section, 0)) - int(_worn.get(section, 0)))


func _release(part: Core, voxels: Array, axis: Vector3, kg: float, whole := false) -> void:
	if voxels.is_empty():
		return
	if BossDeath.has(self) and not whole:
		# What a blow takes off a boss comes down in lumps: one slab of it would hide the fight and lie on the winner.
		var lumps := BossDeath.lumps(voxels)
		if lumps.size() > 1:
			for lump: Array in lumps:
				_release(part, lump, axis, kg * lump.size() / voxels.size())
			return
	# (A cut-off half is no chip: the next ones do not push it out.)
	var live := get_tree().get_nodes_in_group(CHIP_GROUP).filter(func(c: Node) -> bool: return not c.has_meta("cut_off"))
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
		if whole:
			_fit(piece, voxels)
			piece.set_meta("cut_off", voxels.size())
			piece.linear_velocity = part.velocity_at(piece.global_position) + axis * 0.7
			piece.angular_velocity = Vector3.UP.cross(axis) * 0.9
			get_tree().create_timer(float(_body.whole_piece_s), false, true).timeout.connect(piece.queue_free)   # (gone with its room before that: no call)


## A great piece lies on its own flesh, not on the corners of the box round it: a box for each third of it, each way.
func _fit(piece: Chunk, voxels: Array) -> void:
	var into := piece.global_transform.affine_inverse()
	var shape: CollisionShape3D = null
	for n in piece.get_children():
		if n is CollisionShape3D:
			shape = n
	if shape == null or voxels.size() < 60:
		return
	var whole := AABB(shape.position - piece.half, piece.half * 2.0)
	var steps := Vector3.ONE
	for i in 3:
		steps[i] = clampf(ceilf(whole.size[i] / (whole.size[whole.size.max_axis_index()] / 4.0)), 1.0, 4.0)
	var rough := {}
	for v in voxels:
		var p: Vector3 = into * (v.p as Vector3)
		var at := Vector3i(((p - whole.position) / whole.size * steps).clamp(Vector3.ZERO, steps - Vector3.ONE * 0.01))
		rough[at] = (rough[at] as AABB).expand(p) if rough.has(at) else AABB(p, Vector3.ZERO)
	var unit: float = visual.voxel_m
	shape.free()
	for at: Vector3i in rough:
		var box := BoxShape3D.new()
		var room := (rough[at] as AABB).grow(unit * 0.5)
		box.size = room.size
		var part := CollisionShape3D.new()
		part.shape = box
		part.position = room.get_center()
		piece.add_child(part)


func erase_cells(keys: Array, scatter: bool = false, axis := Vector3.DOWN, school := "", whole := false) -> int:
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
			if _tired.erase(k):
				_worn[section] = int(_worn.get(section, 0)) - 1
				_unseen -= 1.0 / maxf(1.0, _whole_cells)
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
				_release(part, voxels, axis, kg, whole)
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
	erase_cells(keys, true, Vector3.DOWN, "", true)


## A copied lesson is still a real blow, but its caster has to remain
## legible. Use the same anchors for chips and loose pieces on that
## cast only. The next ordinary hit can still knock the cap off.
func _quest_parts() -> Array:
	if memory.has("copy_anchors") and last_spell_id>0 and memory.copy_ids.has(director.projectiles.event_for(last_spell_id)):
		return memory.copy_anchors
	return QUEST_PARTS


## After a blow on these of its bodies: everything it has cut loose falls, and what hung on that, until all that is left holds.
func drop_cut(struck: Array, axis: Vector3, school: String) -> void:
	for turn in 4:
		var had: int = visual.cell_count()
		for part: Core in struck:
			_separate(part, axis, school)
		_let_unheld(axis, school)
		if visual.cell_count() == had:
			return
		struck = parts.filter(func(p: Core) -> bool: return p.strikes > 0 and p.alive_count > 0)


## Where the biggest lump is not the creature itself: the part that is (the lecturer, not his blackboard).
const BASE := {"forgotten_lecturer": "mantle"}


## The lumps of a body beside its base: all but the biggest, or but the one with most of the part that is its base.
func _pieces(part: Core) -> Array:
	var out := part.loose_lumps()
	var base := str(BASE.get(model_id, ""))
	if out.is_empty() or base == "" or _layout.get(base, "") != part.primary or not active_part(base):
		return out
	var most := int(_remaining[base])
	var holds := -1
	for i in out.size():
		var n := 0
		for idx: int in out[i]:
			n += int(_section(part.grid_key(idx)) == base)
		if n * 2 > int(_remaining[base]):
			holds = i
		most -= n
	if holds < 0 or most * 2 > int(_remaining[base]):
		return out
	var other := {}
	for loose in out:
		for idx: int in loose:
			other[idx] = true
	var big := PackedInt32Array()
	for i in part.alive.size():
		if part.alive[i] and not other.has(i):
			big.append(i)
	out[holds] = big
	return out


## What no longer holds to the body's base falls off it in one piece (Guy, 25 Dec: as in WRECKSMITH). The base of each body is its
## biggest lump. Runes, orbiting specks and other pieces that floated before the cut keep their own anchors; of a living boss the
## lump that still has most of a puzzle part stays too.
func _separate(part: Core, axis: Vector3, school: String) -> void:
	if part.alive_count == 0:
		return
	var anchors := _quest_parts()
	var pieces := _pieces(part)
	# Leaves and gems that never touched the body but sat on it go when what they sat on has gone; several may sit on one another.
	var leaning := []
	var adrift := {}
	# (Of a thing that hung free and is itself cut, the biggest piece hangs on.)
	var biggest := {}
	for loose in pieces:
		var id := int(part.anchor_cells.get(loose[0], 0))
		if id > 0 and loose.size() > (biggest[id].size() if biggest.has(id) else 0):
			biggest[id] = loose
	for loose in pieces:
		var id := int(part.anchor_cells.get(loose[0], 0))
		if id > 0 and biggest[id] == loose:
			continue
		if id < 0:
			leaning.append(loose)
		for idx: int in loose:      # (what has just been cut off holds nothing any more)
			adrift[part.grid_key(idx)] = true
	var found := true
	while found and not leaning.is_empty():
		found = false
		for loose in leaning.duplicate():
			if _leans(part, loose, adrift):
				found = true
				leaning.erase(loose)
				for idx: int in loose:
					adrift.erase(part.grid_key(idx))
	_let_float(part, pieces, adrift)
	for loose in pieces:
		var lump := []
		var attached := false
		var quest := {}
		for idx: int in loose:
			var k := part.grid_key(idx)
			if part.anchor_cells.has(idx) and not adrift.has(k):
				attached = true
				break
			var name_ := _section(k)
			if boss and not _collapsed and name_ in anchors:
				quest[name_] = int(quest.get(name_, 0)) + 1
			lump.append(k)
		for name_: String in quest:
			attached = attached or int(quest[name_]) * 2 > int(_remaining[name_])
		if not attached:
			_part_off(lump, axis, school)
	if part == torso or part.alive_count == 0 or part.strikes < 2:
		return
	if part.alive_count * 2 > int(_counts[part.primary]) or _holds_quest(part):
		return
	_part_off(_cells_of(part), axis, school)


## A drop that floats by itself belongs to the flesh it floats by: where that has just been cut off, it falls too.
func _let_float(part: Core, pieces: Array, adrift: Dictionary) -> void:
	if adrift.size() < 200:
		return
	var small := []
	var floating := {}
	for loose in pieces:
		if int(part.anchor_cells.get(loose[0], 0)) > 0 and loose.size() * 40 < _whole_cells and not adrift.has(part.grid_key(loose[0])):
			small.append(loose)
			for idx: int in loose:
				floating[idx] = true
	if small.is_empty():
		return
	# (Some fifteen hundred cells of each side are enough to tell which is nearer.)
	var gone := PackedVector3Array()
	var keys := adrift.keys()
	for n in range(0, keys.size(), maxi(1, keys.size() / 1500)):
		gone.append(Vector3(keys[n]))
	var stays := PackedVector3Array()
	var step := maxi(1, part.alive_count / 1500)
	var seen := 0
	for idx in part.alive.size():
		if not part.alive[idx] or floating.has(idx):
			continue
		seen += 1
		if seen % step == 0:
			var k := part.grid_key(idx)
			if not adrift.has(k):
				stays.append(Vector3(k))
	for loose in small:
		var p := Vector3(part.grid_key(loose[loose.size() / 2]))
		if _gap(gone, p) < _gap(stays, p):
			for idx: int in loose:
				adrift[part.grid_key(idx)] = true


static func _gap(points: PackedVector3Array, p: Vector3) -> float:
	var least := INF
	for q in points:
		least = minf(least, q.distance_squared_to(p))
	return least


## What floats of a body before it is first struck: every cell of it, with the number of its piece; below 0 if that does not hang in
## the air by itself (a rune, a spark) but sits right by the body without quite touching it (a leaf on its twig).
func note_floating(part: Core) -> void:
	var id := 0
	for loose in _pieces(part):
		var own := {}
		for idx: int in loose:
			own[part.grid_key(idx)] = true
		id += 1
		# (A great piece is a thing of its own: a blackboard does not fall with the sleeve that touched it.)
		var mark := -id if loose.size() * 7 < _whole_cells and _leans(part, loose, own) else id
		for idx: int in loose:
			part.anchor_cells[idx] = mark


## Whether a live cell that is not of `but` lies within two cells of the lump (of a big one, some forty of its cells are asked).
func _leans(part: Core, loose: Array, but: Dictionary) -> bool:
	for n in range(0, loose.size(), maxi(1, loose.size()/40)):
		var k := part.grid_key(loose[n])
		for x in range(-2, 3):
			for y in range(-2, 3):
				for z in range(-2, 3):
					var near := k + Vector3i(x, y, z)
					if visual.cells.has(near) and not but.has(near):
						return true
	return false


## A torn outer page can share a rigid body with a guarded cover or the glass around a heart: the puzzle never goes along with it.
func _holds_quest(part: Core) -> bool:
	if boss and not _collapsed:
		for section: String in _quest_parts():
			if active_part(section) and body_for(section) == part:
				return true
	return false


func _cells_of(part: Core) -> Array:
	var out := []
	for i in part.alive.size():
		if part.alive[i]:
			out.append(part.grid_key(i))
	return out


func _part_off(lump: Array, axis: Vector3, school: String) -> void:
	if boss and not _collapsed:
		# What is left keeps its own floor: the lost half is no debt of it.
		for k: Vector3i in lump:
			_stock[_section(k)] -= 1
	erase_cells(lump, true, axis, school, lump.size() > 40)


## Where two of its bodies touched when it was whole: {body: {other body: [[cell, neighbour], ...]}}; the same for every one of a model.
static var _touching := {}
func _links_of() -> Dictionary:
	if not _touching.has(model_id):
		var out := {}
		if bodies.size() > 1 and not model_id.begins_with("foldling_"):
			for id: String in bodies:
				if bodies[id] == torso:
					continue
				for k: Vector3i in _cells_of(bodies[id]):
					for step: Vector3i in [Vector3i.RIGHT,Vector3i.LEFT,Vector3i.UP,Vector3i.DOWN,Vector3i.BACK,Vector3i.FORWARD]:
						if not visual.cells.has(k+step):
							continue
						var other: String = _layout[_section(k+step)]
						if other == id:
							continue
						for pair: Array in [[id,other,k,k+step],[other,id,k+step,k]]:
							if not out.has(pair[0]):
								out[pair[0]] = {}
							if not out[pair[0]].has(pair[1]):
								out[pair[0]][pair[1]] = []
							out[pair[0]][pair[1]].append([pair[2],pair[3]])
		_touching[model_id] = out
	return _touching[model_id]


## A limb whose joint has been shot away on either side falls off whole.
func _let_unheld(axis: Vector3, school: String) -> void:
	if bodies.size() < 2 or not _touching.has(model_id) or model_id.begins_with("foldling_") or cid == "ink_drops" or memory.get("one_piece", false):
		return
	var links := _links_of()
	var held := [torso]
	var i := 0
	while i < held.size():
		var id: String = (held[i] as Core).primary
		i += 1
		for other: String in links.get(id, {}):
			var part = bodies.get(other)
			if not is_instance_valid(part) or part in held or part.alive_count == 0:
				continue
			for pair: Array in links[id][other]:
				if visual.cells.has(pair[0]) and visual.cells.has(pair[1]):
					held.append(part)
					break
	for id: String in bodies:
		var part: Core = bodies[id]
		# (One that never touched another hangs by a chain, a thread or a spell: its joint is not of flesh.)
		if part in held or part.alive_count == 0 or not links.has(id) or _holds_quest(part):
			continue
		_part_off(_cells_of(part), axis, school)


# Palm Press redistributes which cells break INSIDE the existing wear
# sphere. Keep exactly the old number of fresh and already worn cells
# in its core. Never enlarge the strike or strike the creature twice.
static func _press_core(rows: Array, axis: Vector3, limit: float, heart: float, weight: float, worn: Dictionary) -> Dictionary:
	var groups := [[], []]
	var quota := [0, 0]
	for row: Array in rows:
		var offset: Vector3 = row[1]
		var r2 := offset.length_squared()
		if r2 > limit:
			continue
		var group := int(worn.has(row[0]))
		if r2 <= limit * heart * heart:
			quota[group] += 1
		var depth := offset.dot(axis)
		groups[group].append([r2 + (weight - 1.0) * depth * depth, row[0]])
	var core := {}
	for i in 2:
		var cells: Array = groups[i]
		cells.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		for j in int(quota[i]):
			core[cells[j][1]] = true
	return core


func chip(at: Vector3, direction: Vector3, impulse: float, school: String, section := "", cut_normal := Vector3.ZERO, pointed := false, guarded := false, push := true, palm_axis_k := 1.0) -> int:
	_last_removed = []
	last_cells = []
	last_wear = 0.0
	_severed.clear()
	if impulse <= 0.0 or visual.cells.is_empty():
		return 0
	var axis := direction.normalized()
	if axis.is_zero_approx():
		axis = Vector3.UP
	var center := _nearest(at, section)
	last_part = section if section != "" else (_section(center) if center.x >= 0 else "")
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
	var share := 1.0 if model_id.begins_with("foldling_") or cid == "ink_drops" else float(_body.break_share)
	if model_id.begins_with("foldling_") and age < float(memory.get("wet", 0.0)):
		radius *= pow(float(memory.spec.damage.wet_tear_mult), 1.0/3.0)
	if share < 1.0 and not cut_normal.is_zero_approx():
		share = sqrt(share)      # (an edge goes on through: that is how a body is cut in two)
	# The whole of the blow wears the body down (last_wear); only its heart, of this radius to the whole, breaks out.
	var heart := clampf(maxf(struck.vf * struck.part_scale, radius * pow(share, 1.0/3.0)) / radius, 0.0, 1.0)
	if center.x < 0:
		return 0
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
				spare[quest] = int(_remaining.get(quest, 0)) - int(_worn.get(quest, 0)) - ceili(float(_stock[quest]) * floor_share)
		if visual.cell_count() < float(_body.base_min) * _whole_cells:
			for name_: String in _stock:
				spare[name_] = 0
	var reach := radius * (2.0 if slice else 1.0) + (radius * 2.0 if pointed else 0.0)
	var rows := _about(center, near, reach)
	var core := {}
	if not is_equal_approx(palm_axis_k, 1.0) and not boss and not guarded and not slice and not pointed and share < 1.0:
		core = _press_core(rows, axis, limit, heart, palm_axis_k, _tired)
	for row: Array in rows:
		var key: Vector3i = row[0]
		var delta: Vector3 = row[1]
		var in_heart := true
		if pointed:
			# Ice and metal pierce along the incoming velocity.
			var depth := delta.dot(axis)
			var wide := delta.slide(axis).length_squared()
			if depth < -thickness or depth > radius * 2.0 or wide > limit * 0.42:
				continue
			in_heart = depth <= radius * 2.0 * heart and wide <= limit * 0.42 * heart * heart
		else:
			var far := delta.length_squared()
			if far > limit or (slice and absf(plane.dot(delta)) > thickness):
				continue
			in_heart = far <= limit * heart * heart if core.is_empty() else core.has(key)
		var name_ := _section(key)
		var tired := _tired.has(key)
		if tired and not in_heart:
			continue
		if spare.has(name_):
			if int(spare[name_]) <= 0:
				continue
			spare[name_] = int(spare[name_]) - int(not tired)
		last_wear += 0.0 if tired else 1.0
		if not in_heart:
			_tired[key] = true
			_worn[name_] = int(_worn.get(name_, 0)) + 1
			_unseen += 1.0 / maxf(1.0, _whole_cells)
			continue
		var part := body_for(name_) as Core
		affected[part] = true
		last_cells.append(key)
	for part: Core in affected:
		if part.strikes == 0:
			note_floating(part)
		part.strikes += 1
	var count: int = visual.cell_count()
	erase_cells(last_cells, true, axis, school)
	drop_cut(affected.keys(), axis, school)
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
	# Creature has its own crater path. Spend the same shell as a wizard
	# after pending_hit is consumed and before chip() can cut the skin.
	if has_meta(&"ord_puck_skin"):
		var shell: Variant = get_meta(&"ord_puck_skin")
		if is_instance_valid(shell) and shell.stop_puck(self, part, str(hit.get("type", "blunt")), float(hit.get("impulse", 0.0))):
			_last_removed = []
			last_cells = []
			last_wear = 0.0
			_severed.clear()
			result.blocked = true
			result.armor = true
			result.armor_mat = "ice"
			return result
	var velocity: Vector3 = hit.get("dir", Vector3.UP)
	var plane := Vector3.ZERO
	if hit.get("type") == "edge" or hit.get("kind") == "cut":
		var edge: Vector3 = hit.get("axis", Vector3.RIGHT)
		plane = edge.cross(velocity)
		if plane.is_zero_approx():
			plane = Vector3.UP.cross(velocity)
	# Change only the material crater. Preserve guard, force and
	# the creature's original puzzle and sever checks.
	var tissue := 1.0
	if hit.has("tailor_depth") and not bool(hit.get("guarded", false)) and not boss:
		tissue = sqrt(float(hit.tailor_depth))
	result.dmg = float(chip(hit.get("point", part.global_position), velocity,
		float(hit.get("impulse", 0.0)) * tissue, str(hit.get("school", "")), str(hit.get("section", "")), plane, hit.get("type") == "point",
		bool(hit.get("guarded", false)), not spell, float(hit.get("palm_axis_k", 1.0))))
	if spell:
		var row := react_row()
		var school := str(hit.get("school", ""))
		var matter := CreatureReactData.matter_of(row, last_part)
		var resist := float(((CreatureReactData.shared().matter_resist as Dictionary).get(matter, {}) as Dictionary).get(school, 1.0))
		var shares: Array = CreatureReactData.arr("creature_max_share")
		var cap := float(shares[1] if str(hit.get("section", last_part)) in (row.get("sever", {}) as Dictionary) else shares[0]) * float(_whole_cells) / 0.8
		var dmg := float(hit.get("impulse", 0.0)) * CreatureReactData.f("chip_dmg_per_Ns") * resist * float(hit.get("chip_share", 1.0))
		# (HitChips breaks out its share too, and the rest is wear: break_share.)
		result.dmg = maxf(float(result.dmg), minf(dmg, cap) * (1.0 if model_id.begins_with("foldling_") or cid == "ink_drops" else float(_body.break_share)))
		_sever_by_damage(part, hit, result)
	result.removed = _last_removed
	result.severed = _severed.duplicate()
	if has_meta(&"ord_life_seal") and not result.removed.is_empty() and not hit.get("guarded",false) and not hit.get("ord_closed_cut",false) and (hit.get("type","") in ["edge","point"] or hit.get("kind","") in ["cut","stab"]):
		var seal_owner: Variant = get_meta(&"ord_life_seal")
		if is_instance_valid(seal_owner):
			var actual_cells := 0
			for cut: Dictionary in result.removed:
				actual_cells += cut.get("indices",[]).size()
			seal_owner.fresh_cut(self,part,minf(float(result.dmg),float(actual_cells)),Vector2.ZERO)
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
			keep[quest] = int(_remaining.get(quest, 0)) - int(_worn.get(quest, 0)) - ceili(float(_stock[quest]) * floor_share)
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
