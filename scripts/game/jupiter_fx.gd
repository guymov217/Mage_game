class_name JupiterFx
extends Node3D
## The Hand of Jupiter, seen and heard (user: nothing showed the grip but a few sparks; "invest in the effects"). A grip is a great golden hand that comes down out of a shaft of light and closes
## on the man, a glow round him with golden motes rising off it, a sigil turning on the sand under him, three bolts of lightning that leap from the captor's gloved hand to him (and fork), a gold
## light on the sand, and a hum that rises with the grip. A slam wound up shows on the sand how far its shock will reach. When it lets go: the hand opens and goes up, a crack; a hurled man
## trails gold as he flies; where he lands there is a flash, a ring of shock, sparks, dust and a shake of the view, and for a slam cracks in the sand and bolts running over it.
## Drawn from Match.mind_links (a host's own grips, a guest's from the host's `mind` messages) and the host's `fx` messages, so every screen in the room sees the same. Visuals and sound only:
## nothing here touches the fight. Every shape is made of its own UVs in a shader, or of boxes: no textures to make.

const GOLD := Color(1.0, 0.78, 0.28)
const HOT := Color(1.0, 0.96, 0.78)
const FADE_IN := 0.2
const FADE_OUT := 0.5
const REACH_T := 0.4           # the hand comes down and closes in this
const BOLT_DT := 0.06          # the bolts leap to new places this often: a flicker
const BEAM_H := 14.0           # the shaft of light, m
const RING_T := 0.5            # seconds a ring of shock spreads
const CRACK_T := 9.0           # seconds the cracks in the sand last
const FLIGHT_PTS := 26         # a hurled man's trail, in points
const HAND_S := 1.6            # the hand's size, in men
const HAND_TURN := 1.0         # how far from the line of sight its fingers point (turned to the viewer's right), radians

## A translucent gold shell with a bright rim, unlit and writing no depth, so that it tints what is behind it and never hides it.
const GLOW := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.26, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform float strength = 1.0;
uniform float base = 0.12;
void fragment() {
	float f = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(f, 2.2);
	ALBEDO = mix(tint.rgb, hot.rgb, rim);
	ALPHA = clamp((base + rim * 0.8) * strength, 0.0, 0.9);
}
"""

## The hand: gold that is nearly solid (it writes depth, so that its fingers hide one another), lit from above so that every face of every joint has its own brightness, a bright bevel round each block, a rim, and a pulse of light that runs over it. The forearm fades out upward (fade_h > 0).
const HAND := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always;
uniform vec4 tint : source_color = vec4(1.0, 0.74, 0.18, 1.0);
uniform vec4 deep : source_color = vec4(0.46, 0.22, 0.03, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.97, 0.8, 1.0);
uniform float strength = 1.0;
uniform float fade_y0 = 0.0;
uniform float fade_h = 0.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float lit = clamp(dot(wn, normalize(vec3(0.35, 0.85, 0.4))) * 0.5 + 0.5, 0.0, 1.0);
	float f = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(f, 2.5);
	vec2 fu = fract(UV * vec2(3.0, 2.0));
	float edge = min(min(fu.x, 1.0 - fu.x), min(fu.y, 1.0 - fu.y));
	float bevel = 1.0 - smoothstep(0.0, 0.16, edge);
	float pulse = smoothstep(0.82, 1.0, sin((wpos.x + wpos.z) * 2.6 + wpos.y * 3.4 - TIME * 4.5) * 0.5 + 0.5);
	vec3 base = mix(deep.rgb, tint.rgb, smoothstep(0.2, 0.9, lit));
	ALBEDO = mix(base, hot.rgb, clamp(rim * 0.7 + bevel * 0.5 * (0.4 + lit) + pulse * 0.3, 0.0, 1.0));
	float up = fade_h > 0.0 ? clamp((wpos.y - fade_y0) / fade_h, 0.0, 1.0) : 0.0;
	ALPHA = clamp((0.97 + rim * 0.03) * strength, 0.0, 0.99) * (1.0 - up * up);
}
"""

## A shaft of light from the sky: brightest down its middle and at its foot, gone high up.
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.84, 0.4, 1.0);
uniform float strength = 1.0;
uniform float base_y = 0.0;
uniform float height = 14.0;
varying float wy;
void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	float f = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float h = clamp((wy - base_y) / height, 0.0, 1.0);
	ALBEDO = tint.rgb;
	ALPHA = pow(f, 1.4) * (1.0 - h * h) * 0.36 * strength;
}
"""

## A sigil on the sand: rings, a ring of ticks, six spokes, and a ring that spreads out of the middle again and again; all out of the quad's UVs.
const SIGIL := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float strength = 1.0;
uniform float spin = 0.0;
float ring(float d, float r, float w) {
	return smoothstep(w, 0.0, abs(d - r));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x) + spin;
	float v = 0.0;
	v = max(v, ring(d, 0.96, 0.022));
	v = max(v, ring(d, 0.78, 0.014));
	v = max(v, ring(d, 0.46, 0.018));
	v = max(v, 0.24 * exp(-pow((d - 0.96) / 0.05, 2.0)));
	v = max(v, 0.18 * exp(-pow((d - 0.46) / 0.05, 2.0)));
	float tick = abs(fract(a * 24.0 / 6.2831853) - 0.5);
	v = max(v, step(0.82, d) * step(d, 0.93) * step(tick, 0.05) * 0.9);
	float spoke = abs(fract(a * 6.0 / 6.2831853) - 0.5);
	v = max(v, step(0.46, d) * step(d, 0.78) * smoothstep(0.465, 0.5, spoke) * 0.8);
	float t = fract(TIME * 0.45);
	v = max(v, ring(d, 0.05 + t * 0.9, 0.025) * (1.0 - t) * 0.7);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.97, 0.82), clamp(v * 0.6, 0.0, 1.0));
	ALPHA = clamp(v, 0.0, 1.0) * strength * (1.0 - smoothstep(0.97, 1.0, d));
}
"""

## A flash: a hot core with four long rays and four short, facing the camera, added to the light.
const STAR := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform float strength = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x);
	float core = exp(-d * d * 12.0);
	float rays = pow(abs(cos(a * 2.0)), 24.0) * exp(-d * 2.6) + pow(abs(cos(a * 2.0 + 1.5708)), 30.0) * exp(-d * 3.2) * 0.8 + pow(abs(cos(a * 2.0 + 0.7854)), 40.0) * exp(-d * 4.5) * 0.5;
	float v = clamp(core + rays, 0.0, 1.0) * (1.0 - smoothstep(0.8, 1.0, d));
	ALBEDO = mix(tint.rgb, vec3(1.0), core);
	ALPHA = v * strength;
}
"""

var m: Node
var _vis := {}                  # the held Fighter -> his grip's things (see _make)
var _flights := []              # a man in flight: {t, pts (the trail), last, age, fade, mesh}
var _rings := []                # a ring of shock spreading: {node, t, r}
var _marks := []                # things that flash or stay a while on the sand: {node, t, life, kind}
static var _shaders := {}      # (made once for the whole session: a second match finds them, and their pipelines, as the first left them)
var _warm_nodes: Array = []
var _warm_frames := 0
var _ribbon_mat: StandardMaterial3D = null     # (lightning: seen through bodies)
var _ground_mat: StandardMaterial3D = null     # (cracks and bolts on the sand: hidden by what stands in front)
var _clock := 0.0
var _shake_t := 0.0
var _shake_k := 0.0
var _rng := RandomNumberGenerator.new()

func _init(match_: Node) -> void:
	m = match_
	name = "JupiterFx"
	_rng.randomize()
	if _shaders.is_empty():
		for kv in [["GLOW", GLOW], ["HAND", HAND], ["BEAM", BEAM], ["SIGIL", SIGIL], ["STAR", STAR], ["GLOWBOTH", GLOW.replace("cull_back", "cull_disabled")]]:
			var sh := Shader.new()
			sh.code = String(kv[1])
			_shaders[String(kv[0])] = sh
	_ribbon_mat = _ribbon_material(true)
	_ground_mat = _ribbon_material(false)

func _ribbon_material(see_through: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.no_depth_test = see_through
	return mat

func _mat(shader: String, strength := 1.0, tint := Color(0, 0, 0, 0)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _shaders[shader]
	mat.set_shader_parameter("strength", strength)
	if tint.a > 0.0:
		mat.set_shader_parameter("tint", tint)
	return mat

func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _quad(size: float, mat: Material, flat: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if flat:
		mi.rotation.x = -PI / 2.0
	return mi

## A hand: a palm and a wrist, four fingers of three joints and a thumb of two, in a pose with its fingers straight out ahead (−Z) and its palm down. `_curl` bends the joints.
func _build_hand(mat: Material, arm_mat: Material) -> Dictionary:
	var hand := Node3D.new()
	hand.add_child(_box(Vector3(0.62, 0.15, 0.58), Vector3.ZERO, mat))
	hand.add_child(_box(Vector3(0.4, 0.13, 0.34), Vector3(0, 0, 0.44), mat))
	# The wrist's cuff, and the forearm going back and up into the light, fading out as it rises.
	var arm := Node3D.new()
	arm.position = Vector3(0, 0.0, 0.58)
	arm.rotation.x = -1.1
	arm.add_child(_box(Vector3(0.52, 0.34, 0.16), Vector3(0, 0, 0.1), mat))
	arm.add_child(_box(Vector3(0.3, 0.24, 3.4), Vector3(0, 0, 1.9), arm_mat))
	hand.add_child(arm)
	var lens := [0.3, 0.34, 0.31, 0.24]
	var xs := [0.235, 0.08, -0.08, -0.235]
	var wid := [0.13, 0.14, 0.13, 0.11]
	var k1 := []
	var k2 := []
	var k3 := []
	for i in 4:
		var L: float = lens[i]
		var w: float = wid[i]
		var p1 := Node3D.new()
		p1.position = Vector3(float(xs[i]), 0.0, -0.29)
		p1.add_child(_box(Vector3(w, w * 0.9, L), Vector3(0, 0, -L / 2.0), mat))
		var p2 := Node3D.new()
		p2.position = Vector3(0, 0, -L)
		p2.add_child(_box(Vector3(w * 0.92, w * 0.82, L * 0.78), Vector3(0, 0, -L * 0.39), mat))
		var p3 := Node3D.new()
		p3.position = Vector3(0, 0, -L * 0.78)
		p3.add_child(_box(Vector3(w * 0.84, w * 0.74, L * 0.6), Vector3(0, 0, -L * 0.3), mat))
		p2.add_child(p3)
		p1.add_child(p2)
		hand.add_child(p1)
		k1.append(p1)
		k2.append(p2)
		k3.append(p3)
	var t1 := Node3D.new()
	t1.position = Vector3(0.34, 0.0, 0.05)
	t1.add_child(_box(Vector3(0.15, 0.14, 0.26), Vector3(0, 0, -0.13), mat))
	var t2 := Node3D.new()
	t2.position = Vector3(0, 0, -0.26)
	t2.add_child(_box(Vector3(0.13, 0.12, 0.2), Vector3(0, 0, -0.1), mat))
	t1.add_child(t2)
	hand.add_child(t1)
	return {"root": hand, "k1": k1, "k2": k2, "k3": k3, "t1": t1, "t2": t2}

## The fingers closed by `c` (0 straight out, 1 clenched), spread by `spread`.
func _curl(h: Dictionary, c: float, spread: float) -> void:
	for i in 4:
		(h.k1[i] as Node3D).rotation = Vector3(-c * 0.95, (float(i) - 1.5) * -0.07 * spread, 0.0)
		(h.k2[i] as Node3D).rotation.x = -c * 1.05
		(h.k3[i] as Node3D).rotation.x = -c * 0.75
	(h.t1 as Node3D).rotation = Vector3(-0.2 - c * 0.3, -0.9 + c * 0.35 - 0.2 * spread, 0.0)
	(h.t2 as Node3D).rotation.x = -c * 0.8

## The things of one grip: a glow, a shaft of light, a hand, a sigil (and the ring of a slam's reach), a light, an orb at the captor's glove, the bolts, golden motes, and the hum.
func _make(l: Dictionary) -> Dictionary:
	var v := {"c": l.c, "t": l.t, "age": 0.0, "fade": 0.0, "ending": false, "wind": 0.0, "snapped": false, "bolt_t": 0.0, "bolts": [], "forks": [], "rise": 0.0, "left": 3.0}
	var t: Fighter = l.t
	var aura := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 20
	sph.rings = 10
	aura.mesh = sph
	var aura_mat := _mat("GLOW", 0.5)
	aura_mat.set_shader_parameter("base", 0.05)
	aura.material_override = aura_mat
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aura)
	v.aura = aura
	v.aura_mat = aura_mat
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.75
	cyl.bottom_radius = 0.9
	cyl.height = BEAM_H
	cyl.radial_segments = 20
	cyl.rings = 1
	beam.mesh = cyl
	var beam_mat := _mat("BEAM", 1.0)
	beam_mat.set_shader_parameter("height", BEAM_H)
	beam.material_override = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	v.beam = beam
	v.beam_mat = beam_mat
	var hand_mat := _mat("HAND", 1.0)
	var arm_mat := _mat("HAND", 1.0)
	arm_mat.set_shader_parameter("fade_h", 3.2)
	var hd := _build_hand(hand_mat, arm_mat)
	add_child(hd.root)
	v.hand = hd
	v.hand_mat = hand_mat
	v.arm_mat = arm_mat
	var sigil_mat := _mat("SIGIL", 1.0)
	var sigil := _quad(1.0, sigil_mat, true)
	add_child(sigil)
	v.sigil = sigil
	v.sigil_mat = sigil_mat
	var reach_mat := _mat("SIGIL", 0.0, Color(1.0, 0.42, 0.18, 1.0))
	var reach := _quad(1.0, reach_mat, true)
	add_child(reach)
	v.reach = reach
	v.reach_mat = reach_mat
	var orb := MeshInstance3D.new()
	var os := SphereMesh.new()
	os.radius = 0.5
	os.height = 1.0
	os.radial_segments = 12
	os.rings = 6
	orb.mesh = os
	var orb_mat := _mat("GLOWBOTH", 1.3)
	orb_mat.set_shader_parameter("base", 0.5)
	orb.material_override = orb_mat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)
	v.orb = orb
	v.orb_mat = orb_mat
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.82, 0.45)
	light.light_energy = 1.4
	light.omni_range = 6.0
	light.shadow_enabled = false
	add_child(light)
	v.light = light
	var bolts := MeshInstance3D.new()
	bolts.mesh = ImmediateMesh.new()
	bolts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolts.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 30, 80))
	add_child(bolts)
	v.tether = bolts
	v.motes = null
	if m.fx != null and not m.headless:
		v.motes = m.fx.emitter("goldmote", aura, 26, 0.7)
	v.hum = null
	if DisplayServer.get_name() != "headless" and Sfx != null and not Sfx._players.is_empty():
		var hp := AudioStreamPlayer3D.new()
		hp.stream = Sfx.hum_stream()
		hp.bus = "SFX"
		hp.max_distance = 32.0
		hp.unit_size = 7.0
		hp.volume_db = linear_to_db(clampf(0.4 * Sfx.volume * Sfx.backdrop_mul, 0.01, 1.0))
		hp.pitch_scale = 0.8
		add_child(hp)
		hp.play()
		v.hum = hp
		Sfx.play("zap", t.torso.global_position, 1.0)
	_regen_bolts(v)
	return v

func _free_vis(v: Dictionary) -> void:
	for k in ["aura", "beam", "sigil", "reach", "orb", "light", "tether", "hum"]:
		var n = v.get(k)
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	var hd = v.get("hand")
	if hd is Dictionary and is_instance_valid(hd.root):
		(hd.root as Node).queue_free()

## The first grip of a session would make its shaders as it came into view: a stop, at the worst moment. So each is drawn once while the match is still being built, with nothing to show (strength 0),
## a couple of metres in front of the view, and let go after a few frames.
func _warm_step() -> void:
	if _warm_frames >= 4:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position - cam.global_basis.z * 2.0
	if _warm_nodes.is_empty():
		for kv in [["GLOW", SphereMesh.new()], ["GLOWBOTH", SphereMesh.new()], ["HAND", BoxMesh.new()], ["BEAM", CylinderMesh.new()], ["SIGIL", QuadMesh.new()], ["STAR", QuadMesh.new()]]:
			var mi := MeshInstance3D.new()
			mi.mesh = kv[1]
			mi.material_override = _mat(String(kv[0]), 0.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.scale = Vector3.ONE * 0.3
			add_child(mi)
			_warm_nodes.append(mi)
		for mat in [_ribbon_mat, _ground_mat]:
			var im := ImmediateMesh.new()
			_ribbon(im, PackedVector3Array([Vector3(-0.2, 0, 0), Vector3(0, 0.1, 0), Vector3(0.2, 0, 0)]), at + Vector3(0, 0, 5), 0.05, 0.0, Color(1, 1, 1, 0), false, mat)
			var mi := MeshInstance3D.new()
			mi.mesh = im
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_warm_nodes.append(mi)
	for n in _warm_nodes:
		(n as Node3D).global_position = at
	_warm_frames += 1
	if _warm_frames >= 4:
		for n in _warm_nodes:
			(n as Node).queue_free()
		_warm_nodes.clear()

func _process(dt: float) -> void:
	_clock += dt
	_warm_step()
	var links: Array = m.mind_links()
	var live := {}
	for l in links:
		live[l.t] = true
		var v = _vis.get(l.t)
		if v == null:
			v = _make(l)
			_vis[l.t] = v
		_update(v, l, dt)
	for t in _vis.keys():
		var v: Dictionary = _vis[t]
		if not is_instance_valid(t) or not live.has(t):
			if not v.ending:
				v.ending = true
				_release(v)
			v.fade -= dt / FADE_OUT
			v.rise += dt
			if v.fade <= 0.0:
				_free_vis(v)
				_vis.erase(t)
			else:
				_pose(v, dt, 0.0)
	_flights_step(dt)
	_rings_step(dt)
	_marks_step(dt)
	_shake_step(dt)

## As it lets go: a crack, and a burst of gold off him.
func _release(v: Dictionary) -> void:
	var t = v.t
	if is_instance_valid(t):
		if Sfx != null:
			Sfx.play("crack", t.torso.global_position, 0.8)
		if m.fx != null:
			m.fx.burst("goldspark", t.torso.global_position + Vector3(0, 0.4, 0), 18, Vector3.UP, 1.0)

func _update(v: Dictionary, l: Dictionary, dt: float) -> void:
	v.c = l.c
	v.age += dt
	v.fade = minf(1.0, v.fade + dt / FADE_IN)
	v.left = float(l.left)
	_pose(v, dt, float(l.get("charge", 0.0)))

## Everything in its place for this frame; `charge` is how far the captor has wound up a slam (0..1).
func _pose(v: Dictionary, dt: float, charge: float) -> void:
	var t = v.t
	var c = v.c
	if not is_instance_valid(t) or not is_instance_valid(c):
		return
	var fade: float = clampf(float(v.fade), 0.0, 1.0)
	var S := float(t.S)
	v.wind = lerpf(float(v.wind), charge, minf(1.0, dt * 8.0))
	var wind: float = v.wind
	var age: float = v.age
	var pulse := 0.5 + 0.5 * sin(_clock * 7.0)
	var torso: Vector3 = t.torso.global_position
	var feet := Vector3(torso.x, 0.0, torso.z)
	var rising: float = clampf(float(v.rise) / FADE_OUT, 0.0, 1.0)
	# The glow, and the motes it throws off.
	var aura: MeshInstance3D = v.aura
	aura.global_position = torso + Vector3.UP * 0.1 * S
	aura.scale = Vector3(1.45, 2.1, 1.45) * S * (1.0 + 0.04 * pulse + 0.1 * wind)
	(v.aura_mat as ShaderMaterial).set_shader_parameter("strength", fade * (0.5 + 0.2 * pulse + 0.5 * wind))
	# The shaft of light the hand comes down in.
	var beam: MeshInstance3D = v.beam
	beam.global_position = feet + Vector3.UP * (BEAM_H * 0.5)
	(v.beam_mat as ShaderMaterial).set_shader_parameter("strength", fade * (0.85 + 0.3 * wind + 0.15 * pulse))
	# The sigil on the sand under him, turning, and the ring a slam's shock would reach when it is wound up.
	var sigil: MeshInstance3D = v.sigil
	sigil.global_position = feet + Vector3.UP * 0.05
	sigil.scale = Vector3.ONE * S * 3.4
	(v.sigil_mat as ShaderMaterial).set_shader_parameter("spin", _clock * 0.7)
	(v.sigil_mat as ShaderMaterial).set_shader_parameter("strength", fade * (0.8 + 0.2 * pulse + 0.3 * wind))
	var reach: MeshInstance3D = v.reach
	reach.global_position = feet + Vector3.UP * 0.06
	reach.scale = Vector3.ONE * Social.MIND_SHOCK_R * 2.0 * lerpf(0.55, 1.0, wind)
	(v.reach_mat as ShaderMaterial).set_shader_parameter("spin", -_clock * 1.4)
	(v.reach_mat as ShaderMaterial).set_shader_parameter("strength", fade * clampf(wind * 1.6, 0.0, 1.0) * (0.55 + 0.35 * pulse))
	# The light on the sand and on both men.
	var light: OmniLight3D = v.light
	light.global_position = torso + Vector3.UP * 0.5
	light.light_energy = fade * (1.3 + 0.5 * pulse + 2.2 * wind)
	# The hand: down out of the sky and closing in REACH_T, then over his head, its fingers about him, tightening and shaking as a slam is wound up; opening and going up as it lets go.
	var hd: Dictionary = v.hand
	var hand: Node3D = hd.root
	# Turned so that whoever is looking sees it from the side, three-quarters on: its curled fingers to their right, its thumb toward them.
	var cam := get_viewport().get_camera_3d()
	var view_d: Vector3 = (torso - cam.global_position) if cam != null else (torso - c.torso.global_position)
	view_d.y = 0.0
	view_d = view_d.normalized() if view_d.length() > 0.1 else Vector3(0, 0, -1)
	var fwd := view_d.rotated(Vector3.UP, -HAND_TURN)
	var yaw := atan2(-fwd.x, -fwd.z) + 0.1 * sin(_clock * 1.7)
	var reach_k := smoothstep(0.0, 1.0, clampf(age / REACH_T, 0.0, 1.0))
	var drop := (1.0 - reach_k) * 2.6
	var shake := wind * 0.03
	var hs := S * HAND_S
	hand.global_position = t.head.global_position + Vector3(0, 0.7 * S + 0.1 - 0.1 * wind + drop + rising * 1.6 + sin(_clock * 2.3) * 0.02, 0) - fwd * (0.26 * hs) + Vector3(sin(_clock * 53.0), sin(_clock * 47.0 + 1.0), sin(_clock * 61.0 + 2.0)) * shake
	hand.global_basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * hs)
	var closing := 0.12 + 0.62 * smoothstep(0.5, 1.0, reach_k) + 0.14 * wind + 0.03 * sin(_clock * 3.0)
	if age > REACH_T and age < REACH_T + 0.12:
		closing += 0.22 * sin((age - REACH_T) / 0.12 * PI)   # (it snaps shut a little too far, then settles)
	if rising > 0.0:
		closing = lerpf(closing, 0.05, clampf(rising * 4.0, 0.0, 1.0))
	_curl(hd, closing, 1.0 + rising * 2.0)
	(v.hand_mat as ShaderMaterial).set_shader_parameter("strength", fade * (0.9 + 0.25 * wind))
	(v.arm_mat as ShaderMaterial).set_shader_parameter("strength", fade * (0.9 + 0.25 * wind))
	(v.arm_mat as ShaderMaterial).set_shader_parameter("fade_y0", hand.global_position.y)
	if not v.snapped and age >= REACH_T:
		v.snapped = true
		_snap(t)
	# The orb at the captor's glove, and the lightning from it.
	var glove: Vector3 = c.hand_world("R")
	var orb: MeshInstance3D = v.orb
	orb.global_position = glove
	orb.scale = Vector3.ONE * (0.2 + 0.05 * pulse + 0.08 * wind) * fade
	(v.orb_mat as ShaderMaterial).set_shader_parameter("strength", fade * (1.1 + 0.4 * pulse))
	v.bolt_t -= dt
	if v.bolt_t <= 0.0:
		v.bolt_t = BOLT_DT * _rng.randf_range(0.7, 1.4)
		_regen_bolts(v)
	_bolts(v, glove, torso, fade * (0.9 + 0.4 * wind))
	# The hum rising with the grip.
	var hum = v.hum
	if hum != null and is_instance_valid(hum):
		(hum as AudioStreamPlayer3D).global_position = torso
		(hum as AudioStreamPlayer3D).pitch_scale = 0.8 + 0.6 * clampf(age / 3.0, 0.0, 1.0) + 0.3 * wind
		(hum as AudioStreamPlayer3D).volume_db = linear_to_db(clampf(0.4 * fade * Sfx.volume * Sfx.backdrop_mul, 0.001, 1.0))

## The hand has closed: a ring on the sand, sparks, a flash and a crack.
func _snap(t: Fighter) -> void:
	if not is_instance_valid(t):
		return
	var at := t.torso.global_position
	shock(Vector3(at.x, 0.0, at.z), 1.7)
	if m.fx != null:
		m.fx.burst("goldspark", at, 26, Vector3.UP, 1.0)
		m.fx.flash(at, HOT, 3.5, 5.0)
	if Sfx != null:
		Sfx.play("crack", at, 0.7)

# ---------- Lightning ----------

## A bolt as offsets from a straight line, in the line's own frame: (how far along 0..1, sideways, up), found by halving it again and again and pushing each new middle aside.
func _bolt_shape(depth: int, jag: float) -> PackedVector3Array:
	var pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0)])
	var disp := jag
	for d in depth:
		var next := PackedVector3Array()
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var mid := (a + b) * 0.5
			mid.y += _rng.randf_range(-1.0, 1.0) * disp
			mid.z += _rng.randf_range(-1.0, 1.0) * disp
			next.append(a)
			next.append(mid)
		next.append(pts[pts.size() - 1])
		pts = next
		disp *= 0.55
	return pts

## New bolts for the next flicker: three from the glove to places on him (the first to his middle), and two forks off them.
func _regen_bolts(v: Dictionary) -> void:
	var t = v.t
	var parts: Array = []
	if is_instance_valid(t):
		parts = (t.parts as Array).filter(func(p): return not p.severed)
	var bolts := []
	for i in 3:
		var part = null
		if i > 0 and not parts.is_empty():
			part = parts[_rng.randi_range(0, parts.size() - 1)]
		bolts.append({"shape": _bolt_shape(4, 0.13), "part": part})
	var forks := []
	for i in 2:
		forks.append({"shape": _bolt_shape(3, 0.2), "main": _rng.randi_range(0, 2), "s": _rng.randf_range(0.25, 0.8), "dir": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 0.8), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(0.5, 1.1)})
	v.bolts = bolts
	v.forks = forks

## The points of a stored bolt shape laid between `a` and `b`.
func _lay(shape: PackedVector3Array, a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var dir := b - a
	var len := dir.length()
	if len < 0.05:
		return out
	var fwd := dir / len
	var up := Vector3.UP if absf(fwd.y) < 0.95 else Vector3.RIGHT
	var side := fwd.cross(up).normalized()
	var up2 := side.cross(fwd).normalized()
	for o in shape:
		out.append(a.lerp(b, o.x) + side * (o.y * len) + up2 * (o.z * len))
	return out

## A ribbon along `pts`, thickest at its middle (`taper` of it off at the ends), as a triangle strip turned to the camera (or lying flat on the sand).
func _ribbon(im: ImmediateMesh, pts: PackedVector3Array, cam_pos: Vector3, width: float, taper: float, col: Color, flat := false, mat: Material = null) -> void:
	var n := pts.size()
	if n < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, mat if mat != null else _ribbon_mat)
	for i in n:
		var s := float(i) / float(n - 1)
		var p := pts[i]
		var tang := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		tang = tang.normalized() if tang.length() > 0.0001 else Vector3.FORWARD
		var side: Vector3 = tang.cross(Vector3.UP if flat else (cam_pos - p).normalized())
		var w := width * (1.0 - taper * absf(2.0 * s - 1.0))
		side = side.normalized() * w if side.length() > 0.0001 else Vector3.RIGHT * w
		im.surface_set_color(col)
		im.surface_add_vertex(p - side)
		im.surface_set_color(col)
		im.surface_add_vertex(p + side)
	im.surface_end()

## The bolts of this frame, from the glove `a` to him: each a wide soft gold ribbon with a white-hot one along it.
func _bolts(v: Dictionary, a: Vector3, torso: Vector3, alpha: float) -> void:
	var im: ImmediateMesh = (v.tether as MeshInstance3D).mesh
	im.clear_surfaces()
	if alpha <= 0.01:
		return
	var cam := get_viewport().get_camera_3d()
	var cam_pos: Vector3 = cam.global_position if cam != null else torso + Vector3(0, 3, 0)
	var mains := []
	for i in (v.bolts as Array).size():
		var bd: Dictionary = v.bolts[i]
		var b: Vector3 = torso
		var part = bd.part
		if part != null and is_instance_valid(part):
			b = (part as Node3D).global_position
		var pts := _lay(bd.shape, a, b)
		mains.append(pts)
		_ribbon(im, pts, cam_pos, 0.085, 0.75, Color(GOLD.r, GOLD.g, GOLD.b, 0.5 * alpha))
		_ribbon(im, pts, cam_pos, 0.032, 0.7, Color(1.0, 0.98, 0.85, 0.95 * alpha))
	for fd in v.forks:
		var mp: PackedVector3Array = mains[int(fd.main)] if int(fd.main) < mains.size() else PackedVector3Array()
		if mp.size() < 4:
			continue
		var from: Vector3 = mp[clampi(int(float(fd.s) * float(mp.size() - 1)), 0, mp.size() - 1)]
		var pts := _lay(fd.shape, from, from + (fd.dir as Vector3))
		_ribbon(im, pts, cam_pos, 0.05, 0.8, Color(GOLD.r, GOLD.g, GOLD.b, 0.45 * alpha))
		_ribbon(im, pts, cam_pos, 0.02, 0.75, Color(1.0, 0.98, 0.85, 0.85 * alpha))

# ---------- Flight and landing ----------

## A hurled or slammed man is followed from here: a trail of gold behind him until he comes down.
func track_flight(t: Fighter) -> void:
	if not is_instance_valid(t):
		return
	for f in _flights:
		if f.t == t:
			return
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 30, 80))
	add_child(mi)
	_flights.append({"t": t, "pts": PackedVector3Array([t.torso.global_position]), "last": t.torso.global_position, "age": 0.0, "fade": 1.0, "mesh": mi})
	if Sfx != null:
		Sfx.play("whoosh", t.torso.global_position, 0.9)

func _flights_step(dt: float) -> void:
	for f in _flights.duplicate():
		var t = f.t
		var mi: MeshInstance3D = f.mesh
		if not is_instance_valid(t) or not is_instance_valid(mi):
			if is_instance_valid(mi):
				mi.queue_free()
			_flights.erase(f)
			continue
		f.age += dt
		var p: Vector3 = t.torso.global_position
		var speed := p.distance_to(f.last) / maxf(dt, 0.0001)
		f.last = p
		var over: bool = f.age > 4.0 or (f.age > 0.25 and speed < 3.5)
		if over:
			f.fade -= dt / 0.35
		if f.fade <= 0.0:
			mi.queue_free()
			_flights.erase(f)
			continue
		var pts: PackedVector3Array = f.pts
		if not over:
			pts.append(p)
			if pts.size() > FLIGHT_PTS:
				pts.remove_at(0)
		f.pts = pts
		var im: ImmediateMesh = mi.mesh
		im.clear_surfaces()
		var cam := get_viewport().get_camera_3d()
		var cam_pos: Vector3 = cam.global_position if cam != null else p + Vector3(0, 3, 0)
		var a: float = clampf(float(f.fade), 0.0, 1.0)
		_ribbon(im, pts, cam_pos, 0.2 * float(t.S), 0.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.4 * a))
		_ribbon(im, pts, cam_pos, 0.07 * float(t.S), 0.0, Color(1.0, 0.97, 0.82, 0.9 * a))

## A man has come down where `at`, with the blow `J` (0..52): a flash and a starburst, a ring of shock, sparks and dust, a shake of the view; a slam (`slam`) is more, with cracks in the sand and
## bolts running over it.
func land(at: Vector3, J: float, slam: bool) -> void:
	var k := clampf(J / 52.0, 0.15, 1.0) * (1.35 if slam else 1.0)
	var ground := Vector3(at.x, 0.0, at.z)
	if m.fx != null:
		m.fx.flash(at + Vector3(0, 0.3, 0), HOT, 3.0 + 6.0 * k, 5.0 + 4.0 * k)
		m.fx.burst("goldspark", at + Vector3(0, 0.2, 0), int(22.0 + 55.0 * k), Vector3.UP, 1.0 + 0.6 * k)
		m.fx.burst("dust", ground + Vector3(0, 0.1, 0), int(14.0 + 40.0 * k), Vector3.UP, 1.0 + 0.8 * k)
	_star(at + Vector3(0, 0.3, 0), 1.6 + 3.8 * k)
	shock(ground, Social.MIND_SHOCK_R if slam else 1.3 + 1.6 * k)
	if slam:
		shock(ground, Social.MIND_SHOCK_R * 0.6)
		_cracks(ground, Social.MIND_SHOCK_R * 0.85)
		_ground_bolts(ground, Social.MIND_SHOCK_R)
	if Sfx != null:
		Sfx.play("thunder" if slam else "crack", at, 1.0 if slam else 0.8)
	# The shake: of the local man's view, by how near he is.
	if m.me != null and is_instance_valid(m.me.get("f")):
		var dist: float = (m.me.f.torso.global_position as Vector3).distance_to(at)
		var kk := k * clampf(1.0 - dist / 16.0, 0.0, 1.0)
		if kk > 0.05:
			_shake_k = maxf(_shake_k, kk)
			_shake_t = maxf(_shake_t, 0.45)

func _shake_step(dt: float) -> void:
	if _shake_t <= 0.0:
		return
	_shake_t -= dt
	var cam = m.cam
	if cam != null and is_instance_valid(cam):
		var f := clampf(_shake_t / 0.45, 0.0, 1.0)
		for i in 3:
			cam.jolt(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)), _shake_k * f * 1.6)
	if _shake_t <= 0.0:
		_shake_k = 0.0

## A flash of light at `at`, a starburst `size` metres across that is gone in a fifth of a second.
func _star(at: Vector3, size: float) -> void:
	var mi := _quad(1.0, _mat("STAR", 1.0), false)
	add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * size * 0.3
	_marks.append({"node": mi, "t": 0.0, "life": 0.22, "kind": "star", "size": size})

## A ring of shock spreading over the sand from `at` to `radius`.
func shock(at: Vector3, radius: float) -> void:
	var ring := _quad(1.0, _mat("SIGIL", 1.0, Color(1.0, 0.86, 0.45, 1.0)), true)
	add_child(ring)
	ring.global_position = Vector3(at.x, 0.08, at.z)
	ring.scale = Vector3.ONE * 0.5
	_rings.append({"node": ring, "t": 0.0, "r": radius})

func _rings_step(dt: float) -> void:
	for r in _rings.duplicate():
		r.t += dt
		var k := clampf(float(r.t) / RING_T, 0.0, 1.0)
		var node: MeshInstance3D = r.node
		if not is_instance_valid(node) or k >= 1.0:
			if is_instance_valid(node):
				node.queue_free()
			_rings.erase(r)
			continue
		var d := lerpf(0.5, float(r.r) * 2.0, 1.0 - pow(1.0 - k, 2.0))
		node.scale = Vector3.ONE * d
		(node.material_override as ShaderMaterial).set_shader_parameter("strength", 1.0 - k)
		(node.material_override as ShaderMaterial).set_shader_parameter("spin", float(r.t) * 2.0)

## Cracks in the sand round `at`: dark, with gold along them for a moment, and they stay a few seconds. (A flat mesh of jagged ribbons.)
func _cracks(at: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var n := 9
	var a0 := _rng.randf() * TAU
	for i in n:
		var ang := a0 + TAU * float(i) / float(n) + _rng.randf_range(-0.2, 0.2)
		var len := radius * _rng.randf_range(0.7, 1.1)
		var from := at + Vector3(cos(ang), 0.0, sin(ang)) * 0.25
		var to := at + Vector3(cos(ang), 0.0, sin(ang)) * len
		var shape := _bolt_shape(4, 0.1)
		var pts := PackedVector3Array()
		var dir := to - from
		var side := Vector3(-dir.z, 0.0, dir.x).normalized()
		for o in shape:
			pts.append(from.lerp(to, o.x) + side * (o.y * dir.length()) + Vector3(0, 0.04, 0))
		_ribbon(im, pts, Vector3.ZERO, 0.06, 0.9, Color(0.1, 0.07, 0.04, 0.9), true, _ground_mat)
		for j in pts.size():
			pts[j].y = 0.045
		_ribbon(im, pts, Vector3.ZERO, 0.022, 0.8, Color(1.0, 0.85, 0.4, 0.9), true, _ground_mat)
	_marks.append({"node": mi, "t": 0.0, "life": CRACK_T, "kind": "cracks"})

## Bolts that run over the sand from `at` out to `radius`, for a flicker or two.
func _ground_bolts(at: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 30, 80))
	add_child(mi)
	_marks.append({"node": mi, "t": 0.0, "life": 0.42, "kind": "bolts", "at": at, "r": radius, "next": 0.0})

func _marks_step(dt: float) -> void:
	for mk in _marks.duplicate():
		mk.t += dt
		var node: Node3D = mk.node
		if not is_instance_valid(node) or float(mk.t) >= float(mk.life):
			if is_instance_valid(node):
				node.queue_free()
			_marks.erase(mk)
			continue
		var k := clampf(float(mk.t) / float(mk.life), 0.0, 1.0)
		match String(mk.kind):
			"star":
				node.scale = Vector3.ONE * float(mk.size) * (0.3 + 0.7 * sqrt(k))
				((node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("strength", 1.0 - k)
			"cracks":
				(node as MeshInstance3D).transparency = clampf((k - 0.75) / 0.25, 0.0, 1.0)
			"bolts":
				mk.next -= dt
				if mk.next <= 0.0:
					mk.next = 0.07
					var im: ImmediateMesh = (node as MeshInstance3D).mesh
					im.clear_surfaces()
					var a: float = 1.0 - k
					for i in 7:
						var ang := _rng.randf() * TAU
						var to: Vector3 = (mk.at as Vector3) + Vector3(cos(ang), 0.0, sin(ang)) * float(mk.r) * _rng.randf_range(0.7, 1.0)
						var from: Vector3 = (mk.at as Vector3) + Vector3(0, 0.15, 0)
						var shape := _bolt_shape(4, 0.14)
						var pts := PackedVector3Array()
						var dir := to - from
						var side := Vector3(-dir.z, 0.0, dir.x).normalized()
						for o in shape:
							pts.append(from.lerp(to, o.x) + side * (o.y * dir.length()) + Vector3(0, 0.12 + absf(o.z) * dir.length() * 0.5, 0))
						_ribbon(im, pts, Vector3.ZERO, 0.07, 0.8, Color(GOLD.r, GOLD.g, GOLD.b, 0.5 * a), true, _ground_mat)
						_ribbon(im, pts, Vector3.ZERO, 0.026, 0.75, Color(1.0, 0.98, 0.85, 0.95 * a), true, _ground_mat)
