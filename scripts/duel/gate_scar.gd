extends "res://scripts/duel/gate_beast_art.gd"
## A thwarted hunter tears three copper grooves across the rim. World
## geometry only, with the normal depth test and a fixed contact point.
const LIFE := 0.84
const COPPER := Color("ff873e")
const SPARK := Color("fff1ad")
var up_wall := Vector3.UP
var elapsed := 0.0


static func _seen(lab, eye: Vector3, point: Vector3) -> bool:
	if not lab._clear(eye, point):
		return false
	var mist: Matter = lab.duel.court.matter
	if is_instance_valid(mist) and mist.obscures(eye, point):
		return false
	var spells: Node = lab.duel.court.get_node_or_null("DuelSpells")
	if spells != null:
		for effect in spells.get_children():
			if effect.has_method("obscures") and effect.obscures(eye, point):
				return false
	return true


# A body, an arena limit, or a lost line of sight isn't a wall decal.
# In particular, don't let a second exit give away a hidden target.
static func contact(lab, caster: Fighter, target: Fighter, aim: Vector3, exit_at: Vector3, radius: float) -> Dictionary:
	var world: PhysicsDirectSpaceState3D = lab.duel.court.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(aim, exit_at, VoxelPart.LAYER_WORLD)
	ray.hit_from_inside = true
	var hit := world.intersect_ray(ray)
	var at: Vector3
	var normal: Vector3
	if not hit.is_empty():
		at = hit.position
		normal = hit.normal
	else:
		# The centre can miss the wall while the mouth just grazes it.
		var ball := SphereShape3D.new()
		ball.radius = radius
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = ball
		query.transform = Transform3D(Basis.IDENTITY, exit_at)
		query.collision_mask = VoxelPart.LAYER_WORLD
		var rest := world.get_rest_info(query)
		if rest.is_empty():
			return {}
		at = rest.point
		normal = rest.normal
	if not at.is_finite() or not normal.is_finite() or normal.is_zero_approx() or absf(normal.y) > 0.70:
		return {}
	var from := caster.torso.global_position
	var foe_at := target.torso.global_position
	var face := at + normal * 0.022
	var lens: MagisterCam = lab.duel.cams[caster.slot]
	var eye := lens.global_position if is_instance_valid(lens) else from
	for origin: Vector3 in [from, eye]:
		if (origin - face).dot(normal) <= 0.0 or not _seen(lab, origin, aim) \
				or not _seen(lab, origin, foe_at) or not _seen(lab, origin, face):
			return {}
	return {"at":at, "normal":normal}


func begin(at: Vector3, normal: Vector3) -> void:
	front = normal.normalized()
	side = U.cross(front).normalized()
	up_wall = front.cross(side)
	root = at + front * 0.021
	elapsed = 0.0
	frame = -1
	_redraw()


func _process(dt: float) -> void:
	elapsed += dt
	if elapsed >= LIFE:
		queue_free()
		return
	_redraw()


func _p(x: float, y: float, z: float) -> Vector3:
	return root + side * x + up_wall * y + front * z


func _redraw() -> void:
	var tick := floori(elapsed * 36.0)
	if frame == tick:
		return
	frame = tick
	alpha = 1.0 - smoothstep(0.43, LIFE, elapsed)
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_rim()
	for i in 3:
		_groove(i)
	pen.surface_end()


func _rim() -> void:
	# Separated, bevelled facets of the turquoise portal collapse in
	# little clusters. The centre stays open to the actual masonry.
	var snap := 1.0 - smoothstep(0.0, 0.14, elapsed)
	for i in 20:
		if i in [1, 2, 6, 11, 12, 17]:
			continue
		var tear := smoothstep(0.09 + (i % 4) * 0.056, 0.78, elapsed)
		var a := 0.22 + i * TAU / 20.0 + tear * (0.08 if i % 3 == 0 else -0.06)
		var b := a + 0.305 - 0.088 * tear
		var x := side * cos(a) + up_wall * sin(a)
		var y := side * cos(b) + up_wall * sin(b)
		var radius := 0.555 + snap * 0.10 + tear * (0.064 + 0.022 * (i % 3))
		var drift := root - up_wall * (0.16 * tear * tear) + front * (0.074 * tear)
		var p := drift + x * radius
		var q := drift + y * radius
		var thick := 0.066 if i % 3 != 0 else 0.11
		var r := p - x * thick + front * 0.046
		var s := q - y * 0.047 + front * 0.029
		_quad(p, q, r, s, GLOW if i % 4 == 0 else GATE)
		_quad(r, s, r - x * 0.045 - front * 0.039, s - y * 0.032 - front * 0.018, BLUE)
		if i % 3 == 0:
			_tri(p, q, p.lerp(q, 0.3) + x * (0.085 + tear * 0.11) + front * 0.035, PAPER)


func _groove(i: int) -> void:
	# The tips slide down in sequence. Each cut has an ink edge, a
	# copper fold and a hot core. The chips spring out and fall.
	var k := float(i - 1)
	var t := clampf(elapsed - 0.023 * i, 0.0, LIFE)
	var travel := smoothstep(0.0, 0.16, t)
	var anchor := _p(k * 0.17 + 0.132, 0.405 - absf(k) * 0.079 + k * 0.044, 0.022)
	var bend := anchor - (side * 0.155 + up_wall * 0.27) * (0.2 + 0.8 * travel)
	var end := anchor - (side * 0.286 + up_wall * (0.85 - absf(k) * 0.155)) * (0.17 + travel * 0.83)
	var wide := (side - up_wall * 0.32) * (0.073 - 0.015 * absf(k))
	var crest := bend + front * 0.066
	_tri(anchor, bend - wide, bend + wide, INK)
	_tri(end, bend - wide, bend + wide, EDGE)
	_tri(anchor, bend - wide * 0.83, crest, COPPER)
	_tri(end, bend - wide * 0.83, crest, COPPER)
	_tri(anchor, crest, bend + wide * 0.49, SPARK)
	_tri(end, crest, bend + wide * 0.49, PAPER)
	for j in 3:
		var f := maxf(0.0, t - 0.074 - 0.047 * j)
		var chip := end + front * (0.04 + f * (0.44 + 0.18 * j)) \
			+ side * f * (k * 0.45 + 0.2 * (j - 1)) + up_wall * f * (1.04 - 0.34 * j - 3.8 * f)
		var edge := (side * cos(12.0 * f + i) + up_wall * sin(12.0 * f + i)) * 0.034
		_tri(chip - edge, chip + edge, chip + edge.cross(front) * 2.8 + front * 0.03, GLOW if j == 1 else COPPER)
