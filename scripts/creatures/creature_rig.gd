extends RefCounted
## Rig definition is shared by the voxel partitioner and the physics driver.
const DEFS := "res://data/creatures/joints.json"
## Bodies whose bones move them: their joints only give way to a blow, except the parts named here, which still turn on theirs.
const BENT := {"ink_whale":[],"pot_heart":["glass_pot"],"root_lurker":[],"moth_mother":["moth_"],
	"open_tome":["left_","right_"],"forgotten_lecturer":[],"mirror_double":[],"wandering_echo":[],"devouring_cloud":["vortex","bolt"]}
static var _data := {}
static var _settings := {}

static func _plan(key: String) -> Dictionary:
	if _data.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DEFS))
		_data = raw.models
		for k in raw.tuning:
			_settings[k] = float(raw.tuning[k].value)
	return _data[key]


static func root(key: String) -> String:
	return _plan(key).root


static func layout(key: String, names: Array) -> Dictionary:
	var info := _plan(key)
	var mapping := {}
	for id: String in names:
		mapping[id] = info.root
	for id: String in info.bodies:
		mapping[id] = id
		for member: String in info.bodies[id].get("include", []):
			mapping[member] = id
	return mapping

# Godot hinges turn about local +Z. Jolt reports the motor velocity of body A
# relative to B, whereas the pose controller below measures B relative to A.
const AXES := {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK,
	"page": Vector3(0.0, -0.73, 0.68)}
var _bodies := {}
var _centers := {}
var _links := {}
var _owner := {}
var _ids := {}
var _key := ""
var _root := ""


func build(a: Creature, bodies: Dictionary, centers: Dictionary) -> void:
	clear()
	_bodies = bodies.duplicate()
	_centers = centers.duplicate()
	_key = a.model_id
	var info := _plan(_key)
	var names: Array = a.visual._names
	_owner = layout(_key, names)
	for i in names.size():
		_ids[names[i]] = i
	var keys := _bodies.keys()
	for i in keys.size():
		var part: VoxelPart = _bodies[keys[i]]
		if part == a.torso:
			_root = keys[i]
		# Adjacent and overlapping feathers, leaves, links etc. are physically
		# one actor. Never let contacts between them fight the hinge solver.
		for j in i:
			part.add_collision_exception_with(_bodies[keys[j]])
	if keys.size() < 2 or _root.is_empty():
		return

	# Traverse undirected edges from the live core. Splitting a snake can put
	# its new torso on either side of the original middle stone.
	var joined := {_root: true}
	while joined.size() < keys.size():
		var count := joined.size()
		for key: String in info.bodies:
			var spec: Dictionary = info.bodies[key]
			var parent: String = spec.get("parent", info.root)
			if not _bodies.has(key) or not _bodies.has(parent):
				continue
			if joined.has(parent) and not joined.has(key):
				_connect(a, parent, key, spec)
				joined[key] = true
			elif joined.has(key) and not joined.has(parent):
				_connect(a, key, parent, spec)
				joined[parent] = true
		if joined.size() == count:
			# A severed parent may have left several retained branches.
			for key: String in keys:
				if not joined.has(key):
					_connect(a, _root, key, info.bodies.get(key, {}))
					joined[key] = true
					break


func _connect(a: Creature, parent_id: String, key: String, spec: Dictionary) -> void:
	var parent: VoxelPart = _bodies[parent_id]
	var body: VoxelPart = _bodies[key]
	var axis: Vector3 = AXES[spec.get("axis", "z")]
	axis = axis.normalized()
	var pivot: Vector3 = _centers[parent_id].lerp(_centers[key], 0.5)
	if spec.has("pivot") and _ids.has(spec.pivot):
		pivot = a.visual._rest[_ids[spec.pivot]]
	elif _key == "foldling_sheet":
		# Panel A is the lower left quarter, but the torso origin remains at
		# the page center. Use the paper creases, not the torso origin.
		var origin_a: Vector3 = a.visual._rest[_ids[parent_id]]
		pivot = origin_a.lerp(a.visual._rest[_ids[key]], 0.5)
	var hinge := HingeJoint3D.new()
	hinge.name = "Hinge_" + key
	var basis := Basis(Quaternion(Vector3.BACK, axis))
	hinge.transform = a.global_transform.affine_inverse() * a.torso.global_transform * Transform3D(basis, pivot)
	# The orbits and the rotating vortex turn freely. Anatomy has a hard stop.
	var rotary := _key in ["star_grain", "moth_mother"] or key == "vortex"
	var limit := float(_settings.snake_limit if _key == "rune_snake" else _settings.limit)
	hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, not rotary)
	hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -limit)
	hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, limit)
	hinge.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, true)
	a.add_child(hinge)
	hinge.node_a = hinge.get_path_to(parent)
	hinge.node_b = hinge.get_path_to(body)
	body.parent_part = parent
	parent.child_parts.append(body)
	body.joint = hinge
	body.ca = pivot - (_centers[key] as Vector3)
	body.pa = pivot - (_centers[parent_id] as Vector3)
	# VoxelPart.loose_lumps seeds its flood from the hinge face for an
	# attached limb. Without ca in the definition it keeps the largest
	# fragment instead, even when the strike destroyed the whole root.
	body.def.ca = body.ca
	var inertia := PD.inertia_of(body) + body.mass * body.ca.cross(axis).length_squared()
	_links[key] = {"joint": hinge, "body": body, "parent": parent,
		"axis": axis, "rotary": rotary, "limit": limit, "inertia": inertia}


func _target(a: Creature, key: String, axis: Vector3) -> float:
	if a.visual.bones != null and BENT.has(_key) and not (BENT[_key] as Array).any(func(k: String) -> bool: return key.begins_with(k)):
		return 0.0      # (its bones move it; the hinge only gives way to a blow)
	var part: MeshInstance3D = a.visual._parts[_ids[key]]
	var q := part.basis.orthonormalized().get_rotation_quaternion()
	# Extract twist only. A rotating orbit can also be tilted off-axis;
	# its tilt must not introduce a discontinuity as it passes 180 degrees.
	var target := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w), -PI, PI)
	var t: float = a.age + float(a.serial) * 1.7
	var side := signf((a.visual._rest[_ids[key]] as Vector3).x)
	var wind := clampf(1.0 - a.telegraph / maxf(0.3, float(a.cfg.windup)), 0.0, 1.0) if a.telegraph > 0.0 else 0.0
	# Some of the authored gestures use translation or squash. Convert these
	# into joint targets instead of sliding a mesh away from its rigid body.
	match _key:
		"foldling_frog", "alchemy_toad":
			if key == "head" and _key == "alchemy_toad":
				target = 0.08 * cos(3.0*t) - 0.25 * wind
			elif key != "head":
				var leg := -1.0 if key.begins_with("hind") or key.begins_with("haunch") else 1.0
				target += leg * (0.16 * clampf(a.torso.linear_velocity.y, -2.0, 2.0) + 0.1 * sin(7.0*t))
		"foldling_sheet":
			if absf(axis.x) > 0.5:
				target += 0.24 * sin(t * 5.0)
		"rune_snake":
			if key.begins_with("stone_"):
				target = 0.095 * sin(t * 3.4 - float(_ids[key]) * 0.43)
			elif key == "head":
				target = 0.14 * sin(t * 3.4) + 0.12 * wind
			elif key == "rattle":
				target = 0.2 * cos(12.0*t)
		"mana_leech":
			target = 0.22 * sin(t*9.0 - float(key.right(2))*0.42)
		"living_bell":
			if key == "clapper":
				var shell: MeshInstance3D = a.visual._parts[_ids.shell]
				target -= shell.rotation.z
				if a.stagger > 0.0:
					target = 0.0
		"mirror_double":
			if key.begins_with("boot"):
				target = side * 0.22 * sin(t*5.0)
			elif key == "mask":
				target = 0.16 * cos(t*2.0)
			elif key == "arm_l":
				target = 0.11 * sin(t*2.4) - 0.21 * wind
		"forgotten_lecturer":
			if key == "head":
				target = -0.08 * cos(t*4.0) - 0.08 * wind
			elif key == "sleeve_left":
				target = 0.09 * sin(t*2.2)
		"devouring_cloud":
			if key == "bolt":
				target = 0.10 * sin(t*8.0)
		"ink_whale":
			target = 0.22 * sin(t*3.5) * (-1.0 if key == "fin_far" else 1.0)
		"open_tome":
			if key.ends_with("_binding"):
				target = side * (0.04 * sin(t*2.8) + 0.06 * wind)
		"wandering_echo":
			target += 0.12 * sin(t*4.0 + float(_ids[key]))
	return target


## At the story bell's first step, set the iron strap length. Rebind
## the actual pendulum, keeping the yoke fixed. Its mesh, swept spell
## contacts and the Jolt body then all follow the same hinge.
func fit_clapper(drop_m: float) -> void:
	if _key!="living_bell" or not _links.has("clapper"):
		return
	var link: Dictionary = _links.clapper
	var body: VoxelPart = link.body
	var parent: VoxelPart = link.parent
	var hinge: HingeJoint3D = link.joint
	var path := hinge.node_b
	hinge.node_b = NodePath()
	body.ca += Vector3.UP*drop_m
	body.def.ca = body.ca
	parent._anchors.erase(body)
	var anchor := parent.to_global(body.pa)
	body.global_position = anchor - body.global_basis*body.ca
	body.reset_physics_interpolation()
	hinge.global_transform = Transform3D(parent.global_basis,anchor)
	hinge.node_b = path
	link.inertia = PD.inertia_of(body) + body.mass * body.ca.cross(link.axis).length_squared()


func _resize_cloud(a: Creature, factor: float) -> void:
	# Storm feeding changes size in discrete steps. Resize the occupied
	# boxes and local anchors, keeping the rigid body bases orthonormal.
	var bolt := _bodies.get("bolt") as Creature.Core
	var bolt_scale := factor
	var bolt_ratio := 1.0
	if bolt!=null and a.memory.has("storm"):
		# The hanging lightning reaches 4.05 m below the kernel even at
		# rest. Fold this link against the belly before descending, and
		# retain the fold until the full link fits above the roof again.
		var folded := bolt.part_scale < a.torso.part_scale*0.5
		var low: bool = a.memory.altitude=="gravity" and a.age<a.memory.altitude_until
		if low or (folded and a.pos().y<factor*(a.extent.y*0.5+0.26)):
			bolt_scale *= 0.25
	if bolt!=null:
		bolt_ratio = bolt_scale / bolt.part_scale
	if is_equal_approx(factor, a.torso.part_scale) and is_equal_approx(bolt_ratio,1.0):
		return
	var ratio := factor / a.torso.part_scale
	for body: Creature.Core in _bodies.values():
		var next := bolt_scale if body==bolt else factor
		if not is_equal_approx(next,body.part_scale):
			body.resize(next)
	for link: Dictionary in _links.values():
		var body: VoxelPart = link.body
		var local_ratio := bolt_ratio if body==bolt else ratio
		if is_equal_approx(local_ratio,1.0) and is_equal_approx(ratio,1.0):
			continue
		var parent: VoxelPart = link.parent
		var hinge: HingeJoint3D = link.joint
		var path := hinge.node_b
		hinge.node_b = NodePath()
		body.ca *= local_ratio
		body.pa *= ratio
		body.def.ca = body.ca
		parent._anchors.erase(body)
		link.inertia *= local_ratio * local_ratio
		var anchor := parent.to_global(body.pa)
		body.global_position = anchor - body.global_basis * body.ca
		var frame := Basis(Quaternion(Vector3.BACK, link.axis))
		hinge.global_transform = Transform3D(parent.global_basis * frame, anchor)
		hinge.node_b = path


func drive(a: Creature, dt: float) -> void:
	if dt <= 0.0 or _bodies.is_empty() or _plan(_key).bodies.is_empty():
		return
	var gain: float = _settings.kp
	if _key == "foldling_sheet":
		gain = _settings.paper_kp
	elif _key == "glyph_moth":
		gain = _settings.moth_kp
	elif _key == "devouring_cloud":
		_resize_cloud(a, a.visual.scale.x)
	var held: bool = _key.begins_with("foldling_") and (a.memory.get("fallen", false)
		or float(a.memory.get("locked", 0.0)) > a.age
		or float(a.memory.get("pinned", 0.0)) > a.age
		or float(a.memory.get("crumpled", 0.0)) > a.age)
	for key: String in _links:
		var link: Dictionary = _links[key]
		var hinge: HingeJoint3D = link.joint
		var body: VoxelPart = link.body
		var parent: VoxelPart = link.parent
		if not is_instance_valid(body) or not is_instance_valid(parent) or not is_instance_valid(hinge):
			continue
		body.gravity_scale = a.torso.gravity_scale
		hinge.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, float(link.inertia) * float(_settings.accel) * dt)
		if held:
			# Brake at the current fold. Driving toward a new resting angle
			# could push a grounded wing into the floor and launch the page.
			hinge.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, 0.0)
			continue
		var axis: Vector3 = link.axis
		if a.rx != null and a.rx.lying() and a.rx.down_t > 0.0:
			# Knocked down: its loose parts go limp while it lies (CreatureReact), its joints hold their shape loosely.
			hinge.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, float(link.inertia) * float(_settings.accel) * dt * 0.1)
			hinge.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, 0.0)
			continue
		var goal := _target(a, key, axis)
		if a.anim != null:
			goal = a.anim.joint_goal(key, axis, goal)   # (keyed poses, layered secondary, flinch and status: CreatureAnimator)
		elif a.rx != null:
			goal = goal * a.rx.idle_k() + a.rx.rig_bias(key)   # (the idle damped after a hit; curl, sag: CreatureReact)
		if link.rotary:
			# A serial-dependent initial angle would launch distant orbiters
			# at the speed limit while their hinges are still settling.
			if not link.has("start_angle"):
				link.start_angle = goal
			goal = wrapf(goal - float(link.start_angle), -PI, PI)
		else:
			goal = clampf(goal, -float(link.limit), float(link.limit))
		var base := PD.quat_of(parent)
		var world_axis := base * axis
		var error := PD.rot_error(base * Quaternion(axis, goal), PD.quat_of(body)).dot(world_axis)
		var rate := (body.angular_velocity - parent.angular_velocity).dot(world_axis)
		var velocity := clampf(gain * error - float(_settings.kd) * rate, -float(_settings.max_speed), float(_settings.max_speed))
		hinge.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, -velocity)

	# Articulated bodies supply their own motion, including the core holding
	# the paper knot. Keep only secondary effects (blinks, glow pulses, etc.).
	a.visual.transform = Transform3D(Basis.from_scale(Vector3.ONE * a.torso.part_scale), Vector3.ZERO)
	var world_to_visual := a.visual.global_transform.affine_inverse()
	for id: String in _ids:
		var key: String = _owner[id]
		if not _bodies.has(key):
			continue
		var body: VoxelPart = _bodies[key]
		if not is_instance_valid(body):
			continue
		var mesh: MeshInstance3D = a.visual._parts[_ids[id]]
		if key == _root and id != _root and _key not in ["mana_leech", "ink_whale", "star_grain"]:
			continue
		var offset: Vector3 = a.visual._rest[_ids[id]] - _centers[key]
		var pose := Transform3D(Basis.from_scale(mesh.scale * body.part_scale), offset * body.part_scale)
		mesh.transform = world_to_visual * body.global_transform * pose


func _release(key: String) -> void:
	var link: Dictionary = _links[key]
	if is_instance_valid(link.parent):
		link.parent.child_parts.erase(link.body)
		link.parent._anchors.erase(link.body)
	if is_instance_valid(link.body):
		link.body.parent_part = null
		link.body.joint = null
		link.body.def.erase("ca")
	if is_instance_valid(link.joint):
		link.joint.free()
	_links.erase(key)


func detach(key: String) -> void:
	if not _bodies.has(key):
		return
	for child: String in _links.keys():
		if child == key or _links[child].parent == _bodies[key]:
			_release(child)
	_bodies.erase(key)


func clear() -> void:
	for key: String in _links.keys():
		_release(key)
	_centers.clear()
	_bodies.clear()
	_ids.clear()
	_owner.clear()
	_root = ""
	_key = ""
