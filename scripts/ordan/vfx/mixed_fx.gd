extends RefCounted
## Deliberate two-glyph casts. The subject's physical body is unchanged. Its front carries
## a payload silhouette, even when the trailing ribbon points straight away from the camera.
## The reaction at contact is a separate world-space drawing, driven by the live field.
## No extra moving nodes, random draws, damage, hit timers or frame-dependent integration.

const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const O := Vector3.ZERO


# Draw on the same two material passes as the parent VoxelShape. Every parameter is local
# to the body or to the field. The zero-emission cells are material with shaded faces.
static func _cell(out: Array, p: Vector3, w: float, col: Color, e := 0.0) -> void:
	out.append(VoxelShape.cube(p, w, col, e, 1.0 if e == 0.0 else 0.0))


static func _line(out: Array, a: Vector3, b: Vector3, w: float, col: Color, e := 0.0) -> void:
	var n := clampi(ceili(a.distance_to(b) / w), 1, 24)
	for i in n + 1:
		_cell(out, a.lerp(b, float(i) / float(n)), w, col, e)


# A partial ellipse in a pair of axes. A pair of axes of different lengths gives
# a tilted edge or a narrow grip. Open gusts never use a whole revolution.
static func _arc(out: Array, at: Vector3, ax: Vector3, ay: Vector3, start: float, sweep: float, w: float, col: Color, e: float) -> void:
	var n := clampi(ceili(maxf(ax.length(), ay.length()) * absf(sweep) / w), 4, 40)
	for i in n + (0 if absf(sweep) >= TAU else 1):
		var a := start + sweep * float(i) / float(n)
		_cell(out, at + ax * cos(a) + ay * sin(a), w, col, e)


# A closed purple thumb-and-finger grip, with enough negative space to keep the object visible.
static func _grip(out: Array, at: Vector3, r: float, phase: float, pal: VfxPalette) -> void:
	var col := pal.color("telekinesis", "body")
	var w := r * 0.22
	_arc(out, at, X * r, UP * r * 0.82, 0.0, TAU, w, col, 0.94)
	for i in 3:
		var p := at + X * r * (i - 1) * 0.51 + UP * r * 0.73
		_line(out, p, p + (UP * (0.54 - phase * 0.34) - Z * 0.36) * r, w, col, 1.1)
	_cell(out, at + (X * 0.84 - UP * 0.29) * r, w * 1.52, pal.color("telekinesis", "core"), 0.9)


# Coordinates for these silhouettes are in body diameters, with -Z facing the foe.
# Put them just ahead of the actual raster, including the long tip of an ice shard.
static func mark(cubes: Array, spec: SpellSpec, size_m: float, step: int, pal: VfxPalette) -> void:
	if spec == null or spec.payload == "" or spec.quality != RecognitionResult.Quality.CLEAN or spec.backfire or size_m <= 0.0:
		return
	var profiles: Dictionary = Tuning.value("combo.duel_profiles")
	var row: Dictionary = profiles.get(spec.subject + "+" + spec.payload, {})
	if row.is_empty():
		return
	var kind := String(row.id)
	var front := -size_m * 0.35
	for cube: Array in cubes:
		front = minf(front, (cube[0] as Vector3).z - float(cube[1]) * 0.5)
	var out := []
	var p := spec.payload
	var col := pal.color(p, "body")
	var lit := pal.color(p, "core")
	var bright := pal.color(p, "accent")
	var ph := float(step) * TAU / VfxData.f("vfx.texture_step_hz")
	var beat := 0.5 + 0.5 * sin(ph * 2.0)
	var w := 0.085
	var glow := 0.76 + 0.24 * beat
	match p:
		"fire":
			match kind:
				"inferno":
					var r := lerpf(0.16, 0.25, beat)
					_arc(out, O, X * r, UP * r, 0.0, TAU, w, bright, 0.95)
					_cell(out, O, 0.24 + 0.09 * beat, lit, 1.35)
				"steam_lane":
					for i in 6:
						var d := float(i) / 5.0
						_arc(out, Z * d * 1.12, X * 0.41, UP * 0.34, d + ph, 2.2, w,
							pal.color("water", "core") if d <= beat else bright, glow)
				"magma_roll":
					for i in 3:
						var dir := Vector3(cos(TAU * i / 3.0), sin(TAU * i / 3.0), 0)
						var knee := dir * 0.26 + X * 0.08
						_line(out, O, knee, w, col, 1.12)
						_line(out, knee, dir * 0.55 + Z * 0.15, w, bright, glow)
				"sear":
					_arc(out, -UP * 0.25, X * 0.68, UP * 0.52, 0.1, PI - 0.2, w, col, 1.14)
				"thaw_runoff":
					_line(out, Z * 0.18, -Z * (0.12 + 0.16 * beat), 0.18, col, 1.22)
					_cell(out, -Z * (0.12 + 0.16 * beat), w, bright, glow)
				_:
					if kind == "torch":
						_cell(out, O, 0.32, pal.color("earth", "body"))
					for i in 3:
						var a := X * (i - 1) * 0.27 - UP * 0.21
						var b := a + Vector3(0.14 * sin(ph + i), 0.42 + 0.11 * cos(ph * 3.0 + i), -0.11)
						_line(out, a, b, w * 1.25, col, 1.14)
						_cell(out, b + UP * w, w, bright, glow)
		"water":
			if kind == "move_pool" or kind == "torrent":
				for i in 9:
					var x := (i - 4) * 0.11
					var top := Vector3(x, 0.26 + 0.14 * sin(6.0 * x + ph * 3.0), 0.0)
					_line(out, Vector3(x, -0.22, 0.05), top, 0.105, col, 0.65)
					_cell(out, top + UP * 0.08, 0.105, lit, glow)
			else:
				var count := 1 if kind == "steam_cloud" else 4
				for i in count:
					var a := float(i) * TAU / float(count) + (ph * 2.5 if kind == "wet_line" else 0.0)
					var q := Vector3(cos(a), sin(a), 0.0) * 0.36
					if kind == "steam_cloud":
						q = X * 0.14 * sin(ph * 2.0)
					elif kind == "mud_cast":
						q = Vector3(0.22 * (i - 1.5), -0.38 - 0.29 * fposmod(ph + i * 0.22, 1.0), 0.0)
					else:
						_line(out, q * 0.55, q, w, bright, 0.88)
					var d := 0.33 if count == 1 else 0.18
					_cell(out, q, d, col, 1.05)
					_cell(out, q + UP * d * 0.61, d * 0.58, bright, glow)
					_cell(out, q - Z * d * 0.55 + X * d * 0.22, d * 0.28, lit, 1.0)
		"earth":
			if kind == "hailstone" or kind == "quarry":
				_cell(out, O, 0.4, col)
				_line(out, Vector3(-0.21, 0.22, 0), Vector3(0.21, 0.22, 0), w, lit, glow)
			else:
				for i in 3:
					var q := Vector3((i - 1) * 0.32, -0.23, 0.0)
					match kind:
						"cleaver": q.y = -0.08
						"landslide": q.y += 0.19 * (1 - i)
						"grit": q.y -= 0.22
						"mud_pool": q.y += 0.12 * sin(ph * 2.0 + i)
						_: q.y -= 0.22 * beat
					_cell(out, q, 0.28, col)
					_line(out, q + Vector3(-0.1, 0.14, 0.0), q + Vector3(0.1, 0.14, 0.0), w, bright, 0.5)
		"air":
			if kind == "through":
				_cell(out, O, 0.35, pal.color("earth", "matter"))
				_line(out, UP * 0.16 - Z * 0.19, -UP * 0.19 - Z * 0.19, w, col, 0.6)
			else:
				for i in 3:
					var r := 0.32 + 0.21 * beat + float(i) * 0.06
					var a := TAU * float(i) / 3.0 + ph * (1.0 if kind == "blizzard" else 0.24)
					if kind == "scythe" or kind == "spindrift_ring":
						_arc(out, UP * 0.13 * (i - 1), X * r * 1.65, UP * r * 0.35, 0.1, 2.88, w, col, 0.79)
					elif kind == "cyclone":
						_arc(out, UP * 0.28 * (i - 1), X * r, Z * r + UP * 0.12, a, 4.4, w, col, glow)
					elif kind == "shrapnel":
						_line(out, O, Vector3(cos(a), sin(a), 0.0) * r, w, col, glow)
					else:
						_arc(out, O, X * r, UP * r, a, 1.43, w, col, glow)
		"ice":
			if kind == "frostbite":
				_arc(out, -UP * 0.26, X * 0.67, UP * 0.55, 0.04, PI - 0.08, w, col, 1.0)
			else:
				for i in 3:
					var q := X * 0.28 * (i - 1)
					var dir := UP * (0.28 + beat * 0.18)
					match kind:
						"permafrost": dir *= -1.0
						"freeze_lane": q.y = 0.27 - i * 0.18
						"snow_gust":
							dir = X * 0.36
							q.y = 0.28 * (i - 1)
						"glacier": q.z = -0.1 * (i % 2); dir *= 1.4
						"arm_lock":
							q.x *= -1.0
							q.y = -i * 0.19
					_cell(out, q, 0.18, col, 0.67)
					_line(out, q, q + dir, w, bright, glow)
					_cell(out, q + dir, w, lit, 1.15)
		"telekinesis":
			if kind == "vise":
				_cell(out, O, 0.23, pal.color(p, "edge"))
			if kind == "hook":
				_line(out, X * 0.49, X * 0.34 + UP * 0.35 - Z * 0.2, w, lit, glow)
			if kind == "undertow":
				for sign_x: int in [-1, 1]:
					_line(out, Vector3(sign_x * 0.5, -0.26, 0.4), -UP * 0.15, w, pal.color("water", "accent"), glow)
			var at := X * 0.5 if kind == "whiplash" else O
			_grip(out, at, 0.42 - 0.13 * beat, beat, pal)
			if kind == "ricochet":
				for i in 3:
					_cell(out, Vector3(cos(ph + i * 2), sin(ph + i * 2), 0.0) * 0.56, 0.13, pal.color("earth", "matter"))
		"blades":
			if kind == "jetcut" or kind == "glass_cut":
				_line(out, -X * 0.42, X * 0.42, w, col, glow)
				_line(out, O, -Z * 0.54, w, lit, 1.0)
			elif kind == "talons":
				for i in 3:
					var q := X * (0.14 + 0.13 * beat) * (i - 1)
					_line(out, q - UP * 0.25, q + UP * 0.25 - X * 0.15, w, col, glow)
			else:
				for i in 3:
					var a := i * TAU / 3.0 + ph * (2.0 if kind == "thresher" else 0.15)
					var q := Vector3(cos(a), sin(a), 0.0) * 0.43
					if kind == "flint":
						q = Vector3((i - 1) * 0.32, -0.38, 0.0)
					_arc(out, q, X * 0.19, UP * 0.2, a, 2.5, w, col, glow)
					_line(out, q, q + X * 0.13 - Z * 0.3, w, lit, 1.08)
	for c: Array in out:
		c[0] = (c[0] as Vector3) * size_m + Z * front
		c[1] = float(c[1]) * size_m
	cubes.append_array(out)


## The same vertical offset in metres is used by SpellMix.obscures.
static func steam_lift(age: float, cfg: Dictionary) -> float:
	return maxf(0.0, age - float(cfg.steam_rise_delay_s)) * float(cfg.steam_bottom_mps)


# Field space uses +Z down the attack lane, +Y against gravity. The live simulation supplies
# the origin and reach each tick. A lane can slope, a ground patch always lies flat.
static func draw(node: VoxelShape, field: Dictionary, age: float, kind: String, first: String, second: String) -> void:
	var pal := VfxPalette.get_default()
	var cfg: Dictionary = Tuning.value("combo.duel")
	var at: Vector3 = field.at
	var to: Vector3 = field.to
	var dir := Vector3(to.x - at.x, 0.0, to.z - at.z)
	dir = dir.normalized() if dir.length_squared() > 0.00001 else Z
	var basis := Basis(UP.cross(dir), UP, dir)
	var life := maxf(0.01, float(field.life))
	if kind == "steam_lane" and field.shape == "corridor" and field.has("until"):
		life = maxf(0.01, float(field["until"]) - float(field.born))
	var u := clampf(age / life, 0.0, 1.0)
	var fade := clampf((life - age) / minf(float(cfg.zone_fade_s), 0.42 * life), 0.0, 1.0)
	var r := maxf(0.08, float(field.radius))
	var shape := String(field.shape)
	var out := []
	var growth := 1.0 - pow(1.0 - u, 3)
	var rad := lerpf(0.15, 1.0, growth) * r
	var v := clampf(r * 0.067, 0.032, 0.11)
	var base := pal.color(first, "body")
	var edge := pal.color(second, "body")
	var hi := pal.color(second, "core")
	var stone := pal.color("earth", "matter")
	var gold := pal.color("blades", "core")
	var frost := pal.color("ice", "accent")
	var sky := pal.color("air", "body")
	var wave := pal.color("water", "accent")
	var heat := pal.color("fire", "body")
	var ph := age * TAU
	# The caller owns the node's lifecycle, and the pure lab may use a detached node.
	var xf := Transform3D(basis, at)
	if node.is_inside_tree():
		node.global_transform = xf
	else:
		node.transform = xf
	match shape:
		"front", "cone":
			_front(out, kind, r, ph, edge, pal, v)
		"corridor":
			var end := basis.inverse() * (to - at)
			var lift := steam_lift(age, cfg) if kind == "steam_lane" else 0.0
			var n := clampi(ceili(end.length() / maxf(0.12, r * 0.56)), 4, 52)
			for i in n + 1:
				var t := float(i) / float(n)
				var q := end * t
				var side := 1.0 if i % 2 == 0 else -1.0
				if kind == "steam_lane":
					_puff(out, q + UP * lift + Vector3(0.22 * side, 0.15 + 0.12 * sin(i + ph), 0) * r, r * 0.37, false)
				elif kind == "freeze_lane":
					_cell(out, q + UP * 0.035, r * 0.64, wave, 0.33)
					var spread := X * side * r * (0.75 + 0.16 * sin(i * 2.0))
					_line(out, q, q + spread + UP * 0.07, r * 0.18, frost, 0.76)
				else:
					_cell(out, q, r * 0.93, base if i % 5 == 0 else edge, 0.36)
					_cell(out, q + X * side * r * 0.48 + UP * 0.035, r * 0.31, wave, 0.9)
		"cloud":
			# First clear the feet. Then the shaded billows climb out of the sight line.
			var lift := steam_lift(age, cfg)
			for i in 17:
				var a := float(i) * 2.4 + ph * 0.05
				var h := float(i % 5) / 4.0
				var width := r * (0.22 + 0.52 * fposmod(i * 0.618, 1.0)) * (0.48 + 0.52 * growth)
				var q := Vector3(cos(a) * width, lift + (0.25 + h * 0.98) * r, sin(a) * width)
				_puff(out, q, r * (0.17 + 0.17 * h), h < 0.22)
		"pool", "roll":
			_pool(out, kind, r, age, ph, pal)
		"ring":
			for i in 28:
				var a := TAU * float(i) / 28.0
				var d := Vector3(cos(a), 0, sin(a))
				var crest := 0.2 * r * sin(u * PI) * (0.7 + 0.3 * sin(i * 1.75))
				var q := d * rad + UP * crest
				if kind == "flint":
					_line(out, q * 0.88, q, v, stone)
					_cell(out, q + UP * v, v * 0.6, gold, 1.2)
				else:
					_cell(out, q, v * 1.2, wave, 0.8)
					_cell(out, q * 0.93 + UP * v, v * 0.66, hi, 1.0)
			if kind == "spindrift_ring":
				_arc(out, UP * 0.03, X * rad, Z * rad, 0.0, TAU, v, wave, 0.76)
		"burst":
			match kind:
				"blastfire":
					_arc(out, UP * 0.12, X * rad, Z * rad, 0.0, TAU, v, sky, 1.08)
					for i in 13:
						var a := i * TAU / 13.0
						var p := Vector3(cos(a), 0.0, sin(a)) * r * 0.26
						var h := 0.24 + 0.3 * growth
						_line(out, p * 0.35, p + UP * r * h, v * 1.35, heat, 0.85)
						_cell(out, p * 1.22 + UP * r * h, v * 1.9, base, 0.8)
				"inferno":
					for i in 11:
						var a := float(i) * TAU / 11.0
						var q := Vector3(cos(a), 0, sin(a)) * r * (0.2 + 0.36 * growth)
						var tip := q + UP * r * (0.55 + 0.21 * sin(i + ph)) + X * 0.05 * sin(ph * 3.0 + i)
						_line(out, q * 0.4, tip, v * 1.6, heat, 0.98)
						_cell(out, q * 0.4 + UP * 0.13, v * 1.8, hi, 1.2)
				"thaw_splash":
					for i in 23:
						var d := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
						var q := d * rad * (0.6 + 0.33 * cos(float(i))) + UP * sin(PI * u) * 0.49
						_cell(out, q, v, wave, 0.94)
						_cell(out, q * 0.8, v * 0.69, frost, 0.7)
				"shrapnel":
					for i in 32:
						var d := Vector3(cos(i * 2.4), (i % 7) * 0.34 - 1.0, sin(i * 2.4)).normalized()
						_line(out, d * rad * 0.76, d * rad, v * 0.6, stone)
						_cell(out, d * rad, v * 0.66, sky, 0.85)
				"hailstone":
					_arc(out, O, X * 0.34, UP * 0.28, 0.0, TAU, v, frost, 0.8)
					for i in 13:
						_cell(out, Vector3(cos(i) * rad, sin(i * 5.0) * rad - u * u, sin(i) * rad), v * 1.6, stone)
		"fan":
			for i in 11:
				var q := Z * rad + Vector3(sin(i * 3.3), cos(i * 2.4), 0) * rad * (0.46 if kind == "cinder" else 0.12)
				if kind == "cinder":
					_arc(out, q, X * 0.19, UP * 0.16, float(i), 2.8, 0.06, gold, 0.96)
					_line(out, q, q - Z * 0.33, 0.07, heat, 0.9)
				else:
					_line(out, q, q - Z * 0.26, 0.08, stone)
			if kind == "through":
				_arc(out, O, X * 0.26, UP * 0.26, 0.0, TAU, 0.045, sky, 0.9)
		"wave":
			for i in 17:
				var lateral := (float(i) / 8.0 - 1.0) * r * 0.72
				var lead := Vector3(lateral, 0.06 + absf(sin(i * 2 + ph)) * 0.34, rad - absf(lateral) * 0.32)
				_cell(out, lead, 0.29, stone)
				_cell(out, lead - Z * 0.22 - UP * 0.07, 0.22, base)
		"vortex":
			for i in 50:
				var a := float(i) * 2.4 + ph * 1.74
				var q := Vector3(cos(a), float(i % 11) * 0.12, sin(a)) * r
				_line(out, q * 0.88, q, v * 0.72, frost, 0.8)
				_cell(out, q - UP * v, v, hi, 0.64)
		"star":
			for i in 7:
				var a := TAU * float(i) / 7.0
				var d := Vector3(cos(a), sin(a), -0.21)
				_line(out, O, d * r, v, frost, 0.86)
				var q := d * r * 0.65
				_line(out, q, q + Vector3(-d.y, d.x, 0.0) * 0.22, v, wave, 0.72)
		"lift":
			var count := 3 if kind == "ricochet" else 1
			for i in count:
				var p := X * 0.44 * (i - count / 2) + UP * sin(u * PI) * minf(r, 0.72)
				_grip(out, p, 0.24, growth, pal)
				_cell(out, p, 0.24, stone)
				if kind == "torch":
					for j in 4:
						_line(out, p, p + Vector3(0.12 * sin(ph + j), 0.26 + j * 0.06, -0.2), v, heat, 1.04)
		"drip":
			for i in 6:
				var q := X * cos(i * 2.4) * r * 0.56
				_line(out, q, q - UP * u * (0.46 + i * 0.13), v, wave, 0.69)
				_cell(out, q, v * 1.15, heat, 0.95 * (1.0 - 0.8 * u))
		"line", "plane":
			var dir2 := X if kind == "scythe" else (X + UP * 0.53).normalized()
			var span := maxf(0.36, r)
			if kind == "jetcut":
				dir2 = Z
				span = 0.66
			_line(out, -dir2 * span, dir2 * span, v, gold, 0.98)
			if kind == "cleaver":
				_cell(out, -UP * u * u, 0.19, stone)
			elif kind == "frostbite":
				for i in 9:
					_line(out, dir2 * (i - 4) * 0.095, dir2 * (i - 4) * 0.095 + UP * (0.1 + 0.07 * sin(i)), v, frost, 0.93)
			elif kind == "sear":
				_line(out, -dir2 * span + UP * v, dir2 * span * growth + UP * v, v * 1.4, heat, 1.09)
			else:
				_line(out, -dir2 * span - UP * v, dir2 * span - UP * v, v, base if kind != "scythe" else sky, 0.8)
		"orbit":
			for i in 3:
				var a := i * TAU / 3.0 + ph * 2.0
				var q := Vector3(cos(a), sin(a), sin(2.0 * a) * 0.34) * r
				_arc(out, q, X * 0.15, UP * 0.15, a, 2.5, v, gold, 1.0)
		"grip":
			_contact(out, kind, u, r, ph, pal)
	node.set_cubes(out)
	node.set_fade(fade)


# Billows have a blue-grey underside and reflect the orange contact briefly at their base.
static func _puff(out: Array, p: Vector3, w: float, warm: bool) -> void:
	var cloud := Color.html("#d8e4e8")
	var shade := Color.html("#8fa3b0")
	_cell(out, p, w * 1.28, shade)
	_cell(out, p + UP * w * 0.59, w, cloud)
	_cell(out, p + (X * 0.63 + UP * 0.15) * w, w * 0.9, cloud)
	_cell(out, p - (X * 0.48 + UP * 0.28) * w, w * 0.86, Color.html("#e9bb85") if warm else shade)


# Mark the whole active footprint promptly. Each concentric band uses the same deterministic
# angular offset each frame. Only the magma seams, foam and frost growth change with age.
static func _pool(out: Array, kind: String, r: float, age: float, ph: float, pal: VfxPalette) -> void:
	var lava := kind in ["magma_pool", "magma_roll"]
	var col := Color.html("#3a2a1a")
	var lip := Color.html("#866047")
	if lava:
		col = Color.html("#271a1c")
		lip = pal.color("fire", "body")
	elif kind == "permafrost":
		col = pal.color("ice", "matter")
		lip = pal.color("ice", "accent")
	elif kind in ["torrent", "move_pool"]:
		col = pal.color("water", "body")
		lip = pal.color("water", "accent")
	var width := r * 0.225
	for band in 5:
		var n := maxi(1, band * 7)
		for j in n:
			var a := TAU * float(j) / float(n) + float(band) * 0.35
			var d := Vector3(cos(a), 0, sin(a))
			var q := d * float(band) * width
			q.y = -width * 0.37 + 0.017
			var e := 0.0
			if lava and (j + band) % 4 == 0:
				e = 0.68 + 0.25 * sin(ph + a * 2.0)
			elif kind in ["torrent", "move_pool", "permafrost"]:
				e = 0.26
			var skin := lip if (lava and e > 0.0) or (not lava and band == 4 and j % 3 == 0) else col
			out.append(VoxelShape.cube(q, width * (1.04 if j % 2 == 0 else 1.1), skin, e, 1.0, 0.9))
			if band == 4:
				var lip_at := d * 0.94 * r + UP * 0.064
				match kind:
					"permafrost":
						if j % 4 == 0:
							_line(out, lip_at * 0.25, lip_at, 0.074, lip, 0.76)
							_line(out, lip_at, lip_at + UP * minf(0.26, age), 0.068, lip, 0.84)
					"torrent":
						var crest := 0.09 + 0.36 * maxf(0.0, sin(a * 2 + ph))
						_line(out, lip_at, lip_at + UP * crest, 0.15, col, 0.54)
						_cell(out, lip_at + UP * (crest + 0.065), 0.14, lip, 0.95)
					"mud_pool":
						_cell(out, lip_at, width * 0.44, lip)
					_:
						_cell(out, lip_at, width * 0.22, lip, 0.96 if lava else 0.61)
	if kind == "magma_roll":
		for i in 11:
			var a := ph + i * TAU / 11.0
			var p := Vector3(0, 0.29 + 0.21 * cos(a), 0.21 * sin(a))
			_cell(out, p, 0.18, col)
			_cell(out, p + X * 0.1, 0.092, lip, 1.04)
	elif kind == "move_pool":
		_grip(out, UP * 0.21, 0.27, 0.5, pal)


# Transverse front on a moving cone. Keep mint strokes open. The separate purple grip on
# Whiplash stays at one side rather than dyeing the whole gust violet.
static func _front(out: Array, kind: String, r: float, ph: float, col: Color, pal: VfxPalette, v: float) -> void:
	var sky := pal.color("air", "body")
	if kind == "cyclone":
		for i in 5:
			var h := float(i) / 4.0
			var reach := (0.24 + h * 0.76) * r
			_arc(out, UP * (h * 1.65 - 0.8) + Z * h * 0.28, X * reach, Z * reach + UP * 0.27,
				ph * 2.0 + i, 4.5, v, sky, 0.8)
		return
	for i in 3:
		var high := (i - 1) * 0.26
		if kind == "grit":
			high = -0.7 + i * 0.1
		_arc(out, UP * high - Z * 0.14 * i, X * r, Z * (0.24 * r) + UP * 0.13, 0.1, PI - 0.2, v, sky, 0.63)
	for i in 15:
		var side := (float(i) / 7.0 - 1.0)
		var q := Vector3(r * side, 0.32 * sin(i * 2.4 + ph), 0.11 * cos(i))
		match kind:
			"firestorm":
				var tongue := q + UP * (0.17 + absf(sin(i + ph)) * 0.46) - Z * 0.49
				_line(out, q, tongue, v * 1.21, col, 1.0)
				_cell(out, q, v * 1.33, pal.color("fire", "accent"), 0.92)
			"rain_fan":
				_line(out, q, q + UP * 0.28 - X * 0.18, v * 0.78, pal.color("water", "accent"), 0.92)
				_cell(out, q, v * 1.4, col, 0.92)
			"grit":
				q.y = -0.7 + 0.1 * sin(ph + i)
				_cell(out, q, v * 1.75, Color.html("#ac7542"))
				_cell(out, q - Z * 0.21, v * 1.4, Color.html("#c18951"))
			"snow_gust":
				_line(out, q, q + X * 0.26, v * 0.77, col, 0.84)
				_cell(out, q + X * 0.26, v * 1.32, pal.color("ice", "accent"), 0.84)
			"shear":
				_arc(out, q, X * 0.14, UP * 0.13, ph + float(i), PI, v * 0.7, col, 1.08)
	if kind == "whiplash":
		_grip(out, X * 0.68 * r + UP * 0.16, 0.25, 0.58, pal)


# Part-local cues have a tight footprint so the wearer and the direction of a hit stay legible.
static func _contact(out: Array, kind: String, u: float, r: float, ph: float, pal: VfxPalette) -> void:
	var frost := pal.color("ice", "accent")
	var col := pal.color("telekinesis", "body")
	var gold := pal.color("blades", "core")
	var grip := r * (0.82 - 0.28 * u)
	if kind not in ["glacier", "mud_cast"]:
		_grip(out, O, grip, u, pal)
	match kind:
		"burning_hem":
			for i in 4:
				var q := X * (i - 1.5) * 0.075
				_line(out, q, q + UP * (0.22 + 0.09 * sin(ph + i)), 0.055, pal.color("fire", "body"), 1.0)
		"undertow":
			for i in 2:
				_arc(out, UP * 0.12 * i, X * r, Z * r + UP * 0.11, ph + PI * i, 5.4, 0.064, pal.color("water", "accent"), 0.75)
		"mud_cast":
			for i in 16:
				var q := Vector3(cos(i * 2.4), -u * 0.53 - float(i % 4) * 0.21, sin(i * 2.4)) * r
				out.append(VoxelShape.cube(q * 0.57, 0.13, Color.html("#543321"), 0.0, 1.0, 0.9))
		"glacier":
			for row in 4:
				for i in 8:
					var a := i * TAU / 8.0 + row * 0.2
					var q := Vector3(cos(a), (row - 1.5) * 0.59, sin(a)) * r * 0.57
					_cell(out, q, 0.16, frost if i % 3 == 0 else pal.color("ice", "body"), 0.56)
		"rivet":
			_arc(out, O, X * 0.15, UP * 0.15, 0, TAU, 0.055, frost, 0.94)
			_cell(out, O, 0.17, frost, 0.61)
		"arm_lock":
			_line(out, O, (-Z + UP) * r * u, 0.09, frost, 0.88)
		"talons":
			for i in 3:
				var start := UP * 0.29 + X * (i - 1) * 0.14
				_line(out, start, start - UP * 0.58 - X * 0.14, 0.041, gold, 1.02)
		"hook":
			_line(out, O, -Z * (0.23 + 0.79 * u), 0.043, col, 1.0)
			_arc(out, O, X * 0.16, UP * 0.14, 0.3, 3.8, 0.037, gold, 0.96)
		"vise":
			_grip(out, O, grip * 0.63, u, pal)
			_cell(out, O, 0.12, pal.color("telekinesis", "edge"))
