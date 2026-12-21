class_name AcademyWard
extends StaticBody3D
## The academy ward: the arena's bound (docs/tech/destruction.md section 9). Never "Ward" alone: that is the player's
## shield spell. A closed box around the playable volume, behind the outer walls and the structure behind them:
##   - solid: thin boxes (ward.thick_m) on the world layer AND SpellLayers.LAYER_WARD, mask 0, so everything that meets
##     the world meets it (a wizard's parts and his ground ray, missiles, rubble, falling blocks, the dead, the camera's
##     ray) with no mask changed anywhere; friction ward.friction, bounce ward.bounce. It is not a Breakable: nothing
##     breaks it, and StructureHits' blasts are cut by it;
##   - seen, never invisible: the ward line (carved posts every ward.post_step_m with a faint inlaid glow, drawing only),
##     the proximity shimmer (its veil fades in under any wizard within ward.show_m: ward.near_alpha at 0.5 m; the look
##     is ward.style: 0 woven light, 1 leaded veil, 2 aurora script), and ripples where something strikes it (a skin
##     Area3D 0.3 m in front of each plane reports bodies arriving faster than ward.touch_min_mps; StructureHits reports
##     blasts; `touched` is the one entry); a plane is drawn only while something is near it;
##   - its sound: the "ward" grain set (harmonic, low, never a crack) by the hit's power.
## Planes: x0, x1 (west, east), z0, z1 (north, south), the lid at `lid`. Deterministic: its look is no part of play.

const RIPPLES := 8
const MAX_WIZARDS := 8             # Matches the wizards uniform in academy_ward.gdshader

var x0 := -9.0
var x1 := 9.0
var z0 := -9.0
var z1 := 9.0
var lid := 12.0
var floor_y := -0.2
var drawn := false
var touches := 0                   # every touch reported (tests)
var wizards: Array = []            # live roster shared with the arena, including replacement bodies
var _mats: Array = []              # ShaderMaterial per plane
var _shows: Array = []             # [MeshInstance3D, normal, a point of the plane] per plane: hidden while nothing is near
var style := 0                     # the look (ward.style)
var _rip: Array = []               # [pos, age, power] per slot
var _rip_next := 0
var _skin_last := {}               # body instance id -> ms of its last ripple


static func build(holder: Node3D, box: Dictionary, drawn_: bool) -> AcademyWard:
	var w := AcademyWard.new()
	w.name = "AcademyWard"
	w.x0 = float(box.x0)
	w.x1 = float(box.x1)
	w.z0 = float(box.z0)
	w.z1 = float(box.z1)
	w.lid = float(box.get("lid", Tuning.f("ward.lid_m")))
	w.floor_y = float(box.get("floor_y", -0.2))
	w.drawn = drawn_
	w.style = Tuning.i("ward.style")
	w.collision_layer = VoxelPart.LAYER_WORLD | SpellLayers.LAYER_WARD
	w.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = Tuning.f("ward.friction")
	pm.bounce = Tuning.f("ward.bounce")
	w.physics_material_override = pm
	holder.add_child(w)
	w._planes()
	w._skins()
	if drawn_:
		w._posts()
	for i in RIPPLES:
		w._rip.append([Vector3.ZERO, -1.0, 0.0])
	return w


## Its planes: [name, centre, size, normal (into the arena), u axis, v axis].
func planes() -> Array:
	var t := Tuning.f("ward.thick_m")
	var h := lid - floor_y
	var cy := floor_y + h * 0.5
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var sx := x1 - x0
	var sz := z1 - z0
	return [
		["west", Vector3(x0 - t * 0.5, cy, cz), Vector3(t, h, sz + 2.0 * t), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		["east", Vector3(x1 + t * 0.5, cy, cz), Vector3(t, h, sz + 2.0 * t), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		["north", Vector3(cx, cy, z0 - t * 0.5), Vector3(sx + 2.0 * t, h, t), Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		["south", Vector3(cx, cy, z1 + t * 0.5), Vector3(sx + 2.0 * t, h, t), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		["lid", Vector3(cx, lid + t * 0.5, cz), Vector3(sx + 2.0 * t, t, sz + 2.0 * t), Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	]


func _planes() -> void:
	var sh: Shader = load("res://shaders/academy_ward.gdshader") if drawn else null
	for p: Array in planes():
		var cs := CollisionShape3D.new()
		cs.name = "Plane_" + String(p[0])
		var bs := BoxShape3D.new()
		bs.size = p[2]
		cs.shape = bs
		cs.position = p[1]
		add_child(cs)
		if not drawn:
			continue
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("plane_n", p[3])
		m.set_shader_parameter("axis_u", p[4])
		m.set_shader_parameter("axis_v", p[5])
		m.set_shader_parameter("show_m", Tuning.f("ward.show_m"))
		m.set_shader_parameter("near_alpha", Tuning.f("ward.near_alpha"))
		m.set_shader_parameter("ripple_mps", Tuning.f("ward.ripple_mps"))
		m.set_shader_parameter("ripple_s", Tuning.f("ward.ripple_s"))
		m.set_shader_parameter("ripple_alpha", Tuning.f("ward.ripple_alpha"))
		m.set_shader_parameter("ward_color", ward_color())
		m.set_shader_parameter("deep_color", _rgb("ward.deep_rgb"))
		m.set_shader_parameter("flare_color", _rgb("ward.flare_rgb"))
		m.set_shader_parameter("style", style)
		for k in ["depth_m", "drift_mps", "weave_m", "pane_m", "glyph_m"]:
			m.set_shader_parameter(k, Tuning.f("ward." + k))
		var mi := MeshInstance3D.new()
		mi.name = "Shimmer_" + String(p[0])
		var qm := QuadMesh.new()
		var n: Vector3 = p[3]
		var size: Vector3 = p[2]
		# The quad faces the arena, on the plane's inner face.
		if absf(n.x) > 0.5:
			qm.size = Vector2(size.z, size.y)
			mi.rotation.y = PI * 0.5
		elif absf(n.z) > 0.5:
			qm.size = Vector2(size.x, size.y)
		else:
			qm.size = Vector2(size.x, size.z)
			mi.rotation.x = PI * 0.5
		qm.material = m
		mi.mesh = qm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = (p[1] as Vector3) + n * (Tuning.f("ward.thick_m") * 0.5 + 0.01)
		mi.visible = false
		add_child(mi)
		_mats.append(m)
		_shows.append([mi, n, mi.position])


## The look: 0 woven light, 1 leaded veil, 2 aurora script (drawing only).
func set_style(s: int) -> void:
	style = s
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("style", s)


## The academy's brass-parchment (C* <= 25: never a school's colour; tested against every launch school).
static func ward_color() -> Color:
	return _rgb("ward.color_rgb")


static func _rgb(key: String) -> Color:
	var c: Array = Tuning.arr(key)
	return Color(float(c[0]), float(c[1]), float(c[2]))


## A skin 0.3 m in front of each plane: bodies, rubble and missiles arriving fast enough start a ripple.
func _skins() -> void:
	for p: Array in planes():
		var a := Area3D.new()
		a.name = "Skin_" + String(p[0])
		a.collision_layer = 0
		a.collision_mask = VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_WEAPON
		a.monitorable = false
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var size: Vector3 = p[2]
		var n: Vector3 = p[3]
		bs.size = Vector3(0.3 if absf(n.x) > 0.5 else size.x, 0.3 if absf(n.y) > 0.5 else size.y, 0.3 if absf(n.z) > 0.5 else size.z)
		cs.shape = bs
		a.add_child(cs)
		add_child(a)
		a.position = (p[1] as Vector3) + n * (Tuning.f("ward.thick_m") * 0.5 + 0.15)
		a.body_entered.connect(_on_skin.bind(n))


func _on_skin(body: Node, n: Vector3) -> void:
	if not (body is Node3D):
		return
	var v := Vector3.ZERO
	if body is RigidBody3D:
		v = (body as RigidBody3D).linear_velocity
	elif body is PhysicsBody3D:
		v = PhysicsServer3D.body_get_state((body as PhysicsBody3D).get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	var toward := -v.dot(n)
	if toward < Tuning.f("ward.touch_min_mps"):
		return
	var now := Time.get_ticks_msec()
	var key := body.get_instance_id()
	if now - int(_skin_last.get(key, -9999)) < 250:
		return
	_skin_last[key] = now
	var at := (body as Node3D).global_position
	touched(_onto(at, n), clampf(toward / 8.0, 0.2, 1.0))


## The point of its nearest plane's inner face nearest `p`.
func nearest(p: Vector3) -> Vector3:
	var best := Vector3(0, 0, 1)
	var bd := absf(p.z - z0)
	for e: Array in [[Vector3(-1, 0, 0), absf(x1 - p.x)], [Vector3(1, 0, 0), absf(p.x - x0)], [Vector3(0, 0, -1), absf(z1 - p.z)], [Vector3(0, -1, 0), absf(lid - p.y)]]:
		if float(e[1]) < bd:
			bd = float(e[1])
			best = e[0]
	return _onto(p, best)


## A point moved onto the plane whose normal is `n` (its inner face).
func _onto(at: Vector3, n: Vector3) -> Vector3:
	if n.x > 0.5:
		at.x = x0
	elif n.x < -0.5:
		at.x = x1
	elif n.z > 0.5:
		at.z = z0
	elif n.z < -0.5:
		at.z = z1
	else:
		at.y = lid
	return at


## The final bell lights each side of the academy. These are ripples in the
## existing skin, with one shared sound cue and no physical touches.
func flare() -> void:
	if not drawn:
		return
	var h := floor_y + Tuning.f("camera.pivot_h_m")
	for side: Array in planes():
		var normal: Vector3 = side[3]
		if not is_zero_approx(normal.y):
			continue
		var point: Vector3 = side[1]
		point.y = h
		_rip[_rip_next] = [_onto(point, normal), 0.0, 1.0]
		_rip_next = (_rip_next + 1) % RIPPLES


## Something struck the ward at `at` with `power` (0..1): a ripple, and its harmonic grains.
func touched(at: Vector3, power: float) -> void:
	touches += 1
	_rip[_rip_next] = [at, 0.0, power]
	_rip_next = (_rip_next + 1) % RIPPLES
	if drawn:
		ChunkSound.burst("ward", clampi(int(power * 40.0), 3, 120), at, clampf(power, 0.4, 1.0))


## The shimmer's alpha at point `p` of a plane (normal `n`) with a wizard at `w` (the shader's own rule, for tests).
static func shimmer_alpha(w: Vector3, p: Vector3, n: Vector3) -> float:
	var d := w - p
	var dp := absf(d.dot(n))
	var lat := (d - d.dot(n) * n).length()
	var show := Tuning.f("ward.show_m")
	var k := clampf((show - dp) / (show - 0.5), 0.0, 1.0)
	return Tuning.f("ward.near_alpha") * k * (1.0 - smoothstep(0.0, 2.5, lat))


## Inside the ward (with a margin): the arena's volume.
func inside(p: Vector3, margin := 0.0) -> bool:
	return p.x > x0 + margin and p.x < x1 - margin and p.z > z0 + margin and p.z < z1 - margin and p.y < lid - margin


func _process(dt: float) -> void:
	if not drawn:
		return
	var wz := []
	for w in wizards:
		if wz.size() >= MAX_WIZARDS:
			break
		if is_instance_valid(w) and w is Node3D:
			var p := (w as Node3D).global_position + Vector3(0, 1.0, 0)
			# By name, not by class: the ward stays loadable where the wizard's scripts are not (the data suites).
			var f = w.get("f")
			if f is Object and is_instance_valid(f) and f.get("torso") is Node3D:
				p = (f.get("torso") as Node3D).global_position
			wz.append(Vector4(p.x, p.y, p.z, 1.0))
	while wz.size() < MAX_WIZARDS:
		wz.append(Vector4(0, 0, 0, 0))
	var rp := []
	var pw := []
	for r: Array in _rip:
		if float(r[1]) >= 0.0:
			r[1] = float(r[1]) + dt
		var p: Vector3 = r[0]
		rp.append(Vector4(p.x, p.y, p.z, float(r[1]) if float(r[1]) <= Tuning.f("ward.ripple_s") else -1.0))
		pw.append(float(r[2]))
	# A plane is drawn only while a wizard is within show_m of it or a live ripple can reach it: nobody near, no cost.
	var reach := Tuning.f("ward.ripple_mps") * Tuning.f("ward.ripple_s")
	var show := Tuning.f("ward.show_m")
	for e: Array in _shows:
		var n: Vector3 = e[1]
		var o: Vector3 = e[2]
		var on := false
		for v: Vector4 in wz:
			if v.w > 0.5 and absf((Vector3(v.x, v.y, v.z) - o).dot(n)) < show:
				on = true
				break
		if not on:
			for r: Vector4 in rp:
				if r.w >= 0.0 and absf((Vector3(r.x, r.y, r.z) - o).dot(n)) < reach:
					on = true
					break
		(e[0] as MeshInstance3D).visible = on
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("wizards", wz)
		m.set_shader_parameter("ripples", rp)
		m.set_shader_parameter("ripple_power", PackedFloat32Array(pw))


## The ward line: a carved post every ward.post_step_m at the ward's foot, a faint inlaid glow (drawing only).
func _posts() -> void:
	var step := Tuning.f("ward.post_step_m")
	var pts := []
	var x := x0
	while x <= x1 + 0.01:
		pts.append([Vector3(x, floor_y, z0), 0.0])
		pts.append([Vector3(x, floor_y, z1), PI])
		x += step
	var z := z0 + step
	while z < z1 - 0.01:
		pts.append([Vector3(x0, floor_y, z), PI * 0.5])
		pts.append([Vector3(x1, floor_y, z), -PI * 0.5])
		z += step
	for e: Array in pts:
		var v := VoxelArt.make("dr_ward_post")
		if v == null:
			return
		add_child(v)
		v.global_position = e[0]
		v.rotation.y = float(e[1])
