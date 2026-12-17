class_name CourtyardDressing
extends RefCounted
## The Duel Courtyard's dressing pass (docs/maps/courtyard_dressing.md; judged against docs/style/environment_bar.md): a
## lived-in night academy around the duel that never competes with it. Called once from Courtyard.build() after its own
## props (so every Breakable here gets its pid after the courtyard's).
##   Headless: only what has collision: the two founders' plinths (one static box each) and the ten Breakables (benches,
##   notice boards, register lecterns, urns), in a fixed order, the same as in a drawn build.
##   Drawn: also the art (tools/gen_env_art.py, art/voxel/env_*): the floor, the walls with their gate, windows, door and ivy,
##   the banners, the skyline in three layers; the sky shader, the moon re-aimed across the duel axis, the haze, the water,
##   the gate spills, the torch flicker. The old visuals it replaces (ac_floor, ac_wall_*, ac_tower, ac_hall) are hidden;
##   their colliders, the torches and the cover are untouched.
## Numbers: data/tuning.json env.* (impl).

## Shading of the environment's own surface materials (as scripts/game/voxel_art.gd KINDS: grain, roughness, metallic,
## specular, emission, flicker). Emission of glass and lamps comes from tuning.
const ENV_KINDS := {
	"slate": [0.04, 0.4, 0.0, 0.5, 0.0, 0.0],
	"brass": [0.05, 0.4, 0.6, 0.5, 0.0, 0.0],
	"glass": [0.03, 0.25, 0.0, 0.5, -1.0, 0.0],
	"glassdark": [0.02, 0.12, 0.0, 0.7, 0.0, 0.0],
	"puddle": [0.0, 0.06, 0.0, 0.7, 0.0, 0.0],
	"leaf": [0.14, 0.85, 0.0, 0.3, 0.0, 0.0],
	"lamp": [0.02, 0.5, 0.0, 0.3, -2.0, 0.12],
	"warmlit": [0.05, 0.9, 0.0, 0.3, -3.0, 0.0],
}

## The old visuals the dressing draws anew.
const REPLACED := ["ac_floor", "ac_wall_long", "ac_wall_short", "ac_tower", "ac_hall"]

## The props with collision, in build order: [model, kind ("" = static, unbreakable), wall ("N"/"S"), local x along the wall,
## distance of the prop's origin from the wall face, box size, box centre]. The south wall's are the north's turned half a turn
## (point symmetry): local x on the south wall runs the other way (world x = -local x).
const PROPS := [
	["env_statue_carto", "", "N", 5.0, 0.32, Vector3(0.8, 2.5, 0.6), Vector3(0, 1.25, 0)],
	["env_statue_scribe", "", "S", 5.0, 0.32, Vector3(0.8, 2.5, 0.6), Vector3(0, 1.25, 0)],
	["env_bench", "wood", "N", 7.5, 0.24, Vector3(1.6, 0.5, 0.42), Vector3(0, 0.25, 0)],
	["env_bench", "wood", "S", 7.5, 0.24, Vector3(1.6, 0.5, 0.42), Vector3(0, 0.25, 0)],
	["env_notice", "wood", "N", -7.5, 0.06, Vector3(1.44, 2.0, 0.12), Vector3(0, 1.0, 0)],
	["env_notice", "wood", "S", -7.5, 0.06, Vector3(1.44, 2.0, 0.12), Vector3(0, 1.0, 0)],
	["env_lectern", "wood", "N", -6.55, 0.6, Vector3(0.62, 1.12, 0.42), Vector3(0.05, 0.56, 0)],
	["env_lectern", "wood", "S", -6.55, 0.6, Vector3(0.62, 1.12, 0.42), Vector3(0.05, 0.56, 0)],
	["env_urn", "clay", "N", 9.2, 0.8, Vector3(0.6, 0.62, 0.6), Vector3(0, 0.31, 0)],
	["env_urn", "clay", "N", -9.2, 0.8, Vector3(0.6, 0.62, 0.6), Vector3(0, 0.31, 0)],
	["env_urn", "clay", "S", 9.2, 0.8, Vector3(0.6, 0.62, 0.6), Vector3(0, 0.31, 0)],
	["env_urn", "clay", "S", -9.2, 0.8, Vector3(0.6, 0.62, 0.6), Vector3(0, 0.31, 0)],
]

static var _mats := {}
## Off: Courtyard.build() leaves the courtyard undressed (the tests' and probes' "before", the physics A/B).
static var off := false


## Dresses the courtyard `c`. Returns the dressing's root (a child of `c` named "Dressing").
static func dress(c: Courtyard, headless: bool) -> Node3D:
	if off:
		return null
	var root := Node3D.new()
	root.name = "Dressing"
	# It joins the scene (and its bodies the physics world) at the end of this frame, after the duellists: the bodies of the
	# duel are made in the same order as in the bare courtyard, so its physics is the same, step for step (test_env_courtyard).
	c.add_child.call_deferred(root)
	_props(c, root, headless)
	if headless:
		return root
	_hide_replaced(c)
	_art(c, root)
	_sky_light(c, root)
	_water(c)
	_lights(c, root)
	return root


# ------------------------------------------------------------------------------------------------ what has collision

## A wall's frame: where local (lx, 0, off) of the wall is in the world, and the yaw that turns a model's front (+z) away
## from the wall into the courtyard.
static func wall_frame(wall: String) -> Array:
	var hz := Tuning.f("court.size_z_m") * 0.5
	if wall == "N":
		return [Vector3(0, 0, -hz), 0.0, 1.0]
	return [Vector3(0, 0, hz), PI, -1.0]


static func prop_place(spec: Array) -> Transform3D:
	var fr := wall_frame(String(spec[2]))
	var sgn: float = fr[2]
	var origin: Vector3 = fr[0] + Vector3(float(spec[3]) * sgn, 0.0, float(spec[4]) * sgn)
	return Transform3D(Basis(Vector3.UP, float(fr[1])), origin)


static func _props(c: Courtyard, root: Node3D, headless: bool) -> void:
	var warmed := {}
	for spec in PROPS:
		var tr := prop_place(spec)
		var bs := BoxShape3D.new()
		bs.size = spec[5]
		var kind := String(spec[1])
		if kind == "":
			var body := StaticBody3D.new()
			body.name = "Founder_" + String(spec[0]).trim_prefix("env_statue_")
			body.collision_layer = VoxelPart.LAYER_WORLD
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			cs.shape = bs
			cs.position = spec[6]
			body.add_child(cs)
			root.add_child(body)
			body.transform = tr
			if not headless:
				var v := make(String(spec[0]))
				if v != null:
					body.add_child(v)
		else:
			var b := Breakable.make(root, String(spec[0]), kind, tr.origin, tr.basis.get_euler().y, bs, spec[6], [], {}, not headless, 1.0)
			b.name = "Dressing_" + String(spec[0]).trim_prefix("env_")
			if kind == "wood":
				b.add_to_group("flammable")
			if b.visual != null:
				_env_materials(b.visual)
			if not warmed.has(spec[0]):
				warmed[spec[0]] = true
				Breakable.warm(String(spec[0]))


# ------------------------------------------------------------------------------------------------ the art

## A copy of an env_* model with the environment's own surface materials.
static func make(model: String) -> Node3D:
	var n := VoxelArt.make(model)
	if n != null:
		_env_materials(n)
	return n


static func _env_materials(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mesh := mi.mesh
		if mesh != null:
			for i in mesh.get_surface_count():
				var sm := mesh.surface_get_material(i)
				var tag := sm.resource_name if sm else ""
				var kind := tag.get_slice("@", 0)
				if ENV_KINDS.has(kind):
					mi.set_surface_override_material(i, env_material(tag))
	for ch in n.get_children():
		_env_materials(ch)


## The voxel shader with an environment kind's settings ("glass@5").
static func env_material(tag: String) -> ShaderMaterial:
	if _mats.has(tag):
		return _mats[tag]
	var kind := tag.get_slice("@", 0)
	var cm := float(tag.get_slice("@", 1)) if tag.contains("@") else 5.0
	var k: Array = ENV_KINDS[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/voxel.gdshader")
	m.set_shader_parameter("voxel_size", cm / 100.0)
	m.set_shader_parameter("grain", k[0])
	m.set_shader_parameter("roughness", k[1])
	m.set_shader_parameter("metallic", k[2])
	m.set_shader_parameter("specular", k[3])
	var em: float = k[4]
	if em == -1.0:
		em = Tuning.f("env.window_emission")
	elif em == -2.0:
		em = Tuning.f("env.lamp_emission")
	elif em == -3.0:
		em = Tuning.f("env.vestibule_glow")
	m.set_shader_parameter("emission", em)
	m.set_shader_parameter("flicker", k[5])
	_mats[tag] = m
	return m


static func _has_model(n: Node, model: String) -> bool:
	if n.name == model:
		return true
	for ch in n.get_children():
		if ch.name == model:
			return true
	return false


## Hides the old visuals by their model's name: never a collider, a torch or a cover piece.
static func _hide_replaced(c: Courtyard) -> void:
	var holders: Array = [c, c.floor_body]
	holders.append_array(c.perimeter)
	for h in holders:
		for ch in (h as Node).get_children():
			if not (ch is Node3D) or ch is CollisionObject3D or ch is CollisionShape3D:
				continue
			for m in REPLACED:
				if _has_model(ch, m):
					(ch as Node3D).visible = false
					break


static func _put(root: Node3D, model: String, at: Vector3, yaw: float) -> Node3D:
	var v := make(model)
	if v == null:
		return null
	root.add_child(v)
	v.position = at
	v.rotation.y = yaw
	return v


static func _art(c: Courtyard, root: Node3D) -> void:
	var sx := Tuning.f("court.size_x_m") * 0.5
	var sz := Tuning.f("court.size_z_m") * 0.5
	_put(root, "env_floor", Vector3.ZERO, 0.0)
	# The walls on the perimeter's frames (the inner face at the model's z = 0, its front +z inward).
	for p: StaticBody3D in c.perimeter:
		var side := absf(p.position.z) > 0.1
		for m in (["env_wall_side", "env_wall_side_top"] if side else ["env_wall_end", "env_wall_end_top"]):
			_put(root, m, p.position, p.rotation.y)
	# The banners on the end walls (z = +-5 along each), swaying.
	var k := 0
	for p: StaticBody3D in c.perimeter:
		if absf(p.position.z) > 0.1:
			continue
		for lx in [-5.0, 5.0]:
			var b := Node3D.new()
			root.add_child(b)
			b.transform = p.transform * Transform3D(Basis(), Vector3(lx, 0, 0))
			var v := make("env_banner")
			if v != null:
				b.add_child(v)
				_sway(v, k)
			k += 1
	# The skyline: near ranges right behind the walls, the mid set (the Great Hall behind B, the Library and its dome behind A,
	# two towers), the far ring.
	var rz := Tuning.f("env.range_side_z_m")
	_put(root, "env_range_side", Vector3(0, 0, -rz), 0.0)
	_put(root, "env_range_side", Vector3(0, 0, rz), PI)
	_put(root, "env_range_end", Vector3(sx + 0.6, 0, 0), -PI / 2.0)
	_put(root, "env_range_end", Vector3(-sx - 0.6, 0, 0), PI / 2.0)
	_put(root, "env_mid_hall", Vector3(sx + 15.0, 0, 0.5), -PI / 2.0)
	_put(root, "env_mid_library", Vector3(-sx - 15.0, 0, -1.0), PI / 2.0)
	_put(root, "env_mid_tower", Vector3(-9.0, 0, -sz - 17.0), 0.3)
	_put(root, "env_mid_tower", Vector3(12.0, 0, sz + 19.0), 1.1)
	var cone := VoxelArt.make("ac_tower")
	if cone != null:
		_glass_for_ember(cone)
		root.add_child(cone)
		cone.position = Vector3(19.0, 0, -sz - 14.0)
		cone.name = "ConeTower"
	_put(root, "env_far", Vector3.ZERO, 0.0)


## The old tower's lit windows were embers (bright, flickering): the dressing's calm window glass instead.
static func _glass_for_ember(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			if sm != null and sm.resource_name.begins_with("ember"):
				mi.set_surface_override_material(i, env_material("glass@" + sm.resource_name.get_slice("@", 1)))
	for ch in n.get_children():
		_glass_for_ember(ch)


static func _sway(n: Node, k: int) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			if sm != null and sm.resource_name.begins_with("cloth"):
				var m := ShaderMaterial.new()
				m.shader = load("res://scripts/ordan/maps/env_sway.gdshader")
				m.set_shader_parameter("voxel_size", 0.05)
				m.set_shader_parameter("amp", Tuning.f("env.banner_amp_m"))
				m.set_shader_parameter("freq", Tuning.f("env.banner_hz") * (0.85 + 0.1 * float(k % 4)))
				m.set_shader_parameter("phase", float(k) * 1.7)
				mi.set_surface_override_material(i, m)
	for ch in n.get_children():
		_sway(ch, k)


# ------------------------------------------------------------------------------------------------ sky, moon, haze

static func _sky_light(c: Courtyard, root: Node3D) -> void:
	for ch in c.get_children():
		if ch is WorldEnvironment:
			var e: Environment = (ch as WorldEnvironment).environment
			var sm := ShaderMaterial.new()
			sm.shader = load("res://scripts/ordan/maps/env_sky.gdshader")
			sm.set_shader_parameter("sky_gain", Tuning.f("env.sky_gain"))
			e.sky.sky_material = sm
			e.sky.radiance_size = Sky.RADIANCE_SIZE_32
			e.ambient_light_energy = Tuning.f("env.ambient_energy")
			e.fog_density = Tuning.f("env.fog_density")
			e.fog_height = Tuning.f("env.fog_height_m")
			e.fog_height_density = Tuning.f("env.fog_height_density")
			e.fog_aerial_perspective = Tuning.f("env.fog_aerial")
			e.fog_light_color = Color(0.10, 0.13, 0.22)
		elif ch is DirectionalLight3D and ch.name == "Moon":
			var moon := ch as DirectionalLight3D
			# Across the duel axis: it shines from +z (over the south wall), its light travelling toward -z.
			moon.rotation = Vector3(deg_to_rad(Tuning.f("env.moon_pitch_deg")), 0.0, 0.0)
			moon.light_energy = Tuning.f("env.moon_energy")
		elif ch is OmniLight3D and ch.name == "FountainLamp":
			(ch as OmniLight3D).light_energy = Tuning.f("env.fountain_lamp_energy")


# ------------------------------------------------------------------------------------------------ the fountain's water

static func _water(c: Courtyard) -> void:
	if c.fountain == null:
		return
	var shader: Shader = load("res://scripts/ordan/maps/env_water.gdshader")
	for ch in c.fountain.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is CylinderMesh:
			var mi := ch as MeshInstance3D
			var m := ShaderMaterial.new()
			m.shader = shader
			m.set_shader_parameter("glow", Tuning.f("env.water_glow"))
			m.set_shader_parameter("rings", 1.0 if mi.position.y < 1.0 else 0.0)
			mi.material_override = m
	# Four thin streams from the upper bowl's lip into the basin (diagonal: symmetric under both mirrors).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wy := Tuning.f("court.water_y_m")
	for k in 4:
		var a := PI / 4.0 + float(k) * PI / 2.0
		var radial := Vector3(cos(a), 0, sin(a))
		var tang := Vector3(-sin(a), 0, cos(a))
		var n := 10
		for crossing in 2:
			var wdir := tang if crossing == 0 else (tang * 0.35 + Vector3.UP * 0.0 + radial * 0.0).normalized()
			var half := 0.035 if crossing == 0 else 0.022
			for i in n:
				var p0 := _stream_point(radial, float(i) / n, wy)
				var p1 := _stream_point(radial, float(i + 1) / n, wy)
				var w0 := wdir * half * (1.0 + 0.4 * float(i) / n)
				var w1 := wdir * half * (1.0 + 0.4 * float(i + 1) / n)
				if crossing == 1:
					var d0 := (p1 - p0).normalized()
					w0 = d0.cross(tang).normalized() * half
					w1 = w0
				var v0 := float(i) / n
				var v1 := float(i + 1) / n
				st.set_uv(Vector2(0, v0)); st.add_vertex(p0 - w0)
				st.set_uv(Vector2(1, v0)); st.add_vertex(p0 + w0)
				st.set_uv(Vector2(1, v1)); st.add_vertex(p1 + w1)
				st.set_uv(Vector2(0, v0)); st.add_vertex(p0 - w0)
				st.set_uv(Vector2(1, v1)); st.add_vertex(p1 + w1)
				st.set_uv(Vector2(0, v1)); st.add_vertex(p1 - w1)
	st.generate_normals()
	var mi2 := MeshInstance3D.new()
	mi2.name = "Streams"
	mi2.mesh = st.commit()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/ordan/maps/env_stream.gdshader")
	mi2.material_override = sm
	mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.fountain.add_child(mi2)


## A stream's path from the upper bowl's lip (r 0.74, y 1.43) falling into the basin (r ~0.95 at the water), t in 0..1.
static func _stream_point(radial: Vector3, t: float, wy: float) -> Vector3:
	var r := 0.74 + 0.22 * t
	var y := 1.43 - (1.43 - wy) * t * t
	return radial * r + Vector3.UP * y


# ------------------------------------------------------------------------------------------------ lights

static func _lights(c: Courtyard, root: Node3D) -> void:
	var torches: Array = []
	for p: StaticBody3D in c.perimeter:
		var end_wall := absf(p.position.z) < 0.1
		for l in p.find_children("*", "OmniLight3D", true, false):
			var ol := l as OmniLight3D
			ol.light_energy = Tuning.f("env.end_torch_energy") if end_wall else Tuning.f("env.torch_energy")
			ol.omni_range = Tuning.f("env.end_torch_range_m") if end_wall else Tuning.f("env.torch_range_m")
			if end_wall:  # (the mount, wall-local x along the wall: out to the outer pilasters, its sign kept)
				var mount := ol.get_parent() as Node3D
				mount.position.x = signf(mount.position.x) * Tuning.f("env.end_torch_z_m")
			ol.light_color = Color(1.0, 0.7, 0.44)  # a touch less orange than the bare court's: warm, not paint on the marble
			ol.shadow_enabled = false
			torches.append(ol)
	# The gate spills: warm light from each gate's lantern onto the edge band, aimed at the middle and down, short of the lane.
	var hz := Tuning.f("court.size_z_m") * 0.5
	for sgn in [-1.0, 1.0]:
		var sp := SpotLight3D.new()
		sp.name = "GateSpill"
		sp.light_color = Color(1.0, 0.7, 0.42)
		sp.light_energy = Tuning.f("env.gate_spill_energy")
		sp.spot_range = Tuning.f("env.gate_spill_range_m")
		sp.spot_angle = Tuning.f("env.gate_spill_angle_deg") * 0.5
		sp.spot_attenuation = 1.2
		sp.shadow_enabled = false
		root.add_child(sp)
		var at := Vector3(0, 2.2, (hz - 0.3) * sgn)
		var down := deg_to_rad(Tuning.f("env.gate_spill_down_deg"))
		var dir := Vector3(0, -sin(down), -cos(down) * sgn)
		sp.transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD), at)
	_dust(root, hz)
	_wizard_key(c, root)
	var fl := Flicker.new()
	fl.name = "TorchFlicker"
	fl.lights = torches
	root.add_child(fl)


## The wizard keys (environment_bar.md gate 4's fallback lever; docs/maps/courtyard_dressing.md light 17): two cool,
## shadowless directional lights along the duel axis, one each way, from env.key_pitch_deg up, that light layer 1 only.
## Everything the courtyard and its dressing draw moves to env.scene_layer first (the wizards, spawned later, their wands
## and spells stay on layer 1), so each foe's front, the side his opponent sees, is lit against his calm, dark backdrop.
## (The doc's single key "along the moon's azimuth" lights only the wizards' sides and tops: measured, it moved the foe's
## median luma 0.14 -> 0.17, not enough.) The pair is symmetric under the half turn and the x mirror by construction.
## Debris a broken prop throws later is on layer 1 too: it catches the keys, which reads fine.
static func _wizard_key(c: Courtyard, root: Node3D) -> void:
	var scene_layer := 1 << (Tuning.i("env.scene_layer") - 1)
	var geo: Array = c.find_children("*", "GeometryInstance3D", true, false)
	geo.append_array(root.find_children("*", "GeometryInstance3D", true, false))
	for g: GeometryInstance3D in geo:
		if g.layers == 1:
			g.layers = scene_layer
	var p := deg_to_rad(Tuning.f("env.key_pitch_deg"))
	for sgn in [1.0, -1.0]:
		var key := DirectionalLight3D.new()
		key.name = "WizardKeyE" if sgn > 0.0 else "WizardKeyW"
		key.light_color = Color(0.9, 0.93, 1.0)
		key.light_energy = Tuning.f("env.key_energy")
		key.shadow_enabled = false
		key.light_cull_mask = 1
		key.transform = Transform3D(Basis.looking_at(Vector3(sgn * cos(p), sin(p), 0.0), Vector3.UP), Vector3.ZERO)
		root.add_child(key)


## Doorway dust: a few motes drifting slowly in each gate's light (2 emitters of env.dust_count; warm-neutral, faint, lit
## by the spill, never glowing; nowhere near the lane).
static func _dust(root: Node3D, hz: float) -> void:
	for sgn in [-1.0, 1.0]:
		var p := GPUParticles3D.new()
		p.name = "GateDust"
		p.amount = Tuning.i("env.dust_count")
		p.lifetime = 9.0
		p.preprocess = 9.0
		p.use_fixed_seed = true
		p.seed = 7 if sgn > 0.0 else 8
		p.visibility_aabb = AABB(Vector3(-1.5, -1.5, -1.5), Vector3(3, 3, 3))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.9, 1.0, 0.5)
		pm.direction = Vector3(0.3, 0.2, 0.0)
		pm.spread = 180.0
		pm.initial_velocity_min = 0.02
		pm.initial_velocity_max = 0.05
		pm.gravity = Vector3(0, -0.004, 0)
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.3
		pm.turbulence_noise_scale = 2.0
		pm.turbulence_influence_min = 0.02
		pm.turbulence_influence_max = 0.05
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 0))
		ramp.add_point(0.2, Color(1, 1, 1, 1))
		ramp.add_point(0.8, Color(1, 1, 1, 1))
		ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
		var gt := GradientTexture1D.new()
		gt.gradient = ramp
		pm.color_ramp = gt
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.006, 0.006)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(0.85, 0.8, 0.7, 0.15)
		m.roughness = 1.0
		q.material = m
		p.draw_pass_1 = q
		root.add_child(p)
		p.position = Vector3(0, 1.3, (hz - 0.7) * sgn)


## Torch flicker (drawn only): each torch's energy +- env.torch_flicker by a slow seeded noise (0.4-1.5 Hz).
class Flicker extends Node:
	var lights: Array = []
	var base: Array = []
	var t := 0.0

	func _ready() -> void:
		for l in lights:
			base.append((l as Light3D).light_energy)
			(l as Light3D).set_meta("base_energy", (l as Light3D).light_energy)

	func _process(dt: float) -> void:
		t += dt
		var a := Tuning.f("env.torch_flicker")
		for i in lights.size():
			var l: Light3D = lights[i]
			if not is_instance_valid(l):
				continue
			var s := float(i) * 1.618
			var n := 0.55 * sin(t * (2.6 + 0.9 * fmod(s, 1.0)) + s * 7.0) + 0.3 * sin(t * (5.1 + 1.7 * fmod(s * 3.1, 1.0)) + s * 3.0) + 0.15 * sin(t * 9.3 + s)
			l.light_energy = float(base[i]) * (1.0 + a * n)
