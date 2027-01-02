class_name GreatLibrary
extends Node3D
## The Great Library, the second map (docs/DESIGN.md "המפות": wooden shelves and paper that burn fast, balconies and
## ladders, books that can be animated; ranked; favours fire and animation. Art direction: docs/maps/great_library.md).
## A tall reading hall at night: a stone nave between two arcades, wooden galleries of books over the aisles, a barrel
## vault, the moon through the north clerestory, three iron chandeliers, a stone cistern of rainwater in the middle.
## The same public face as Courtyard (open, build, spawn_duelists, play; spawns, wizards, water, cam, magister, caster,
## cover, floor_body), so the wizards, the camera and the casting run in it unchanged.
##
## The PvP rules ("כללי בניית מפות ל-PvP", tests/test_map_library.gd):
##   - a water source: the cistern's water, an Area3D in group "water_source", equidistant from both spawns;
##   - 6 cover pieces (2 reading tables off the meridian, 4 tall bookcases), Breakable "wood" x lib.cover_hp_mul: each survives one strong
##     hit (cover.strong_hit_J) and falls on the second; a bookcase hit once LEANS away from the blow (its collider too),
##     trickles dust and creaks: the hazard marked in colour and sound (group "hazard");
##   - no hiding place: the aisles are closed by a 1 m stone parapet; only the cover hides a wizard;
##   - everything breaks (docs/tech/destruction.md): the hall's stone - flagstones, walls, piers, parapets, arcades, the
##     galleries, the vaults, the spiral stairs and the cistern's kerb - is the structure asset "lib_hall"
##     (tools/slice_map_art.py: the approved art sliced into sleeping Breakable blocks in one support graph), over the
##     bedrock (FloorLayer, never breaks: a crater is one flagstone deep); the arena bound is the academy's ward;
##   - symmetric spawns 12 m apart (duel.spawn_distance_m); every collider and Breakable has its point-symmetric twin.
## The standard two-seat rules are above. A group enters from sheltered corners and can flank the cistern.
## Everything wooden is Breakable "wood" in group "flammable", meta "burn_mul" (lib.paper_burn_mul where it holds books
## or paper) for p3's PropFire. Book chunks are tagged `_bk`; 24 loose books (32 in a group) are Marker3D in group "animatable_book".
## Headless builds the same colliders and Breakables in the same order; only drawing (models, lights' motion, water,
## glass, shafts, dust) is skipped.

const SHADERS := "res://scripts/ordan/maps/"
## Candle light, desaturated (HSV saturation about 0.28): lit stone and wood stay under the bar's 0.45 (gate 6), so a
## fire trace still stands out against them. The key lamps are paler still.
const CANDLE := Color(1.0, 0.85, 0.72)
const KEY := Color(1.0, 0.88, 0.78)
const MAP_LAYER := 2             # the map's drawing (visual layer 2); the wizards stay on layer 1

## The overview (a high three-quarter from inside the south-west gallery corner, pitched about -15 degrees): the vault,
## the galleries, the chandeliers and both spawns read as layers.
const OVERVIEW_EYE := Vector3(-9.0, 4.8, 4.8)
const OVERVIEW_LOOK := Vector3(1.0, 1.6, -1.5)

var headless := true
var seats := 2
var open_arena := false
var spawns: Array = []           # Marker3D in seat order
var wizards: Array = []          # Wizard
var trial_room := false          # Chapter one, one apprentice facing the cleared nave
var water: Area3D
var cistern: Node3D              # the cistern's water holder (its kerb stones are the structure's "cistern" element)
var cam: Camera3D
var floor_body: StaticBody3D     # the bedrock (FloorLayer)
var magister: MagisterCam
var caster: CasterInput
var debug_click := true
var cover: Array = []            # Breakable: tables followed by bookcases
var tables: Array = []
var cases: Array = []
var props: Array = []            # every Breakable of the map, in build order (cover first)
var nave_props: Array[Breakable] = []   # Group-only equipment inside the walkable hall
var statics: Array = []          # every StaticBody3D of the map that is not a Breakable (the bedrock only)
var lights: Array = []           # Light3D (the moon first)
var books: Array = []            # Marker3D, group "animatable_book"
var emitters: Array = []         # CPUParticles3D (dust)
var leaned := {}                 # bookcase -> the lean's sign (it leaned once)
var dressing: Node3D             # all the drawing (null when headless)
var _flicker: Array = []         # [light, base energy, phase]
var _chandeliers: Array = []
var _sconces: Array = []         # Node3D: the pier sconces (riders on their pier stones)
var _riding: Array = []          # [Node3D, anchor point, element tags, light name or ""]: the rest of the drawn dressing,
                                 # riders on the block that holds it (everything breaks: nothing floats when its stone goes)
var _creak_t := 0.0
var _t := 0.0
var _keys: Array = []         # OmniLight3D, in seat order
static var warm_chunks := true  # Breakable.warm for every chunked model at build (a probe that breaks nothing skips it)
var robe_override: Array = []    # [Color, Color]: both robes given (the probe's fairness check dresses both alike)
var masonry: Array = []          # Breakable: the structure's blocks, in node order
var structure: Structure
var asset: Dictionary
var ward: AcademyWard
const ASSET := "lib_hall"


## The library built under `parent`, with its two duellists and the player on the first.
static func open(parent: Node, headless_: bool) -> GreatLibrary:
	var g := GreatLibrary.new()
	parent.add_child(g)
	g.build(headless_)
	g.spawn_duelists()
	g.play()
	if not headless_:
		OrdanScore.attach(g, "library", g.wizards, g.cover).begin()
	return g


func play() -> void:
	magister = MagisterCam.attach(wizards[0], true)
	caster = CasterInput.attach(wizards[0], magister)
	debug_click = false


## A LibraryDuel already has one combat stage. Keep this node responsible
## for exactly the same scenery, breakable order and hazards in both modes.
func build(headless_: bool, stage_wizards := true) -> void:
	headless = headless_
	name = "GreatLibrary"
	Breakable.quiet = headless
	if stage_wizards:
		Wizard.stage(self, headless)
	else:
		debug_click = false
		set_process_unhandled_input(false)
	if not headless:
		dressing = Node3D.new()
		dressing.name = "Dressing"
		add_child(dressing)
	_light()
	_floor()
	_structure()
	if not trial_room:
		_cistern()
	_cover()
	_shelves()
	_aisles()
	if seats == 2:
		place_spawns()
	_loose_books()
	if not headless:
		_dressing()
		_sconce_riders()
		_atmosphere()
		_map_layer(self)
	# The keys illuminate layer 1 only. Attach them after the scenery
	# leaves that layer, so Forward+ never pairs a key with the hall.
	for key: OmniLight3D in _keys:
		add_child(key)
	cam = Camera3D.new()
	cam.name = "Overview"
	cam.fov = 60.0
	add_child(cam)
	cam.position = OVERVIEW_EYE
	cam.look_at(OVERVIEW_LOOK)
	cam.current = true


func spawn_duelists() -> void:
	var a: Marker3D = spawns[0]
	var b: Marker3D = spawns[1]
	var ra := Color.hex(Tuning.i("look.robe_a_hex") << 8 | 0xff)
	var rb := Color.hex(Tuning.i("look.robe_b_hex") << 8 | 0xff)
	if robe_override.size() == 2:
		ra = robe_override[0]
		rb = robe_override[1]
	wizards.append(Wizard.spawn(self, a.position, b.position, ra, 0, "ice", "Wizard A", "adept"))
	wizards.append(Wizard.spawn(self, b.position, a.position, rb, 1, "fire", "Wizard B", "master"))
	light_duelists(wizards)


## A match uses the actual net looks. Light the robes those wizards
## wear, while the standalone room can still override both probe colours.
func light_duelists(players: Array) -> void:
	wizards = players
	_key_energies(players.map(func(w: Wizard): return w.robe))


# ------------------------------------------------------------------------------------------------ light

func _light() -> void:
	var env_node := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.012, 0.025)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Cool ambient (Color(0.42, 0.47, 0.6)): what the candles do not reach goes blue, not brown (style guide: night blue,
	# stone, candle light; magic the only saturated thing).
	e.ambient_light_color = Color(0.42, 0.47, 0.6)
	e.ambient_light_energy = Tuning.f("lib.ambient_energy")
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.1
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_bloom = 0.03
	e.glow_hdr_threshold = 1.3
	e.fog_enabled = true
	e.fog_light_color = Color(0.07, 0.07, 0.08)
	e.fog_density = 0.012
	e.fog_height = 5.0
	e.fog_height_density = -0.06
	e.fog_sky_affect = 0.0
	env_node.environment = e
	add_child(env_node)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.78, 0.83, 0.96)   # (nearly neutral: the window pools stay grey-blue, never lavender)
	moon.light_energy = Tuning.f("lib.moon_energy")
	moon.shadow_enabled = true
	moon.light_angular_distance = Tuning.f("lib.moon_soft_deg")
	moon.shadow_blur = 1.5
	moon.directional_shadow_max_distance = 45.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# Shining from the -z side (the north clerestory) toward +z, perpendicular to the duel axis: fair to both duellists.
	moon.rotation = Vector3(deg_to_rad(Tuning.f("lib.moon_pitch_deg")), PI, 0.0)
	add_child(moon)
	lights.append(moon)
	_key_lights()
	if trial_room:
		# Warm light beneath the centre chandelier separates ink from the dark floor.
		_omni("LessonFill", Vector3(-1.5, 3.0, 0), CANDLE, Tuning.f("court.trial_fill_energy"), Tuning.f("lib.chandelier_range_m"), 1.0)
	var cy := Tuning.f("lib.chandelier_y_m")
	var cx := Tuning.f("lib.chandelier_x_m")
	for x in [0.0, -cx, cx]:
		_omni("Chandelier", Vector3(x, cy - 0.15, 0.0), CANDLE, Tuning.f("lib.chandelier_energy"), Tuning.f("lib.chandelier_range_m"), 1.1)
	# The eight pier sconces are emissive flames only; four shared fills light their pools (point- and mirror-symmetric).
	var zf := Tuning.f("lib.nave_half_z_m")
	for px in [-6.0, 6.0]:
		for sz in [-1.0, 1.0]:
			_omni("CandleFill", Vector3(px, 2.4, sz * (zf + 0.2)), CANDLE, Tuning.f("lib.fill_energy"), Tuning.f("lib.fill_range_m"), 1.3)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_omni("Lantern", Vector3(sx * 4.5, 2.7, sz * 7.9), CANDLE, Tuning.f("lib.lantern_energy"), Tuning.f("lib.lantern_range_m"), 1.5)


## The wizards' key (docs/maps/great_library.md, gate 4's fallback; docs/style: readability before beauty): one soft
## lamp in front of each spawn, toward the centre, that lights ONLY what is on visual layer 1 (the wizards; the map's
## drawing is on MAP_LAYER): the duellist on that spawn is lit on his front, the side his foe sees, and his own camera
## behind him sees his back unlit. Point- and mirror-symmetric (fair); it reaches no further than the spawn's end of
## the hall. No shadow. When drawn it follows its duellist (_follow_keys): always key_ahead_m in front of him, toward
## his foe, so a wizard who walks off his spawn stays lit the same way (both the same: fair).
func _key_lights() -> void:
	for point: Vector3 in _start_points():
		if trial_room and not _keys.is_empty():
			break
		var k := OmniLight3D.new()
		k.name = "WizardKey"
		k.light_color = KEY
		k.light_energy = Tuning.f("lib.key_energy")
		k.omni_range = Tuning.f("lib.key_range_m")
		k.omni_attenuation = 1.0
		k.light_cull_mask = 1 | WizardLook.LargeHand.LAYER
		k.shadow_enabled = false
		k.light_specular = 0.15
		k.position = point - point.normalized() * Tuning.f("lib.key_ahead_m") + Vector3.UP * Tuning.f("lib.key_y_m")
		lights.append(k)
		_keys.append(k)


## Each key lamp's energy by its duellist's robe (lib.key_robe_comp): a darker robe gets a brighter key, so both foes
## separate from the hall alike (gate 5, fair light). Called by spawn_duelists.
func _key_energies(robes: Array) -> void:
	var lum := []
	var mean := 0.0
	for c: Color in robes:
		var linear := c.srgb_to_linear()
		var l := maxf(0.002, 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b)
		lum.append(l)
		mean += l
	mean /= float(lum.size())
	for i in lum.size():
		var k: OmniLight3D = _keys[i]
		k.light_energy = Tuning.f("lib.key_energy") * pow(mean / float(lum[i]), Tuning.f("lib.key_robe_comp"))


func _follow_keys() -> void:
	if wizards.size() != _keys.size():
		return
	for i in wizards.size():
		var me: Wizard = wizards[i]
		if not is_instance_valid(me):
			continue
		var p := _torso(me)
		# In a group each robe has its own gentle key ahead of the face.
		var d := Vector3(sin(me.face_yaw), 0, cos(me.face_yaw))
		if wizards.size() == 2:
			var foe: Wizard = wizards[1 - i]
			if not is_instance_valid(foe):
				continue
			d = _torso(foe) - p
			d.y = 0.0
		if d.length() < 0.01:
			continue
		var k: OmniLight3D = _keys[i]
		var at := p + d.normalized() * Tuning.f("lib.key_ahead_m")
		k.global_position = Vector3(at.x, Tuning.f("lib.key_y_m"), at.z)


func _torso(w: Wizard) -> Vector3:
	return w.f.torso.global_position if w.f != null and w.f.torso != null else w.global_position


## Everything the map draws on MAP_LAYER (not layer 1): the wizards' key lights pass it by.
func _map_layer(n: Node) -> void:
	if n is VisualInstance3D and not (n is Light3D):
		(n as VisualInstance3D).layers = MAP_LAYER
	for c in n.get_children():
		_map_layer(c)


func _omni(nm: String, at: Vector3, col: Color, energy: float, rng: float, att: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = nm
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = att
	l.shadow_enabled = false
	l.position = at
	add_child(l)
	lights.append(l)
	_flicker.append([l, energy, float(lights.size()) * 1.7])
	return l


# ------------------------------------------------------------------------------------------------ the shell (it breaks)

## The bedrock under the whole ward (never breaks; a crater is at most one flagstone deep). The flagstones are the
## structure's "floor" element.
func _floor() -> void:
	var wd: Dictionary = (Masonry.load_asset(ASSET) as Dictionary).get("ward", {})
	var top := Tuning.f("lib.bedrock_y_m")
	var r := Rect2(float(wd.get("x0", -12.6)) - 1.0, float(wd.get("z0", -10.6)) - 1.0, 0.0, 0.0)
	r.end = Vector2(float(wd.get("x1", 12.6)) + 1.0, float(wd.get("z1", 10.6)) + 1.0)
	floor_body = FloorLayer.build(self, r, top, not headless)
	floor_body.name = "Floor"
	floor_body.set_meta("structure", "bedrock")
	floor_body.set_meta("breaks", "never")
	statics.append(floor_body)


## The hall's structure (docs/tech/destruction.md section 18): every flagstone, wall stone, pier, parapet, arcade and
## gallery stone, vault course, stair step and kerb stone, sleeping in one support graph; the academy's ward around it.
func _structure() -> void:
	structure = Structure.attach(self, not headless)
	asset = Masonry.place(self, ASSET, structure, not headless)
	var floating := structure.finalize()
	if not floating.is_empty():
		push_error("GreatLibrary: %d blocks float at build" % floating.size())
	if trial_room:
		_clear_cistern()
	for b in structure.blocks:
		if b is Breakable:
			masonry.append(b)
	var wd: Dictionary = (asset.get("ward", {}) as Dictionary).duplicate()
	wd["floor_y"] = Tuning.f("lib.bedrock_y_m")
	ward = AcademyWard.build(self, wd, not headless)


## Remove the ring and both spouts silently, like Courtyard._clear_fountain.
## Retire every stone before notifying dependants so no spout starts to
## collapse during setup. The original flagstones already span the basin.
func _clear_cistern() -> void:
	var ring := ids("cistern")
	var stones: Array[Breakable] = []
	for n: int in ring:
		stones.append(block(n))
		structure.gone(n)
	for n: int in ring:
		structure.lost(n, Structure.CAUSE_AWAY)
	for b: Breakable in stones:
		if is_instance_valid(b):
			Breakable.all.erase(b)
			b.free()


## The node ids of an element ("floor", "north_wall", "north_arcade", "north_vault", "cistern", "spiral_0", ...).
func ids(tag: String) -> Array:
	var out := []
	for i in (asset.get("elements", {}) as Dictionary).get(tag, []):
		out.append(int((asset.ids as Array)[int(i)]))
	return out


## The Breakable of node `n` (null once gone).
func block(n: int) -> Breakable:
	if structure == null or n < 0 or n >= structure.blocks.size():
		return null
	var b = structure.blocks[n]
	return b if b is Breakable and is_instance_valid(b) else null


## The block at (or nearest) `p` among `tags`' blocks (a rider's anchor).
func block_at(p: Vector3, tags: Array) -> Breakable:
	var best: Breakable = null
	var bd := INF
	for tg in tags:
		for n in ids(tg):
			var b := block(n)
			if b == null:
				continue
			var box: AABB = b.global_transform * b.local_box
			var d := 0.0 if box.grow(0.02).has_point(p) else box.get_center().distance_to(p)
			if d < bd or (d == bd and best != null and b.node < best.node):
				bd = d
				best = b
	return best


func _cistern() -> void:
	# (The kerb and the spouts are the structure's "cistern" element: its stones break. This holds the water.)
	cistern = Node3D.new()
	cistern.name = "Cistern"
	add_child(cistern)
	water = Area3D.new()
	water.name = "Water"
	water.add_to_group("water_source")
	water.collision_layer = 0
	water.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS
	var wcs := CollisionShape3D.new()
	wcs.shape = _cyl(Tuning.f("lib.water_r_m"), 0.35)
	wcs.position = Vector3(0, Tuning.f("lib.water_y_m") - 0.175, 0)
	water.add_child(wcs)
	add_child(water)


# ------------------------------------------------------------------------------------------------ what breaks and burns

## A wooden Breakable of the map: group "flammable", its burn multiplier (paper burns fast), and its twin through the
## centre made right after it by the callers (point symmetry).
func _wood(model: String, at: Vector3, yaw: float, shape: Shape3D, shape_at: Vector3, hp_mul: float, paper: bool) -> Breakable:
	var b := Breakable.make(self, model, "wood", at, yaw, shape, shape_at, [], {}, not headless, hp_mul)
	b.add_to_group("flammable")
	b.set_meta("burn_mul", Tuning.f("lib.paper_burn_mul") if paper else 1.0)
	b.set_meta("material", "paper" if paper else "wood")
	props.append(b)
	if b.visual != null and not (model in ["lib_table", "lib_bookcase"]):
		_no_shadow(b.visual)   # (out of the moon's way: the shadow passes skip them)
	return b


func _table(at: Vector3, yaw: float) -> void:
	var t := _wood("lib_table", at, yaw, _box(Vector3(1.0, 1.0, 2.8)), Vector3(0, 0.5, 0),
		Tuning.f("lib.cover_hp_mul"), true)
	t.name = "Table"
	t.broke.connect(_on_table_broke)
	tables.append(t)
	cover.append(t)


const CASE_SIZE := Vector3(2.4, 2.7, 0.6)


func _case(at: Vector3, yaw: float) -> void:
	var c := _wood("lib_bookcase", at, yaw, _box(CASE_SIZE), Vector3.UP * (0.5 * CASE_SIZE.y),
		Tuning.f("lib.cover_hp_mul"), true)
	c.name = "Bookcase"
	c.hit.connect(_on_case_hit)
	cases.append(c)
	cover.append(c)


func _cover() -> void:
	var cx := Tuning.f("lib.case_x_m")
	if trial_room:
		# Reading desks between the stacks, parallel to each side gallery.
		# Keep their books and breakable cover out of the entire practice lane.
		var edge := Tuning.f("lib.nave_half_z_m") - 0.9
		for side in [-1.0, 1.0]:
			_table(Vector3(0, 0, side * edge), side * PI * 0.5)
			for x in [-cx, cx]:
				_case(Vector3(x, 0, side * edge), 0.0 if side < 0 else PI)
	elif seats > 2:
		_group_cover(cx)
	else:
		var tx := Tuning.f("lib.table_x_m")
		var tz := Tuning.f("lib.table_z_m")
		for sx in [-1.0, 1.0]:
			# The duel leaves the opponent visible and low cover a strafe away.
			_table(Vector3(sx * tx, 0, -sx * tz), 0.0 if sx < 0.0 else PI)
		var cz := Tuning.f("lib.case_z_m")
		for p in [Vector3(-cx, 0, -cz), Vector3(cx, 0, cz), Vector3(cx, 0, -cz), Vector3(-cx, 0, cz)]:
			_case(p, 0.0 if p.z < 0.0 else PI)
	if warm_chunks:
		Breakable.warm("lib_table")
		Breakable.warm("lib_bookcase")


## Two routes around each tall screen. The outer galleries flank both
## desks. The inner route leads between a desk and the cistern. At each
## end a divider blocks fire between neighbors on the same short side.
## Trios split that divider behind the line. The anchor gets a clear
## lane over the cistern and both wings can step inside their case.
func _group_cover(cx: float) -> void:
	var end := Tuning.f("lib.party_spawn_x_m")
	var cz := Tuning.f("lib.party_case_z_m")
	var tz := _desk_z()
	for z in [-tz, tz]:
		_table(Vector3(0, 0, z), signf(z) * PI * 0.5)
	for sx in [-1.0, 1.0]:
		if seats == 3 and sx < 0.0:
			# A single west player has two exits before the longer rows
			# of shelves. The first pull cannot reach the forward case.
			_case(Vector3(-cx, 0, 0), -PI * 0.5)
			for z in [-tz, tz]:
				_case(Vector3(-end, 0, z), 0.0 if z < 0.0 else PI)
		else:
			for z in [-cz, cz]:
				_case(Vector3(sx * cx, 0, z), sx * PI * 0.5)
			if _split_dividers():
				for side in [-1.0, 1.0]:
					_case(_trio_divider(sx, side), 0.0 if side > 0.0 else PI)
			else:
				_case(Vector3(sx * end, 0, 0), 0.0 if sx < 0.0 else PI)


func _split_dividers() -> bool:
	return seats >= 7 if open_arena else seats == 6


func _desk_z() -> float:
	return Tuning.f("lib.open_desk_z_m" if open_arena and seats > 4 else "lib.party_table_z_m")


func _trio_divider(sx: float, side: float) -> Vector3:
	return Vector3(sx * (Tuning.f("lib.party_spawn_x_m") + CASE_SIZE.x * 0.5), 0,
		side * Tuning.f("lib.party_spawn_z_m") * 0.5)


## The galleries' balustrades, the aisle wall shelves (ground and gallery level) and the end-wall shelves.
func _shelves() -> void:
	var hz := Tuning.f("lib.size_z_m") * 0.5
	var hx := Tuning.f("lib.size_x_m") * 0.5
	var az := Tuning.f("lib.arcade_z_m")
	var gy := Tuning.f("lib.gallery_y_m")
	for x in [-4.5, 4.5]:
		for sz in [-1.0, 1.0]:
			var b := _wood("lib_balustrade", Vector3(x * -sz, gy, sz * az), 0.0 if sz < 0.0 else PI, _box(Vector3(8.5, 1.0, 0.2)), Vector3(0, 0.5, 0), Tuning.f("lib.balustrade_hp_mul"), false)
			b.name = "Balustrade"
	for y in [0.0, gy]:
		for x in [-4.5, 4.5]:
			for sz in [-1.0, 1.0]:
				# (the gallery's units are the calm-book variant: seen from 5 m and more, through the balustrade)
				var s := _wood("lib_shelf_wall" if y == 0.0 else "lib_shelf_gallery", Vector3(x * -sz, y, sz * (hz - 0.225)), 0.0 if sz < 0.0 else PI, _box(Vector3(8.4, 2.9, 0.45)), Vector3(0, 1.45, 0), Tuning.f("lib.shelf_hp_mul"), true)
				s.name = "WallShelf"
	for z in [-4.85, 4.85]:
		for sx in [1.0, -1.0]:
			var e := _wood("lib_shelf_end", Vector3(sx * (hx - 0.225), 0, z * sx), -PI / 2.0 if sx > 0.0 else PI / 2.0, _box(Vector3(2.9, 3.2, 0.45)), Vector3(0, 1.6, 0), Tuning.f("lib.shelf_hp_mul"), true)
			e.name = "EndShelf"
	for m in ["lib_balustrade", "lib_shelf_wall", "lib_shelf_gallery", "lib_shelf_end"]:
		if warm_chunks:
			Breakable.warm(m)


## The aisle props that break (behind the parapet: out of a walking wizard's reach, hittable by spells over it), each
## with its twin through the centre; and the duels' own traces (the bar's storytelling): the duel register on its
## lectern in each aisle, a sand bucket and a water bucket by each door (outside the lane and the camera cylinders, under
## 1 m in the nave). [model, at, collider size, holds paper, hit points key]
const AISLE := [
	["lib_cart", Vector3(-4.5, 0, -7.75), Vector3(1.0, 1.0, 0.5), true, "lib.prop_hp_mul"],
	["lib_globe", Vector3(4.5, 0, -7.7), Vector3(0.8, 0.95, 0.8), false, "lib.prop_hp_mul"],
	["lib_scroll_rack", Vector3(7.4, 0, -8.25), Vector3(1.0, 1.6, 0.45), true, "lib.prop_hp_mul"],
	["lib_cabinet", Vector3(-1.6, 0, -8.2), Vector3(0.8, 1.35, 0.5), true, "lib.prop_hp_mul"],
	["lib_lectern", Vector3(7.5, 0, -7.35), Vector3(0.6, 1.15, 0.5), true, "lib.story_hp_mul"],
	["lib_buckets", Vector3(-10.5, 0, 2.5), Vector3(0.9, 0.45, 0.45), false, "lib.story_hp_mul"],
]

func _aisles() -> void:
	for spec in AISLE:
		for twin in [false, true]:
			var p: Vector3 = spec[1]
			var at := Vector3(-p.x, p.y, -p.z) if twin else p
			_equipment(spec, at, PI if twin else 0.0)
	if seats > 2:
		_group_equipment()


## The nave and the rear galleries use the same Ordan wood, hulls and
## paper rates. Each prop receives an independent breakable slot.
func _equipment(spec: Array, at: Vector3, yaw: float) -> Breakable:
	var sz: Vector3 = spec[2]
	var b := _wood(String(spec[0]), at, yaw, _box(sz), Vector3(0, sz.y * 0.5, 0),
		Tuning.f(String(spec[4])), bool(spec[3]))
	b.name = String(spec[0]).substr(4).capitalize().replace(" ", "")
	if seats > 2 and b.model == "lib_cart":
		b.broke.connect(_on_table_broke)
	if warm_chunks:
		Breakable.warm(b.model)
	return b


## The book carts and star globes extend the low ends of the two reading
## desks. The register and scroll rack stand against opposite sides of
## each divider, leaving the outside running lane and central passages open.
func _group_equipment() -> void:
	var end := Tuning.f("lib.party_spawn_x_m")
	var tz := _desk_z()
	var desk_half := ((tables[0] as Breakable).whole_shape.shape as BoxShape3D).size.z * 0.5
	for spec: Array in AISLE:
		for sign_x in [-1.0, 1.0]:
			var point: Vector3
			var face: float
			match spec[0]:
				"lib_cart", "lib_globe":
					var half := (spec[2] as Vector3).x * 0.5
					face = sign_x if spec[0] == "lib_cart" else -sign_x
					point = Vector3(sign_x * (desk_half + half + 0.08), 0, -face * tz)
				"lib_scroll_rack", "lib_lectern":
					var side: float = sign_x if spec[0] == "lib_scroll_rack" else -sign_x
					var single: bool = seats == 3 and sign_x < 0
					face = -side if single else side
					if _split_dividers():
						point = _trio_divider(sign_x, side) + Vector3.BACK * face * 0.7
					else:
						point = Vector3(sign_x * end + side * 0.65, 0, (side * tz if single else 0.0) + face * 0.7)
				_:
					continue
			nave_props.append(_equipment(spec, point, 0.0 if face > 0 else PI))


func _start_points() -> Array:
	if seats == 2:
		var half := Tuning.f("duel.spawn_distance_m") * 0.5
		return [Vector3(-half, 0, 0), Vector3(half, 0, 0)]
	var x := Tuning.f("lib.party_spawn_x_m")
	var z := Tuning.f("lib.party_spawn_z_m")
	if open_arena:
		# The two reading desks guard the new side lanes. Stand between
		# the arcade piers so the chase camera clears the stonework.
		var side := Vector3(CASE_SIZE.x * 0.5, 0, Tuning.f("lib.open_spawn_z_m"))
		var pads := [Vector3(-x, 0, -z), Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(-x, 0, z),
			side, -side, Vector3(-x, 0, 0), Vector3(x, 0, 0)]
		return pads.slice(0, seats)
	if seats == 3:
		return [Vector3(-x, 0, 0), Vector3(x, 0, z), Vector3(x, 0, -z)]
	if seats == 6:
		return [Vector3(-x, 0, -z), Vector3(-x, 0, 0), Vector3(-x, 0, z),
			Vector3(x, 0, z), Vector3(x, 0, 0), Vector3(x, 0, -z)]
	return [Vector3(-x, 0, -z), Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(-x, 0, z)]


func place_spawns() -> void:
	if not spawns.is_empty():
		return
	for point: Vector3 in _start_points():
		var marker := Marker3D.new()
		marker.name = "Spawn" + "ABCDEFGH"[spawns.size()]
		marker.position = point
		marker.rotation.y = atan2(-point.x, -point.z)
		add_child(marker)
		spawns.append(marker)


## The loose books (docs/DESIGN.md: books that can be animated; marked, not animated yet): 6 on each reading table's
## desks, 2 at each bookcase's foot (on the floor, outside the lane), 2 on each aisle cart. Point-symmetric.
func _loose_books() -> void:
	var n := 0
	var desk := [Vector3(0.2, 0, 0.0), Vector3(0.2, 0, 0.42), Vector3(0.2, 0, 0.86), Vector3(-0.2, 0, -0.0), Vector3(-0.2, 0, -0.45), Vector3(-0.2, 0, -0.9)]
	for t: Breakable in tables:
		for p: Vector3 in desk:
			var slope := atan(1.0 / 1.6)
			var y := 0.78 + (0.4 - absf(p.x)) / 1.6 + 0.005
			var local := Transform3D(Basis(Vector3(0, 0, 1), slope * signf(p.x)), Vector3(p.x, y, p.z))
			n = _book(n, t.transform * local, "table", t)
	for c: Breakable in cases:
		for dx in [-0.6, 0.6]:
			var local := Transform3D(Basis(Vector3.UP, 0.4 * dx), Vector3(dx, 0.0, 0.66))
			n = _book(n, c.transform * local, "floor", null)
	for b in props:
		if (b as Breakable).model == "lib_cart":
			for dx in [-0.22, 0.22]:
				n = _book(n, (b as Breakable).transform * Transform3D(Basis(Vector3.UP, 0.2 + dx), Vector3(dx, 0.95, 0.0)), "cart", b)


func _book(n: int, xf: Transform3D, on: String, holder: Variant) -> int:
	var m := Marker3D.new()
	m.name = "Book%02d" % n
	m.add_to_group("animatable_book")
	var size := "folio" if n % 5 == 4 else "octavo"
	m.set_meta("id", n)
	m.set_meta("size", size)
	m.set_meta("on", on)
	if holder != null:
		m.set_meta("holder", (holder as Breakable).pid)
	add_child(m)
	m.transform = xf
	books.append(m)
	if not headless:
		var v := VoxelArt.make("lib_book_" + "abcde"[n % 5])
		if v != null:
			m.add_child(v)
	return n + 1


## A table or book cart breaks. Its books drop where they lay, still animatable.
func _on_table_broke(t: Breakable) -> void:
	for m: Marker3D in books:
		if is_instance_valid(m) and int(m.get_meta("holder", -1)) == t.pid:
			var p := m.global_position
			m.global_position = Vector3(p.x, 0.0, p.z)
			m.rotation = Vector3(0, m.rotation.y, 0)
			m.set_meta("on", "floor")


## The first strong blow on a bookcase: it leans away from the blow by lib.case_lean_deg about its foot (the body and so
## its collider), and from then on it is a hazard, marked for both players: it trickles dust and creaks every few
## seconds until it falls.
func _on_case_hit(b: Breakable, _at: Vector3, J: float, dir: Vector3) -> void:
	if b.broken or leaned.has(b) or J < Tuning.f("cover.strong_hit_J") * 0.75:
		return
	var local_dir := b.global_transform.basis.inverse() * dir
	var side := signf(local_dir.z)
	if side == 0.0:
		side = 1.0
	var pivot := Vector3(0, 0, side * 0.3)
	var ang := deg_to_rad(Tuning.f("lib.case_lean_deg")) * side
	b.transform = b.transform * Transform3D(Basis(), pivot) * Transform3D(Basis(Vector3(1, 0, 0), ang), Vector3.ZERO) * Transform3D(Basis(), -pivot)
	leaned[b] = side
	b.add_to_group("hazard")
	b.set_meta("hazard_color", HAZARD_DUST)
	b.set_meta("hazard_sound", "scrape")
	b.set_meta("hazard", "leaning")
	_slide_books(b, side)


## Pale plaster-and-paper dust (value about 0.45 lit): the leaning bookcase's warning reads against the dark wood.
const HAZARD_DUST := Color(0.74, 0.72, 0.68, 0.6)

## A few books slide off the top shelf on the side it leans to and drop (drawn only: debris like the Breakable's own
## pieces, in Breakable.pieces: capped, and they settle and sleep).
func _slide_books(b: Breakable, side: float) -> void:
	if headless or Breakable.quiet:
		return
	var n := Tuning.i("lib.hazard_books")
	for k in n:
		var piece := Breakable.Piece.new()
		piece.collision_layer = Breakable.LAYER_RUBBLE
		piece.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
		piece.mass = 0.8
		piece.linear_damp = 0.3
		piece.angular_damp = 1.2
		var cs := CollisionShape3D.new()
		cs.shape = _box(Vector3(0.3, 0.08, 0.4))
		cs.position = Vector3(0, 0.04, 0)
		piece.add_child(cs)
		var v := VoxelArt.make("lib_book_" + "abcde"[k % 5])
		if v != null:
			piece.add_child(v)
		add_child(piece)
		var local := Vector3(-0.7 + 0.7 * float(k), 2.45, side * 0.3)
		piece.global_transform = b.global_transform * Transform3D(Basis(Vector3.UP, 0.4 * float(k)), local)
		var out := b.global_transform.basis * Vector3(0, 0, side)
		piece.linear_velocity = out.normalized() * (0.9 + 0.25 * float(k)) + Vector3(0, 0.4, 0)
		piece.angular_velocity = Vector3(1.5 * side, 0.6 * float(k - 1), 0.0)
		Breakable.pieces.append(piece)
	while Breakable.pieces.size() > Breakable.CAP:
		var old = Breakable.pieces.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


# ------------------------------------------------------------------------------------------------ drawing

## Only what stands in the moonlight casts the moon's shadow (the walls, the vault, the arcades, the cover, the cistern):
## the shadow passes render far less. The candles' lights cast none.
func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)


func _place(model: String, at: Vector3, yaw := 0.0, parent: Node = null, shadow := false) -> Node3D:
	var v := VoxelArt.make(model)
	if v == null:
		return null
	if not shadow:
		_no_shadow(v)
	(parent if parent != null else dressing).add_child(v)
	v.position = at
	v.rotation.y = yaw
	return v


func _dressing() -> void:
	# (The floor, walls, arcades, vaults, cistern and spiral stairs are the structure's blocks, sliced from their art.)
	var gy := Tuning.f("lib.gallery_y_m")
	for sz in [-1.0, 1.0]:
		var bs := _place("lib_basin", Vector3(0, 0, sz * 8.4), 0.0 if sz < 0.0 else PI)
		_riding.append([bs, Vector3(0, -0.03, sz * 8.4), ["floor"], ""])
	var cy := Tuning.f("lib.chandelier_y_m")
	var cx := Tuning.f("lib.chandelier_x_m")
	for x in [0.0, -cx, cx]:
		var ch := _place("lib_chandelier", Vector3(x, cy, 0.0), x * 0.3)
		_chandeliers.append(ch)
		# (hung from the crown of the vault over it: the vault stone nearest the chain's top)
		_riding.append([ch, Vector3(x, Tuning.f("lib.vault_y_m"), 0.0), ["north_vault", "south_vault"], "Chandelier"])
	var zf := Tuning.f("lib.nave_half_z_m")
	for px in [-9.0, -3.0, 3.0, 9.0]:
		for sz in [-1.0, 1.0]:
			var sc := _place("lib_sconce", Vector3(px, 2.25, sz * zf), 0.0 if sz < 0.0 else PI)
			if sc != null:
				_sconces.append(sc)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var ln := _place("lib_lantern", Vector3(sx * 4.5, 3.2, sz * 7.9))
			_riding.append([ln, Vector3(sx * 4.5, gy - 0.1, sz * 7.9), ["north_arcade", "south_arcade"], "Lantern"])
	for p in [Vector3(-4.5, gy, -7.3), Vector3(4.5, gy, 7.3), Vector3(4.5, gy, -7.3), Vector3(-4.5, gy, 7.3)]:
		var cr := _place("lib_carrel", p, PI if p.z < 0.0 else 0.0)
		_riding.append([cr, p - Vector3(0, 0.1, 0), ["north_arcade", "south_arcade"], ""])
	var dk := _place("lib_desk", Vector3(0.0, gy, -7.7), PI)
	_riding.append([dk, Vector3(0.0, gy - 0.1, -7.7), ["north_arcade"], ""])
	_glass()
	if not trial_room:
		_water()


## The sconces ride on the pier stones behind them (docs/tech/destruction.md 5.3 "Rider"): when the stone falls its
## sconce goes with it, when it bursts the flame goes out.
func _sconce_riders() -> void:
	for sc: Node3D in _sconces:
		var back := sc.global_position + Vector3(0, 0, signf(sc.global_position.z) * 0.25)
		var b := block_at(back, ["north_arcade", "south_arcade"])
		if b != null:
			var xf := sc.global_transform
			sc.get_parent().remove_child(sc)
			b.add_child(sc)
			sc.global_transform = xf
			var list: Array = b.get_meta("riders", [])
			list.append(sc)
			b.set_meta("riders", list)
	# The basins on their flagstones, the chandeliers from the vault, the lanterns under the galleries, the carrels and the
	# desk on the gallery stones; a chandelier's or a lantern's own light rides with it (it fades when its stone bursts).
	for r: Array in _riding:
		var n := r[0] as Node3D
		if n == null:
			continue
		var b := block_at(r[1], r[2])
		if b == null:
			continue
		if String(r[3]) != "":
			for l in lights:
				if l is OmniLight3D and is_instance_valid(l) and String((l as Node).name).begins_with(String(r[3])) \
						and Vector2((l as Node3D).global_position.x - n.global_position.x, (l as Node3D).global_position.z - n.global_position.z).length() < 0.3 \
						and absf((l as Node3D).global_position.y - n.global_position.y) < 1.0:
					var lx := (l as Node3D).global_transform
					(l as Node).get_parent().remove_child(l)
					n.add_child(l)
					(l as Node3D).global_transform = lx
		var xf := n.global_transform
		n.get_parent().remove_child(n)
		b.add_child(n)
		n.global_transform = xf
		var list: Array = b.get_meta("riders", [])
		list.append(n)
		b.set_meta("riders", list)


## The window glass (lib_glass.gdshader): the north clerestory lit by the moon, the south barely, the round windows over
## the doors dark. No shadow: the moon comes through.
func _glass() -> void:
	var sh: Shader = load(SHADERS + "lib_glass.gdshader")
	for wx in [-4.5, -1.5, 1.5, 4.5]:
		for sz in [-1.0, 1.0]:
			_glass_quad(sh, Vector3(wx, 9.8, sz * 9.45), Vector2(1.4, 3.6), 0.0 if sz < 0.0 else PI, 0, 0.42 if sz < 0.0 else 0.16)
	for sx in [-1.0, 1.0]:
		_glass_quad(sh, Vector3(sx * 11.45, 8.3, 0), Vector2(3.6, 3.6), -PI / 2.0 * sx, 1, 0.13)


func _glass_quad(sh: Shader, at: Vector3, size: Vector2, yaw: float, shape: int, glow: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("size_m", size)
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("glow", glow)
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dressing.add_child(mi)
	mi.position = at
	mi.rotation.y = yaw


## The cistern's water, the runnels' water under their grates, the catch basins', the two trickles from the spouts.
func _water() -> void:
	var sh: Shader = load(SHADERS + "lib_water.gdshader")
	var wm := ShaderMaterial.new()
	wm.shader = sh
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = Tuning.f("lib.water_r_m")
	cm.bottom_radius = cm.top_radius
	cm.height = 0.01
	cm.radial_segments = 48
	cm.material = wm
	disc.mesh = cm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = Vector3(0, Tuning.f("lib.water_y_m"), 0)
	dressing.add_child(disc)
	for sz in [-1.0, 1.0]:
		var rm := ShaderMaterial.new()
		rm.shader = sh
		rm.set_shader_parameter("flow", 0.08)
		rm.set_shader_parameter("scale_m", 0.2)
		rm.set_shader_parameter("alpha_", 1.0)
		var strip := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.3, 5.2)
		pm.material = rm
		strip.mesh = pm
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.position = Vector3(0, -0.035, sz * (3.0 + 5.2 * 0.5))
		strip.rotation.y = 0.0 if sz > 0.0 else PI
		dressing.add_child(strip)
		# The trickle from the spout into the cistern: a thin falling ribbon.
		var tr := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.03, 0.16)
		var tm := ShaderMaterial.new()
		tm.shader = sh
		tm.set_shader_parameter("flow", 1.2)
		tm.set_shader_parameter("scale_m", 0.05)
		tm.set_shader_parameter("alpha_", 0.55)
		tm.set_shader_parameter("deep", Color(0.2, 0.26, 0.28))
		qm.material = tm
		tr.mesh = qm
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tr.position = Vector3(0, 0.43, sz * 1.03)
		tr.rotation.y = PI / 2.0
		dressing.add_child(tr)


## Moon shafts (four slanted prisms from the north windows to their floor patches, lib_shaft.gdshader) and two dust
## emitters (the shafts, the central chandelier's pool): soft, slow, warm-neutral, lit by what lights them.
func _atmosphere() -> void:
	var sh: Shader = load(SHADERS + "lib_shaft.gdshader")
	var pitch := deg_to_rad(-Tuning.f("lib.moon_pitch_deg"))
	var d := Vector3(0, -sin(pitch), cos(pitch))
	var hz := Tuning.f("lib.size_z_m") * 0.5
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	for wx in [-4.5, -1.5, 1.5, 4.5]:
		# The beam's box: across the window (x), up the window (y), along the moonlight (z) far enough to reach the floor
		# from the window's top; the shader ends it at whatever is in front.
		var w := 1.25
		var hgt := 3.3
		var y0 := 8.1
		var reach := (y0 + hgt) / sin(pitch) + 0.5
		var bas := Basis(Vector3(w, 0, 0), Vector3(0, hgt, 0), d * reach)
		var centre := Vector3(wx, y0 + hgt * 0.5, -hz) + d * reach * 0.5
		var mi := MeshInstance3D.new()
		mi.name = "Shaft"
		mi.mesh = box
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("strength", Tuning.f("lib.shaft_strength"))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dressing.add_child(mi)
		mi.transform = Transform3D(bas, centre)
	# The motes: in the moon shafts (north of the lane) and in the central chandelier's pool, always above lib.dust_y0_m
	# (over the wizards' heads: never specks round the foe that could read as embers), unshaded warm grey (luma <= 0.35).
	var y0 := Tuning.f("lib.dust_y0_m")
	for spec in [[Vector3(0, (y0 + 8.4) * 0.5, -5.2), Vector3(5.5, (8.4 - y0) * 0.5, 2.0)], [Vector3(0, (y0 + 6.8) * 0.5, 0), Vector3(2.5, (6.8 - y0) * 0.5, 2.5)]]:
		var p := CPUParticles3D.new()
		p.amount = Tuning.i("lib.dust_count")
		p.lifetime = 14.0
		p.preprocess = 14.0
		p.fixed_fps = 30
		p.randomness = 1.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = spec[1]
		p.direction = Vector3(0, 1, 0)
		p.spread = 180.0
		p.gravity = Vector3(0, -0.004, 0)
		p.initial_velocity_min = 0.01
		p.initial_velocity_max = 0.035
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		var qm := QuadMesh.new()
		qm.size = Vector2(0.018, 0.018)
		var mat := StandardMaterial3D.new()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.36, 0.35, 0.33, 0.5)
		mat.roughness = 1.0
		qm.material = mat
		p.mesh = qm
		p.position = spec[0]
		p.seed = 7 + emitters.size()
		p.use_fixed_seed = true
		dressing.add_child(p)
		emitters.append(p)


func _process(dt: float) -> void:
	if headless:
		return
	_t += dt
	_follow_keys()
	var fl := Tuning.f("lib.flicker")
	for f in _flicker:
		if not is_instance_valid(f[0]):
			continue   # (a rider's light, gone with its stone)
		var l: Light3D = f[0]
		var ph: float = f[2]
		l.light_energy = float(f[1]) * (1.0 + fl * (0.6 * sin(_t * 6.3 + ph) + 0.4 * sin(_t * 15.1 + ph * 2.3)))
	for i in _chandeliers.size():
		var ch = _chandeliers[i]
		# (it turns slowly on its chain while it hangs from its vault stone; fallen, it is the falling body's)
		if ch != null and is_instance_valid(ch) and (ch as Node).get_parent() is Breakable:
			(ch as Node3D).global_rotation = Vector3(0.0, float(i) * 0.3 + deg_to_rad(0.5) * sin(_t * TAU * 0.05 + i), 0.0)
	# The leaning bookcases: dust trickles from their cornice and they creak (the hazard, marked for both players).
	_creak_t += dt
	if _creak_t >= Tuning.f("lib.creak_every_s"):
		_creak_t = 0.0
		for b in leaned.keys():
			if is_instance_valid(b) and not (b as Breakable).broken:
				var top: Vector3 = (b as Breakable).global_transform * Vector3(0, 2.6, 0.0)
				if Fx.current != null:
					Fx.current.burst("dust", top, Tuning.i("lib.hazard_dust_n"), Vector3.DOWN, 0.6, HAZARD_DUST)
				if Sfx != null:
					Sfx.play("scrape", top, 0.35)


# ------------------------------------------------------------------------------------------------ the debug click

func _unhandled_input(ev: InputEvent) -> void:
	if debug_click and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var c := get_viewport().get_camera_3d()
		if c != null:
			click_at(c, (ev as InputEventMouseButton).position)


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
