extends Node3D
## A market bell answers once and comes apart of its own toll (its second one): the bronze goes out in quarters, the plinth
## opens, and the little glowing clapper, thrown up highest, comes down last and rings once more, small. Drawn only, on each
## screen by itself: the pieces fall on the floor and are held up by whoever lies there, and nobody feels them (they are on
## no layer; the referee may have none). They lie where they fell till the bell stands again or the round is laid anew.
const Models := preload("res://scripts/ordan/maps/relic_models.gd")
const Print := preload("res://scripts/ordan/maps/bell_print.gd")
const BALL := "ball"
const FACE := "face"
static var _cut := []          # [{key, at, size, draws}], cut once

var sound: SoundDirector
var pieces := {}               # key -> RigidBody3D
var rang := false
var _fast := 0.0


## `base`: the bell's own frame, foot in the middle. `calm`: reduced motion, they only slump. `from`: the side (in that
## frame) where a face was left in the bronze, `up` metres high: that plate comes off whole and drops where he came from.
func burst(base: Transform3D, calm := false, from := Vector3.ZERO, up := 0.0) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(base.origin.snappedf(0.01))
	var cuts := _pieces().duplicate()
	if from != Vector3.ZERO:
		cuts.append({"key": FACE, "at": from * 0.62 + Vector3.UP * clampf(up, Print.LOW, Print.HIGH), "size": Print.size() / 0.82, "draws": Print.plate()})
	for cut: Dictionary in cuts:
		var p := RigidBody3D.new()
		p.collision_layer = 0
		p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
		p.mass = 0.8 if cut.key == BALL else 9.0
		p.continuous_cd = true
		var shape := CollisionShape3D.new()
		if cut.key == BALL:
			var round_ := SphereShape3D.new()
			round_.radius = 0.11
			shape.shape = round_
		else:
			var box := BoxShape3D.new()
			box.size = (cut.size as Vector3) * 0.82
			shape.shape = box
		p.add_child(shape)
		for mesh: MultiMesh in cut.draws:
			var part := MultiMeshInstance3D.new()
			part.multimesh = mesh
			p.add_child(part)
		add_child(p)
		p.global_transform = base * Transform3D(Basis(Vector3.UP.cross(from), Vector3.UP, from) if cut.key == FACE else Basis.IDENTITY, cut.at)
		var out := base.basis * (cut.at as Vector3).slide(Vector3.UP)
		out = out.normalized() if out.length() > 0.02 else Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		var high := clampf((cut.at as Vector3).y / 1.7, 0.0, 1.0)
		var k := 0.45 if calm else 1.0
		if cut.key == BALL:
			p.linear_velocity = (out * 0.5 + Vector3.UP * 6.4) * k
		elif cut.key == FACE:
			# Over once and on its back, face up, beside whoever left it.
			p.mass = 2.0
			p.linear_velocity = (out * 0.9 + out.cross(Vector3.UP) * 0.5 + Vector3.UP * 4.2) * k
			p.angular_velocity = Vector3.UP.cross(out) * -7.0 * k
		else:
			p.linear_velocity = (out * rng.randf_range(1.0, 1.7) * (0.5 + high) + Vector3.UP * (0.5 + 3.1 * high) * rng.randf_range(0.8, 1.15)) * k
			p.angular_velocity = (Vector3.UP.cross(out) * rng.randf_range(2.0, 4.5) + Vector3.UP * rng.randf_range(-1.5, 1.5)) * high * k
		pieces[cut.key] = p


## The last thing to come down is the smallest.
func _physics_process(_dt: float) -> void:
	var ball: RigidBody3D = pieces.get(BALL)
	if rang or not is_instance_valid(ball):
		return
	if _fast < -1.5 and ball.linear_velocity.y > 0.4 * _fast:
		rang = true
		if is_instance_valid(sound):
			var ting := sound.play("world.market_bell", ball.global_position, "Market", -9.0) as AudioStreamPlayer3D
			if ting:
				ting.pitch_scale = 1.5
	_fast = ball.linear_velocity.y


static func _pieces() -> Array:
	if not _cut.is_empty():
		return _cut
	var kit := Models.new()
	kit._bell_foot()
	kit._bell_shell()
	var groups := {}
	for row: Array in kit._blocks:
		var size := (row[0] as Transform3D).basis.get_scale()
		if size.y > 1.0:
			continue       # (the post it hung on is inside the noise)
		for half: Array in _halves(row, size):
			var key := _key((half[0] as Transform3D).origin, size)
			if not groups.has(key):
				groups[key] = []
			groups[key].append(half)
	for key: String in groups:
		var box := AABB()
		for row: Array in groups[key]:
			var b: AABB = (row[0] as Transform3D) * AABB(-Vector3.ONE * 0.5, Vector3.ONE)
			box = b if box.size == Vector3.ZERO else box.merge(b)
		var mid := box.get_center()
		var one := Models.new()
		for row: Array in groups[key]:
			one._blocks.append([(row[0] as Transform3D).translated(-mid), row[1], row[2]])
		_cut.append({"key": key, "at": mid, "size": box.size, "draws": one._batches()})
	return _cut


## A strip of a ring runs from one side to the other: cut through the middle.
static func _halves(row: Array, size: Vector3) -> Array:
	var t: Transform3D = row[0]
	if absf(t.origin.x) > 0.01 or size.x < 0.3 or absf(t.basis.x.y) > 0.01 or absf(t.basis.x.z) > 0.01:
		return [row]
	var out := []
	for s: float in [-0.25, 0.25]:
		out.append([Transform3D(Basis(t.basis.x * 0.5, t.basis.y, t.basis.z), t.origin + t.basis.x * s), row[1], row[2]])
	return out


static func _key(at: Vector3, size: Vector3) -> String:
	if at.y > 0.45 and at.y < 0.65 and size.x < 0.3:
		return BALL
	var side := ("e" if at.x > 0.0 else "w") + ("s" if at.z > 0.0 else "n")
	if at.y < 0.45:
		return "foot_" + side
	if at.y < 0.87:
		return "lip_" + side
	if at.y < 1.18:
		return "waist_" + side
	if at.y < 1.44:
		return "shoulder_" + side
	return "crown"
