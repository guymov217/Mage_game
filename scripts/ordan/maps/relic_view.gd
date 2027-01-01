extends Node3D
## Two sets of 48 fragments in one batch. Spills also share a single
## procedural surface. Every viewer uses the same referee clock.
const Models = preload("res://scripts/ordan/maps/relic_models.gd")
const Smash := preload("res://scripts/destruction/smash.gd")
const COUNT := 48
const COLORS := {"acid":"bcf043", "oil":"ff9d27", "flask":"ff5038",
	"glass":"8bf4ff", "bell":"ffce55", "tomb":"67ffd2", "seed":"96ed70"}
var active := false
var kind := ""
var radius := 0.0
var _base: Node3D
var _other: Node3D
var _bits: MultiMesh
var _effect: MultiMeshInstance3D
var _light: OmniLight3D
var _pool: MeshInstance3D
static var _film: PlaneMesh
## The bell hangs by its crown on the post of its plinth. Struck, the mouth
## swings the way it was shoved and back until the second toll.
const CROWN_M := 1.62
const SWING_HZ := 1.75
var sound: SoundDirector
var calm := false          # reduced motion: a small sway, the ring says the rest
var _shell: Node3D
var _swing_axis := Vector3.RIGHT
const Wreck := preload("res://scripts/ordan/maps/bell_wreck.gd")
var _wreck: Wreck         # what is left of it after its second toll
var _force := -1.0        # how hard a body met it, 0 to 1; -1: rung by a spell
const Print := preload("res://scripts/ordan/maps/bell_print.gd")
const CLEAR_S := 0.25     # a body rang it: the gold waits this long, so that the blow itself is seen
const CLEAR_COS := 0.34   # and never rises on the side he hit (70 degrees each way): he and his print are there
const NEAR_COS := 0.2      # the burst's gold on the watcher's side of the bell (78 degrees each way) is thin and low: he sees who lies there
const PRINT_S := 0.12     # when his face has met the bronze (the slam is measured a hand's breadth before it)
var _from := Vector3.ZERO  # the side he came from, in the bell's own frame
var _face: Node3D
var _face_m := 0.0

const SPILL := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec2 spill; // elapsed seconds, ignited oil flag
varying vec2 site;
void vertex() {
	site = VERTEX.xz * 2.0;
}

float seed_of(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void fragment() {
	float age = spill.x;
	float r = length(site);
	float aa = clamp(length(fwidth(site)), 0.001, 0.035);
	// The damage boundary stays fixed. Let the liquid move within it.
	vec2 p = site * 6.0;
	p += 0.46 * sin(p.yx * 1.6 + vec2(age * 1.2, -age * 0.65));
	float depth = 0.50 + 0.25 * sin(p.x * 1.8 + p.y + age) + 0.25 * cos(p.y * 2.1 - p.x - age);
	// Forks of fluid and isolated droplets break up the contact edge. The
	// outermost warning fragments still mark the actual spill radius.
	float bank = min(1.0, 0.80 + 0.24 * depth + 0.046 * sin(4.0*p.x + p.y) * cos(3.0*p.y));
	float shore = smoothstep(bank - 0.064, bank, r);
	float film = 1.0 - smoothstep(bank - aa, bank + aa, r);
	float flecks = smoothstep(0.77, 0.98, 0.5 + 0.5 * cos(4.6*p.x) * sin(6.2*p.y));
	vec3 tint;
	float opacity;
	if (spill.y < 0.5) {
		// Bubbles swell, catch light on one side, then leave a rippling rim.
		vec2 grid = site * 6.3 + 0.10 * sin(p.yx + age);
		float k = seed_of(floor(grid));
		float phase = fract(k * 4.0 + age * (0.65 + 0.76 * k));
		vec2 q = fract(grid) - vec2(0.33 + 0.34 * k, 0.49);
		float size = (0.13 + k * 0.16) * sqrt(phase) + 0.065 * smoothstep(0.70, 1.0, phase);
		float bubble = (1.0 - smoothstep(0.72, 1.0, phase)) * smoothstep(0.02, 0.12, phase);
		float edge = 1.0 - smoothstep(0.002, 0.038 + aa * 4.0, abs(length(q) - size));
		float glint = 1.0 - smoothstep(0.012, 0.088, length(q + vec2(0.41, 0.38) * size));
		tint = mix(vec3(0.022, 0.055, 0.001), vec3(0.30, 0.57, 0.012), depth);
		tint = mix(tint, vec3(0.61, 0.89, 0.11), max(shore, bubble * max(edge, glint)));
		opacity = 0.52 + 0.24 * max(shore, bubble * edge);
	} else {
		// Bands of reflected blue and copper under a hot, broken flame front.
		float band = 0.5 + 0.5 * sin(19.0 * depth + 7.0 * r - age);
		float hot = max(shore, smoothstep(0.64, 0.97, depth));
		tint = mix(vec3(0.013, 0.009, 0.033), vec3(0.076, 0.064, 0.19), band);
		tint = mix(tint, vec3(0.64, 0.095, 0.008), hot);
		tint += vec3(0.35, 0.30, 0.04) * hot * band;
		opacity = 0.71 + 0.15 * hot;
	}
	ALBEDO = tint;
	ALPHA = opacity * max(film, flecks) * (1.0 - smoothstep(1.0 - aa, 1.0, r));
}
"""


func setup(id: String, reach: float) -> void:
	kind = id
	radius = reach
	if id == "bell":
		_base = Node3D.new()
		add_child(_base)
		Models.dress(_base, "bell_foot")
		_shell = Node3D.new()
		_shell.position.y = CROWN_M
		_base.add_child(_shell)
		Models.dress(_shell, "bell_shell").position.y = -CROWN_M
	else:
		_base = Models.dress(self, id)
	if id in ["seed", "tomb"]:
		_other = Models.dress(self, "hedge" if id == "seed" else "bones")
		_other.hide()
	var color := Color(COLORS[kind])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = color * 0.42
	var cube := BoxMesh.new()
	cube.material = mat
	_bits = MultiMesh.new()
	_bits.transform_format = MultiMesh.TRANSFORM_3D
	_bits.use_colors = true
	_bits.mesh = cube
	_bits.instance_count = COUNT * 2
	_effect = MultiMeshInstance3D.new()
	_effect.multimesh = _bits
	_effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_effect.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_effect)
	_effect.position.y = -get_parent().position.y
	_effect.hide()
	for i in _bits.instance_count:
		_bits.set_instance_color(i, color.lerp(Color.WHITE, 0.35 if i % 4 == 0 else 0.0))
	_light = OmniLight3D.new()
	_light.omni_range = maxf(2.0, reach)
	_light.light_color = color
	_light.position.y = 0.9
	_effect.add_child(_light)
	if kind in ["acid", "oil"]:
		if _film == null:
			var shader := Shader.new()
			shader.code = SPILL
			var slick := ShaderMaterial.new()
			slick.shader = shader
			_film = PlaneMesh.new()
			_film.size = Vector2.ONE
			_film.material = slick
		_pool = MeshInstance3D.new()
		_pool.mesh = _film
		_pool.scale = Vector3(2.0 * reach, 1.0, 2.0 * reach)
		_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_effect.add_child(_pool)
		_pool.position.y = 0.025


func change(state: int, old: int) -> void:
	active = state == 1 or (state == 2 and old == 1 and kind in ["flask", "tomb", "glass", "bell"])
	_effect.visible = active
	var stood := _base.visible
	if _shell != null:
		_shell.basis = Basis.IDENTITY
	if is_instance_valid(_wreck):
		_wreck.queue_free()
		_wreck = null
	if kind == "bell" and state == 2 and old == 1:
		_wreck = Wreck.new()
		add_child(_wreck)
		_wreck.sound = sound
		_wreck.burst(global_transform, calm, _from if is_instance_valid(_face) else Vector3.ZERO, _face_m)
	if is_instance_valid(_face):
		_face.queue_free()
		_face = null
	_base.visible = state == 0 or (state == 1 and kind in ["seed", "flask", "bell"])
	if stood and not _base.visible and not is_instance_valid(_wreck):
		# (A tomb's lid and a glass roof drop, by their own weight; a flask goes off. A bell after its toll has its own wreck.)
		Smash.spent(_base, 0.0 if kind == "glass" else 1.5 if kind == "flask" else 0.8, 0.0, kind)
	if _other != null and _other.visible and state == 2:
		Smash.spent(_other, 0.8, 0.0, kind)
	if _other != null:
		_other.visible = state in [1, 3]
		if state == 3:
			_other.scale = Vector3.ONE
			_other.position.y = 0.0


## The way (in the world) a body drove into the bell, and how hard (0 to 1).
## Without one (a spell rang it) it sways a little across its own face.
## `face`: how high over the floor his head came at it, 0 when he did not come head first.
func shove(way: Vector3, force: float, face := 0.0) -> void:
	var into := (global_transform.basis.inverse() * way).slide(Vector3.UP)
	_force = -1.0 if into.is_zero_approx() else force
	_swing_axis = Vector3.RIGHT if into.is_zero_approx() else into.normalized().cross(Vector3.UP)
	_from = -into.normalized()
	if face > 0.0:
		print_face(face)


## His head met the bronze, `face` metres over the floor: with the blow, or a moment after his hand rang it. Once a ring.
func print_face(face: float) -> void:
	if _shell != null and _force >= 0.0 and not is_instance_valid(_face):
		_face_m = face
		_face = Print.wrap(_shell, _from, face)
		_face.position.y = -CROWN_M
		_face.hide()


## The angle of the shell, `age` seconds after it was struck: away from the
## blow first. `force` as in shove(). Reduced motion keeps a third of it.
static func swing(age: float, quiet: bool, force := -1.0) -> float:
	var deg := Tuning.arr("party.bell_swing_deg")
	var most := float(deg[0]) if force < 0.0 else lerpf(float(deg[0]), float(deg[1]), force)
	return deg_to_rad(most * (0.3 if quiet else 1.0)) * sin(TAU * SWING_HZ * age) * exp(-0.5 * age)


## Whether the rising gold leaves this way (in the bell's frame) empty, `age` seconds after the blow.
func keeps_clear(dir: Vector3, age: float) -> bool:
	return _force >= 0.0 and (age < CLEAR_S or dir.dot(_from) > CLEAR_COS)


## How much of the burst's bar number `i`, going off along `dir`, is drawn for somebody who looks from the side `eye` (both in
## the bell's frame, flat): one in three on his own side, and that one low. Drawn only: the throw is the same all round.
static func burst_share(i: int, dir: Vector3, eye: Vector3) -> float:
	if dir.dot(eye) < NEAR_COS:
		return 1.0
	return 0.4 if i % 3 == 0 else 0.0


## Which way the one who looks at this screen stands, flat, in the bell's frame. Zero when nobody looks.
func _eye_side() -> Vector3:
	var watcher := get_viewport().get_camera_3d() if is_inside_tree() else null
	return Vector3.ZERO if watcher == null else to_local(watcher.global_position).slide(Vector3.UP).normalized()


func update_effect(state: int, left: float, duration: float) -> void:
	var burst := state == 2
	var t := clampf(1.0 - left / duration, 0.0, 1.0)
	if burst:
		t = maxf(0, (Tuning.f("relics.rearm_s") - left) / 0.48)
		if t >= 1.0:
			active = false
			_effect.hide()
			return
	if _shell != null and not burst:
		_shell.basis = Basis(_swing_axis, swing(maxf(0.0, duration - left), calm, _force))
		if is_instance_valid(_face):
			_face.visible = duration - left >= PRINT_S
	var pulse := 0.5 + 0.5 * sin(t * TAU * 3.0)
	_light.light_energy = 4.0 * (1.0 - t) if burst else 0.85 + pulse
	if _pool != null:
		_pool.set_instance_shader_parameter(&"spill", Vector2(t * duration, 1.0 if kind == "oil" else 0.0))
	if _other != null and not burst:
		_other.scale.y = lerpf(0.08, 1.0, smoothstep(0, 1, t if kind == "seed" else t * 3))
		if kind == "tomb":
			_other.position.y = 0.16 + 0.12 * pulse
	var eye := _eye_side() if burst and kind == "bell" else Vector3.ZERO
	for i in COUNT:
		var a := TAU * i / COUNT
		var dir := Vector3(cos(a), 0, sin(a))
		var k := fposmod(i * 0.61803, 1.0)
		var phase := fposmod(k + t * (6.0 if _pool != null else 1.0), 1.0)
		var pos := dir * radius * sqrt(k)
		var size := Vector3.ONE * 0.085
		var mark := dir * radius
		var step := Vector3(0.15, 0.046 + pulse * 0.04, 0.075)
		var spin := Basis(Vector3.RIGHT, a + 5.0 * t)
		if burst:
			var rise := t * (1.0 - t)
			var front := 1.0 - pow(1.0 - t, 3)
			mark *= front * (0.65 + 0.35 * k)
			pos *= front
			if kind == "glass":
				step = Vector3(0.45, 0.03, 0.066)
				pos.y = 0.10 + (0.45 + k * 2.1) * rise
				size = Vector3(0.17, 0.033, 0.29)
			elif kind == "bell":
				# Gold splinters leap up and a white-hot crest chases them out.
				step = Vector3(0.16, 0.42 + k * 0.64, 0.09)
				pos.y = 0.44 + (6.0 + 5.0 * k) * rise
				size = Vector3(0.12, 0.21, 0.085)
				var share := maxf(burst_share(i, dir, eye), 0.0001)
				step *= share
				size *= share
			elif kind == "tomb":
				step = Vector3(0.10, 0.9 * k + 0.16, 0.10)
				pos.y = 0.12 + (4.0 + k * 6.0) * rise
				size = Vector3(0.09, 0.39, 0.085)
			else:
				step = Vector3(0.37, 0.20 * k + 0.09, 0.12)
				pos.y = 0.12 + (1.4 + k * 5.2) * rise
				size *= 2.8
			size *= 1.0 - t
			step *= 1.0 - t
		elif kind == "bell":
			# Fixed teeth mark the safe edge. Four rising arpeggios
			# gather around the bell as the server's deadline approaches.
			step = Vector3(0.11, 0.11 + (0.14 if i % 3 else 0.36) * pulse, 0.09)
			var beat := fposmod(2.0 * t + (i % 12) / 12.0, 1.0)
			pos = dir * (0.93 + (radius - 1.0) * (1.0 - t) * (1.0 - beat))
			pos.y = 0.12 + beat * (1.15 + t * 1.31)
			size = Vector3(0.064, 0.14 + 0.23 * beat, 0.066)
			spin = Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.53)
			if keeps_clear(dir, duration - left):
				size = Vector3.ONE * 0.0001
		elif kind == "seed":
			# The hedge is a box in local space, with no circular damage zone.
			mark = Vector3(2.6 * (k - 0.5), 0, 0.41 if i % 2 else -0.41)
			step = Vector3(0.056, 0.11 + k * 0.17, 0.056)
			pos = mark + Vector3.UP * (0.15 + t * 2.35) + dir * 0.13
			size = Vector3(0.16, 0.053, 0.085)
		elif kind == "glass":
			pos.y = Tuning.f("relics.roof_m") * (1.0 - t*t)
			size = Vector3(0.22, 0.09, 0.36)
			# Radial slivers of reflected light under a failing roof.
			if i % 3 != 0:
				mark *= 0.22 + k * 0.65
				step = Vector3(0.18 + k * 0.32, 0.033, 0.042)
		elif _pool != null:
			if i % 3 != 0:
				mark *= 0.40 + 0.55 * k
			if kind == "acid":
				step = Vector3.ONE * (0.052 + phase * 0.058)
				pos.y = 0.05 + (1.35 + 1.5 * k) * phase * (1.0 - phase)
				size *= 1.0 - phase * 0.62
			else:
				step = Vector3(0.08 + 0.16 * k, 0.15 + 0.46 * sin(phase * PI), 0.12)
				pos += Vector3(0.22, 0, 0.16) * phase * sin(phase * TAU + a)
				pos.y = 0.21 + phase * (0.51 + k)
				size = Vector3(0.18, 0.48 + 0.23 * k, 0.14) * (1.0 - phase)
				spin = Basis(Vector3.RIGHT, 0.28 * sin(phase * TAU + a))
		elif kind == "tomb":
			# Pairs of teeth rise in sequence as the sentinel takes shape.
			step = Vector3(0.092, 0.18 + (1.0 - phase) * 0.42, 0.10)
			if i % 3 != 0:
				mark *= 1.0 - phase * 0.65
			pos.y = phase * 2.4
			pos *= 1.0 - 0.72 * t
		else:
			# Ember trails close in on the fuse. Leave every third tick
			# at the full detonation radius until it bursts or is doused.
			if i % 3 != 0:
				mark *= 1.0 - t * (0.51 + 0.31 * k)
				step.x = 0.28 + 0.26 * k
			pos *= (1.0 - t) * 0.85 + 0.12
			pos.y = phase * 2.4
		mark.y = 0.04 + step.y * 0.5
		_bits.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a).scaled_local(step), mark))
		_bits.set_instance_transform(i + COUNT, Transform3D(spin.scaled_local(size), pos))
