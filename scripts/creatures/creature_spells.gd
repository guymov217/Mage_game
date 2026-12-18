extends Node3D
## Trial-only spell executor. Input comes from Caster.cast, including echoes and
## miscasts. World queries and timed effects run on the director's physics clock.
## Each cast retains its own SpellSpec. Several projectiles can be airborne while
## the player is already drawing a different school.

const COVER := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const BODIES := COVER | VoxelPart.LAYER_BODY
const SOLID := ["earth", "ice", "metal", "blades", "nature", "life", "necromancy", "magnetism"]
const FLUID := ["water", "blood"]
const SEGMENT := Vector3(0.60, 2.4, 0.45) # sp_wall_stone/ice kit, tests/p3_foundations.gd

var director
var _cfg: Dictionary = {}
var _casts: Array[CastEvent] = []
var _shots: Array[Dictionary] = []
var _fields: Array[Dictionary] = []
var _debris: Array[Dictionary] = []
var _probe := SphereShape3D.new()
var _epoch := 0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/creature_spells.json"))
	for key in data:
		_cfg[key] = data[key].value


func clear() -> void:
	_epoch += 1
	_casts.clear()
	_shots.clear()
	_fields.clear()
	# Includes small spell fragments lodged on a moving body outside this subtree.
	for piece in _debris:
		_release_piece(piece)
	_debris.clear()
	for item in get_children():
		_dispose(item)


func _dispose(item) -> void:
	if not is_instance_valid(item) or item.is_queued_for_deletion():
		return
	if item is CollisionObject3D:
		item.collision_layer = 0
	for child in item.get_children():
		if child is Breakable:
			child.away()
		elif child is CollisionObject3D:
			child.collision_layer = 0
	item.queue_free()


func launch(ev: CastEvent) -> void:
	if ev != null and ev.spec != null:
		_casts.append(ev)


func hostile(a: Creature, school: String, at: Vector3, power: float) -> void:
	if not is_instance_valid(a) or not a.alive:
		return
	var origin := a.pos()
	var direction := origin.direction_to(at)
	if direction.is_zero_approx():
		direction = Vector3.FORWARD
	_shot(origin, direction * float(_cfg.hostile_speed), float(_cfg.hostile_radius),
			school, power, null, _parts(a))


func advance(dt: float) -> void:
	# A killing blow can end the room synchronously. Never finish that step in
	# a newly opened room, or advance a reflected shot in its birth step.
	var generation := _epoch
	var flights := _shots.duplicate()
	while not _casts.is_empty():
		_execute(_casts.pop_front())
		if generation != _epoch:
			return
	for s in flights:
		var consumed := _travel(s, dt)
		if generation != _epoch:
			return
		if consumed:
			_dispose(s.visual)
			_shots.erase(s)
	for field in _fields.duplicate():
		var expired := _field_step(field, dt)
		if generation != _epoch:
			return
		if expired:
			_dispose(field.visual)
			_fields.erase(field)
	for i in range(_debris.size() - 1, -1, -1):
		var piece: Dictionary = _debris[i]
		piece.life -= dt
		if piece.life <= 0.0 or not is_instance_valid(piece.node):
			_release_piece(piece)
			_debris.remove_at(i)


func _execute(ev: CastEvent) -> void:
	var spec := ev.spec
	if spec.backfire:
		director.strike_at(ev.tip, spec.subject, spec.power)
		return
	var generation := _epoch
	for i in spec.copies:
		var offset := spec.spread_deg * (float(i) - (spec.copies - 1) * 0.5)
		var aim := ev.aim_dir.rotated(Vector3.UP, deg_to_rad(offset)).normalized()
		var distance := ev.tip.distance_to(ev.lock_point)
		match spec.form:
			"bolt":
				var velocity: Vector3 = aim * spec.speed_mps + Grammar.extras(spec).get("carry_lateral", Vector3.ZERO)
				var g := 0.0
				if spec.arc:
					g = float(_cfg.arc_gravity)
					velocity.y += 0.5 * g * distance / maxf(spec.speed_mps, 0.1)
				var r := spec.radius_m * float(_cfg.bolt_core)
				_shot(ev.tip, velocity, r, spec.subject, spec.power, spec, _parts(director.wizard.f), g)
			"burst":
				_burst(ev.tip, aim, spec)
			"beam", "nova", "imbue":
				_field(spec, ev.tip, aim)
			"wall", "raise", "rune":
				# Only place on this side of the first obstruction.
				var dest := ev.tip + aim * distance
				var hit := _ray(ev.tip, dest)
				if not hit.is_empty():
					dest = hit.position
				var foot := Vector3(dest.x, 0.0, dest.z)
				var facing := Vector3(aim.x, 0.0, aim.z).normalized()
				if facing.is_zero_approx():
					facing = Vector3.FORWARD
				if spec.form != "rune":
					foot -= facing * (SEGMENT.z * 0.5)
				_field(spec, foot, facing)
		if generation != _epoch:
			return


func _parts(f: Fighter) -> Array[RID]:
	var ids: Array[RID] = []
	for p in f.parts:
		if is_instance_valid(p) and p is CollisionObject3D:
			ids.append(p.get_rid())
	return ids


func _ray(start: Vector3, finish: Vector3, mask: int = COVER, skip: Array[RID] = []) -> Dictionary:
	if start.is_equal_approx(finish):
		return {}
	var query := PhysicsRayQueryParameters3D.create(start, finish, mask, skip)
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query)


## The motion test alone ignores initial overlap. Test both ends of the safe
## travel interval, not just the centre line, even for a fast shot at a small drop.
func _sweep(start: Vector3, delta: Vector3, radius: float, skip: Array[RID], enemy: bool) -> Dictionary:
	var world := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	_probe.radius = radius
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, start)
	query.exclude = skip
	query.collision_mask = BODIES | (SpellLayers.LAYER_SPELL if enemy else 0)
	query.collide_with_areas = enemy
	var info := world.get_rest_info(query)
	if info.is_empty():
		query.motion = delta
		var ranges := world.cast_motion(query)
		if ranges.size() < 2 or ranges[0] >= 1.0:
			return {}
		query.motion = Vector3.ZERO
		query.transform = Transform3D(Basis.IDENTITY, start + delta * ranges[1])
		query.margin = 0.004
		info = world.get_rest_info(query)
	if not info.is_empty():
		return {"collider": instance_from_id(info.collider_id), "position": info.point, "normal": info.normal}
	# At grazing incidence floating point tolerances can leave no rest contact.
	return _ray(start, start + delta, BODIES, skip)


func _shot(origin: Vector3, velocity: Vector3, radius: float, school: String, power: float,
		spec: SpellSpec, ignored: Array[RID], gravity := 0.0) -> void:
	var root := _anchor(origin)
	var color := Caster.school_color(school)
	_missile_art(root, radius, school, color, spec == null)
	_look(root, velocity)
	var target = null
	if spec != null and spec.homing:
		var best := 0.6
		for a: Creature in director.active:
			var alignment := velocity.normalized().dot(origin.direction_to(a.pos()))
			if alignment > best:
				best = alignment
				target = a
	_shots.append({"pos": origin, "v": velocity, "radius": radius, "school": school, "power": power,
			"spec": spec, "exclude": ignored, "target": target, "gravity": gravity, "visual": root,
			"color": color, "left": Tuning.f("aim.max_range_m"), "bounces": spec.bounces if spec != null else 0})


func _turn(current: Vector3, toward: Vector3, step: float) -> Vector3:
	var cross := current.cross(toward)
	if cross.is_zero_approx():
		return current
	return current.rotated(cross.normalized(), minf(step, current.angle_to(toward)))


func _travel(s: Dictionary, dt: float) -> bool:
	var spec: SpellSpec = s.spec
	var enemy := spec == null
	var v: Vector3 = s.v
	var start: Vector3 = s.pos
	if is_instance_valid(s.target) and s.target.alive:
		v = _turn(v, s.target.pos() - start, float(_cfg.homing_turn) * dt)
	if not enemy and director.has_effect("gravity"):
		for a: Creature in director.active:
			if a.cid == "star_grain":
				var towards := a.pos() - start
				var tangent := towards.cross(Vector3.UP)
				var pull := float(_cfg.star_pull) * (1.9 if spec.homing else 1.0)
				v += (towards.normalized() + tangent.normalized()) * pull * dt / maxf(1.0, towards.length() * 0.5)
	var step := v * dt + Vector3.DOWN * (0.5 * float(s.gravity) * dt * dt)
	s.v = v + Vector3.DOWN * float(s.gravity) * dt
	s.left -= step.length()
	if s.left <= 0.0 or step.is_zero_approx():
		return true
	var hit := _sweep(start, step, s.radius, s.exclude, enemy)
	if hit.is_empty():
		s.pos = start + step
		s.visual.global_position = s.pos
		_look(s.visual, s.v)
		return false
	var p: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var body = hit.collider
	var direction := step.normalized()
	director.flash(p, s.color, s.radius * 1.65)
	if body is VoxelPart:
		if enemy and body.fighter == director.wizard.f:
			director.strike_at(start, s.school, s.power)
		elif not enemy and body.fighter is Creature:
			_contact(body.fighter, spec, spec.power, p, direction)
		return true
	if body is Area3D:
		return true
	_cover(body, p, direction, s.school, s.power)
	if not enemy and int(s.bounces) > 0 and normal.length_squared() > 0.8:
		s.bounces -= 1
		s.v = v.bounce(normal.normalized())
		s.pos = p + normal * (float(s.radius) + 0.012)
		return false
	if s.school in SOLID or s.school in FLUID:
		_scatter(s.school, p, normal)
	return true


func _cover(body, at: Vector3, direction: Vector3, school: String, power: float) -> void:
	if body is Breakable and not body.broken:
		var factor := 0.85 if school in SOLID else 0.48
		if school == "fire" and body.kind in ["wood", "ice"]:
			factor = 1.0
		body.struck(at, Tuning.f("cover.strong_hit_J") * factor * power, direction)
	elif body is RigidBody3D and not body.freeze:
		body.apply_impulse(direction * 4.0 * power, at - body.global_position)


func _contact(a: Creature, spec: SpellSpec, power: float, p: Vector3, direction: Vector3) -> void:
	if not is_instance_valid(a) or not a.alive:
		return
	if spec.subject in SOLID:
		if spec.subject != "earth" or spec.size_class == RecognitionResult.Size.SMALL or spec.form == "burst":
			_lodge(a.torso, p, spec.subject)
		else:
			_scatter(spec.subject, p, -direction)
	elif spec.subject in FLUID:
		_scatter(spec.subject, p, -direction)
	director.impact(a, spec.subject, spec.form, power, p, direction, spec.payload)


func _burst(tip: Vector3, aim: Vector3, spec: SpellSpec) -> void:
	var angle := deg_to_rad(float(_cfg.cone_degrees))
	var reach := spec.radius_m
	var generation := _epoch
	for a: Creature in director.active.duplicate():
		if not is_instance_valid(a) or not a.alive:
			continue
		var diff := a.pos() - tip
		var radius := float(a.cfg.radius)
		var near := maxf(0.0, diff.length() - radius)
		if near > reach or (diff.dot(aim) + radius < diff.length() * cos(angle)):
			continue
		var dir := diff.normalized()
		var contact := tip + dir * near
		if not _ray(tip, contact).is_empty():
			continue
		_contact(a, spec, spec.power * (1.0 - 0.35 * near / reach), contact, dir)
		if generation != _epoch:
			return
	var cover := _ray(tip, tip + aim * reach)
	if not cover.is_empty():
		_cover(cover.collider, cover.position, aim, spec.subject, spec.power)
	if not director.yard.headless:
		var axis := aim.cross(Vector3.UP if absf(aim.y) < 0.9 else Vector3.RIGHT).normalized()
		for i in 7:
			var dir := aim.rotated(axis, angle * 0.60).rotated(aim, TAU * i / 7.0)
			var ray := _ray(tip, tip + dir * reach)
			var end: Vector3 = ray.get("position", tip + dir * reach)
			director.flash(tip.lerp(end, 0.73), spec.color, 0.12)


func _field(spec: SpellSpec, at: Vector3, axis: Vector3) -> void:
	var root := _anchor(at)
	var kind := spec.form
	var field := {"visual": root, "spec": spec, "axis": axis, "next": 0.0,
			"life": spec.duration_s, "center": at, "panels": [], "reach": spec.radius_m}
	if kind in ["wall", "raise", "rune"]:
		var cap := int(_cfg.rune_cap) if kind == "rune" else Tuning.i("duel.max_walls")
		var same: Array[Dictionary] = []
		for prev in _fields:
			if prev.spec.form == kind:
				same.append(prev)
		if same.size() >= cap:
			_dispose(same.front().visual)
			_fields.erase(same.front())
	match kind:
		"wall", "raise":
			_wall(field)
		"beam":
			# Unit length along local -Z, anchored at the tip.
			if not director.yard.headless:
				var core := Vector3(spec.radius_m * 0.36, spec.radius_m * 0.36, 1.0)
				_box(root, Vector3(0,0,-0.5), core, spec.color.lightened(0.32), 2.2)
				_box(root, Vector3(0,0,-0.5), core * Vector3(2,2,1), Color(spec.color, 0.34), 1.4)
		_:
			if not director.yard.headless:
				_sigil(root, spec.radius_m, spec.color, spec.subject)
	_fields.append(field)


func _wall(field: Dictionary) -> void:
	var spec: SpellSpec = field.spec
	var root: Node3D = field.visual
	var axis: Vector3 = field.axis
	root.rotation.y = atan2(axis.x, axis.z)
	var solid := spec.subject in SOLID or spec.form == "raise"
	var panels := maxi(1, roundi(2.0 * spec.radius_m / SEGMENT.x))
	field.reach = 0.5 * panels * SEGMENT.x
	if solid:
		var kind := "ice" if spec.subject == "ice" else "stone"
		var sz := Vector3(SEGMENT.x, SEGMENT.y, 0.40 if kind == "ice" else SEGMENT.z)
		for i in panels:
			var x := (float(i) - (panels - 1) * 0.5) * SEGMENT.x
			var wall := Breakable.make(root, "sp_wall_" + kind, kind, Vector3.RIGHT * x, 0.0,
					Courtyard._box(sz), Vector3.UP * sz.y * 0.5, [], {}, not director.yard.headless, spec.power)
			wall.solid_rubble = true
			field.panels.append(wall)
	else:
		# A curtain intercepts projectiles but lets actors cross its live field.
		var curtain := Area3D.new()
		curtain.collision_layer = SpellLayers.LAYER_SPELL
		curtain.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = Courtyard._box(Vector3(field.reach * 2, SEGMENT.y, 0.24))
		curtain.add_child(shape)
		root.add_child(curtain)
		curtain.position.y = SEGMENT.y * 0.5
		if not director.yard.headless:
			for i in panels * 3:
				var x := (i - (panels * 3 - 1) * 0.5) * SEGMENT.x / 3.0
				var h := SEGMENT.y * (1.0 - (i % 3) * 0.055)
				_box(root, Vector3(x, h*0.5, 0), Vector3(0.16, h, 0.09), Color(spec.color, 0.33), 0.85)
				_box(root, Vector3(x, h, 0), Vector3(0.16, 0.07, 0.16), spec.color, 1.8)


func _field_step(field: Dictionary, dt: float) -> bool:
	var spec: SpellSpec = field.spec
	field.life -= dt
	field.next -= dt
	if spec.form == "beam":
		return _beam(field, dt)
	if spec.form in ["nova", "imbue"]:
		field.center = director.player()
		field.visual.global_position = field.center
		field.visual.rotate_y(dt * 1.8)
	if field.next > 0.0:
		return field.life <= 0.0
	var generation := _epoch
	var center: Vector3 = field.center
	var fired := false
	var axis: Vector3 = field.axis
	var right := Vector3.UP.cross(axis)
	for a: Creature in director.active.duplicate():
		if not is_instance_valid(a) or not a.alive:
			continue
		var pos := a.pos()
		var diff := pos - center
		var radius := float(a.cfg.radius)
		var direction := diff.normalized()
		var power := spec.power
		match spec.form:
			"wall", "raise":
				if absf(diff.dot(axis)) > SEGMENT.z * 0.5 + radius or absf(diff.dot(right)) > field.reach + radius:
					continue
				if diff.y - a.extent.y * 0.5 > SEGMENT.y:
					continue
				if not field.panels.is_empty():
					var idx := clampi(floori((diff.dot(right) + float(field.reach)) / SEGMENT.x), 0, field.panels.size()-1)
					if not is_instance_valid(field.panels[idx]) or field.panels[idx].broken:
						continue
				direction = axis if diff.dot(axis) >= 0.0 else -axis
				if spec.form == "raise":
					direction = Vector3.UP
				power *= float(_cfg.beam_power)
			"rune":
				if Vector2(diff.x, diff.z).length() > spec.radius_m + radius or diff.y - 0.5 * a.extent.y > 0.14:
					continue
				if not _ray(center + Vector3.UP * 0.1, pos).is_empty():
					continue
				if spec.subject in ["earth", "air"]:
					direction = (direction + Vector3.UP * 1.5).normalized()
				elif spec.subject == "telekinesis":
					direction = -direction
				fired = true
			_:
				if diff.length() > spec.radius_m + radius or not _ray(center, pos).is_empty():
					continue
				power *= float(_cfg.beam_power)
		_contact(a, spec, power, pos - direction * radius, direction)
		if generation != _epoch:
			return true
	if fired:
		director.flash(center, spec.color, spec.radius_m)
		return true
	if spec.form != "rune":
		field.next = float(_cfg.pulse_s)
	return field.life <= 0.0


func _beam(field: Dictionary, dt: float) -> bool:
	var spec: SpellSpec = field.spec
	if director.drawing() or director.warded() or director.caster.pool.mana <= 0.0:
		return true
	var per_second := float(Grammar.extras(spec).get("beam_mana_per_s", spec.mana_cost))
	director.drain(per_second * dt / spec.copies)
	var start: Vector3 = director.hand()
	var axis := _turn(field.axis, director.aim(), deg_to_rad(Tuning.f("beam.follow_deg_per_s")) * dt)
	field.axis = axis
	var travel := axis * Tuning.f("aim.max_range_m")
	var hit := _sweep(start, travel, spec.radius_m, _parts(director.wizard.f), false)
	var p: Vector3 = hit.get("position", start + travel)
	var visual: Node3D = field.visual
	visual.global_position = start
	_look(visual, axis)
	visual.scale.z = maxf(0.001, start.distance_to(p))
	if field.next <= 0.0 and not hit.is_empty():
		field.next = float(_cfg.pulse_s)
		var body = hit.collider
		var power := spec.power * float(_cfg.beam_power)
		director.flash(p, spec.color, spec.radius_m)
		if body is VoxelPart and body.fighter is Creature:
			_contact(body.fighter, spec, power, p, axis)
		else:
			_cover(body, p, axis, spec.subject, power)
	return field.life <= 0.0


## Small stones and shards lodge in the rigid body. Their weight leaves with
## the chip. Larger pieces ricochet and settle on the floor with continuous CCD.
func _lodge(part: VoxelPart, at: Vector3, school: String) -> void:
	var node := Node3D.new()
	part.add_child(node)
	node.global_position = at
	var load_kg := minf(part.mass * 0.12, 0.16)
	part.mass += load_kg
	_debris.append({"node": node, "body": part, "kg": load_kg, "life": _cfg.fragment_s})
	if not director.yard.headless:
		_box(node, Vector3.ZERO, Vector3(0.10, 0.15, 0.08), Caster.school_color(school), 0.18)
		node.rotate_x(0.42)


func _scatter(school: String, at: Vector3, normal: Vector3) -> void:
	var fluid := school in FLUID
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in (4 if fluid else 2):
		var shard := RigidBody3D.new()
		var size := 0.038 if fluid else 0.09
		shard.mass = 0.01 if fluid else 0.17
		shard.collision_layer = VoxelPart.LAYER_DEBRIS
		shard.collision_mask = BODIES
		shard.continuous_cd = true
		var shape := CollisionShape3D.new()
		shape.shape = Courtyard._box(Vector3.ONE * size)
		shard.add_child(shape)
		add_child(shard)
		shard.global_position = at + normal * size
		shard.linear_velocity = normal * 1.8 + side * (1.0 if i%2 else -1.0) + Vector3.UP * (0.6 * i)
		shard.angular_velocity = Vector3(2, 3, -4)
		if not director.yard.headless:
			_box(shard, Vector3.ZERO, Vector3.ONE * size, Caster.school_color(school), 0.15)
		_debris.append({"node": shard, "life": 0.52 if fluid else _cfg.fragment_s})


func _release_piece(piece: Dictionary) -> void:
	if is_instance_valid(piece.get("body")):
		# Refolding or merging may already have reset the body to its dry mass.
		piece.body.mass = maxf(piece.body.nominal_mass, piece.body.mass - piece.kg)
	_dispose(piece.node)


func _anchor(at: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = at
	n.reset_physics_interpolation()
	return n


func _look(root: Node3D, dir: Vector3) -> void:
	if dir.is_zero_approx():
		return
	var aim := dir.normalized()
	root.global_basis = Basis.looking_at(aim, Vector3.UP if absf(aim.y)<0.99 else Vector3.RIGHT)


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color, intensity: float) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if intensity > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = intensity
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.mesh = mesh
	parent.add_child(part)
	part.position = at
	return part


func _missile_art(root: Node3D, radius: float, school: String, color: Color, enemy: bool) -> void:
	if director.yard.headless:
		return
	var r := radius
	var air := school == "air"
	var solid := school in SOLID
	if school == "telekinesis":
		_sigil(root, r, color, school)
		root.get_child(0).rotate_x(PI * 0.5)
		_box(root, Vector3.ZERO, Vector3.ONE * r, color.darkened(0.8), 0.1)
	elif not air:
		var body := _box(root, Vector3.ZERO, Vector3(1.35,1.35,1.75) * r,
				color if solid else color.lightened(0.38), 0.25 if solid else 2.1)
		body.rotation.z = PI * 0.25
		if solid:
			_box(root, Vector3.FORWARD * r, Vector3(0.72,0.72,1.2) * r, color.lightened(0.2), 0.1)
	# Open, broken wakes for air and a hot leading barb on incoming magic.
	for i in 9:
		var a := i * 2.33
		var p := Vector3(cos(a), sin(a), i * 0.42) * r
		var c := Color(color, 0.95 - 0.075 * i)
		if enemy and i < 3:
			c = Color("ff784d")
		var streak := _box(root, p, Vector3(0.28, 0.28, 1.35) * r, c, 0.0 if air else 1.15)
		streak.rotation = Vector3(0.22 * cos(a), 0.22 * sin(a), a)


func _sigil(parent: Node3D, r: float, color: Color, school: String) -> void:
	var mark := Node3D.new()
	parent.add_child(mark)
	mark.position.y = 0.038
	for i in 16:
		var theta := TAU * i / 16.0
		if school == "air" and i % 5 == 0:
			continue
		var p := Vector3(sin(theta), 0.0, cos(theta)) * r
		var edge := _box(mark, p, Vector3(r * 0.39, 0.032, 0.036),
				color.lightened(0.35) if i % 4 == 0 else color, 0.0 if school == "air" else 1.9)
		edge.rotation.y = theta
		if i % 4 == 0:
			var spike := _box(mark, p * 0.76, Vector3(0.04, 0.04, r * 0.42), color, 0.0 if school == "air" else 1.5)
			spike.rotation.y = theta
