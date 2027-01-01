class_name Courtyard
extends Node3D
## The Duelling Courtyard of the Academy at night (docs/DESIGN.md, "חצר הדו-קרבות": a fountain in the centre, marble columns
## and arches; the basic, fair map). Built in code from the ac_* voxel kit (tools/gen_ordan_art.py):
##   - EVERYTHING BREAKS (Guy's order; docs/tech/destruction.md section 18): the floor's flagstones, the four walls with their
##     gates, windows, doors, ivy and cornices, the fountain and the two founders' statues are one structure asset sliced
##     from the approved art (tools/slice_map_art.py -> art/voxel/ac_court_*): 2244 sleeping Breakables in one support
##     graph (Structure), drawn by cells until hit; under the flagstones the bedrock (FloorLayer) never breaks; around it
##     all the academy's ward (AcademyWard) is the arena's bound; the torches ride on their wall stones (Riders);
##   - the fountain's water an Area3D in the group "water_source" (for douse and steam, later phases);
##   - 4 marble columns and 2 low stone walls as cover: Breakable, each falls in two strong hits (cover.strong_hit_J);
##   - the two spawns 12 m apart facing each other across the fountain (duel.spawn_distance_m);
##   - night light: a cold moon, warm torches, candle-warm light over the fountain (docs/style: night blue, stone, candles).
## Build step 1's debug hook: a left click on a column strikes it (Breakable.struck, debug.click_J); off once a player plays
## (build step 2: Courtyard.play, the magister camera and CasterInput on the first wizard).
## Never creates an Arena, a Match, a Hud or a menu, and plays no crowd.

var headless := true
var trial_room := false # An open practice lane for the academy encounters, including the six-metre tome.
var columns: Array = []          # Breakable
var low_walls: Array = []        # Breakable
var group_size := 2
var open_arena := false
var relics: Variant # Only interactive college arenas own a prop controller.
var things: Variant # The social map's one special physical thing (maps/map_things.gd); null everywhere else.


func prefers_reduced_motion() -> bool:
	return is_instance_valid(hud) and hud.reduce_motion


func can_read_trace(viewer: Wizard, source: Wizard) -> bool:
	if is_instance_valid(source) and source.has_meta(&"dark_wand"):
		return false
	if is_instance_valid(source) and preload("res://scripts/duel/pairs/flare_reveal.gd").marked(source.f):
		return true
	if viewer!=source:
		if is_inside_tree() and is_instance_valid(source):
			for cover in get_tree().get_nodes_in_group(&"pair_conceals_trace"):
				if cover.court == self and not cover.retired and cover.hides_trace(viewer, source):
					return false
		var magic:=get_node_or_null("PartyMagic")
		if magic!=null and magic.lab!=null and magic.lab.perception!=null and magic.lab.perception.veiled(source):
			return false
	if relics == null or relics.fog <= 0.0 or viewer == source:
		return true
	return is_instance_valid(viewer) and is_instance_valid(source) and is_instance_valid(viewer.f.torso) \
		and is_instance_valid(source.f.torso) and viewer.f.torso.global_position.distance_squared_to( \
			source.f.torso.global_position) <= relics.fog * relics.fog


var _return_query: PhysicsShapeQueryParameters3D
var spawns: Array = []           # Marker3D in seat order
var wizards: Array = []          # Wizard
var matter: Matter               # (phase 3) the state of matter: burning and stone run here (Fire.tick, Stone.tick)
var hits: HitQueue               # (phase 3) spell blows, at most one Fighter.apply_hit per wizard per step
var knock: Knockback             # every hit pushes, blasts throw; thrown wizards followed (docs/tech/knockback.md)
var solid: SolidPieces           # spell matter is solid: its pieces swept, lodged, dropped (docs/DESIGN.md "חומר של קסם הוא מוצק")
var rules: RoundRules            # a round's end by the body: a head off (decap), both hands off, death (RoundRules)
var cloth: ClothLayer             # the clothes as their own breakable layer (docs/tech/clothes.md)
var physics: SpellPhysics       # every spell is physical: energy bodies, the Ward contact, spells meeting (docs/tech/spell_physics.md)
var training := false            # (phase 3) the training variant: a wooden practice screen stands in the yard (never ranked)
var screens: Array = []          # (phase 3) Breakable wooden screens (the training variant's, or put by tests and probes)
var fountain: Node3D              # the water's holder at the middle (the basin itself is masonry: the "fountain" element)
var water: Area3D
var cam: Camera3D
var floor_body: StaticBody3D     # the bedrock (FloorLayer): the flagstones over it are Breakables
var perimeter: Array = []        # Node3D: the four walls' frames (inner face, +z inward), the torches' mounts
var structure: Structure         # the support graph of every block, tile and statue part
var asset: Dictionary = {}       # the sliced asset (Masonry.place): ids, elements
var ward: AcademyWard
const ASSET := "ac_court"
var magister: MagisterCam        # the player's camera on the first wizard (build step 2; null until play())
var caster: CasterInput          # and his mouse and keys
var casting: Caster              # and what his strokes cast (build steps 3-4: recognizer + grammar; null until play())
var debug_click := true          # build step 1's click on a column (off once a player draws with the buttons)
var hud: OrdanHud                # the player's mana and focus (build step 7; no text)
var lost_slot := -1              # the wizard whose round is lost ("הפסד באיבוד שתי הידיים"), -1 while it goes on
var sound: SoundDirector         # the courtyard's sound (SoundDirector; null when sound is off)
var build_seed := 0              # (duel core, package C) != 0: the round's seed (DuelMatch.round_seed): every RNG of the build and the round

signal round_lost(slot: int, why: String)


# The trial room's warm lantern fill (a look, not gameplay): colour and direction.
const TRIAL_FILL_COLOR := Color("ffe1b0")
const TRIAL_FILL_DEG := Vector3(-27, -124, 0)

## The default scene (main.gd): the courtyard built under `parent`, with its two duellists.
static func open(parent: Node, headless_: bool, practice := false) -> Courtyard:
	var c := Courtyard.new()
	c.training = practice
	parent.add_child(c)
	c.build(headless_)
	c.spawn_duelists()
	c.play()
	if practice:
		var recovery := PracticeRecovery.new()
		recovery.player = c.wizards[0]
		recovery.knock = c.knock
		recovery.player.add_child(recovery)
	if not headless_:
		var music := OrdanScore.attach(c, "courtyard", c.wizards, c.columns + c.low_walls)
		music.begin()
		c.rules.round_over.connect(func(winner: int, _loser: int, _cause: String) -> void: music.finish(winner, false))
	return c


## Only the local student in free spell practice gets the fighter's assisted
## rise. Keep the flight, landing, injuries and the real support springs.
class PracticeRecovery extends Node:
	var player: Wizard
	var knock: Knockback
	var assisted := false

	func _physics_process(_dt: float) -> void:
		var f := player.f
		if not is_instance_valid(f) or not f.alive:
			return
		if f.state != "down":
			assisted = false
			return
		if assisted or f.limp or not f.can_stand() or knock.gripped(f) or is_instance_valid(f.grabbed_by):
			return
		# on_ground measures support by the legs. Lying bodies use the
		# height over the same ground ray and the speed of the trunk.
		if f.torso.global_position.y - f.ground_level > Tuning.f("court.practice_landed_m") * f.S:
			return
		if absf(f.torso.linear_velocity.y) > Tuning.f("court.practice_landed_mps"):
			return
		assisted = true
		f.help_up()
		f.down_timer = minf(f.down_timer, Tuning.f("court.practice_rest_s"))


func reduce_spell_motion() -> bool:
	return is_instance_valid(hud) and hud.reduce_motion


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


func _stage_duel(headless_: bool) -> void:
	headless = headless_
	name = "Courtyard"
	if build_seed != 0:
		seed(build_seed)
	Breakable.quiet = headless
	Wizard.stage(self, headless)
	matter = Matter.attach(self)
	hits = HitQueue.attach(self)
	knock = Knockback.attach(self)
	solid = SolidPieces.attach(self)
	physics = SpellPhysics.attach(self)   # (EVERY SPELL IS PHYSICAL: the law's scene side, docs/tech/spell_physics.md)
	if not headless:
		SolidDraw.attach(self, solid)
		SprayDraw.attach(self)
	rules = RoundRules.attach(self)
	cloth = ClothLayer.attach(self)
	Fx.lit_dust = true   # (Ordan's dust is shaded, never glowing: spell_vfx_bible 2.1)
	# (The marks on the ground stay on the floor (Fx.ground_only), never on a wizard lying in a pool.)
	Fx.ground_only = true
	tree_exiting.connect(func() -> void: Fx.ground_only = false)


func build(headless_: bool) -> void:
	_stage_duel(headless_)
	_light()
	_floor()
	_structure()
	_perimeter()
	if not trial_room:
		_fountain()
	_cover()
	_spawns()
	if training:
		var sp: Array = Tuning.arr("court.training_screen_at")
		var at := Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
		var to_a := (spawns[0] as Marker3D).position - at
		add_wood_screen(at, atan2(to_a.x, to_a.z))
	_backdrop()
	CourtyardDressing.dress(self, headless)
	_torch_riders()
	if not trial_room:
		_duel_bells()
		_court_lanterns()
	cam = Camera3D.new()
	cam.name = "Overview"
	cam.fov = 60.0
	add_child(cam)
	cam.position = Vector3(-9.0, 5.5, 9.5)
	cam.look_at(Vector3(0.0, 1.0, 0.0))
	cam.current = true
	sound = SoundDirector.attach(self)


## Bronze handbells at the foot of the outer walls, the same for both sides (half a turn). They stood in the lanes at first:
## a knee-high bell stopped bolts and took one paid Wall's place in seven. Here metal and sound spells still reach them and no
## duellist casts over them (test_court_props_lane). Added after the dressing to preserve every old prop ID.
func _duel_bells() -> void:
	for sign_x: float in [-1.0, 1.0]:
		for spot: Array in Tuning.arr("court.bells_at"):
			var at := Vector3(float(spot[0]), 0, float(spot[1])) * sign_x
			var tile := block_at(at, ["floor"])
			if tile == null:
				continue
			var bell := Breakable.make(self, "", "bronze", at, 0.0, _cyl(0.154, 0.41), Vector3.UP * 0.205, [], {}, false, 0.23)
			bell.name = "CourtBell"
			bell.has_chunk_model = false
			bell.litres_total = 0.74
			# A hollow bell comes off its own flagstone when the floor is taken.
			tile.broke.connect(Breakable.Smash.crumble.bind(bell).unbind(1), CONNECT_ONE_SHOT)
			if not headless:
				bell.visual = preload("res://scripts/ordan/maps/relic_models.gd").dress(bell, "bell")
				bell.visual.scale = Vector3.ONE * 0.22
				CourtyardDressing.off_the_key(bell)


## One real lamp behind each approach, at the foot of the end wall. The light and the iron frame share one
## body, so taking or breaking either removes the same resource.
func _court_lanterns() -> void:
	var spot := Tuning.arr("court.lantern_at")
	for side: float in [-1.0, 1.0]:
		var at := Vector3(float(spot[0]), 0, float(spot[1])) * side
		var tile := block_at(at, ["floor"])
		if tile == null:
			continue
		var lamp := Breakable.make(self, "", "iron", at, 0.0, _cyl(0.168, 0.566), Vector3.UP * 0.283, [], {}, false, 0.23)
		lamp.name = "CourtLantern"
		lamp.has_chunk_model = false
		lamp.litres_total = 0.85
		lamp.set_meta(&"ord_lantern", true)
		tile.broke.connect(Breakable.Smash.crumble.bind(lamp).unbind(1), CONNECT_ONE_SHOT)
		if not headless:
			lamp.visual = preload("res://scripts/ordan/maps/relic_models.gd").dress(lamp, "court_lantern")
			CourtyardDressing.off_the_key(lamp)


## The lake scales these directions to its radius. Keep the four-seat
## order for free-for-all and pairs. In trios A/B/C take adjacent lanes
## facing D/E/F across the centre, exactly a half turn away.
func party_spawns(count: int) -> void:
	var side := Tuning.f("duel.spawn_distance_m")
	for i in count:
		if i >= spawns.size():
			var m := Marker3D.new()
			m.name = "Spawn" + "ABCDEFGH"[i]
			add_child(m)
			spawns.append(m)
		var marker: Marker3D = spawns[i]
		if count == 3:
			var theta := deg_to_rad(Tuning.f("party.triangle_deg")) + TAU * float(i) / 3.0
			marker.position = Vector3(cos(theta), 0, sin(theta)) * (side / sqrt(3.0))
		elif count == 6 or open_arena:
			var angle := TAU * i / count
			marker.position = Vector3(cos(angle), 0, sin(angle)) * side * 0.5
		else:
			marker.position = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][i] * side * 0.5
		marker.rotation.y = atan2(-marker.position.x, -marker.position.z)


## Personal looks in network seat order. The original pair may also play
## locally using the saved look. Group defaults never depend on a local save.
func spawn_duelists(room_looks: Array = []) -> void:
	for i in spawns.size():
		var point: Marker3D = spawns[i]
		var target: Vector3 = spawns[1-i].position if spawns.size() == 2 else Vector3.ZERO
		var w := spawn_wizard(i, point.position, target, room_looks)
		wizards.append(w)
		rules.watch(w)
	if ward != null:
		ward.wizards = wizards


## Build a fresh body with the same face, colours and wand on every life.
## The referee owns the roster and the listener for this seat.
func spawn_wizard(slot: int, at: Vector3, target: Vector3, room_looks: Array = []) -> Wizard:
	var look: Dictionary = {}
	if room_looks.size() == spawns.size() and room_looks[slot] is Dictionary:
		look = room_looks[slot]
	elif slot == 0 and spawns.size() <= 2:
		var mine: Variant = Save.get_value("look", null)
		if mine is Dictionary:
			look = LookData.migrate(mine)
	var robe := Color.hex(Tuning.i("look.robe_a_hex" if slot == 0 else "look.robe_b_hex") << 8 | 0xff)
	if open_arena:
		robe = LookData.color("robe", ["storm", "wine", "oat", "forest", "clay", "deep_teal", "dusty_rose", "olive"][slot])
	elif spawns.size() == 6:
		robe = LookData.color("robe", ["storm", "deep_teal", "juniper", "brick", "wine", "clay"][slot])
	elif slot >= 2:
		robe = LookData.color("robe", LookData.options("robe")[slot])
	var glow := ["ice", "fire", "earth", "air", "water", "telekinesis", "blades", "fire"]
	return Wizard.spawn(self, at, target, robe, slot, glow[slot],
		"Wizard " + "ABCDEFGH"[slot], "adept" if slot % 2 == 0 else "master", look)


func _return_bounds() -> Rect2:
	return Rect2(ward.x0, ward.z0, ward.x1 - ward.x0, ward.z1 - ward.z0)


## A reserve grid supplements the starting positions. Ask safe_return
## at the instant of use because a wall can fall or rise during a life.
func return_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for marker: Marker3D in spawns:
		points.append(marker.position)
	var area := _return_bounds()
	var step := Tuning.f("open.return_step_m")
	var nx := floori(area.size.x / step)
	var nz := floori(area.size.y / step)
	for iz in nz:
		for ix in nx:
			points.append(Vector3(area.position.x + (ix + 0.5) * area.size.x / nx, 0,
				area.position.y + (iz + 0.5) * area.size.y / nz))
	return points


func safe_return(point: Vector3) -> bool:
	var radius := Tuning.f("open.return_margin_m")
	if not point.is_finite() or not is_zero_approx(point.y) or point.x < ward.x0 + radius or point.x > ward.x1 - radius \
			or point.z < ward.z0 + radius or point.z > ward.z1 - radius:
		return false
	if things != null and not things.safe(point):
		return false
	# Ignore floor seams. Check all the way above the head for shelves,
	# new spell walls, columns and settled solid debris. Distances to
	# active players are evaluated by the referee, including fresh returns.
	var bottom := Tuning.f("env.lane_y0_m")
	var top := Tuning.f("env.lane_y1_m")
	if _return_query == null:
		_return_query = PhysicsShapeQueryParameters3D.new()
		_return_query.shape = _cyl(radius, top - bottom)
		_return_query.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	_return_query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * ((top + bottom) * 0.5))
	return get_world_3d().direct_space_state.intersect_shape(_return_query, 1).is_empty()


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
	if trial_room:
		# The open lane has no pale fountain to pick out the wizard's silhouette.
		e.ambient_light_energy = Tuning.f("court.trial_ambient_energy")
		var fill := DirectionalLight3D.new()
		fill.name = "TrialLanterns"
		fill.light_color = TRIAL_FILL_COLOR
		fill.light_energy = Tuning.f("court.trial_fill_energy")
		fill.rotation_degrees = TRIAL_FILL_DEG
		add_child(fill)
	var lamp := OmniLight3D.new()
	lamp.name = "FountainLamp"
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = Tuning.f("court.fountain_lamp_energy")
	lamp.omni_range = 6.0
	lamp.position = Vector3(0.0, 2.6, 0.0)
	add_child(lamp)


# ------------------------------------------------------------------------------------------------ the ground and the walls

func _floor() -> void:
	# The bedrock under the whole ward (never breaks; a crater is at most one flagstone deep). The flagstones are the
	# structure's "floor" element.
	var wd: Dictionary = (Masonry.load_asset(ASSET) as Dictionary).get("ward", {"x0": -11.0, "x1": 11.0, "z0": -10.2, "z1": 10.2})
	var top := Tuning.f("court.bedrock_y_m")
	floor_body = FloorLayer.build(self, Rect2(float(wd.x0) - 1.0, float(wd.z0) - 1.0, float(wd.x1) - float(wd.x0) + 2.0, float(wd.z1) - float(wd.z0) + 2.0), top, not headless)
	floor_body.name = "Floor"
	if not headless:
		_on_ground_layer(floor_body)
		# Beyond the walls: dark ground, so the horizon is not empty.
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(200, 200)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.06, 0.08)
		m.roughness = 1.0
		pm.material = m
		mi.mesh = pm
		mi.position = Vector3(0, -0.12 - (top + 0.1), 0)
		floor_body.add_child(mi)


## The courtyard's structure (docs/tech/destruction.md section 18): every flagstone, wall stone, cornice block, gate leaf,
## pane, door, patch of ivy, fountain stone and statue part, sleeping in one support graph; the academy's ward around it.
func _structure() -> void:
	structure = Structure.attach(self, not headless)
	asset = Masonry.place(self, ASSET, structure, not headless)
	if structure.draw != null:
		structure.draw.add_layer_to_cells(ids("floor"), Fx.GROUND_LAYER)
	var floating := structure.finalize()
	if not floating.is_empty():
		push_error("Courtyard: %d blocks float at build" % floating.size())
	if trial_room:
		_clear_fountain()
	var wd: Dictionary = (asset.get("ward", {}) as Dictionary).duplicate()
	wd["floor_y"] = Tuning.f("court.bedrock_y_m")
	ward = AcademyWard.build(self, wd, not headless)
	if Courtyard.warm_pieces and headless:
		_warm_pieces()


## The trial lane is open (CreatureDirector.open): the fountain's basin, pedestal and bowl are the structure's "fountain"
## blocks (maps/alive), so leaving out _fountain() no longer clears them. Its blocks go before the fight, quietly: nothing
## rests on them, they are hidden in the batch and their Breakables are freed (no pieces, no sound, no events but "lost").
## All of them are gone before any is lost: a basin lost first would make the pedestal and bowl on it creak (dust, and the
## groan's ChunkSound added to the root while the scene is still being set up: an error on a drawn trial).
func _clear_fountain() -> void:
	var ids := []
	var bs := []
	for n in (asset.get("by_tag", {}) as Dictionary).get("fountain", []):
		ids.append(int(n))
		bs.append(structure.blocks[int(n)])
		structure.gone(int(n))
	for id: int in ids:
		structure.lost(id, Structure.CAUSE_AWAY)
	for b: Variant in bs:
		if b != null and is_instance_valid(b):
			Breakable.all.erase(b)
			(b as Node).free()


## Every element's pieces read now on a headless peer (the host: the rubble is cover for every peer), so the first blow on
## a wall never stalls its step while its pieces' file loads. A drawn peer reads an element's pieces at its first break
## (memory: the GPU copies of every piece of the map are not kept for walls that never break).
static var warm_pieces := true
func _warm_pieces() -> void:
	var seen := {}
	for m in (asset.get("models", {}) as Dictionary):
		var f := String(m).get_slice(":", 0)
		if not seen.has(f):
			seen[f] = true
			var n := VoxelArt.make(String(m) + "_chunks")
			if n != null:
				n.free()


## The node ids of an element ("north_wall", "floor", "fountain", "founder_carto", ...).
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


## The wall stone at (or nearest) `p` among `tags`' blocks (a rider's anchor).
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


## `n` and what is drawn under it on Fx.GROUND_LAYER as well: the marks project onto it (Fx.ground_only).
func _on_ground_layer(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers |= Fx.GROUND_LAYER
	for c in n.get_children():
		_on_ground_layer(c)


func _perimeter() -> void:
	var sx := Tuning.f("court.size_x_m") * 0.5
	var sz := Tuning.f("court.size_z_m") * 0.5
	# (position of the inner face, yaw that turns the model's +z inward, model, length)
	var sides := [
		[Vector3(0, 0, sz), PI, "ac_wall_long", sx * 2.0 + 1.2],
		[Vector3(0, 0, -sz), 0.0, "ac_wall_long", sx * 2.0 + 1.2],
		[Vector3(sx, 0, 0), -PI / 2.0, "ac_wall_short", sz * 2.0],
		[Vector3(-sx, 0, 0), PI / 2.0, "ac_wall_short", sz * 2.0],
	]
	for s in sides:
		# (A frame only: the walls themselves are the structure's blocks, sliced from the env art.)
		var frame := Node3D.new()
		frame.name = "Perimeter"
		add_child(frame)
		frame.position = s[0]
		frame.rotation.y = s[1]
		perimeter.append(frame)
		if not headless:
			_torches(frame, float(s[3]))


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


## The torches ride on the wall stones behind them (docs/tech/destruction.md 5.3 "Rider"): when a stone falls its torch
## falls with it, when it bursts the flame goes out in sparks and the light fades. After the dressing has placed them.
func _torch_riders() -> void:
	if headless:
		return
	for frame: Node3D in perimeter:
		var tags := []
		for tg in (asset.get("elements", {}) as Dictionary):
			if String(tg).ends_with("_wall"):
				tags.append(tg)
		for mount in frame.get_children():
			if not (mount is Node3D) or (mount as Node3D).find_children("*", "OmniLight3D", true, false).is_empty():
				continue
			var m3 := mount as Node3D
			var back := m3.global_position - frame.global_basis.z * 0.25
			var b := block_at(back, tags)
			if b != null:
				var xf := m3.global_transform
				frame.remove_child(m3)
				b.add_child(m3)
				m3.global_transform = xf
				var list: Array = b.get_meta("riders", [])
				list.append(m3)
				b.set_meta("riders", list)
	# The banners hang on the end walls' stones behind their cloth's middle: a breach that takes the stone takes the banner.
	var d := get_node_or_null("Dressing")
	if d == null:
		return
	var wall_tags := []
	for tg in (asset.get("elements", {}) as Dictionary):
		if String(tg).ends_with("_wall"):
			wall_tags.append(tg)
	for bn in d.find_children("Banner*", "Node3D", true, false):
		var n3 := bn as Node3D
		var box := AABB()
		var first := true
		for mi in n3.find_children("*", "MeshInstance3D", true, false):
			var wb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = wb if first else box.merge(wb)
			first = false
		if first:
			continue
		var top := Vector3(box.get_center().x, box.end.y - 0.1, box.get_center().z) - n3.global_basis.z * 0.25
		var b := block_at(top, wall_tags)
		if b != null:
			var xf := n3.global_transform
			n3.get_parent().remove_child(n3)
			b.add_child(n3)
			n3.global_transform = xf
			var list: Array = b.get_meta("riders", [])
			list.append(n3)
			b.set_meta("riders", list)


func _fountain() -> void:
	var r := Tuning.f("court.fountain_r_m")
	# (The basin, pedestal and bowl are the structure's "fountain" element: its stones break. This holds the water.)
	fountain = Node3D.new()
	fountain.name = "Fountain"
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
	var cz := Tuning.f("court.trial_column_z_m" if trial_room else "court.column_z_m")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Breakable.make(self, "ac_column", "marble", Vector3(sx * cx, 0, sz * cz), 0.0, _cyl(0.32, 4.5), Vector3(0, 2.25, 0), [], {}, not headless, Tuning.f("cover.column_hp_mul"))
			c.name = "Column"
			# (Phase 3: a column goes over whole and lies as cover, on every peer and in tests: FallingShaft.)
			c.topples = 4.5 / 0.64 >= Tuning.f("cover.topple_ratio")
			c.solid_rubble = true
			columns.append(c)
	Breakable.warm("ac_column", true)
	if trial_room:
		return
	var wx := Tuning.f("court.low_wall_x_m")
	for sx in [-1.0, 1.0]:
		var w := Breakable.make(self, "ac_low_wall", "stone", Vector3(sx * wx, 0, 0), PI / 2.0, _box(Vector3(3.1, 0.92, 0.6)), Vector3(0, 0.46, 0), [], {}, not headless, Tuning.f("cover.wall_hp_mul"))
		w.name = "LowWall"
		w.topples = 0.92 / 0.6 >= Tuning.f("cover.topple_ratio")
		w.solid_rubble = true
		low_walls.append(w)
	# (Headless too: the rubble is cover on the host, and a cold first fall costs ~0.6 s of shape making in one step.)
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
