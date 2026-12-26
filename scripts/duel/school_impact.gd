extends MeshInstance3D
## A short, world-space accent at the actual sweep contact. One mesh for
## both schools. The opening expands, the payload answers from inside it.
## Neither this renderer nor the school gallery calls any combat function.
const DoubleImpact := preload("res://scripts/duel/double_impact.gd")
const Wake := preload("res://scripts/duel/mixed_wake.gd")
const PALETTE := {
	"fire": ["ff531b", "ffd665"], "water": ["1777ea", "96ecff"], "earth": ["a76635", "ffc779"],
	"air": ["80d9ba", "f3fff3"], "ice": ["2dc9eb", "defaff"], "lightning": ["ffb413", "ffffac"],
	"telekinesis": ["9536eb", "ffc0ff"], "levitation": ["bc83f9", "fff0ff"], "metal": ["7293bb", "ebf5ff"],
	"psychic": ["f13e9d", "ffb5e8"], "shadow": ["37205d", "ad78ff"], "necromancy": ["36c789", "efffd3"],
	"life": ["74d538", "fff191"], "blood": ["ca143b", "ff6971"], "arcane": ["557dff", "bffbff"],
	"time": ["ed9c23", "fff5b4"], "blades": ["a1b5dd", "ffffff"], "gravity": ["6138c2", "bd9aff"],
	"space": ["0dadaa", "9ffff4"], "alchemy": ["65c137", "f6ff6a"], "size": ["ed8023", "ffeab0"],
	"illusion": ["7558ef", "ffd0ff"], "sound": ["10bab8", "d6ffef"], "nature": ["288f4d", "c4fb79"],
	"light": ["ffcf33", "fffbd3"], "animation": ["b36f40", "ffc98d"], "beasts": ["c35018", "ffce70"],
	"chaos": ["e12f9b", "ffef3c"]
}
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const O := Vector3.ZERO
var primary := ""
var secondary := ""
var age := 0.0
var life := 0.85
var drift := Vector3.ZERO
var follow: Node3D
var frame := -1
var pen := ImmediateMesh.new()
var material := StandardMaterial3D.new()
var tint := Color.WHITE
var glow := Color.WHITE
var alpha := 1.0
var size_k := 1.0
var turn := 0.0
var offset := O
var stroke_count := 0
var _lead: Wake
var _reply: Wake
var _still := false


static func play(parent: Node3D, point: Vector3, a: String, b := "", duration := 0.86, gain := 1.0):
	if DisplayServer.get_name() == "headless" or a not in PALETTE or not is_instance_valid(parent):
		return null
	var effect := new()
	effect.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	effect.primary = a
	effect.secondary = b if b in PALETTE else ""
	effect._still = Wake.reduced(parent)
	effect.life = duration
	parent.add_child(effect)
	effect.global_position = point
	var cam := effect.get_viewport().get_camera_3d()
	var yaw := cam.global_rotation.y if cam != null else 0.0
	effect.global_basis = Basis(U, yaw).scaled(Vector3.ONE * gain)
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	effect.material.vertex_color_use_as_albedo = true
	effect.material.vertex_color_is_srgb = true
	effect.material.cull_mode = BaseMaterial3D.CULL_DISABLED
	effect.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	effect.mesh = effect.pen
	effect.render(0.025)
	return effect


func _process(dt: float) -> void:
	age += dt
	if age >= life:
		queue_free()
		return
	if is_instance_valid(follow):
		global_position = follow.global_position
	else:
		global_position += drift * dt
	var tick := int(age * 30.0)
	if tick != frame:
		frame = tick
		render(age / life)


func render(t: float) -> void:
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	stroke_count = 0
	if primary == secondary and DoubleImpact.FLIGHTS.has(primary):
		tint = Color(PALETTE[primary][0])
		glow = Color(PALETTE[primary][1])
		alpha = 1.0 - smoothstep(0.61, 1.0, t)
		size_k = lerpf(0.62, 1.0, smoothstep(0.0, 0.17, t))
		offset = O
		turn = 0.0
		DoubleImpact.draw(self, primary, t, tint, glow)
		pen.surface_end()
		return
	var pair := not secondary.is_empty()
	var twice := primary == secondary
	var joined := pair and not twice and primary in Wake.EDGES and secondary in Wake.EDGES
	var delay := 0.16
	if joined:
		if _lead == null or _lead.school != primary:
			_lead = Wake.new(primary, false)
		if _reply == null or _reply.school != secondary:
			_reply = Wake.new(secondary, true)
		# Anticipate the school's second beat, even on a wall where
		# there is only one physical hit. Keep shortened accents legible.
		delay = clampf(_reply.delay / maxf(life, 0.01), 0.08, 0.32)
	for stage in (2 if pair else 1):
		var u := t
		if pair:
			u = (t if stage == 0 else t - delay) / (1.0 - delay)
		if u <= 0.0 or u >= 1.0:
			continue
		var id := primary if stage == 0 else secondary
		tint = Color(PALETTE[id][0])
		glow = Color(PALETTE[id][1])
		alpha = 1.0 - smoothstep(0.53, 1.0, u)
		size_k = 0.4 + 0.6 * (1.0 - pow(1.0 - u, 7.0))
		offset = O
		turn = 0.0
		if pair:
			size_k *= 1.06 if stage == 0 else (0.62 if twice else 0.8)
			turn = 0.0 if stage == 0 else (0.75 if twice else -0.32)
			offset = U * (0.02 if stage == 0 else 0.22) + X * (-0.11 if stage == 0 else 0.12)
			alpha *= 0.86 if stage == 0 else 1.0
		if joined:
			if _still:
				size_k = 1.0 if stage == 0 else 0.79
			_signature(id, 0.42 if _still else u)
			var edge := _lead if stage == 0 else _reply
			edge.draw(self, u, _still)
			continue
		_signature(id, u)
		# Bright tips with short parabolic tails. The second wave rotates
		# in the opposite direction and carries its own highlight colour.
		for i in 7:
			var a := i * 2.399 + u * (1.0 if stage == 0 else -1.0)
			var d := _rad(a)
			var head := d * (0.26 + (0.71 + i * 0.047) * u) + U * (0.12 + u * (2.2 + sin(i * 4.0)) - u * u * 2.5)
			_facet(head, Vector3(0.021, 0.036, 0.021), glow)
			_line(head, head - d * 0.12, 0.011, Color(tint, 0.74))
	pen.surface_end()


func _rad(a: float) -> Vector3:
	return Vector3(cos(a), 0.0, sin(a))


func _face(a: float) -> Vector3:
	return Vector3(cos(a), sin(a), 0.0)


func _point(p: Vector3) -> Vector3:
	return offset + (p.rotated(U, turn) if turn != 0.0 else p) * size_k


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	pen.surface_set_color(Color(color, color.a * alpha))
	pen.surface_add_vertex(_point(a))
	pen.surface_add_vertex(_point(b))
	pen.surface_add_vertex(_point(c))
	stroke_count += 1


func _line(a: Vector3, b: Vector3, w: float, c: Color) -> void:
	var v := b - a
	var normal := v.cross(Z)
	if normal.length_squared() < 0.015 * v.length_squared():
		normal = v.cross(U)
	var edge := normal.normalized() * w * 0.5
	_tri(a - edge, b - edge, a + edge, c)
	_tri(b - edge, b + edge, a + edge, c)


func _facet(p: Vector3, r: Vector3, c: Color) -> void:
	var top := p + U * r.y
	var bottom := p - U * r.y
	for k in 4:
		var a := p + r * _rad(k * PI * 0.5)
		var b := p + r * _rad((k + 1) * PI * 0.5)
		_tri(a, b, top, c.lightened(0.18) if k % 2 == 0 else c)
		_tri(a, b, bottom, c.darkened(0.33))


func _arc(center: Vector3, a: Vector3, b: Vector3, start: float, sweep: float, w: float, c: Color, count := 24) -> void:
	var last := center + a * cos(start) + b * sin(start)
	for i in count:
		var u := start + sweep * (i + 1) / count
		var next := center + a * cos(u) + b * sin(u)
		_line(last, next, w, c)
		last = next


func _blade(p: Vector3, v: Vector3, across: Vector3, c: Color) -> void:
	var mid := p + v * 0.36
	var tip := p + v
	_tri(p, mid - across, tip, c.darkened(0.18))
	_tri(p, mid + across, tip, c)
	_line(mid + across, tip, 0.018, glow)


func _signature(id: String, t: float) -> void:
	var pulse := sin(t * PI)
	var center := U * 0.27
	var radius := 0.32 + 0.46 * t
	match id:
		"fire":
			for i in 11:
				var d := _rad(i * TAU / 11.0 + t * 0.75)
				var p := d * radius
				var tip := U * (0.5 + 0.3 * cos(i * 7 + t * 8)) + d.cross(U) * 0.24
				_blade(p, tip, d.cross(U) * 0.12, tint)
				_blade(p, tip * 0.62, d.cross(U) * 0.055, glow)
		"water":
			_arc(O, X * radius, Z * radius, 0, TAU, 0.041, glow)
			for i in 12:
				var d := _rad(i * TAU / 12.0)
				var p := d * radius
				var h := (0.32 + 0.2 * sin(i * 11.0)) * pulse
				_blade(p, d * 0.18 + U * h, d.cross(U) * 0.14, tint)
				_facet(p + d * 0.24 + U * (0.12 + h), Vector3(0.046, 0.067, 0.046), glow)
		"earth":
			for i in 9:
				var d := _rad(i * TAU / 9.0)
				var h := maxf(0.03, (0.45 + 0.22 * sin(i * 13.0)) * pulse)
				var p := d * radius
				var w := d.cross(U) * 0.13
				var top := p + U * h + d * 0.11
				_tri(p - w, top - w, top + w, tint)
				_tri(p - w, top + w, p + w, tint.darkened(0.23))
				_tri(top - w, top + w, top - d * 0.19, glow)
				_line(p * 0.5, p, 0.033, glow)
		"air":
			for i in 3:
				var a := i * TAU / 3 + t * TAU
				for j in 14:
					var u := j / 14.0
					var p := _rad(a + u * 3.0) * (0.8 - 0.4 * u) + U * (0.75 * u)
					var q := _rad(a + (u + 1.0 / 14) * 3.0) * (0.8 - 0.4 * (u + 1.0 / 14)) + U * (0.75 * (u + 1.0 / 14))
					_line(p, q, sin(u * PI) * 0.087, tint.lerp(glow, u))
		"ice":
			for i in 9:
				var d := _rad(i * TAU / 9.0)
				var tip := d * (0.51 + t * 0.16) + U * (0.5 + 0.36 * cos(i * 4))
				_blade(d * 0.16, tip, d.cross(U) * 0.09, tint)
				_line(d * 0.16, tip * 0.87, 0.014, glow)
		"lightning":
			for i in 6:
				var a := i * 2.4 + t * 0.85
				var dir := (_rad(a) + U * sin(i * 4.2)).normalized()
				var last := center
				for j in 6:
					var noise := sin(j * 74.3 + i * 35.7 + floor(t * 16.0) * 13.0)
					var point := center + dir * ((j + 1) * 0.155) + _face(a + j) * noise * 0.155
					_line(last, point, 0.06, Color(tint, 0.48))
					_line(last, point, 0.023, glow)
					if j == 3:
						_line(point, point + _face(a * 4) * 0.21, 0.017, glow)
					last = point
		"telekinesis":
			for sign_: float in [-1.0, 1.0]:
				var palm := center + X * sign_ * (0.75 - 0.42 * pulse)
				for j in 4:
					var knuckle := palm + U * (j - 1.5) * 0.122
					var joint := knuckle + Z * 0.18 - X * sign_ * 0.09
					_line(knuckle, joint, 0.058, tint)
					_line(joint, joint - X * sign_ * 0.17 - Z * 0.08, 0.031, glow)
				_line(palm - U * 0.25, palm + U * 0.25, 0.067, tint)
		"levitation":
			for i in 3:
				var u := fposmod(t * 1.12 + i / 3.0, 1.0)
				var r := 0.56 - 0.32 * u
				_arc(U * u * 0.74, X * r, Z * r, t * TAU, TAU * 0.86, 0.034, tint.lerp(glow, u))
			for sign_: float in [-1.0, 1.0]:
				for i in 4:
					var root := X * sign_ * (0.23 + i * 0.11) + U * (0.12 + t * 0.42)
					_blade(root, Vector3(sign_ * 0.27, 0.52 - i * 0.088, 0.0), X * 0.074, glow)
		"metal":
			for i in 7:
				var d := _rad(i * TAU / 7.0 + t * 0.9)
				var p := d * (0.97 - 0.64 * pulse) + center
				var tangent := d.cross(U)
				_arc(p, d * 0.128, U * 0.128, -PI / 2, PI, 0.066, tint, 8)
				for s: float in [-1.0, 1.0]:
					var base := p + U * s * 0.128
					_line(base, base - d * 0.17, 0.064, glow)
				_line(p + d * 0.1, p + d * 0.29 + tangent * 0.08, 0.017, glow)
		"psychic":
			var blink := 0.09 + pulse * 0.25
			for s: float in [-1.0, 1.0]:
				_arc(center, X * 0.67, U * blink, 0, PI * s, 0.04, tint)
			_arc(center, X * blink * 0.72, U * blink * 0.72, t * TAU, TAU, 0.035, glow)
			_facet(center + X * sin(t * TAU) * 0.06, Vector3(0.058,0.15,0.04), tint)
		"shadow":
			for i in 6:
				var wing := 0.16 * sin(22 * t + i * 3)
				var p := center + _rad(t * 3.0 + i * 2.4) * radius + U * sin(i * 3.7) * 0.32
				for s: float in [-1.0, 1.0]:
					var tip := p + X * 0.24 * s + U * wing
					_tri(p, tip, p - U * 0.12 + X * s * 0.10, tint)
					_line(p, tip, 0.016, glow)
		"necromancy":
			for i in 6:
				var d := _rad(i * TAU / 6 + t * PI)
				var p := d * (0.84 - 0.46 * pulse) + center
				var v := (d.cross(U) + U * sin(i + t * TAU)) * 0.20
				_line(p - v, p + v, 0.064, glow)
				for s: float in [-1.0, 1.0]:
					_facet(p + v * s, Vector3(0.073,0.077,0.048), tint)
		"life":
			for s: float in [-1.0, 1.0]:
				for i in 17:
					var a := t * 5.0 + i * 0.4
					var p := U * i * 0.054 + _rad(a) * s * 0.34
					var q := U * (i + 1) * 0.054 + _rad(a + 0.4) * s * 0.34
					_line(p, q, 0.047, tint)
					if i % 4 == 0:
						_line(p, U * i * 0.054, 0.022, glow)
		"blood":
			for i in 9:
				var d := _rad(i * 2.4)
				var h := 1.0 - fposmod(i * 0.27 + t, 1.0)
				var p := d * radius + U * h * h
				_facet(p, Vector3(0.071,0.110,0.071), tint)
				_line(p + U * 0.05, p + U * 0.21, 0.024, glow)
		"arcane":
			for sign_: float in [-1.0, 1.0]:
				var top := center + U * sign_ * 0.59
				for i in 4:
					var a := t * PI * sign_ + PI * 0.5 * i
					var p := center + _rad(a) * 0.53
					_line(top, p, 0.028, glow)
					_line(p, center + _rad(a + PI * 0.5) * 0.53, 0.036, tint)
			_facet(center, Vector3(0.13, 0.20, 0.13), glow)
		"time":
			_arc(center, X * 0.52, U * 0.52, 0.0, TAU, 0.026, tint)
			for i in 12:
				var d := _face(i * PI / 6)
				_line(center + d * 0.41, center + d * 0.52, 0.045 if i % 3 == 0 else 0.024, glow)
			_line(center, center + _face(t * TAU * 1.6) * 0.38, 0.033, glow)
			_line(center, center + _face(t * PI + 2.0) * 0.24, 0.052, tint)
		"blades":
			for i in 3:
				var angle := t * 3.0 + i * TAU / 3
				_arc(center, X * 0.61, U * 0.48, angle, 1.75, 0.027, glow, 12)
				_blade(center + _face(angle) * 0.51, _face(angle + 2) * 0.66, _face(angle) * 0.105, tint)
		"gravity":
			_facet(center, Vector3.ONE * (0.15 + 0.11 * pulse), Color("171129"))
			for i in 4:
				var a := i * PI / 2 + t * 5.0
				for j in 12:
					var r := 0.88 - j * 0.056
					var p := center + _rad(a + j * 0.19) * r
					var q := center + _rad(a + (j + 1) * 0.19) * (r - 0.056)
					_line(p, q, 0.037, tint.lerp(glow, j / 12.0))
				_facet(center + _rad(a) * 0.88, Vector3(0.064,0.08,0.064), glow)
		"space":
			for sign_: float in [-1.0, 1.0]:
				var p := center + X * (0.36 + 0.18 * pulse) * sign_
				var d := Vector3(0.22, 0, sign_ * 0.16)
				_arc(p, d, U * 0.57, t * sign_ * 4, TAU * 0.89, 0.05, tint)
				_arc(p, d * 1.3, U * 0.66, -t * sign_ * 7, PI, 0.026, glow)
			_facet(center + X * (fposmod(t * 2.0, 1.0) - 0.5), Vector3.ONE * 0.087, glow)
		"alchemy":
			for i in 9:
				var d := _rad(i * 2.4 + t)
				var h := fposmod(i * 0.35 + t, 1.0)
				var p := d * (0.21 + 0.43 * h) + U * h
				var r := 0.045 + 0.072 * h
				if h < 0.54:
					_facet(p, Vector3.ONE * r, tint)
				else:
					_arc(p, X * r, U * r, 0.0, TAU, 0.029, glow, 12)
					_line(p + U * r * 0.5, p + X * r * 0.44 + U * r * 0.4, 0.021, glow)
		"size":
			for i in 3:
				var r := 0.08 + 0.47 * fposmod(i / 3.0 + t, 1.0)
				for j in 4:
					var d := _rad(j * PI * 0.5 + t) * r
					var q := _rad((j + 1) * PI * 0.5 + t) * r
					_line(center + d - U * r, center + d + U * r, 0.022, tint)
					for sign_: float in [-1.0, 1.0]:
						var p := center + U * r * sign_
						_line(p + d, p + q, 0.024, tint if sign_ < 0 else glow)
		"illusion":
			for i in 3:
				var p := center + X * (i - 1) * (0.2 + 0.49 * pulse)
				var c := Color(tint, 0.76)
				_facet(p + U * 0.19, Vector3(0.071,0.084,0.064), glow)
				_blade(p + U * 0.24, U * 0.24 + X * 0.06, X * 0.135, tint)
				_tri(p - U * 0.27 - X * 0.19, p + U * 0.16, p - U * 0.27 + X * 0.19, c)
				_line(p - X * 0.11, p + X * 0.2 + U * sin(t * 8 + i) * 0.16, 0.033, glow)
		"sound":
			for i in 4:
				var r := 0.13 + fposmod(i * 0.25 + t, 1.0) * 0.72
				for sign_: float in [-1.0, 1.0]:
					_arc(center, X * r * sign_, U * r, -0.91, 1.82, 0.036, tint.lerp(glow, r), 10)
			_facet(center, Vector3(0.086,0.25 * pulse,0.086), glow)
		"nature":
			for i in 5:
				var base := _rad(i * 2.4) * 0.44
				var root := base
				for j in 6:
					var u := (j + 1) / 6.0
					var p := base + U * u * 0.79 + _rad(u * 4.0 + i + t) * u * 0.19
					_line(root, p, 0.055 - 0.031 * u, tint)
					if j % 2 == 1:
						var d := _rad(i * 3.6 + j)
						_blade(p, d * 0.24 + U * 0.16, d.cross(U) * 0.091, tint.lerp(glow, u * 0.72))
					root = p
		"light":
			for i in 12:
				var d := _face(i * PI / 6 + t * 0.23)
				_blade(center, d * (0.75 if i % 3 == 0 else 0.41), d.cross(Z) * 0.058, glow if i % 2 == 0 else tint)
			_arc(center, X * radius, U * radius, 0, TAU, 0.025, Color(tint, 0.8))
		"animation":
			for i in 3:
				var x := (i - 1) * 0.37
				var head := X * x + U * (0.89 + 0.13 * cos(i + 7 * t))
				var item := head - U * 0.6 + X * 0.15 * sin(i + t * 8)
				_line(head, item, 0.017, glow)
				_line(head - X * 0.15, head + X * 0.15, 0.064, tint)
				_facet(item, Vector3(0.108,0.154,0.108), tint)
				_line(item, item + X * 0.15 + U * 0.13, 0.034, glow)
		"beasts":
			for i in 3:
				var x := X * (i - 1) * 0.27
				var p := center + x + X * 0.26 + U * 0.41
				_blade(p, -X * 0.56 - U * 0.94, X * 0.078, tint)
				_facet(p.lerp(p - X * 0.56 - U * 0.94, t), Vector3(0.064,0.14,0.07), glow)
		"chaos":
			for i in 9:
				var a := TAU * i / 9.0 + t * 4.0
				var p := center + _face(a) * (0.43 + 0.18 * cos(7 * a + 3 * t))
				var c := Color.from_hsv(fposmod(i * 0.42 + t * 0.4, 1.0), 0.74, 1.0)
				_blade(p, _face(a + PI / 2.0) * 0.29, _face(a) * 0.12, c)
				_line(p * 0.52, p, 0.018, c)
