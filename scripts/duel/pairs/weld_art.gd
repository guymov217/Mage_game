extends RefCounted
## Forge clamps and overlapping molten scales. The iron becomes
## cherry-red first, the thin white joining seam appears last.
const Joint := preload("res://scripts/duel/pairs/weld_joint.gd")
const UP := Vector3.UP
const SLATE := Color("30303a")
const STEEL := Color("91a7b8")
const RED := Color("dc2533")
const ORANGE := Color("ff7a18")
const GOLD := Color("ffbc3b")
const WHITE := Color("fff6d8")
const VAPOUR := Color("a7c4d1")


static func ball(t: float, speed: float) -> Array:
	var out := []
	for p: Vector3 in VoxelShape.shell_cells(Vector3(0.161, 0.161, 0.188), 0.063):
		var gleam := maxf(0.0, p.y * 5.8)
		out.append(VoxelShape.cube(p, 0.068, SLATE.lerp(STEEL, gleam), 0.22, 1.0, 0.85))
	for i in 6:
		var seed := i * TAU / 6.0
		for j in 17:
			var u := j / 16.0
			var turn := seed + t * 5.3 - u * 1.81
			var d := Vector3(cos(turn), sin(turn), 0)
			var v := fposmod(t * 3.76 + u * 2.0 + i * 0.292, 1.0)
			var h := 0.13 + 0.154 * sin(pow(u, 0.72) * PI) + v * 0.035
			var tail := -0.16 + minf(t * speed + 0.12, 1.04) * u
			var q := d * h + Vector3.BACK * tail + UP * u * u * 0.28
			out.append(VoxelShape.cube(q, 0.104 - 0.065 * u, ORANGE.lerp(RED, u), 1.58 - u))
			if v > 0.61:
				out.append(VoxelShape.cube(q + d * 0.057, 0.049, WHITE if v > 0.93 else GOLD, 1.85))
	return out


static func _tong(out: Array, p: Vector3, d: Vector3, side: Vector3, r: float, heat: float) -> void:
	# Two hooked steel jaws that pinch inwards as they glow.
	for sign_: float in [-1.0, 1.0]:
		for i in 7:
			var u := i / 6.0
			var width := 0.19 + 0.42 * sin(PI * u) + (0.56 - 0.47 * heat) * u
			var tip := p + (d * (1.48 * u - 0.47) + side * width * sign_) * r
			out.append(VoxelShape.cube(tip, r * 0.335, STEEL.lerp(SLATE, u), 0.24, 1.0, 0.81))
			out.append(VoxelShape.cube(tip - side * r * 0.23 * sign_, r * 0.213, RED.lerp(GOLD, heat * u), heat + 0.48))
	out.append(VoxelShape.cube(p - d * r * 0.36, r * 0.49, GOLD, 1.31))


static func _press(out: Array, at: Vector3, flat: Vector3, heat: float) -> void:
	# A treadle of iron slats over the two crossing molten arrows.
	var side := flat.cross(UP)
	for i in range(-5, 6):
		var n := 5 if absi(i) <= 3 else 3
		for j in range(-n, n + 1):
			var p := at + (side * i + flat * j) * 0.105
			var arrow := absi(i) == 1 + absi(j) and absi(j) <= 3
			var tone := STEEL if absf(i) == 5 or absf(j) == 5 else SLATE
			out.append(VoxelShape.cube(p + UP * 0.029, 0.107, RED.lerp(GOLD, heat) if arrow else tone, 1.6 if arrow else 0.14, 1.0, 0.75))
	for k: float in [-1.0, 1.0]:
		_tong(out, at + side * 0.78 * k + UP * 0.11, -side * k, UP, 0.194, heat)


static func _post(out: Array, a: Vector3, flat: Vector3, h: float, t: float, r: float, tall: bool) -> void:
	var side := flat.cross(UP)
	var height := maxf(0.04, h * r)
	var step := 0.105
	var n := maxi(1, ceili(height / step))
	for i in n:
		var u := float(i) / n
		var p := a + UP * (u * height + 0.046)
		var band := i % 6 == 1 or i < 2
		var pulse := pow(maxf(0.0, cos(u * TAU - t * 7.9)), 4.0)
		for sign_: float in [-1.0, 1.0]:
			var d := side * sign_
			out.append(VoxelShape.cube(p + d * 0.084, 0.154 if band else 0.119, STEEL if band else SLATE, 0.13, 1.0, 0.76))
			out.append(VoxelShape.cube(p + flat * sign_ * 0.095, 0.092, RED.lerp(ORANGE, pulse), 0.86 + pulse))
		if i % 5 == 2:
			out.append(VoxelShape.cube(p + side * 0.153, 0.078, GOLD, 0.89))
	for i in (4 if tall else 2):
		var d := flat.rotated(UP, i * (PI * 0.5 if tall else PI))
		var warm := 0.49 + 0.47 * sin(t * 5.36 + i * 1.6)
		var q := a + UP * height * (0.75 + i * 0.072)
		_tong(out, q + d * 0.17, d, UP, 0.285 if tall else 0.21, warm)
		for j in 5:
			var u := fposmod(t * 1.43 + i * 0.27 + j * 0.2, 1.0)
			var p := q + d * (0.23 + u * 0.18) - UP * height * 0.68 * u * u
			out.append(VoxelShape.cube(p, 0.063 - 0.037 * u, GOLD.lerp(RED, u), 1.29))


static func _plate(out: Array, tile: Dictionary, k: float) -> void:
	if not Joint.intact(tile):
		return
	var p: VoxelPart = tile.p
	var local: Vector3 = tile.ad.pts[tile.i]
	for i in tile.ad.pts.size():
		if not tile.ad.on[i]:
			continue
		var q: Vector3 = tile.ad.pts[i]
		var g := q.distance_squared_to(local)
		if g > 0.026:
			continue
		var hot := k * maxf(0.0, 1.0 - g / 0.026)
		var at := p.to_global(q + q.normalized() * 0.014)
		out.append(VoxelShape.cube(at, 0.043, RED.lerp(GOLD, hot * hot), 0.64 + hot))


static func _seam(out: Array, a: Vector3, b: Vector3, hot: float, t: float, joined: bool) -> void:
	var span := a.distance_to(b)
	var n := clampi(ceili(span / 0.042), 2, 175)
	var way := a.direction_to(b)
	var frame := SolidPieces.basis_fwd(way if span > 0.002 else UP)
	for i in n + 1:
		var u := float(i) / n
		var p := a.lerp(b, u)
		var flare := 0.5 + 0.5 * sin(u * 13.0 - t * 24.0)
		if joined:
			var m := RED.lerp(WHITE, hot * (0.63 + 0.37 * flare))
			out.append(VoxelShape.cube(p, 0.068, m, 0.58 + hot * 1.81))
			out.append(VoxelShape.cube(p + frame.x * 0.042 * (-1.0 if i % 2 else 1.0), 0.046, GOLD.lerp(RED, u), hot + 0.25))
		elif (i + floori(t * 18.0)) % 6 < 4:
			# Two loose threads stream toward each other until the jaws close.
			var offset := frame.x * 0.068 * sin(u * TAU * 1.6 + t * 9.0) * sin(u * PI)
			out.append(VoxelShape.cube(p + offset, 0.047, STEEL, 0.67))
			out.append(VoxelShape.cube(p - offset, 0.041, RED.lerp(GOLD, flare), 1.22))
	if joined and hot > 0.41:
		for i in 9:
			var d := frame.x.rotated(frame.z, TAU * i / 9.0)
			var u := fposmod(t * 4.4 + i / 9.0, 1.0)
			var p := a + (d * 0.35 + UP * (0.47 - u * 0.59)) * u
			out.append(VoxelShape.cube(p, 0.064 - 0.043 * u, WHITE.lerp(GOLD, u), 1.75))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var flat: Vector3 = c.flat_aim()
	if not c.wave.is_empty():
		var r := float(c.wave.r)
		for tooth: Dictionary in c.wave.teeth:
			if r <= float(tooth.gap):
				var d: Vector3 = tooth.d
				var lip: Vector3 = c.wave.at + d * r
				_tong(out, lip, d, UP, 0.16 + 0.043 * r, r / float(c.wave.far))
				for i in 5:
					out.append(VoxelShape.cube(lip - d * i * 0.09 + UP * i * 0.028, 0.123 - i * 0.017, ORANGE, 1.45))
	for post: Dictionary in c.posts:
		if not post.spent:
			_post(out, post.at, flat, float(post.h), t + float(post.at.x), minf(t / float(c.cfg.melt_s), 1.0), c.spec.form == "raise")
	if not c.trap.is_empty():
		_press(out, c.trap.at, flat, minf(t / float(c.cfg.arm_s), 1.0))
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var side := flat.cross(UP)
		var n := clampi(ceili(a.distance_to(b) / 0.068), 1, 247)
		for i in n:
			var u := (i + fposmod(t * 43.0, 1.0)) / n
			var p := a.lerp(b, u)
			var d := side.rotated(c.ray.dir, u * 21.0 - t * 9.4)
			out.append(VoxelShape.cube(p, 0.079, WHITE, 1.76))
			out.append(VoxelShape.cube(p + d * (0.11 - 0.084 * u), 0.074, ORANGE, 1.16))
			out.append(VoxelShape.cube(p - d * (0.11 - 0.084 * u), 0.067, STEEL, 0.62))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL", "forearmR"]:
			var p: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(p) and not p.severed and not p.missing:
				_tong(out, p.global_position, -p.global_basis.y, p.global_basis.x, 0.19, 0.54 + 0.43 * sin(t * 4.7))
	for hot: Dictionary in c.warm.values():
		_plate(out, hot.tile, 0.51)
	for j: Dictionary in c.joints:
		var heat := clampf((float(j.end) - t) / 0.36, 0.0, 1.0)
		_plate(out, j.tile, heat)
		if j.anchor.has("rune"):
			_press(out, j.to - UP * 0.11, flat, heat)
		if j.anchor.has("tile"):
			_plate(out, j.anchor.tile, heat)
		_seam(out, j.at, j.to, heat, t, float(j.fused) >= 0.0)
		if float(j.fused) >= 0.0 and t - float(j.fused) < float(c.cfg.flash_s):
			out.append(VoxelShape.cube(j.at, 0.153, WHITE, 2.54))
	for s: Dictionary in c.seams:
		var k := clampf((float(s.end) - t) / float(c.cfg.trail_s), 0.0, 1.0)
		_seam(out, s.a, s.b, k, t, true)


static func glows(c: Node) -> Array:
	var out := []
	for j: Dictionary in c.joints:
		if out.size() < 3:
			out.append({"at": j.at, "e": 1.86, "c": ORANGE, "r": 1.93})
	if out.is_empty():
		if not c.posts.is_empty():
			out.append({"at": c.posts[c.posts.size() >> 1].at + UP, "e": 2.48, "c": RED, "r": 3.03})
		elif not c.ray.is_empty():
			out.append({"at": c.ray.to, "e": 1.72, "c": GOLD, "r": 1.75})
	return out
