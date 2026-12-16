class_name GazeFx
extends Node3D
## How a stare looks (Gaze; drawing only, on every screen alike): the danger laid out as a wedge of sick light on the sand, as wide as the
## stare is where it will fall, growing brighter till it does, and a thin line of it in the air from the eyes, with the eyes flaring. At the
## moment it falls the wedge flashes; a held stare stays lit and follows the man it is on; then it goes out. Nothing here moves or harms
## anything: the same unshaded, see-through, vertex-coloured material as the swing's sweep (SwingTrail), so there is no new shader.

const FADE := 0.35
const COLORS := {"basilisk": Color(0.62, 0.95, 0.2), "medusa": Color(0.92, 0.88, 0.34), "gust": Color(0.9, 0.82, 0.62)}

var beams := {}   # entity id -> {mi, mesh, o, d, kind, phase (wind|fire|hold|out), age, dur, len, w0, k}
static var _mat: StandardMaterial3D

func _init() -> void:
	name = "GazeFx"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.vertex_color_use_as_albedo = true
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.disable_receive_shadows = true

## What the host tells: `k` wind (the line is laid, `t` seconds to fall), fire (it fell; `t` seconds more if it is held), aim (a held stare
## turned), off (gone). `kind`, `len`, `w0`, `wk`: which stare and how far and wide it reaches.
func event(id: int, k: String, o: Vector3, d: Vector3, t: float, kind: String, len: float, w0: float, wk: float) -> void:
	var b: Dictionary = beams.get(id, {})
	if k == "off":
		if not b.is_empty():
			b.phase = "out"
			b.age = 0.0
		return
	if b.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = ImmediateMesh.new()
		mi.top_level = true
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		b = {"mi": mi, "age": 0.0}
		beams[id] = b
		# A stare lights what it is on: a lamp at the eyes in its own sickly colour, brighter as the stare grows and flaring when it falls, and glints of it at the
		# eyes now and then (a gust has no eyes: none).
		var fx_l = Fx.current
		if kind != "gust" and fx_l != null and not fx_l.headless:
			var l := OmniLight3D.new()
			l.light_color = COLORS.get(kind, COLORS.basilisk)
			l.light_energy = 0.0
			l.omni_range = 5.5
			l.shadow_enabled = false
			l.top_level = true
			add_child(l)
			b["light"] = l
			b["glint"] = 0.0
	b.o = o
	b.d = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	b.kind = kind
	b.len = clampf(len, 1.0, 20.0)
	b.w0 = clampf(w0, 0.1, 3.0)
	b.k = clampf(wk, 0.0, 0.5)
	match k:
		"wind":
			b.phase = "wind"
			b.age = 0.0
			b.dur = maxf(0.2, t)
		"fire":
			b.phase = "fire" if t <= 0.0 else "hold"
			b.age = 0.0
			b.dur = maxf(0.0, t)
			if kind == "gust":
				_dust(b)
			else:
				var fx_ = Fx.current
				if fx_ != null and not fx_.headless:
					fx_.flash(o, COLORS.get(kind, COLORS.basilisk), 5.0, 6.0)   # (it falls: a flash of its light)
		"aim":
			pass

## A gust falls: the sand lifts along the cone, thickest near the beast (a few puffs, no more).
func _dust(b: Dictionary) -> void:
	var fx_ = Fx.current
	if fx_ == null or fx_.headless:
		return
	var o: Vector3 = b.o
	var d: Vector3 = b.d
	var flat := Vector3(d.x, 0.0, d.z)
	if flat.length() < 0.05:
		return
	flat = flat.normalized()
	var side := Vector3(-flat.z, 0.0, flat.x)
	for i in 5:
		var s := 0.12 + 0.17 * float(i)
		var w: float = (float(b.w0) + float(b.len) * s * float(b.k)) * 0.6
		var p := Vector3(o.x, 0.12, o.z) + flat * (float(b.len) * s) + side * (((i * 7) % 5) - 2.0) * 0.25 * w
		fx_.burst("dust", p, 8, flat + Vector3(0, 0.15, 0), 1.8 + 0.4 * float(i), Color(0.8, 0.7, 0.52, 0.5))

func _process(dt: float) -> void:
	for id in beams.keys():
		var b: Dictionary = beams[id]
		b.age = float(b.age) + dt
		var age: float = b.age
		var a := 0.0   # how lit it is
		match String(b.phase):
			"wind":
				a = (0.18 + 0.7 * clampf(age / float(b.dur), 0.0, 1.0)) * (0.85 + 0.15 * sin(age * 22.0))   # (a flicker that quickens: it is about to fall)
				if age > float(b.dur) + 2.0:
					b.phase = "out"   # (the word that it fell never came)
					b.age = 0.0
			"fire":
				a = 1.0 - clampf(age / 0.4, 0.0, 1.0)
				if age >= 0.4:
					b.phase = "out"
					b.age = 0.0
			"hold":
				a = 0.9 + 0.1 * sin(age * 13.0)
				if age > float(b.dur) + 1.5:
					b.phase = "out"
					b.age = 0.0
			"out":
				a = clampf(1.0 - age / FADE, 0.0, 1.0) * 0.6
				if age >= FADE:
					(b.mi as Node).queue_free()
					if b.has("light") and is_instance_valid(b.light):
						(b.light as Node).queue_free()
					beams.erase(id)
					continue
		_lamp(b, a, dt, String(b.phase))
		_draw(b, a, String(b.phase))

## The lamp at a stare's eyes, as lit as the stare is, and the glints that come off them while it grows and while it is held.
func _lamp(b: Dictionary, a: float, dt: float, phase: String) -> void:
	if not b.has("light") or not is_instance_valid(b.light):
		return
	var l: OmniLight3D = b.light
	l.global_position = b.o
	l.light_energy = a * (2.0 if phase == "wind" else 3.2)
	if phase == "wind" or phase == "hold":
		b.glint = float(b.glint) - dt
		if float(b.glint) <= 0.0:
			b.glint = 0.11
			var fx_ = Fx.current
			if fx_ != null and not fx_.headless:
				fx_.burst("goldmote", b.o, 2, b.d, 0.5, COLORS.get(b.kind, COLORS.basilisk))

func _draw(b: Dictionary, a: float, phase: String) -> void:
	var im: ImmediateMesh = (b.mi as MeshInstance3D).mesh
	im.clear_surfaces()
	if a <= 0.01:
		return
	var o: Vector3 = b.o
	var d: Vector3 = b.d
	var col: Color = COLORS.get(b.kind, COLORS.basilisk)
	var len: float = b.len
	var flat := Vector3(d.x, 0.0, d.z)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# The wedge on the sand: where the stare will fall, as wide as it is wide there.
	if flat.length() > 0.05:
		var f := flat.normalized()
		var side := Vector3(-f.z, 0.0, f.x)
		var steps := 8
		var gy := 0.035
		var burst := 1.0 + (0.9 if phase == "fire" else 0.0)
		for i in steps:
			var s0 := float(i) / float(steps)
			var s1 := float(i + 1) / float(steps)
			var p0 := Vector3(o.x, gy, o.z) + f * (len * s0)
			var p1 := Vector3(o.x, gy, o.z) + f * (len * s1)
			var w0: float = float(b.w0) + len * s0 * float(b.k)   # (what Gaze.in_line takes in: the drawing is what is hit)
			var w1: float = float(b.w0) + len * s1 * float(b.k)
			var a0 := a * (0.34 - 0.22 * s0) * burst
			var a1 := a * (0.34 - 0.22 * s1) * burst
			var c0 := Color(col.r, col.g, col.b, a0)
			var c1 := Color(col.r, col.g, col.b, a1)
			var e0 := Color(col.r, col.g, col.b, a0 * 0.15)   # (the edges thin out: not a hard painted bar)
			var e1 := Color(col.r, col.g, col.b, a1 * 0.15)
			_quad(im, p0 - side * w0, e0, p0, c0, p1, c1, p1 - side * w1, e1)
			_quad(im, p0, c0, p0 + side * w0, e0, p1 + side * w1, e1, p1, c1)
	# The line in the air from the eyes, crossed so that it shows from every side (not for a gust: wings, not eyes).
	if String(b.kind) == "gust":
		im.surface_end()
		return
	var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	var r1 := d.cross(up).normalized()
	var r2 := d.cross(r1).normalized()
	var hw := 0.035 * (1.0 + (1.6 if phase == "fire" else 0.0))
	var tip := o + d * len
	for r in [r1, r2]:
		var ca := Color(col.r, col.g, col.b, minf(1.0, a * 0.95))
		var cb := Color(col.r, col.g, col.b, a * 0.12)
		_quad(im, o - r * hw, ca, o + r * hw, ca, tip + r * hw * 0.5, cb, tip - r * hw * 0.5, cb)
	im.surface_end()

func _quad(im: ImmediateMesh, p0: Vector3, c0: Color, p1: Vector3, c1: Color, p2: Vector3, c2: Color, p3: Vector3, c3: Color) -> void:
	for t in [[p0, c0], [p1, c1], [p2, c2], [p0, c0], [p2, c2], [p3, c3]]:
		im.surface_set_color(t[1])
		im.surface_add_vertex(t[0])
