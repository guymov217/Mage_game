extends Node3D
## GRIP AT A DISTANCE. A carried line of living matter from a point that moves to a point that moves. It hangs when slack,
## straightens when it pulls, thins as it stretches, and is a real thing in the air: whatever crosses it is reported, and
## when it parts, two halves whip back to their own ends. The pair gives it a skin (`look`) and decides what it does.
signal crossed(piece: SolidPieces.Piece, at: Vector3, i: int)
const UP := Vector3.UP
const N := 26
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var from_fn: Callable                 # () -> Vector3
var to_fn: Callable
var skin: Callable                    # (cord, out: Array) appends cubes
var thick := 0.075
var reach := 0.0                      # 0..1 how much of it has grown
var grow_s := 0.18
var slack := 0.25
var pull := 0.0                       # 0..1, the tension the pair reports
var age := 0.0
var parted := -1.0                    # age it parted at
var cut_i := 0
var fade_s := 0.8
var owner_f: Fighter
var shape: VoxelShape


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in N:
		pos.append(from_fn.call())
		vel.append(Vector3.ZERO)
	if DisplayServer.get_name() != "headless":
		shape = VoxelShape.new()
		shape.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(shape)


func alive() -> bool:
	return parted < 0.0


func done() -> bool:
	return parted >= 0.0 and age - parted > fade_s


## `hard`: it parted under load and lashes back. Otherwise it lets go and drops.
func part(i: int, hard: bool) -> void:
	if parted >= 0.0:
		return
	parted = age
	cut_i = clampi(i, 1, N - 2)
	for k in N:
		var home := pos[0] if k < cut_i else pos[N - 1]
		var d := (home - pos[k])
		vel[k] = d * (7.0 if hard else 1.2) + UP * (1.4 if hard else 0.2) * sin(k * 1.7)


func step(dt: float) -> void:
	age += dt
	if parted >= 0.0:
		for k in N:
			vel[k] += Vector3.DOWN * 9.8 * dt
			vel[k] *= 1.0 - 2.2 * dt
			pos[k] += vel[k] * dt
			pos[k].y = maxf(pos[k].y, 0.05)
		return
	reach = minf(1.0, reach + dt / grow_s)
	var a: Vector3 = from_fn.call()
	var b: Vector3 = to_fn.call()
	var axis := b - a
	var side := axis.cross(UP).normalized() if absf(axis.normalized().y) < 0.98 else Vector3.RIGHT
	for i in N:
		var u := float(i) / (N - 1) * reach
		var arch := sin(u * PI)
		var goal := a + axis * u - UP * arch * slack * (1.0 - pull) \
			+ side * arch * (0.10 * (1.0 - pull) * sin(age * 5.0 - u * 7.0) + 0.03 * pull * sin(age * 38.0 + u * 9.0))
		pos[i] = goal if i == 0 or i == N - 1 else pos[i].lerp(goal, minf(1.0, dt * 34.0))
	_watch()


## Whatever flies through the line between its ends.
func _watch() -> void:
	for p: SolidPieces.Piece in SolidPieces.current.pieces:
		if p.state != SolidPieces.FLY or p.contacts != 0 or p.caster == owner_f or p.prev.is_equal_approx(p.pos):
			continue
		for i in range(1, N):
			var near := Geometry3D.get_closest_points_between_segments(pos[i - 1], pos[i], p.prev, p.pos)
			if near[0].distance_to(near[1]) <= p.radius + thick:
				crossed.emit(p, near[0], i)
				break
		if parted >= 0.0:
			return


func near(at: Vector3) -> int:
	var best := 0
	for i in N:
		if pos[i].distance_squared_to(at) < pos[best].distance_squared_to(at):
			best = i
	return best


func _process(_dt: float) -> void:
	if shape == null:
		return
	var out := []
	skin.call(self, out)
	shape.set_cubes(out)
	shape.set_fade(1.0 if parted < 0.0 else clampf(1.0 - (age - parted) / fade_s, 0.0, 1.0))
