extends RefCounted
## A hollow triangular lance. In the bank, flat shelves of dense
## blue-black fog stay below the knee. Only the silver fringe rolls.
const UP := Vector3.UP
const NIGHT := Color("182238")
const BLUE := Color("283551")
const GREY := Color("475678")
const ICE := Color("288aca")
const GLINT := Color("6deaff")
const WHITE := Color("e2ffff")


static func rime() -> Dictionary:
	return {"kind":"plaster", "colors":[ICE, GLINT, WHITE], "cold":[BLUE, GREY],
		"fill":0.11, "size":0.046, "climb_s":0.09, "burn_s":0.26, "linger_s":0.47, "top":0.43, "emit":0.77}


static func flight(t: float, _speed: float) -> Array:
	var out := []
	for i in 3:
		var a := i * TAU / 3.0 + 2.8 * t
		var b := a + TAU / 3.0
		var v1 := Vector3(cos(a), sin(a), 0)
		var v2 := Vector3(cos(b), sin(b), 0)
		for j in 13:
			var u := float(j) / 12.0
			var wide := minf(u, 1.0 - 3.1 * (u - 0.75)) * 0.36
			var tip := Vector3.BACK * lerpf(-0.54, 0.43, u)
			out.append(VoxelShape.cube(tip + v1 * wide, 0.094, WHITE if j <= 3 else GLINT, 1.29))
			if j > 2 and j < 11:
				out.append(VoxelShape.cube(tip + v1.lerp(v2, 0.38) * wide, 0.112, ICE, 0.67))
				out.append(VoxelShape.cube(tip + v1.lerp(v2, 0.69) * wide, 0.112, NIGHT, 0.08))
		for j in 7:
			var u := fposmod(t * 3.48 + float(j) / 7.0, 1.0)
			out.append(VoxelShape.cube(v1 * (0.23 + 0.11 * u) + Vector3.BACK * (0.3 + 0.86 * u), 0.083 - u * 0.06, WHITE, 1.35))
	return out


static func _tip(out: Array, a: Vector3, b: Vector3, scale: float, t: float) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 0.087))
	for i in n:
		var u := float(i) / n
		var p := a.lerp(b, u)
		var s := scale * lerpf(0.164, 0.062, u)
		out.append(VoxelShape.cube(p, s * clampf(1.3 - t, 0.1, 1.0), ICE if i % 3 else GLINT, 1.02))


static func _panels(c: Node, out: Array, t: float) -> void:
	var d: Vector3 = c.flat_aim()
	var x := d.cross(UP)
	for panel: Dictionary in c.bank.panels:
		var size: Vector3 = panel.size
		var base: Vector3 = panel.base
		var rows := ceili(size.y / 0.115)
		var cols := maxi(3, ceili(size.x / 0.12))
		for j in rows:
			var u := float(j) / rows
			var wide := 1.0 - 0.88 * u * u if panel.post else 1.0
			for i in cols:
				var v := (float(i) + 0.5) / cols - 0.5
				var p := base + UP * ((float(j) + 0.5) * size.y / rows) + x * v * size.x * wide
				var rim := i == 0 or i + 1 == cols or j + 1 == rows
				var glint := posmod(i - j, 8) == 0
				var tone := GLINT if rim else (ICE if glint else NIGHT)
				for face: float in [-1.0, 1.0]:
					out.append(VoxelShape.cube(p + d * 0.36 * face * size.z * wide, 0.145, tone, 0.84 if rim else 0.24))
		# Broken battlements or a single summit, with hoarfrost
		# trickling down the flat blade faces rather than rising smoke.
		var crown := base + UP * size.y
		if panel.post:
			_tip(out, crown, crown + UP * 0.38, 1.3, 0.0)
		else:
			for i in 2:
				var a := crown + x * (i - 0.5) * size.x * 0.47
				_tip(out, a, a + UP * (0.19 + 0.12 * i) + x * 0.08, 0.9, 0.0)
		for i in 8:
			var u := fposmod(t * 1.14 + i * 0.116, 1.0)
			var p := crown - UP * (u * size.y * 0.84)
			var dir := d.rotated(UP, TAU * i / 8.0)
			out.append(VoxelShape.cube(p + dir * (0.33 + 0.21 * u), 0.057 + 0.091 * u, GREY if i % 3 else WHITE, 0.42))


static func _shelves(c: Node, out: Array, t: float) -> void:
	var viewer: Fighter = null
	for w: Wizard in c.court.wizards:
		if is_instance_valid(w) and is_instance_valid(w.f) and c.home.room.mine(w.f):
			viewer = w.f
			break
	var h := float(c.height)
	for k: Vector2i in c.fog.cells:
		var v: Dictionary = c.fog.cells[k]
		var p: Vector3 = c.fog.place(k)
		var hash_ := int(v.n)
		var edge: bool = not c.fog.cells.has(k + Vector2i.RIGHT) or not c.fog.cells.has(k + Vector2i.DOWN) \
			or not c.fog.cells.has(k + Vector2i.LEFT) or not c.fog.cells.has(k + Vector2i.UP)
		if not c.hides_floor(p, viewer):
			if edge and hash_ % 3 == 1:
				out.append(VoxelShape.cube(p + UP * 0.119, 0.083, GLINT, 0.81))
			continue
		var u := clampf(float(v.t) * 7.0, 0.0, 1.0)
		var roll := sin(p.x * 3.7 - t * 1.8) + cos(p.z * 4.2 + p.x * 1.7 + t * 2.2)
		var top := h * (0.83 + 0.077 * roll) * (0.45 + u * 0.55)
		var mist := GREY if roll >= 0.54 else (BLUE if roll > -0.65 else NIGHT)
		# Opaque roof and skirting hide the objects with actual depth.
		out.append(VoxelShape.cube(p + UP * (top - 0.11), 0.224, mist, 0.21))
		if edge:
			out.append(VoxelShape.cube(p + UP * 0.094, 0.228, BLUE, 0.21))
			var phase := fposmod(t * 0.75 + hash_ * 0.037, 1.0)
			var sparkle := sin(PI * phase)
			out.append(VoxelShape.cube(p + UP * top, 0.056 + 0.041 * sparkle, WHITE if hash_ % 3 else GLINT, 0.45 + sparkle))
			if hash_ % 3 == 1:
				out.append(VoxelShape.cube(p + UP * (top + 0.068), 0.041, GLINT, 1.24))
		elif hash_ % 7 == 0:
			out.append(VoxelShape.cube(p + UP * top, 0.057, GREY, 0.37))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	_shelves(c, out, t)
	_panels(c, out, t)
	for tip: Dictionary in c.tips:
		_tip(out, tip.a, tip.b, float(tip.size), (t - float(tip.born)) / float(c.cfg.glitter_s))
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var n := ceili(a.distance_to(b) / 0.126)
		for i in n:
			var u := fposmod((float(i) + 0.5) / n + t * 0.7, 1.0)
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.112, GLINT if i % 5 == 0 else ICE, 1.08))
			if i % 5 == 0:
				for s: float in [-1.0, 1.0]:
					out.append(VoxelShape.cube(p - d * 0.08 + side * s * 0.089, 0.086, WHITE, 1.24))
	if not c.trap.is_empty():
		for i in 3:
			var axis := d.rotated(UP, TAU * i / 3.0)
			for j in range(1, 5):
				out.append(VoxelShape.cube(c.trap.at + axis * j * 0.067 + UP * 0.047, 0.084, BLUE if j < 4 else GLINT, 0.69))
	if c.coat > 0.0:
		for p: Vector3 in c.Growth.feet(c.source):
			for i in 7:
				var u := fposmod(t * 1.4 + i / 7.0, 1.0)
				var axis := d.rotated(UP, u * TAU)
				out.append(VoxelShape.cube(p + axis * 0.21 + UP * float(c.height) * (1.0 - u), 0.125 - 0.065 * u, ICE if i % 2 else WHITE, 0.87))
