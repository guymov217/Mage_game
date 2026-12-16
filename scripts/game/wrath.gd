class_name Wrath
extends Node3D
## The Wrath of Mars: the Temple Court's own trap, the one thing it does that no other court does. The mosaic of the floor is inlaid with gold, along
## the two axes of the court and in a ring round the altar, and in turn the god sets that gold alight: for TELE seconds the inlay glows and pulses
## (the warning), for BURN seconds fire runs along it, burns whoever stands on it, and dies down in FADE. First the cross (the four arms from the altar to
## the walls), then the ring about the altar, then both together, and round again, each time a little sooner (the god grows impatient): the court is
## cut in four, then shut into a ring and an outside, and then both at once, and the fight goes on between.
##
## All of it is a function of the trap's own clock (`t`, moved by Hazards.update; the guests' is set from the host's snapshot), so every peer shows
## the same fire at the same time, and the host alone decides who is burnt (ArenaMap.tick).

const TELE := 2.0           # s: the gold glows and pulses
const BURN := 2.6           # s: the fire is up
const FADE := 0.9           # s: and dies down
const ARM_FROM := 2.95      # m: the arms of the cross start at the altar's ring
const ARM_TO := 14.9        # and end at the walls
const ARM_HALF := 0.55      # m: how far from a line's middle a man's trunk is burnt (the inlay is 0.2 wide; the flame 0.9)
const RING_R := 5.7         # m: the ring round the altar
const RING_HALF := 0.62
const LAMPS := 8

var spec := {}
var t := 0.0
var _state := {}
var _glow: Array = []            # the MeshInstance3Ds of the glowing inlay (the cross's four arms, the ring)
var _flames: GPUParticles3D
var _embers: GPUParticles3D
var _lights: Array = []
var _last_phase := "idle"
var visuals_on := false

static func default_spec() -> Dictionary:
	return {"type": "wrath", "first": 13.0, "period": 16.0, "shrink": 0.9, "min": 9.5}

## How long the cycle that starts after `i` others lasts, from its start to the next one's.
static func interval(sp: Dictionary, i: int) -> float:
	return maxf(float(sp.get("min", 9.5)), float(sp.get("period", 16.0)) * pow(float(sp.get("shrink", 0.9)), float(i)))

## When the k-th cycle begins.
static func start_of(sp: Dictionary, k: int) -> float:
	var s := float(sp.get("first", 13.0))
	for i in k:
		s += interval(sp, i)
	return s

## The trap at the time `t`: {k (the cycle, -1 before the first), phase ("idle", "tele", "burn", "fade"), u (seconds into the cycle), heat (0..1: how far it has come), cross, ring}.
static func state_at(sp: Dictionary, time_: float) -> Dictionary:
	var first := float(sp.get("first", 13.0))
	if time_ < first:
		return {"k": -1, "phase": "idle", "u": 0.0, "heat": 0.0, "cross": false, "ring": false}
	var k := 0
	var start := first
	while time_ >= start + interval(sp, k):
		start += interval(sp, k)
		k += 1
	var u := time_ - start
	var phase := "idle"
	var heat := 0.0
	if u < TELE:
		phase = "tele"
		heat = u / TELE
	elif u < TELE + BURN:
		phase = "burn"
		heat = 1.0
	elif u < TELE + BURN + FADE:
		phase = "fade"
		heat = 1.0 - (u - TELE - BURN) / FADE
	var pat := k % 3
	return {"k": k, "phase": phase, "u": u, "heat": heat, "cross": pat != 1, "ring": pat != 0}

## Whether the point (x, z) lies on what the state has glowing or burning, `margin` metres wider than the inlay's flame.
static func in_zone(st: Dictionary, x: float, z: float, margin := 0.0) -> bool:
	var r := sqrt(x * x + z * z)
	if st.cross and r >= ARM_FROM - margin and r <= ARM_TO + margin and (absf(x) <= ARM_HALF + margin or absf(z) <= ARM_HALF + margin):
		return true
	return bool(st.ring) and absf(r - RING_R) <= RING_HALF + margin

## Whether fire is up where (x, z) is (the host's: who is burnt).
static func hot(st: Dictionary, x: float, z: float) -> bool:
	return st.phase == "burn" and in_zone(st, x, z)

## Whether (x, z) is on, or within `margin` of, what is glowing or burning (the warning's and the fire's: where a bot keeps off).
static func near_fire(st: Dictionary, x: float, z: float, margin := 1.0) -> bool:
	return (st.phase == "tele" or st.phase == "burn") and in_zone(st, x, z, margin)

func setup(sp: Dictionary) -> void:
	spec = sp.duplicate(true)
	t = 0.0
	_state = state_at(spec, 0.0)
	name = "Wrath"
	if Fx.current != null and not Fx.current.headless:
		_build_visuals()

func state() -> Dictionary:
	return _state

## The clock moved on (Hazards.update), and the fire with it.
func advance(dt: float) -> void:
	set_clock(t + dt)

## The clock set (the host's, from a snapshot).
func set_clock(time_: float) -> void:
	t = time_
	_state = state_at(spec, t)
	if visuals_on:
		_show()

# ---------------------------------------------------------------------------------------------------------
# What it looks like.

func _quad_strip(p0: Vector3, p1: Vector3, half: float) -> ArrayMesh:
	var d := (p1 - p0)
	var side := Vector3(-d.z, 0.0, d.x).normalized() * half
	var verts := PackedVector3Array([p0 - side, p0 + side, p1 + side, p1 - side])
	var uvs := PackedVector2Array([Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)])
	var idx := PackedInt32Array([0, 1, 2, 0, 2, 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _ring_strip(r: float, half: float, n := 96) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in n + 1:
		var a := TAU * float(i) / n
		var c := Vector3(sin(a), 0, cos(a))
		verts.append(c * (r - half))
		verts.append(c * (r + half))
		uvs.append(Vector2(float(i) / n, -1))
		uvs.append(Vector2(float(i) / n, 1))
	for i in n:
		var b := i * 2
		idx.append_array([b, b + 1, b + 3, b, b + 3, b + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _glow_material(length_m: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wrath.gdshader")
	m.set_shader_parameter("length_m", length_m)
	m.set_shader_parameter("heat", 0.0)
	m.set_shader_parameter("burning", 0.0)
	return m

func _build_visuals() -> void:
	visuals_on = true
	var y := 0.045
	# The four arms of the cross, and the ring.
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var mi := MeshInstance3D.new()
		mi.mesh = _quad_strip(dir * ARM_FROM + Vector3(0, y, 0), dir * ARM_TO + Vector3(0, y, 0), 0.55)
		mi.material_override = _glow_material(ARM_TO - ARM_FROM)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		mi.set_meta("kind", "cross")
		add_child(mi)
		_glow.append(mi)
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_strip(RING_R, 0.55)
	ring.material_override = _glow_material(TAU * RING_R)
	ring.position = Vector3(0, y, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.extra_cull_margin = 4.0
	ring.set_meta("kind", "ring")
	add_child(ring)
	_glow.append(ring)
	# Flames and embers rising along the same lines: one particle system each, its points laid out along the arms and the ring.
	var pts := []
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var r := ARM_FROM + 0.2
		while r < ARM_TO:
			pts.append(dir * r + Vector3(0, 0.05, 0))
			r += 0.4
	for i in 90:
		var a := TAU * float(i) / 90.0
		pts.append(Vector3(sin(a) * RING_R, 0.05, cos(a) * RING_R))
	var img := Image.create(pts.size(), 1, false, Image.FORMAT_RGBF)
	for i in pts.size():
		img.set_pixel(i, 0, Color(pts[i].x, pts[i].y, pts[i].z))
	var tex := ImageTexture.create_from_image(img)
	_flames = Fx.current.emitter("brazier", self, 420, 0.1)
	_embers = Fx.current.emitter("embers", self, 160, 0.1)
	for ps in [_flames, _embers]:
		if ps == null:
			continue
		var pm := ps.process_material as ParticleProcessMaterial
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
		pm.emission_point_texture = tex
		pm.emission_point_count = pts.size()
		ps.visibility_aabb = AABB(Vector3(-17, -1, -14), Vector3(34, 9, 28))
		ps.local_coords = true
		ps.emitting = false
	if _flames != null:
		var fm := _flames.process_material as ParticleProcessMaterial
		fm.initial_velocity_min = 1.4
		fm.initial_velocity_max = 3.6
		fm.spread = 22.0
		fm.gravity = Vector3(0, 3.2, 0)
	# The light of it, on the arms and the ring.
	for i in LAMPS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.24)
		l.light_energy = 0.0
		l.omni_range = 7.5
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 2.0
		var pos := Vector3.ZERO
		if i < 4:
			var dir: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][i]
			pos = dir * 9.5
		else:
			var a := TAU * (float(i - 4) + 0.5) / 4.0
			pos = Vector3(sin(a), 0, cos(a)) * RING_R
		add_child(l)
		l.position = pos + Vector3(0, 1.1, 0)
		l.set_meta("kind", "cross" if i < 4 else "ring")
		_lights.append(l)
	_show()

## The picture of the clock's state: the inlay's glow, the flames, the light; the warning's bell and the fire's boom at the moments they begin.
func _show() -> void:
	var st := _state
	var warn_: bool = st.phase == "tele"
	var burn_: bool = st.phase == "burn"
	var fade_: bool = st.phase == "fade"
	for mi in _glow:
		var kind: String = mi.get_meta("kind")
		var on: bool = (st.cross if kind == "cross" else st.ring) and (warn_ or burn_ or fade_)
		var m := (mi as MeshInstance3D).material_override as ShaderMaterial
		m.set_shader_parameter("heat", float(st.heat) if on else 0.0)
		m.set_shader_parameter("burning", 1.0 if (on and (burn_ or fade_)) else 0.0)
		(mi as MeshInstance3D).visible = on
	for l in _lights:
		var kind: String = l.get_meta("kind")
		var on: bool = (st.cross if kind == "cross" else st.ring) and (warn_ or burn_ or fade_)
		(l as OmniLight3D).light_energy = (3.6 * (0.8 + 0.2 * sin(t * 23.0 + (l as Node3D).position.x)) * float(st.heat)) if on and (burn_ or fade_) else (0.8 * float(st.heat) if on else 0.0)
	if _flames != null:
		_flames.emitting = burn_
		_flames.amount_ratio = 1.0 if st.cross and st.ring else 0.7
	if _embers != null:
		_embers.emitting = warn_ or burn_
	if st.phase != _last_phase:
		_last_phase = st.phase
		if Fx.current != null and Sfx != null and not Fx.current.headless:
			if st.phase == "tele":
				Sfx.play("bell", Vector3(0, 2, 0), 0.8)
			elif st.phase == "burn":
				Sfx.play("boom", Vector3(0, 1, 0), 1.0)
				Fx.current.flash(Vector3(0, 2.5, 0), Color(1.0, 0.6, 0.25), 6.0, 24.0)
