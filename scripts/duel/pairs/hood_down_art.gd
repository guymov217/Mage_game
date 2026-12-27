extends RefCounted
## The hand is invisible. Its print blooms one knuckle at a time on
## velvet, like pulling the cloth taut. Amber whip-stitching survives
## on the cuff while the violet print breaks away with the smoke.
const UP := Vector3.UP
const FELT := [Color("150e22"), Color("292039"), Color("49335f"), Color("765495")]
const SEAM := Color("ffd189")
const LILAC := Color("d1a3ff")
const THUMB := Color("a06be5")


static func dust() -> Dictionary:
	return {"kind":"plaster", "colors":FELT, "cold":[FELT[1], FELT[3]], "emit":0.0,
		"size":0.052, "fill":0.12, "climb_s":0.12, "burn_s":0.21, "linger_s":0.62, "top":0.91, "run_m":0.24}


static func front(hat: WizardHat) -> Vector3:
	# Find the forward edge of this identity's own brim, once.
	var tip := Vector3.ZERO
	for cell: Transform3D in hat.cell_xf:
		if cell.origin.z > tip.z:
			tip = cell.origin
	return Vector3(0.0, tip.y, tip.z)


static func press(c: Node, mark: Dictionary) -> float:
	var t := float(c.age) - float(mark.born)
	var span := float(mark.end) - float(mark.born)
	var u := smoothstep(0.0, 0.115, t)
	var bounce := sin(clampf((t - 0.08) / 0.19, 0.0, 1.0) * PI)
	return (u + bounce * 0.13) * (1.0 - smoothstep(0.0, 1.0, float(mark.lift))) * smoothstep(0.0, 0.18, span - t)


static func _print(out: Array, palm: Vector3, right: Vector3, along: Vector3, size: float, curl: float, bright := true) -> void:
	if size < 0.04:
		return
	var normal := right.cross(along).normalized()
	var tint := LILAC if bright else FELT[3]
	var pad := THUMB if bright else FELT[1]
	var glow := 0.42 if bright else 0.0
	for i in range(-2, 3):
		for j in range(-1, 2):
			var point := palm + (right * i + along * (j - 0.074 * i * i)) * (size * 0.063)
			out.append(VoxelShape.cube(point, 0.081 * size, tint if j == -1 else pad, glow))
		var cuff := palm + (right * i * 0.06 - along * 0.164) * size
		out.append(VoxelShape.cube(cuff, 0.06 * size, SEAM if bright and i % 2 == 0 else FELT[2], glow))
	for finger in 4:
		var point := palm + (right * (finger - 1.5) * 0.087 + along * 0.091) * size
		var n := 4 if finger == 1 else (2 if finger == 3 else 3)
		for joint in n:
			var theta := curl * float(joint) * 0.71
			point += (along * cos(theta) + normal * sin(theta) + right * (finger - 1.5) * 0.074) * 0.061 * size
			out.append(VoxelShape.cube(point, size * 0.064, tint if joint == n - 1 else pad, glow))
	for i in 3:
		var thumb := palm + size * (right * (-0.17 - i * 0.031) + along * (i * 0.053 - 0.03))
		out.append(VoxelShape.cube(thumb, 0.078 * size, tint if i == 2 else pad, glow))


static func wisp(t: float, speed: float, look: Dictionary) -> Array:
	var out := []
	var rim := LILAC if look.bright else FELT[2]
	# A hooked fingertip. Even the revealed wisp emits no light.
	for i in 22:
		var u := i / 21.0
		var dt := 7.0 * t - u * PI * 1.25
		var twist := Vector3(cos(dt), sin(dt), 0.0)
		var hook := Vector3(0, 0.19 * sin(u * PI * 2.0), u * minf(1.16, 0.25 + t * speed) - 0.17)
		var width := 0.155 - u * 0.095
		out.append(VoxelShape.cube(hook, width, LILAC if i == 0 else FELT[0], 0.0))
		for side: float in [-1.0, 1.0]:
			var p := hook + side * twist * width * 0.76
			out.append(VoxelShape.cube(p, width * 0.81, rim, 0.0))
			if (look.bright or look.haze) and i % 3 != 0:
				var ripple := p + twist * side * (0.113 + 0.06 * sin(u * 9.2 - t * 8.4))
				out.append(VoxelShape.cube(ripple, width * 0.46, LILAC if look.bright else FELT[3], 0.0))
	return out


static func _pillar(out: Array, p: Vector3, right: Vector3, t: float, height: float, size: float) -> void:
	for j in 3:
		for i in 13:
			var u := i / 12.0
			var a := 7.2 * u + j * TAU / 3.0 - t * 3.1
			var smoke := p + UP * u * height + right.rotated(UP, a) * (0.12 + 0.11 * (1.0 - u)) * size
			out.append(VoxelShape.cube(smoke, size * (0.3 - u * 0.09), FELT[j], 0.0))
	var wrist := p + UP * height
	_print(out, wrist, right, -UP, size * 1.6, 0.72 + 0.28 * sin(t * 5.8))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var right := way.cross(UP)
	for mark: Dictionary in c.grips:
		if not is_instance_valid(mark.f) or not is_instance_valid(mark.hat) or mark.hat.flown or not is_instance_valid(mark.hat.mi) or c.home.room.mine(mark.f):
			continue
		var pose: Transform3D = mark.hat.mi.global_transform
		var centre: Vector3 = pose * mark.brim
		var k := press(c, mark)
		_print(out, centre + pose.basis.y * 0.049, pose.basis.x, -pose.basis.y, k * 0.78, 0.87)
		for i in range(-5, 6):
			var a := i * 0.25
			var point: Vector3 = pose * ((mark.brim as Vector3).rotated(UP, a) + Vector3(0, -0.01, 0.006))
			out.append(VoxelShape.cube(point, 0.038 * k, SEAM if i % 2 else LILAC, 0.3))
	for flap: Dictionary in c.flaps:
		var u := clampf((t - float(flap.born)) / float(c.cfg.slap_s), 0.0, 1.0)
		var point: Vector3 = flap.at + UP * (0.62 * (1.0 - smoothstep(0.0, 0.44, u)) + 0.22 * u)
		_print(out, point, right, -UP, 1.4 * (1.0 - smoothstep(0.36, 1.0, u)), u)
		for i in 7:
			var d := way.rotated(UP, i * TAU / 7.0)
			var spark: Vector3 = flap.at + d * (0.11 + u * 0.416) + UP * (0.25 * sin(u * PI) - u * 0.12)
			out.append(VoxelShape.cube(spark, 0.073 * (1.0 - u), SEAM if i % 3 == 0 else THUMB, 0.37))
	if c.wave.is_finite():
		var n := 11 if c.arc == PI else 6
		var u := clampf(t / float(c.cfg.sweep_s), 0.0, 1.0)
		for i in n:
			var a := lerpf(-float(c.arc), float(c.arc), (i + 0.5) / n)
			var arm := way.rotated(UP, a)
			var tip: Vector3 = c.wave + arm * u * float(c.reach) + UP * (0.22 + 0.51 * sin(u * PI))
			_print(out, tip, arm.cross(UP), -UP, 1.11 * sin(u * PI), u, i % 2 == 0)
			for j in 6:
				var p := tip - arm * j * 0.096 - UP * j * 0.085
				out.append(VoxelShape.cube(p, 0.23 - j * 0.02, FELT[j % 3], 0.0))
	for i in c.posts.size():
		var p: Vector3 = c.posts[i]
		_pillar(out, p, right, t + i * 0.57, 1.77 + sin(i + t * 3.0) * 0.16, 1.0)
	if c.rise.is_finite():
		_pillar(out, c.rise, right, t, smoothstep(0.0, 0.17, t) * 2.31, 1.52)
	if not c.trap.is_empty():
		var armed := t > float(c.trap.arm)
		_print(out, c.trap.at + UP * 0.047, right, way, 2.04, 0.0, armed)
		for i in range(-6, 7):
			var toe: Vector3 = c.trap.at + UP * 0.055 + right * i * 0.093 - way * (0.47 + 0.07 * cos(i * 0.62))
			out.append(VoxelShape.cube(toe, 0.086, SEAM if i % 2 == 0 and armed else FELT[1], 0.25))
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var n := maxi(1, ceili(a.distance_to(b) / 0.079))
		for i in n:
			var u := float(i) / n
			var twist := u * 25.0 - t * 13.0
			var p := a.lerp(b, u) + UP * sin(u * PI) * 0.28
			out.append(VoxelShape.cube(p, 0.108, FELT[0], 0.0))
			var stitch := p + (UP * sin(twist) + right * cos(twist)) * 0.078
			out.append(VoxelShape.cube(stitch, 0.056, THUMB if i % 4 else SEAM, 0.18))
		_print(out, b + UP * 0.22, right, -UP, 1.23, 0.5 + sin(t * 7.8) * 0.45)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.head):
		var head: VoxelPart = c.source.head
		for i in range(-9, 10):
			var a := i * 0.15
			var p := head.to_global(Vector3(0.0, 0.109, 0.24).rotated(UP, a))
			out.append(VoxelShape.cube(p, 0.071, FELT[1], 0.0))
			out.append(VoxelShape.cube(p - UP * 0.048, 0.038, SEAM if i % 2 == 0 else THUMB, 0.33))
