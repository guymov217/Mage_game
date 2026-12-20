class_name Courtyard
extends Node3D
## The Duelling Courtyard of the Academy at night (docs/DESIGN.md, "חצר הדו-קרבות": a fountain in the centre, marble columns
## and arches; the basic, fair map). Built in code from the ac_* voxel kit (tools/gen_ordan_art.py):
##   - an unbreakable flagstone floor and a perimeter of blind arches with torches (StaticBody3D, never Breakable);
##   - the fountain in the middle, its water an Area3D in the group "water_source" (for douse and steam, later phases);
##   - 4 marble columns and 2 low stone walls as cover: Breakable, each falls in two strong hits (cover.strong_hit_J);
##   - the two spawns 12 m apart facing each other across the fountain (duel.spawn_distance_m);
##   - night light: a cold moon, warm torches, candle-warm light over the fountain (docs/style: night blue, stone, candles).
## Build step 1's debug hook: a left click on a column strikes it (Breakable.struck, debug.click_J); off once a player plays
## (build step 2: Courtyard.play, the magister camera and CasterInput on the first wizard).
## Never creates an Arena, a Match, a Hud or a menu, and plays no crowd.

var headless := true
var columns: Array = []          # Breakable
var low_walls: Array = []        # Breakable
var spawns: Array = []           # Marker3D: A then B
var wizards: Array = []          # Wizard
var matter: Matter               # (phase 3) the state of matter: burning and stone run here (Fire.tick, Stone.tick)
var hits: HitQueue               # (phase 3) spell blows, at most one Fighter.apply_hit per wizard per step
var rules: RoundRules            # a round's end by the body: a head off (decap), both hands off, death (RoundRules)
var knock: Knockback             # every hit pushes, blasts throw; thrown wizards followed (docs/tech/knockback.md)
var training := false            # (phase 3) the training variant: a wooden practice screen stands in the yard (never ranked)
var screens: Array = []          # (phase 3) Breakable wooden screens (the training variant's, or put by tests and probes)
var fountain: StaticBody3D
var water: Area3D
var cam: Camera3D
var floor_body: StaticBody3D
var perimeter: Array = []        # StaticBody3D
var magister: MagisterCam        # the player's camera on the first wizard (build step 2; null until play())
var caster: CasterInput          # and his mouse and keys
var casting: Caster              # and what his strokes cast (build steps 3-4: recognizer + grammar; null until play())
var debug_click := true          # build step 1's click on a column (off once a player draws with the buttons)
var hud: OrdanHud                # the player's mana and focus (build step 7; no text)
var lost_slot := -1              # the wizard whose round is lost ("הפסד באיבוד שתי הידיים"), -1 while it goes on

signal round_lost(slot: int, why: String)


## The default scene (main.gd): the courtyard built under `parent`, with its two duellists.
static func open(parent: Node, headless_: bool) -> Courtyard:
	var c := Courtyard.new()
	parent.add_child(c)
	c.build(headless_)
	c.spawn_duelists()
	c.play()
	return c


## Build step 2: the player takes the first wizard: the magister camera behind and above him, aim, lock, draw, release
## (CasterInput). The buttons are his hands now, so build step 1's debug click is off.
func play() -> void:
	magister = MagisterCam.attach(wizards[0], true)
	caster = CasterInput.attach(wizards[0], magister)
	casting = Caster.attach(caster)
	casting.hands_lost.connect(func(w: Wizard) -> void: lose(w.slot, "hands"))
	hud = OrdanHud.attach(self, casting.pool)
	debug_click = false


## A wizard loses the round (both his hands gone: "שתי ידיים כרותות: הקוסם לא יכול להטיל, והוא מפסיד בסיבוב מיד").
## The rounds and the best of three are a later step's; this records it and tells whoever listens.
func lose(slot: int, why: String) -> void:
	if lost_slot >= 0:
		return
	lost_slot = slot
	round_lost.emit(slot, why)


func build(headless_: bool) -> void:
	headless = headless_
	name = "Courtyard"
	Breakable.quiet = headless
	Wizard.stage(self, headless)
	matter = Matter.attach(self)
	hits = HitQueue.attach(self)
	rules = RoundRules.attach(self)
	knock = Knockback.attach(self)
	Fx.lit_dust = true   # (Ordan's dust is shaded, never glowing: spell_vfx_bible 2.1)
	# (The marks on the ground stay on the floor (Fx.ground_only), never on a wizard lying in a pool.)
	Fx.ground_only = true
	tree_exiting.connect(func() -> void: Fx.ground_only = false)
	_light()
	_floor()
	_perimeter()
	_fountain()
	_cover()
	_spawns()
	if training:
		var sp: Array = Tuning.arr("court.training_screen_at")
		var at := Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
		var to_a := (spawns[0] as Marker3D).position - at
		add_wood_screen(at, atan2(to_a.x, to_a.z))
	_backdrop()
	cam = Camera3D.new()
	cam.name = "Overview"
	cam.fov = 60.0
	add_child(cam)
	cam.position = Vector3(-9.0, 5.5, 9.5)
	cam.look_at(Vector3(0.0, 1.0, 0.0))
	cam.current = true


## The two duellists on their spawns, in the two robes of the style guide.
func spawn_duelists() -> void:
	var a: Marker3D = spawns[0]
	var b: Marker3D = spawns[1]
	wizards.append(Wizard.spawn(self, a.position, b.position, Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff), 0, "ice", "Wizard A", "adept"))
	wizards.append(Wizard.spawn(self, b.position, a.position, Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff), 1, "fire", "Wizard B", "master"))
	for w: Wizard in wizards:
		rules.watch(w)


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
	e.ambient_light_color = Color(0.32, 0.38, 0.62)
	e.ambient_light_energy = Tuning.f("court.ambient_energy")
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.1
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_bloom = 0.05
	e.glow_hdr_threshold = 1.2
	e.fog_enabled = true
	e.fog_light_color = Color(0.05, 0.07, 0.14)
	e.fog_density = 0.012
	e.fog_sky_affect = 0.0
	env_node.environment = e
	add_child(env_node)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = Tuning.f("court.moon_energy")
	moon.shadow_enabled = true
	moon.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-35.0), 0.0)
	add_child(moon)
	var lamp := OmniLight3D.new()
	lamp.name = "FountainLamp"
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = Tuning.f("court.fountain_lamp_energy")
	lamp.omni_range = 6.0
	lamp.position = Vector3(0.0, 2.6, 0.0)
	add_child(lamp)


# ------------------------------------------------------------------------------------------------ the ground and the walls

func _floor() -> void:
	var sx := Tuning.f("court.size_x_m")
	var sz := Tuning.f("court.size_z_m")
	floor_body = StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.collision_layer = VoxelPart.LAYER_WORLD
	floor_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(sx + 8.0, 1.0, sz + 8.0)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	floor_body.add_child(cs)
	add_child(floor_body)
	if not headless:
		var v := VoxelArt.make("ac_floor")
		if v != null:
			floor_body.add_child(v)
			_on_ground_layer(v)
		# Beyond the walls: dark ground, so the horizon is not empty.
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(200, 200)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.06, 0.08)
		m.roughness = 1.0
		pm.material = m
		mi.mesh = pm
		mi.position = Vector3(0, -0.12, 0)
		floor_body.add_child(mi)


## `n` and what is drawn under it on Fx.GROUND_LAYER as well: the marks project onto it (Fx.ground_only).
func _on_ground_layer(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers |= Fx.GROUND_LAYER
	for c in n.get_children():
		_on_ground_layer(c)


func _perimeter() -> void:
	var sx := Tuning.f("court.size_x_m") * 0.5
	var sz := Tuning.f("court.size_z_m") * 0.5
	var h := Tuning.f("court.wall_h_m")
	# (position of the inner face, yaw that turns the model's +z inward, model, length)
	var sides := [
		[Vector3(0, 0, sz), PI, "ac_wall_long", sx * 2.0 + 1.2],
		[Vector3(0, 0, -sz), 0.0, "ac_wall_long", sx * 2.0 + 1.2],
		[Vector3(sx, 0, 0), -PI / 2.0, "ac_wall_short", sz * 2.0],
		[Vector3(-sx, 0, 0), PI / 2.0, "ac_wall_short", sz * 2.0],
	]
	for s in sides:
		var body := StaticBody3D.new()
		body.name = "Perimeter"
		body.collision_layer = VoxelPart.LAYER_WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(s[3]), h, 0.6)
		cs.shape = bs
		cs.position = Vector3(0, h * 0.5, -0.3)
		body.add_child(cs)
		add_child(body)
		body.position = s[0]
		body.rotation.y = s[1]
		perimeter.append(body)
		if not headless:
			var v := VoxelArt.make(String(s[2]))
			if v != null:
				body.add_child(v)
			_torches(body, float(s[3]))


## Torches on the pilasters: every other pilaster (they stand at the bay edges, 2.5 m apart, an arch centred on x = 0).
func _torches(wall: Node3D, length: float) -> void:
	var ty := Tuning.f("court.torch_y_m")
	var x := 3.75
	while x < length * 0.5 - 0.5:
		for sgn in [-1.0, 1.0]:
			var mount := Node3D.new()
			wall.add_child(mount)
			mount.position = Vector3(x * sgn, ty, 0.12)
			var t := VoxelArt.make("ac_torch")
			if t != null:
				mount.add_child(t)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.62, 0.3)
			l.light_energy = Tuning.f("court.torch_energy")
			l.omni_range = Tuning.f("court.torch_range_m")
			l.omni_attenuation = 1.4
			l.position = Vector3(0, 0.5, 0.3)
			mount.add_child(l)
		x += 5.0


func _fountain() -> void:
	var r := Tuning.f("court.fountain_r_m")
	fountain = StaticBody3D.new()
	fountain.name = "Fountain"
	fountain.collision_layer = VoxelPart.LAYER_WORLD
	fountain.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = 0.72
	cs.shape = cyl
	cs.position = Vector3(0, 0.36, 0)
	fountain.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var cyl2 := CylinderShape3D.new()
	cyl2.radius = 0.3
	cyl2.height = 1.7
	cs2.shape = cyl2
	cs2.position = Vector3(0, 0.85, 0)
	fountain.add_child(cs2)
	add_child(fountain)
	water = Area3D.new()
	water.name = "Water"
	water.add_to_group("water_source")
	water.collision_layer = 0
	water.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS
	var wcs := CollisionShape3D.new()
	var wcyl := CylinderShape3D.new()
	wcyl.radius = r - 0.22
	wcyl.height = 0.45
	wcs.shape = wcyl
	wcs.position = Vector3(0, Tuning.f("court.water_y_m") - 0.22, 0)
	water.add_child(wcs)
	add_child(water)
	if headless:
		return
	var v := VoxelArt.make("ac_fountain")
	if v != null:
		fountain.add_child(v)
	# The water: a dark, glossy, slightly see-through surface in the basin and in the upper bowl.
	for spec in [[r - 0.2, Tuning.f("court.water_y_m"), 8], [0.5, 1.4, 16]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(spec[0])
		cm.bottom_radius = float(spec[0])
		cm.height = 0.02
		cm.radial_segments = int(spec[2])
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.05, 0.12, 0.2, 0.78)
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.metallic = 0.3
		wm.roughness = 0.06
		wm.emission_enabled = true
		wm.emission = Color(0.02, 0.06, 0.12)
		cm.material = wm
		mi.mesh = cm
		mi.position = Vector3(0, float(spec[1]), 0)
		mi.rotation.y = PI / 8.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fountain.add_child(mi)


# ------------------------------------------------------------------------------------------------ cover

func _cover() -> void:
	var cx := Tuning.f("court.column_x_m")
	var cz := Tuning.f("court.column_z_m")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Breakable.make(self, "ac_column", "marble", Vector3(sx * cx, 0, sz * cz), 0.0, _cyl(0.32, 4.5), Vector3(0, 2.25, 0), [], {}, not headless, Tuning.f("cover.column_hp_mul"))
			c.name = "Column"
			# (Phase 3: a column goes over whole and lies as cover, on every peer and in tests: FallingShaft.)
			c.topples = 4.5 / 0.64 >= Tuning.f("cover.topple_ratio")
			c.solid_rubble = true
			columns.append(c)
	var wx := Tuning.f("court.low_wall_x_m")
	for sx in [-1.0, 1.0]:
		var w := Breakable.make(self, "ac_low_wall", "stone", Vector3(sx * wx, 0, 0), PI / 2.0, _box(Vector3(3.1, 0.92, 0.6)), Vector3(0, 0.46, 0), [], {}, not headless, Tuning.f("cover.wall_hp_mul"))
		w.name = "LowWall"
		w.topples = 0.92 / 0.6 >= Tuning.f("cover.topple_ratio")
		w.solid_rubble = true
		low_walls.append(w)
	# (Headless too: the rubble is cover on the host, and a cold first fall costs ~0.6 s of shape making in one step.)
	Breakable.warm("ac_column", true)
	Breakable.warm("ac_low_wall", true)


## (Phase 3) A wooden practice screen (ac_wood_screen: library oak, Breakable "wood", 140 hp) standing at `at`, its painted
## face turned by `yaw`. For the training variant, tests and probes; never in the ranked courtyard.
func add_wood_screen(at: Vector3, yaw: float) -> Breakable:
	var b := Breakable.make(self, "ac_wood_screen", "wood", at, yaw, _box(Vector3(2.4, 1.82, 0.16)), Vector3(0, 0.91, 0), [], {}, not headless)
	b.name = "WoodScreen"
	b.solid_rubble = true
	Breakable.warm("ac_wood_screen", true)
	screens.append(b)
	return b


func _spawns() -> void:
	var half := Tuning.f("duel.spawn_distance_m") * 0.5
	for i in 2:
		var m := Marker3D.new()
		m.name = "Spawn" + ("A" if i == 0 else "B")
		var x := -half if i == 0 else half
		m.position = Vector3(x, 0, 0)
		m.rotation.y = atan2(-x, 0.0)    # facing the other spawn (yaw = atan2(d.x, d.z))
		add_child(m)
		spawns.append(m)


## The Academy beyond the walls: a few dark halls and towers with lit windows (ac_backdrop is drawing only).
func _backdrop() -> void:
	if headless:
		return
	for spec in [["ac_tower", Vector3(-14.0, 0, 13.0), 0.3], ["ac_tower", Vector3(15.0, 0, -12.0), 1.2], ["ac_hall", Vector3(2.0, 0, 15.5), 0.0], ["ac_hall", Vector3(-3.0, 0, -15.5), PI], ["ac_hall", Vector3(17.0, 0, 3.0), PI / 2.0], ["ac_hall", Vector3(-17.0, 0, -2.0), -PI / 2.0]]:
		var v := VoxelArt.make(String(spec[0]))
		if v == null:
			continue
		add_child(v)
		v.position = spec[1]
		v.rotation.y = float(spec[2])


# ------------------------------------------------------------------------------------------------ the debug click (build step 1)

## A left click on a column (or a low wall) strikes it where the ray meets it, as hard as debug.click_J.
func _unhandled_input(ev: InputEvent) -> void:
	if debug_click and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var c := get_viewport().get_camera_3d()
		if c != null:
			click_at(c, (ev as InputEventMouseButton).position)


## The click's ray from `camera` through the screen point `mp`; returns the Breakable struck, or null.
func click_at(camera: Camera3D, mp: Vector2) -> Breakable:
	var from := camera.project_ray_origin(mp)
	var dir := camera.project_ray_normal(mp)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * Tuning.f("debug.click_ray_m"), VoxelPart.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	var b = hit.get("collider")
	if b is Breakable and is_instance_valid(b) and not (b as Breakable).broken:
		(b as Breakable).struck(hit.position, Tuning.f("debug.click_J"), dir)
		return b
	return null


static func _box(sz: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = sz
	return b


static func _cyl(r: float, h: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	return c
