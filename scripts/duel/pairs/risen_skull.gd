extends RefCounted
## Build in the actor's frame. A travelling skull can pitch up or down,
## so derive both axes from the aim instead of flattening the projectile.
const IVORY := Color("fff1d3")
const BONE := Color("d8c29c")
const SHADE := Color("9d8469")
const HOLLOW := Color("172132")
const WELL := Color("0d111e")
const MINT := Color("7dffc0")


static func draw(out: Array, at: Vector3, face: Vector3, k: float, glow: float, gape := 0.0, eye := MINT) -> void:
	if k < 0.01:
		return
	var f := face.normalized() if not face.is_zero_approx() else Vector3.FORWARD
	var r := f.cross(Vector3.UP if absf(f.y) < 0.999 else Vector3.BACK).normalized()
	var u := r.cross(f)
	f *= k
	r *= k
	u *= k
	# Stepped cranium, narrowed temples and an inset dark opening behind the jaw.
	var dome := at - f * 0.043 + u * 0.061
	out.append(VoxelShape.cube(dome, 0.316 * k, BONE, 0.0))
	out.append(VoxelShape.cube(dome + u * 0.094, 0.215 * k, IVORY, 0.0))
	out.append(VoxelShape.cube(at + f * 0.104 - u * 0.087, 0.151 * k, WELL, 0.0))
	var opening := clampf(gape, 0.0, 1.0)
	# The mandible pivots down and back from the ears. Upper teeth stay fixed.
	var angle := 0.55 * opening
	var pivot := at - u * 0.092
	var chin := pivot + f * (0.174 * cos(angle) - 0.123 * sin(angle)) - u * (0.123 * cos(angle) + 0.174 * sin(angle))
	for sign_: float in [-1.0, 1.0]:
		var side := r * sign_
		out.append(VoxelShape.cube(dome + side * 0.116 + f * 0.031, 0.194 * k, BONE, 0.0))
		out.append(VoxelShape.cube(dome + side * 0.104 + u * 0.097, 0.151 * k, IVORY, 0.0))
		var socket := at + side * 0.102 + f * 0.145
		out.append(VoxelShape.cube(socket, 0.157 * k, HOLLOW, 0.0))
		out.append(VoxelShape.cube(socket + f * 0.039, 0.136 * k, WELL, 0.0))
		out.append(VoxelShape.cube(socket + f * 0.097 - side * 0.014, k * (0.063 + 0.016 * opening), eye, glow, 0.0))
		out.append(VoxelShape.cube(socket + side * 0.083 - f * 0.043, 0.084 * k, SHADE, 0.0))
		out.append(VoxelShape.cube(socket + side * 0.046 + u * 0.112, 0.123 * k, BONE, 0.0))
		out.append(VoxelShape.cube(socket - side * 0.04 + u * 0.092 + f * 0.041, 0.115 * k, IVORY, 0.0))
		out.append(VoxelShape.cube(socket + side * 0.045 - u * 0.102, 0.097 * k, IVORY, 0.0))
		var hinge := pivot + side * 0.142
		var jaw := chin + side * 0.079
		out.append(VoxelShape.cube(hinge, 0.111 * k, SHADE, 0.0))
		out.append(VoxelShape.cube(hinge.lerp(jaw, 0.34), 0.092 * k, BONE, 0.0))
		out.append(VoxelShape.cube(hinge.lerp(jaw, 0.67), 0.087 * k, BONE, 0.0))
		out.append(VoxelShape.cube(jaw, 0.081 * k, BONE, 0.0))
		for j in 2:
			var tooth := side * (0.024 + j * 0.049)
			out.append(VoxelShape.cube(at + tooth + f * 0.205 - u * (0.132 + 0.013 * j), k * 0.046, IVORY, 0.0))
			out.append(VoxelShape.cube(chin + tooth + f * 0.03 + u * 0.036, k * 0.042, IVORY, 0.0))
	out.append(VoxelShape.cube(at + f * 0.196 + u * 0.024, k * 0.065, BONE, 0.0))
	out.append(VoxelShape.cube(at + f * 0.197 - u * 0.069, k * 0.068, WELL, 0.0))
	out.append(VoxelShape.cube(chin, 0.092 * k, IVORY, 0.0))
