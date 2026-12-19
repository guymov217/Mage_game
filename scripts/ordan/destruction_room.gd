class_name DestructionRoom
extends Node3D
## The destruction test room (docs/tech/destruction.md section 17): the system's proving ground and the critic's stage,
## never ranked. Interior 14 x 10 m (x -7..7, z -5..5, north is -z), at night (the courtyard's palette: a moon, torches
## riding on wall stones, a lantern under the gallery, a dim fill behind the outer wall). EVERYTHING in it breaks: it is
## one structure asset (art/voxel/dr_room_blocks.json, tools/gen_masonry_art.py) of 1379 sleeping Breakables in one
## support graph (Structure): a load-bearing wall with a window and an arch, two marble columns under a lintel and a
## frieze, a balustraded stair to a landing on piers, a statue on a plinth, a fountain (its water spills when the basin
## breaks), a wooden gallery floor (a through-layer) on joists and corbels with a bench on it and a lantern hanging under
## it, the outer walls with a corridor, its ceiling slabs and a door behind the north one, earth banks behind the rest,
## the floor's tiles over the bedrock, and the academy ward around it all.
## Same public face as Courtyard: open, build, spawn_duelists, play, wizards, spawns, matter, hits, cam.
## Opened by ORDAN_MAP=destruction_room (scripts/main.gd); probed by tests/destruction_room.gd.

const ASSET := "dr_room"

var headless := true
var spawns: Array = []           # Marker3D: A then B
var wizards: Array = []          # Wizard
var matter: Matter
var hits: HitQueue
var structure: Structure
var asset: Dictionary = {}
var ward: AcademyWard
var bedrock: FloorLayer
var water: Area3D
var water_mesh: MeshInstance3D
var pool_mesh: MeshInstance3D
var spilled := false
var spill_t := -1.0
var cam: Camera3D
var magister: MagisterCam
var caster: CasterInput
var build_ms := 0.0
var _basin: Array = []           # node ids of the basin's segments and floor


static func open(parent: Node, headless_: bool) -> DestructionRoom:
	var r := DestructionRoom.new()
	parent.add_child(r)
	r.build(headless_)
	r.spawn_duelists()
	r.play()
	return r


func play() -> void:
	magister = MagisterCam.attach(wizards[0], true)
	caster = CasterInput.attach(wizards[0], magister)


func build(headless_: bool) -> void:
	var t0 := Time.get_ticks_usec()
	headless = headless_
	name = "DestructionRoom"
	Breakable.quiet = headless
	Wizard.stage(self, headless)
	matter = Matter.attach(self)
	hits = HitQueue.attach(self)
	if not headless:
		_light()
	structure = Structure.attach(self, not headless)
	asset = Masonry.place(self, ASSET, structure, not headless)
	var floating := structure.finalize()
	if not floating.is_empty():
		push_error("DestructionRoom: %d blocks float at build" % floating.size())
	var ws: Dictionary = asset.ward
	bedrock = FloorLayer.build(self, Rect2(float(ws.x0) - 1.0, float(ws.z0) - 1.0, float(ws.x1) - float(ws.x0) + 2.0, float(ws.z1) - float(ws.z0) + 2.0), float(asset.bedrock_y), not headless)
	var wbox := ws.duplicate()
	wbox["floor_y"] = float(asset.bedrock_y)
	ward = AcademyWard.build(self, wbox, not headless)
	_riders()
	_water()
	_spawns()
	cam = Camera3D.new()
	cam.name = "Overview"
	cam.fov = 60.0
	add_child(cam)
	cam.position = Vector3(0.0, 6.5, 12.5)
	cam.look_at(Vector3(-0.5, 1.2, -1.5))
	cam.current = true
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0


func spawn_duelists() -> void:
	var a: Marker3D = spawns[0]
	var b: Marker3D = spawns[1]
	var look := Vector3(0, 0, -6)
	wizards.append(Wizard.spawn(self, a.position, a.position + look, Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "ice", "Wizard A", "adept"))
	wizards.append(Wizard.spawn(self, b.position, b.position + look, Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "fire", "Wizard B", "master"))
	ward.wizards = wizards


## The node ids of an element of the room (asset "elements": north_wall, wall_L, C1, statue, ...).
func ids(tag: String) -> Array:
	var out := []
	var base: int = int((asset.ids as Array)[0]) if not (asset.ids as Array).is_empty() else 0
	for i in (asset.elements as Dictionary).get(tag, []):
		out.append(base + int(i))
	return out


## The Breakable of node `n` (null once gone).
func block(n: int) -> Breakable:
	if n < 0 or n >= structure.blocks.size():
		return null
	var b = structure.blocks[n]
	return b if b is Breakable and is_instance_valid(b) else null


# ------------------------------------------------------------------------------------------------ light

func _light() -> void:
	var env_node := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.012, 0.018, 0.05)
	sm.sky_horizon_color = Color(0.06, 0.075, 0.14)
	sm.ground_bottom_color = Color(0.01, 0.012, 0.02)
	sm.ground_horizon_color = Color(0.06, 0.075, 0.14)
	sm.sun_angle_max = 2.0
	sm.sun_curve = 0.05
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.36, 0.4, 0.6)
	e.ambient_light_energy = Tuning.f("room.ambient_energy")
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.15
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.2
	e.fog_enabled = true
	e.fog_light_color = Color(0.05, 0.07, 0.14)
	e.fog_density = 0.008
	e.fog_sky_affect = 0.0
	env_node.environment = e
	add_child(env_node)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = Tuning.f("room.moon_energy")
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 40.0
	moon.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(-28.0), 0.0)
	add_child(moon)


## Torches on wall stones, fill lights under the corridor's ceiling slabs, the lantern's light: riders on their blocks.
func _riders() -> void:
	if headless:
		return
	var base: int = int((asset.ids as Array)[0])
	for r: Dictionary in asset.get("riders", []):
		var b := block(base + int(r.block))
		if b == null:
			continue
		var at := Vector3(float(r.at[0]), float(r.at[1]), float(r.at[2]))
		var n := Node3D.new()
		n.name = "Rider_" + String(r.kind)
		match String(r.kind):
			"torch":
				var t := VoxelArt.make("ac_torch")
				if t != null:
					n.add_child(t)
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.62, 0.3)
				l.light_energy = Tuning.f("room.torch_energy")
				l.omni_range = Tuning.f("room.torch_range_m")
				l.omni_attenuation = 1.4
				l.position = Vector3(0, 0.5, 0.3)
				n.add_child(l)
			"fill_light":
				var l2 := OmniLight3D.new()
				l2.light_color = Color(1.0, 0.75, 0.5)
				l2.light_energy = Tuning.f("room.fill_energy")
				l2.omni_range = Tuning.f("room.torch_range_m")
				n.add_child(l2)
		Riders.attach(b, n, at, float(r.yaw))
	# The lantern's own light rides on it.
	for bd: Dictionary in asset.blocks:
		for rr: Dictionary in bd.get("riders", []):
			if String(rr.kind) != "lantern_light":
				continue
			var lb := block(base + int(bd.id))
			if lb == null:
				continue
			var l3 := OmniLight3D.new()
			l3.name = "LanternLight"
			l3.light_color = Color(1.0, 0.7, 0.4)
			l3.light_energy = Tuning.f("room.lantern_energy")
			l3.omni_range = Tuning.f("room.torch_range_m") * 0.7
			Riders.attach(lb, l3, lb.global_position, 0.0)


# ------------------------------------------------------------------------------------------------ the fountain's water

func _water() -> void:
	var w: Dictionary = asset.water
	var c := Vector3(float(w.centre[0]), float(w.centre[1]), float(w.centre[2]))
	water = Area3D.new()
	water.name = "Water"
	water.add_to_group("water_source")
	water.collision_layer = SpellLayers.LAYER_SPELL
	water.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = float(w.basin_r)
	cy.height = float(w.basin_y)
	cs.shape = cy
	water.add_child(cs)
	add_child(water)
	water.global_position = c + Vector3(0, float(w.basin_y) * 0.5, 0)
	if not headless:
		water_mesh = MeshInstance3D.new()
		water_mesh.name = "WaterSurface"
		var cm := CylinderMesh.new()
		cm.top_radius = float(w.basin_r)
		cm.bottom_radius = float(w.basin_r)
		cm.height = 0.02
		cm.radial_segments = 32
		water_mesh.mesh = cm
		water_mesh.material_override = _water_mat()
		add_child(water_mesh)
		water_mesh.global_position = c + Vector3(0, float(w.basin_y) - 0.04, 0)
		var bowl := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = float(w.bowl_r)
		bm.bottom_radius = float(w.bowl_r)
		bm.height = 0.02
		bowl.mesh = bm
		bowl.material_override = _water_mat()
		water_mesh.add_child(bowl)
		bowl.position = Vector3(0, float(w.bowl_y) - float(w.basin_y), 0)
	for tag in ["fountain_basin", "fountain_floor"]:
		_basin.append_array(ids(tag))


static func _water_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.26, 0.34, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.9
	return m


## The basin broken: the water spills into a shallow pool on the floor (masonry.pool_r_m over masonry.pool_spread_s); the
## pool is still a water_source (douse, steam), within reach of both spawns.
func _spill() -> void:
	spilled = true
	spill_t = 0.0
	var w: Dictionary = asset.water
	var c := Vector3(float(w.centre[0]), 0.0, float(w.centre[2]))
	var cy := (water.get_child(0) as CollisionShape3D).shape as CylinderShape3D
	cy.radius = Tuning.f("masonry.pool_r_m")
	cy.height = 0.1
	water.global_position = c + Vector3(0, 0.05, 0)
	if headless:
		return
	if is_instance_valid(water_mesh):
		var tw := create_tween()
		tw.tween_property(water_mesh, "position:y", 0.02, Tuning.f("masonry.pool_spread_s") * 0.5)
	pool_mesh = MeshInstance3D.new()
	pool_mesh.name = "Pool"
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.01
	cm.radial_segments = 40
	pool_mesh.mesh = cm
	pool_mesh.material_override = _water_mat()
	add_child(pool_mesh)
	pool_mesh.global_position = c + Vector3(0, 0.012, 0)
	pool_mesh.scale = Vector3(0.05, 1.0, 0.05)
	var r := Tuning.f("masonry.pool_r_m")
	var tw2 := create_tween()
	tw2.tween_property(pool_mesh, "scale", Vector3(r, 1.0, r), Tuning.f("masonry.pool_spread_s")).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if Fx.current != null:
		for k in 6:
			var a := TAU * float(k) / 6.0
			Fx.current.burst("spurt", c + Vector3(cos(a), 0.4, sin(a)) * 0.8, 24, Vector3(cos(a), 0.3, sin(a)), 0.8, Color(0.55, 0.7, 0.85, 0.8))


func _physics_process(_dt: float) -> void:
	if spilled or structure == null:
		return
	for n in _basin:
		if structure.state[n] != Structure.SLEEP:
			_spill()
			return


# ------------------------------------------------------------------------------------------------ spawns

func _spawns() -> void:
	var sp: Array = asset.spawns
	for i in 2:
		var m := Marker3D.new()
		m.name = "Spawn" + ("A" if i == 0 else "B")
		m.position = Vector3(float(sp[i][0]), float(sp[i][1]), float(sp[i][2]))
		m.rotation.y = PI   # facing -z (north): the room is a stage, not a duel lane
		add_child(m)
		spawns.append(m)
