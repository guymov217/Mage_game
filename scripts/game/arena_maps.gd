class_name ArenaMap
extends RefCounted
## The campaign's other arenas (a prototype: nothing in the game asks for them yet; `Arena.build` dresses one only when a bout names it, `Match.setup(opts.arena)`). They are not the colosseum's round of sand
## under a bowl of stands: each is a walled court of its own, a rectangle with the precinct's wall round it, no crowd, and each has a character of its own in the fight: its floor under the men's feet
## (`mods`), what burns or runs on it (`pits`: fire pits; `hazards`), what stands in the way (the cover: low walls, columns, an altar, the barrier down a track: colliders on the world layer, and `obstacles`, their
## footprints, for the bots to go round).
##
##   "temple": the Temple Court (30 x 22 m). The forecourt of a temple: its portico across the north, marble flags underfoot, an altar in the middle with a precinct of low walls round it, and two lanes
##     about it, north and south, a broken column or a low wall in each for cover. The marble is polished (footing 0.85: the men stagger and fall sooner), the two sacred fire pits at the altar's ends burn
##     whoever steps in them, and the way straight across from gate to gate lies between them. The cover stops what is thrown and shot.
##   "hippodrome": the Hippodrome (36 x 22 m). A race track, long, with the spina (the barrier with its obelisk) down the middle and a chariot with scythes on its wheels running the track the whole bout, round
##     the spina and back: the lanes either side of it are its way, the narrow strips by the spina and the ends are not. The track is packed hard (footing 1.1).

const MAPS := {
	"temple": {
		"name": "The Temple Court",
		"rules": "Polished marble: footing is poor. Mars sets the gold of the floor alight: first the cross, then the ring about the altar, and ever sooner. Keep off the glowing gold. The sacred fire pits burn whoever steps in them. Low walls, columns, statues and jars break under heavy blows.",
		"sky": "evening",
		"half": Vector2(15.0, 11.0),
		"bowl": false,
		"look": {
			# Dusk on the hill of the temple: the sun low in the south-west, the court's walls in its shadow, the braziers and the pits the light of the floor.
			"sun_rot": Vector3(-7.0, -135.0, 0.0), "sun_color": Color(1.0, 0.56, 0.32), "sun_energy": 1.55,
			"ambient_color": Color(0.58, 0.5, 0.78), "ambient_energy": 0.85, "exposure": 1.05,
			"fog_color": Color(0.66, 0.4, 0.36), "fog_density": 0.0045, "vol_density": 0.0085, "vol_albedo": Color(0.96, 0.56, 0.4), "vol_aniso": 0.72,
			"glow": 1.0, "saturation": 1.14, "contrast": 1.12, "ground": Color(0.2, 0.15, 0.12),
			"sky": {"top_color": Color(0.03, 0.05, 0.19), "mid_color": Color(0.32, 0.15, 0.36), "horizon_color": Color(0.96, 0.42, 0.22), "glow_color": Color(1.0, 0.54, 0.2),
				"ground_color": Color(0.1, 0.07, 0.07), "cloud_light": Color(1.0, 0.6, 0.42), "cloud_shade": Color(0.2, 0.12, 0.27), "cover": 0.56, "wind": 0.006, "cirrus": 0.75,
				"glow_amount": 1.0, "sun_size": 1.4, "rays": 0.7, "stars_amount": 0.6, "moon": 0.9, "haze": 0.5},
		},
		"mods": {"footing": 0.85},
		"music": "temple",
		# Where the fighters come in (ArenaMap.spawn_at; tools: the places were searched for on the map's own footprints, every one a stride and more from the cover, the walls, the fire
		# pits' and the god's gold, the chariot's track): `a` the west gate's eight (the players, the first side), `b` the east gate's (the foes, the second side), `big_a` and `big_b` two
		# clear places a side for the great ones (a beast, a giant, a boss), `ring` eight spread over the court for a fight of everyone for himself, `hill` the hill's middle. No man of a
		# side stands in front of another within a weapon's reach (a sword held out by the man behind was in the back of the man ahead): side by side, or 2.8 m and more behind.
		"spawn": {
			"a": [Vector2(-12.8, -1.5), Vector2(-12.8, 1.5), Vector2(-12.0, 2.8), Vector2(-12.8, -5.0), Vector2(-12.8, 5.0), Vector2(-12.8, -6.5), Vector2(-10.0, -1.5), Vector2(-10.0, 1.5)],
			"b": [Vector2(12.8, -1.5), Vector2(13.2, 1.5), Vector2(12.0, -2.8), Vector2(12.8, -5.0), Vector2(13.6, 5.0), Vector2(12.8, -6.5), Vector2(10.0, -1.5), Vector2(10.0, -4.0)],
			"big_a": [Vector2(-11.4, 0.0), Vector2(-10.8, 3.4)], "big_b": [Vector2(11.4, 0.0), Vector2(10.8, -3.4)],
			"ring": [Vector2(-12.8, -1.5), Vector2(13.8, 2.0), Vector2(1.8, -9.8), Vector2(-1.6, 9.8), Vector2(8.2, 9.8), Vector2(-7.8, -9.8), Vector2(11.2, -7.0), Vector2(-8.2, 5.2)],
			"hill": Vector2(0.0, -6.9),
		},
		"pits": [Vector3(-4.6, 0.0, 0.0), Vector3(4.6, 0.0, 0.0)],
		"hazards": [{"type": "wrath", "first": 13.0, "period": 16.0, "shrink": 0.9, "min": 9.5}],
	},
	"hippodrome": {
		"name": "The Hippodrome",
		"rules": "A horn, and the gate opens: a team of four with a scythed chariot runs a lap of the track, and each lap is faster. Keep off the track when the horn sounds. The track is packed hard: the footing is good. Hay bales, troughs, wrecks and low walls break under heavy blows.",
		"sky": "noon",
		"half": Vector2(18.0, 11.0),
		"bowl": false,
		"look": {
			# The circus at noon, the sun high and hot, the air thick with the dust of the track.
			"sun_rot": Vector3(-52.0, 35.0, 0.0), "sun_color": Color(1.0, 0.93, 0.8), "sun_energy": 1.9,
			"ambient_color": Color(0.62, 0.72, 0.92), "ambient_energy": 0.7, "exposure": 0.82,
			"fog_color": Color(0.86, 0.78, 0.62), "fog_density": 0.0035, "vol_density": 0.0045, "vol_albedo": Color(0.92, 0.82, 0.62), "vol_aniso": 0.6,
			"glow": 0.8, "saturation": 1.12, "contrast": 1.12, "ground": Color(0.62, 0.5, 0.36), "skyline": true,
			"sky": {"top_color": Color(0.08, 0.27, 0.7), "mid_color": Color(0.32, 0.58, 0.9), "horizon_color": Color(0.82, 0.87, 0.9), "glow_color": Color(1.0, 0.92, 0.74),
				"ground_color": Color(0.45, 0.4, 0.33), "cloud_light": Color(1.0, 0.99, 0.96), "cloud_shade": Color(0.52, 0.58, 0.7), "cover": 0.5, "wind": 0.012, "cirrus": 0.4,
				"glow_amount": 0.3, "sun_size": 0.75, "rays": 0.1, "stars_amount": 0.0, "moon": 0.0, "haze": 0.7},
		},
		"music": "hippodrome",
		"mods": {"footing": 1.1},
		# Where the fighters come in (ArenaMap.spawn_at; tools: the places were searched for on the map's own footprints, every one a stride and more from the cover, the walls, the fire
		# pits' and the god's gold, the chariot's track): `a` the west gate's eight (the players, the first side), `b` the east gate's (the foes, the second side), `big_a` and `big_b` two
		# clear places a side for the great ones (a beast, a giant, a boss), `ring` eight spread over the court for a fight of everyone for himself, `hill` the hill's middle. No man of a
		# side stands in front of another within a weapon's reach (a sword held out by the man behind was in the back of the man ahead): side by side, or 2.8 m and more behind.
		"spawn": {
			"a": [Vector2(-15.8, 0.0), Vector2(-15.8, -1.5), Vector2(-15.8, 1.5), Vector2(-14.8, 2.7), Vector2(-15.4, -3.0), Vector2(-14.8, 4.2), Vector2(-15.8, 6.7), Vector2(-14.0, 5.5)],
			"b": [Vector2(15.8, 0.0), Vector2(15.8, -1.5), Vector2(15.8, 1.5), Vector2(14.8, 2.7), Vector2(15.4, -3.0), Vector2(14.8, 4.2), Vector2(15.8, 6.7), Vector2(14.0, 5.5)],
			"big_a": [Vector2(-15.2, 0.0), Vector2(-13.7, 5.1)], "big_b": [Vector2(15.2, 0.0), Vector2(13.7, 5.1)],
			"ring": [Vector2(-15.8, 0.0), Vector2(16.8, -9.8), Vector2(5.2, 9.8), Vector2(-0.8, -9.4), Vector2(-7.4, 9.4), Vector2(8.2, -1.6), Vector2(15.0, 6.6), Vector2(-10.8, -9.8)],
			"hill": Vector2(0.0, 4.0),
		},
		"pits": [],
		"hazards": [{"type": "race", "track": {"a": 6.0, "r": 6.2}, "first": 8.0, "period": 28.0, "shrink": 0.93, "min": 16.5, "speed": 7.0, "grow": 0.05, "tele": 3.0, "gate_x": -26.0, "exit_x": 26.0}],
	},
}

const PIT_BED_R := 0.52  # m: the bed of coals inside the ring, solid
const PIT_BED_H := 0.24
const PIT_R := 0.55      # m: how near a fire pit's middle a man's trunk is to be burnt by it (the bed of coals is 0.56 across the half)
const WALL_H := 40.0     # the colliders' height (the colosseum's ring is as high: nothing flung sails out of the map)
const WALL_T := 1.3      # and their thickness
const PITCH := 3.0       # m: a length of the precinct's wall
const WALL_IN := 0.7     # m: how far the wall's model stands out from its inner face
const GATE_HALF := 2.1   # m: half the width of a ludus gate

static func has(id) -> bool:
	return MAPS.has(String(id))

## What the arenas are called in a list and what the colosseum's round says of itself (the maps' own are in MAPS).
const COLOSSEUM := "colosseum"
const COLOSSEUM_NAME := "The Colosseum"
const COLOSSEUM_RULES := "The round arena of the games, with its crowd in the stands. Nothing but the fight."

## The arenas a bout can be fought in, as Training offers them: the colosseum's round first, then the maps.
static func choices() -> Array:
	return [COLOSSEUM] + MAPS.keys()

## A choice read back from a save or a start, made safe: one of `choices()`, else the colosseum.
static func clean_choice(v) -> String:
	var s := String(v) if v is String or v is StringName else COLOSSEUM
	return s if MAPS.has(s) else COLOSSEUM

static func name_of(id) -> String:
	return String(info(id).get("name", COLOSSEUM_NAME))

static func rules_of(id) -> String:
	return String(info(id).get("rules", COLOSSEUM_RULES))

## The music of a bout on the arena: a map with a tune of its own (`music`, a mood of Music.MOODS) plays it for a fight and for a hunt; a boss keeps his own, and so does the end of a bout.
static func mood_of(id, mood: String) -> String:
	var own := String(info(id).get("music", ""))
	return own if own != "" and (mood == "fight" or mood == "beast") and Music.MOODS.has(own) else mood

## The time of day a bout on the arena is fought under: a map's own, else the one asked for.
static func sky_of(id, otherwise := "noon") -> String:
	return String(info(id).get("sky", otherwise))

static func info(id) -> Dictionary:
	return MAPS.get(String(id), {})

# ---------------------------------------------------------------------------------------------------------
# Where the fighters come in (the owner: "the enemies and the players are to come in at places that make sense on the map", "places for up to eight real players and bots, for the multiplayer and
# the campaign"). A map's `spawn` (MAPS): the two gates' ends of the court, the players' at the west and the foes' at the east, eight to a side and two more for the great ones; eight spread
# over the court for a fight of everyone for himself; the hill's middle. The colosseum has none: its men come in where they always did (Match, Modes).

const SPAWN_Y := 0.02
const SPAWN_MAN := 0.7     # m: the room a man takes where he comes in (two men 1.4 m apart: the places of a side are 1.5 m and more)
const SPAWN_BIG := 1.3     # and a great one (a beast, a giant, a boss)

static func has_spawns(id) -> bool:
	return info(id).get("spawn") is Dictionary

## The places of one of a map's lists (`a`, `b`, `big_a`, `big_b`, `ring`) on its floor; none where there is no such list (the colosseum, a name nobody knows).
static func spawn_list(id, list: String) -> Array:
	var out := []
	var sp = info(id).get("spawn")
	if sp is Dictionary:
		for v in (sp as Dictionary).get(list, []):
			out.append(Vector3((v as Vector2).x, SPAWN_Y, (v as Vector2).y))
	return out

## The place of the `i`-th of a list: his own, or, where that one is too near a place given out already (`taken`: [{p, r}], the others who come in with him), the next of the list that
## is not; a great one (`big`) from his side's two clear places first. The place and the room he takes are added to `taken`. Vector3.INF where the map has no such list.
static func spawn_pick(id, list: String, i: int, big: bool, taken: Array) -> Vector3:
	var r := SPAWN_BIG if big else SPAWN_MAN
	var best := Vector3.INF
	var best_gap := -INF
	for ln in (["big_" + list, list] if big else [list]):
		var ps := spawn_list(id, ln)
		for k in ps.size():
			var p: Vector3 = ps[(maxi(0, i) + k) % ps.size()]
			var gap := INF
			for q in taken:
				gap = minf(gap, Vector2(p.x - (q.p as Vector3).x, p.z - (q.p as Vector3).z).length() - r - float(q.r))
			if gap >= 0.0:
				taken.append({"p": p, "r": r})
				return p
			if gap > best_gap:
				best_gap = gap
				best = p
	if best != Vector3.INF:
		taken.append({"p": best, "r": r})
	return best

## The middle of the hill (King of the Hill): the map's own, the middle of the sand otherwise.
static func hill_of(id) -> Vector3:
	var sp = info(id).get("spawn")
	var h = (sp as Dictionary).get("hill") if sp is Dictionary else null
	return Vector3((h as Vector2).x, 0.0, (h as Vector2).y) if h is Vector2 else Vector3.ZERO

## The way a man at `p` faces as he comes in: toward the middle of the court.
static func face_middle(p: Vector3) -> float:
	return atan2(-p.x, -p.z)

## `p` moved to the nearest ground that is the court's and no cover's: inside the walls by `margin` and that far from every footprint of `obs` (obstacles_of). For what comes in at a place
## worked out for the colosseum's round (a beast let in by a decree, what falls from the Emperor's box): the round's far side is beyond a court's wall. `p` itself where it is free already.
static func free_near(id, obs: Array, p: Vector3, margin := 0.8) -> Vector3:
	if not has(id):
		return p
	var h := half_of(id)
	var ok := func(q: Vector3) -> bool:
		if absf(q.x) > h.x - margin or absf(q.z) > h.y - margin:
			return false
		for o in obs:
			var mn: Vector2 = o.min
			var mx: Vector2 = o.max
			if Vector2(maxf(maxf(mn.x - q.x, 0.0), q.x - mx.x), maxf(maxf(mn.y - q.z, 0.0), q.z - mx.y)).length() < margin:
				return false
		return true
	var q0 := Vector3(clampf(p.x, -h.x + margin, h.x - margin), p.y, clampf(p.z, -h.y + margin, h.y - margin))
	if ok.call(q0):
		return q0
	for ring in range(1, 41):
		var rr := 0.25 * ring
		for k in 16:
			var a := TAU * k / 16.0
			var q := Vector3(q0.x + cos(a) * rr, p.y, q0.z + sin(a) * rr)
			if ok.call(q):
				return q
	return q0

## Whether the arena is the colosseum's round (ring wall, sand disc, stands, torches, the pebbles along the wall): every theme but a map's.
static func round_of(id) -> bool:
	return not has(id)

## Whether the map is fought in the colosseum's bowl, its stands and its crowd, or inside walls of its own.
static func bowl_of(id) -> bool:
	return bool(info(id).get("bowl", true))

## How far the court reaches from its middle, east-west and north-south (the faces of its walls); the colosseum's round of 15 where it is no map.
static func half_of(id) -> Vector2:
	var h = info(id).get("half")
	return h as Vector2 if h is Vector2 else Vector2(Arena.RADIUS, Arena.RADIUS)

## What every man standing on the map is given: {footing: ..}, multiplied into his own.
static func mods_of(id) -> Dictionary:
	return (info(id).get("mods", {}) as Dictionary).duplicate()

## The traps that are a map's own (a guest builds them from the map it is told, not from the start's list of the decrees' traps).
const MAP_HAZARDS := ["wrath", "race"]
static func hazards_of(id) -> Array:
	return (info(id).get("hazards", []) as Array).duplicate(true)

static func pits_of(id) -> Array:
	return (info(id).get("pits", []) as Array).duplicate()

## The footprints the bots steer round, [{min: Vector2, max: Vector2}] in x, z, as the map's cover put them on the arena (empty for the colosseum).
static func obstacles_of(arena: Node) -> Array:
	return arena.get_meta("obstacles", []) if arena != null and arena.has_meta("obstacles") else []

## The map's props that can be broken, by their numbers (a broken one's place is null from then on): none in the colosseum.
static func breakables_of(arena: Node) -> Array:
	return arena.get_meta("breakables", []) if arena != null and arena.has_meta("breakables") else []

## The prop of that number, if it still stands.
static func breakable(arena: Node, pid: int) -> Breakable:
	var list := breakables_of(arena)
	if pid < 0 or pid >= list.size():
		return null
	var b = list[pid]
	return b as Breakable if is_instance_valid(b) and not (b as Breakable).broken else null

## `p` kept `inset` inside the court (the camera's: a hand's width inside the wall): a rectangle for a map, the colosseum's round otherwise.
static func limit(id, p: Vector3, inset := 0.25) -> Vector3:
	if not has(id):
		var r := Arena.RADIUS - inset
		var flat := Vector2(p.x, p.z)
		if flat.length() > r:
			flat = flat.normalized() * r
		return Vector3(flat.x, p.y, flat.y)
	var h := half_of(id)
	return Vector3(clampf(p.x, -h.x + inset, h.x - inset), p.y, clampf(p.z, -h.y + inset, h.y - inset))

# ---------------------------------------------------------------------------------------------------------
# The walls the men are held in: four tall boxes, the colosseum's ring wall's work (Arena.build calls it where it builds no ring).

static func walls(arena: Node3D, id: String) -> void:
	var h := half_of(id)
	var t := WALL_T
	for sd in [-1.0, 1.0]:
		_box_body(arena, Vector3(0, WALL_H * 0.5 - 1.0, sd * (h.y + t * 0.5)), Vector3(2.0 * (h.x + t), WALL_H, t))   # (south and north, past the corners)
		_box_body(arena, Vector3(sd * (h.x + t * 0.5), WALL_H * 0.5 - 1.0, 0), Vector3(t, WALL_H, 2.0 * (h.y + t)))   # (east and west)

# ---------------------------------------------------------------------------------------------------------

## Dresses a built arena as the map `id`: the colliders and the footprints always, the look (floor, walls, props, flames) when `visuals`.
static func dress(arena: Arena, id: String, visuals := true) -> void:
	if not has(id) or arena == null:
		return
	arena.set_meta("map", id)
	Breakable.quiet = not visuals
	var obs: Array = []
	var holder := Node3D.new()
	holder.name = "Map_" + id
	arena.add_child(holder)
	match id:
		"temple":
			_temple(arena, holder, obs, visuals)
		"hippodrome":
			_hippodrome(arena, holder, obs, visuals)
	arena.set_meta("obstacles", obs)
	# The props that can be broken, numbered in the order the map made them (the same on every machine that builds the map: what the host tells of one, a guest does to his).
	var props := []
	for c in holder.get_children():
		if c is Breakable:
			(c as Breakable).pid = props.size()
			props.append(c)
	arena.set_meta("breakables", props)
	if visuals:
		atmosphere(arena, id)

## The sky of a map's look: the map shader (shaders/sky_map.gdshader) with the look's colours, the noise of the clouds and the photograph of the stars of the colosseum's own.
static func sky_material(id: String) -> ShaderMaterial:
	var look: Dictionary = info(id).get("look", {})
	var old := Arena.sky_material(true)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sky_map.gdshader")
	m.set_shader_parameter("clouds_noise", old.get_shader_parameter("clouds_noise"))
	m.set_shader_parameter("stars", Arena.load_texture("res://art/sky/night_stars.jpg"))
	var sk: Dictionary = look.get("sky", {})
	for k in sk:
		m.set_shader_parameter(k, sk[k])
	return m

## What the map's light and air are, over what the arena was built with (drawing only): its sky, the sun's colour and height, the ambient light, the fog, the glow, the grade.
static func atmosphere(arena: Arena, id: String) -> void:
	var look: Dictionary = info(id).get("look", {})
	var e: Environment = arena.env
	if look.is_empty() or e == null or e.sky == null:
		return
	e.sky.sky_material = sky_material(id)
	var sun: DirectionalLight3D = arena.sun
	if sun != null:
		var r: Vector3 = look.get("sun_rot", Vector3(-38.0, 35.0, 0.0))
		sun.rotation = Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))
		sun.light_color = look.get("sun_color", sun.light_color)
		sun.light_energy = float(look.get("sun_energy", sun.light_energy))
	e.ambient_light_color = look.get("ambient_color", e.ambient_light_color)
	e.ambient_light_energy = float(look.get("ambient_energy", e.ambient_light_energy))
	e.tonemap_exposure = float(look.get("exposure", e.tonemap_exposure))
	e.fog_light_color = look.get("fog_color", e.fog_light_color)
	e.fog_density = float(look.get("fog_density", e.fog_density))
	if e.volumetric_fog_enabled:
		e.volumetric_fog_density = float(look.get("vol_density", e.volumetric_fog_density))
		e.volumetric_fog_albedo = look.get("vol_albedo", e.volumetric_fog_albedo)
		e.volumetric_fog_anisotropy = float(look.get("vol_aniso", e.volumetric_fog_anisotropy))
	if e.glow_enabled:
		e.glow_intensity = float(look.get("glow", e.glow_intensity))
	e.adjustment_saturation = float(look.get("saturation", e.adjustment_saturation))
	e.adjustment_contrast = float(look.get("contrast", e.adjustment_contrast))
	# The colosseum's Rome far off in the haze is this map's own only where its look says so; else the map's own surroundings take its place.
	var sky_line := arena.get_node_or_null("Skyline")
	if sky_line != null:
		sky_line.visible = bool(look.get("skyline", false))

## A model that casts no shadow of its own (a floor: the sun's shadow maps are for what stands on it).
static func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)

static func _rect(obs: Array, centre: Vector3, half_x: float, half_z: float) -> void:
	obs.append({"min": Vector2(centre.x - half_x, centre.z - half_z), "max": Vector2(centre.x + half_x, centre.z + half_z)})

static func _box_body(parent: Node3D, centre: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	parent.add_child(b)
	b.position = centre
	return b

static func _column_body(parent: Node3D, centre: Vector3, r: float, h: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	b.add_child(cs)
	parent.add_child(b)
	b.position = centre + Vector3(0, h * 0.5, 0)
	return b

## A low wall 3.1 m long lying along x (`along_z` false) or along z, its middle at (x, z). It can be broken (Breakable).
static func _wall(holder: Node3D, obs: Array, x: float, z: float, along_z: bool, visuals: bool) -> void:
	_prop_box(holder, obs, "low_wall", "stone", Vector3(x, 0, z), PI / 2.0 if along_z else 0.0, 1.55, 0.3, 0.92, visuals)

static func _broken_column(holder: Node3D, obs: Array, x: float, z: float, visuals: bool) -> void:
	_rect(obs, Vector3(x, 0, z), 0.5, 0.5)
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = 2.0
	Breakable.make(holder, "column_broken", "stone", Vector3(x, 0, z), x * 1.7 + z, shape, Vector3(0, 1.0, 0), obs, obs[obs.size() - 1], visuals)

## A prop on the court that a blow can break: its model, a box for a man to run into (half sizes hx, hz, height h; `yaw` turns both), and its footprint for the bots, which goes when it does.
static func _prop_box(holder: Node3D, obs: Array, model: String, kind: String, at: Vector3, yaw: float, hx: float, hz: float, h: float, visuals: bool, hp_mul := 1.0) -> Breakable:
	var c := absf(cos(yaw))
	var sn := absf(sin(yaw))
	_rect(obs, at, hx * c + hz * sn, hx * sn + hz * c)
	var shape := BoxShape3D.new()
	shape.size = Vector3(hx * 2.0, h, hz * 2.0)
	var b := Breakable.make(holder, model, kind, Vector3(at.x, 0, at.z), yaw, shape, Vector3(0, h * 0.5, 0), obs, obs[obs.size() - 1], visuals, hp_mul)
	if visuals:
		Breakable.warm(model)
	return b

## A brazier on the sand: the model, its light, its flame, smoke and the embers rising off it.
static func _brazier(arena: Arena, holder: Node3D, at: Vector3, seed_: int, model := "brazier", top_y := 1.55) -> void:
	VoxelArt.place(holder, model, at, 0.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 2.2 if model == "brazier" else 3.2
	l.omni_range = 6.5 if model == "brazier" else 9.0
	l.omni_attenuation = 1.3
	l.light_volumetric_fog_energy = 2.0
	holder.add_child(l)
	l.position = at + Vector3(0, top_y + 0.3, 0)
	arena.torches.append(l)
	var top := Node3D.new()
	holder.add_child(top)
	top.position = at + Vector3(0, top_y, 0)
	if Fx.current:
		var f := Fx.current.emitter("brazier", top, 60, 0.18)
		if f:
			f.emitting = true
		var sm := Fx.current.emitter("smoke", top, 8, 0.1)
		if sm:
			sm.emitting = true
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var embers := []
	for k in 14:
		embers.append(top.position + Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2)))
	arena._specks("Embers" + str(seed_), embers, Color(1.0, 0.5, 0.14, 1.0), 1.4, 2.4, 0.05, 0.024, seed_)

## A fire pit let into the paving: its model, the flame licking up from the coals, its light and the embers rising.
static func _fire_pit(arena: Arena, holder: Node3D, at: Vector3, seed_: int) -> void:
	VoxelArt.place(holder, "fire_pit", at, 0.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.light_energy = 2.0
	l.omni_range = 6.0
	l.omni_attenuation = 1.3
	l.light_volumetric_fog_energy = 2.0
	holder.add_child(l)
	l.position = at + Vector3(0, 0.9, 0)
	arena.torches.append(l)
	var top := Node3D.new()
	holder.add_child(top)
	top.position = at + Vector3(0, 0.3, 0)
	if Fx.current:
		var f := Fx.current.emitter("brazier", top, 70, 0.36)
		if f:
			f.emitting = true
		var sm := Fx.current.emitter("smoke", top, 8, 0.14)
		if sm:
			sm.emitting = true
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var embers := []
	for k in 16:
		embers.append(top.position + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4)))
	arena._specks("Embers" + str(seed_), embers, Color(1.0, 0.5, 0.14, 1.0), 1.6, 2.6, 0.06, 0.026, seed_)

# ---------------------------------------------------------------------------------------------------------
# The floor: the arena's own sand shader (shaders/sand.gdshader) over other textures, laid on a rectangle, a stadium's track or its infield.

static func _floor_material(tex_a: String, tex_b: String, tint := 1.0) -> ShaderMaterial:
	var maps := {}
	for k in ["sand_alb", "sand_nrm", "earth_alb", "earth_nrm"]:
		var f: String = {"sand_alb": tex_a + "_albedo", "sand_nrm": tex_a + "_normal", "earth_alb": tex_b + "_albedo", "earth_nrm": tex_b + "_normal"}[k]
		maps[k] = Arena.load_texture("res://art/textures/%s.webp" % f)
	var sh = load("res://shaders/sand.gdshader")
	if sh == null or maps.values().has(null):
		return null
	var sm := ShaderMaterial.new()
	sm.shader = sh
	for k in maps:
		sm.set_shader_parameter(k, maps[k])
	sm.set_shader_parameter("radius", Arena.RADIUS)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("rake", 0.0)
	return sm

## The ground out beyond the court's walls, flat and dull, so that what the sun throws of the walls lands on something and nothing hangs in the haze.
static func _outside(arena: Node3D, color := Color(0.58, 0.47, 0.33)) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Outside"
	var pm := PlaneMesh.new()
	pm.size = Vector2(420.0, 420.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	pm.material = mat
	mi.mesh = pm
	mi.position = Vector3(0, -0.03, 0)
	arena.add_child(mi)

static func _floor_rect(arena: Node3D, name_: String, mat: Material, half: Vector2, y: float) -> void:
	if mat == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = name_
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0 * half.x + 2.0, 2.0 * half.y + 2.0)
	pm.material = mat
	mi.mesh = pm
	mi.position = Vector3(0, y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.add_child(mi)

## The outline of a stadium (two straights of half-length `a` and an end of radius `rho` at each, long along x, its middle at the origin) as (x, z) points, going round once.
static func _stadium_pts(a: float, rho: float, per_arc := 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in per_arc + 1:
		var t := PI * float(i) / per_arc
		pts.append(Vector2(a + rho * sin(t), -rho * cos(t)))
	for i in per_arc + 1:
		var t := PI * float(i) / per_arc
		pts.append(Vector2(-a - rho * sin(t), rho * cos(t)))
	return pts

## A flat ribbon between two stadium outlines (`rho_in` 0: the whole stadium inside `rho_out`), lying `y` over the sand, a material of its own.
static func _stadium_mesh(a: float, rho_in: float, rho_out: float, y: float, mat: Material) -> MeshInstance3D:
	var outer := _stadium_pts(a, rho_out)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var n := outer.size()
	if rho_in <= 0.0:
		verts.append(Vector3(0, y, 0))
		norms.append(Vector3.UP)
		for i in n:
			verts.append(Vector3(outer[i].x, y, outer[i].y))
			norms.append(Vector3.UP)
		for i in n:
			idx.append_array([0, 1 + i, 1 + (i + 1) % n])
	else:
		var inner := _stadium_pts(a, rho_in)
		for i in n:
			verts.append(Vector3(inner[i].x, y, inner[i].y))
			verts.append(Vector3(outer[i].x, y, outer[i].y))
			norms.append(Vector3.UP)
			norms.append(Vector3.UP)
		for i in n:
			var b := i * 2
			var c := ((i + 1) % n) * 2
			idx.append_array([b, b + 1, c, b + 1, c + 1, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# ---------------------------------------------------------------------------------------------------------
# The precinct: a length of the wall every PITCH round the court, a ludus gate in each short end, a column at each corner; `skip_north` leaves out a length of the north wall (where a portico stands).

static func _precinct(holder: Node3D, half: Vector2, skip_north := 0.0) -> void:
	var n_x := int(ceil(2.0 * half.x / PITCH - 0.001))
	for i in n_x:
		var x := -0.5 * n_x * PITCH + PITCH * (float(i) + 0.5)
		VoxelArt.place(holder, "precinct_wall", Vector3(x, 0, -half.y - WALL_IN), 0.0)
		if absf(x) > skip_north:
			VoxelArt.place(holder, "precinct_wall", Vector3(x, 0, half.y + WALL_IN), PI)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for k in int(ceil((half.y - GATE_HALF) / PITCH - 0.001)):
				VoxelArt.place(holder, "precinct_wall", Vector3(sx * (half.x + WALL_IN), 0, sz * (GATE_HALF + PITCH * (float(k) + 0.5))), -sx * PI / 2.0)
		VoxelArt.place(holder, "ludus_gate", Vector3(sx * (half.x + 0.8), 0, 0), -sx * PI / 2.0)
		for sz in [-1.0, 1.0]:
			VoxelArt.place(holder, "column", Vector3(sx * (half.x + 0.7), 0, sz * (half.y + 0.7)), 0.0)

# ---------------------------------------------------------------------------------------------------------

static func _temple(arena: Arena, holder: Node3D, obs: Array, visuals: bool) -> void:
	var half := half_of("temple")
	# The temple at the north: its podium and steps are a solid block to the men, whatever the model draws (its steps' foot on the court's north face).
	_box_body(holder, Vector3(0, 10.0, half.y + 2.6), Vector3(21.8, 20.0, 5.2))   # (as high as the front it holds up: nothing is to land on a top that is not drawn)
	_rect(obs, Vector3(0, 0, half.y + 2.6), 10.9, 2.6)
	# The altar and the precinct of low walls round it: closed on the north, open to the south by a gap the width of a man and a half, open at both ends (the fire pits burn there).
	_box_body(holder, Vector3(0, 0.72, 0), Vector3(5.0, 1.45, 2.6))
	_rect(obs, Vector3(0, 0, 0), 2.5, 1.3)
	for p in pits_of("temple"):
		_rect(obs, p, 0.9, 0.9)
		obs[obs.size() - 1]["soft"] = true   # (the bots keep off the fire; the fire is open to a man, but he steps over the pit's rim to it)
		# (Solid where it is drawn, user: he stood inside its stones. The ring of stones and its coping, 0.5 to 0.88 out, and the bed of coals inside it, a man's ankle high: he
		# steps up onto the coals and burns there.)
		_rim(holder, p, 0.69, 0.38, 0.36, 14)
		_column_body(holder, p, PIT_BED_R, PIT_BED_H)
	_wall(holder, obs, -1.55, 2.9, false, visuals)
	_wall(holder, obs, 1.55, 2.9, false, visuals)
	_wall(holder, obs, -2.45, -2.9, false, visuals)
	_wall(holder, obs, 2.45, -2.9, false, visuals)
	# The lanes, north and south of it: a low wall along each lane's far reach, and a broken column or two beside the altar's end.
	for p in [Vector2(-8.4, -6.8), Vector2(8.4, -6.8), Vector2(-8.4, 6.8), Vector2(8.4, 6.8)]:
		_wall(holder, obs, p.x, p.y, false, visuals)
	for p in [Vector2(-3.6, -7.9), Vector2(3.6, -7.9), Vector2(-3.6, 7.9), Vector2(3.6, 7.9)]:
		_broken_column(holder, obs, p.x, p.y, visuals)
	# The two colossi in the north corners (Mars and his sister Bellona, each 10 m of bronze on a plinth): a solid mass, a landmark from every side of the court.
	for sx in [-1.0, 1.0]:
		_block(holder, obs, Vector3(sx * 12.2, 0, 8.3), 2.9, 2.4, 16.0)   # (the colossus is 14.4 m: its collider is taller, so that nothing stands on a top that is not there)
	# Two marble statues in the south corners, a table of offerings and a fallen column in each lane, memorial stones along the walls.
	for sx in [-1.0, 1.0]:
		_prop_box(holder, obs, "statue_marble", "marble", Vector3(sx * 12.7, 0, -8.8), atan2(-sx * 12.7, 8.8), 0.62, 0.62, 3.0, visuals, 1.6)
	_prop_box(holder, obs, "offering_table", "marble", Vector3(-6.0, 0, 5.7), 0.0, 0.92, 0.5, 1.0, visuals)
	_prop_box(holder, obs, "offering_table", "marble", Vector3(6.4, 0, -5.4), PI, 0.92, 0.5, 1.0, visuals)
	_prop_box(holder, obs, "fallen_column", "stone", Vector3(-10.0, 0, -3.3), 0.0, 2.35, 0.6, 1.1, visuals, 1.3)
	_prop_box(holder, obs, "fallen_column", "stone", Vector3(10.2, 0, 3.6), 0.35, 2.35, 0.6, 1.1, visuals, 1.3)
	for p in [Vector2(-14.3, 6.2), Vector2(14.3, -6.0), Vector2(-5.6, -10.5), Vector2(5.8, 10.3)]:
		_prop_box(holder, obs, "stele", "stone", Vector3(p.x, 0, p.y), 0.0 if absf(p.x) < 14.0 else (-PI / 2.0 if p.x > 0 else PI / 2.0), 0.45, 0.25, 1.9, visuals)
	# Jars in the corners of the north and south walls.
	for a in [[Vector3(-13.6, 0, -9.6), 0.5], [Vector3(13.6, 0, 9.2), 3.4], [Vector3(-13.8, 0, 9.6), 1.9]]:
		_prop_box(holder, obs, "amphora_stack", "clay", a[0], a[1], 0.7, 0.55, 0.9, visuals)
	# The braziers' stands and the heaps of rubble are solid, seen or not.
	for p in TEMPLE_BRAZIERS:
		_pillar(holder, obs, Vector3(p.x, 0, p.y), BRAZIER_FOOT, BRAZIER_HEIGHT)
	for r in TEMPLE_RUBBLE:
		var sz: Vector3 = RUBBLE_SIZE[r[2]]
		_block(holder, obs, Vector3(r[0], 0, r[1]), sz.x, sz.z, sz.y, r[3])
	if not visuals:
		return
	var arena_floor := arena.get_node_or_null("Sand")
	if arena_floor != null:
		arena_floor.visible = false
	_outside(arena, info("temple").get("look", {}).get("ground", Color(0.2, 0.15, 0.12)))
	var floor_m := VoxelArt.place(holder, "temple_floor", Vector3.ZERO, 0.0)
	if floor_m != null:
		_no_shadow(floor_m)
	_wall_run(holder, half)
	VoxelArt.place(holder, "temple_front2", Vector3(0, 0, half.y + 4.2), PI)
	VoxelArt.place(holder, "altar", Vector3(0, 0, 0), 0.0)
	# The altar's bowl burns: a light and a flame on it.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.6, 0.28)
	lamp.light_energy = 2.6
	lamp.omni_range = 8.0
	lamp.light_volumetric_fog_energy = 2.0
	holder.add_child(lamp)
	lamp.position = Vector3(0, 2.0, 0)
	arena.torches.append(lamp)
	var top := Node3D.new()
	holder.add_child(top)
	top.position = Vector3(0, 1.35, 0)
	if Fx.current:
		var f := Fx.current.emitter("brazier", top, 60, 0.3)
		if f:
			f.emitting = true
	for p in pits_of("temple"):
		_fire_pit(arena, holder, p, 71 + int(absf(p.x) * 10.0))
	# The tall braziers: at the gates, at the temple's steps and at the south wall's middle.
	var bi := 0
	for p in TEMPLE_BRAZIERS:
		_brazier(arena, holder, Vector3(p.x, 0, p.y), 91 + bi, "brazier_tall", 3.45)
		bi += 1
	# The colossi and the statues, the offerings, the fallen columns, the stones, the heaps of rubble and the jars.
	for sx in [-1.0, 1.0]:
		VoxelArt.place(holder, "colossus", Vector3(sx * 12.2, 0, 8.3), PI)
	for r in TEMPLE_RUBBLE:
		VoxelArt.place(holder, r[2], Vector3(r[0], 0, r[1]), r[3])
	_backdrop_temple(arena, holder, half)

## The heaps of rubble on the Temple Court's ground, [x, z, model, yaw], and the size of each model's pile (half its length, its height, half its width): low piles, solid to a man (he runs into one,
## or over it as he does a low wall: the owner, "the things in the middle of the map are to be solid, and a man is to be able to bump into them").
## (Solid, they keep a man's width off the places the fighters come in at, the hill and the loose things: the four of the nine that lay on places the fighters come in at, two of them in the
## gates' mouths, are gone, and the rest moved a step or two or not at all.)
const TEMPLE_RUBBLE := [[-4.8, 5.2, "rubble_a", 0.4], [7.6, 5.6, "rubble_b", 2.0], [3.7, -8.2, "rubble_a", 3.6], [-1.2, 7.8, "rubble_b", 2.6], [-8.0, -7.8, "rubble_a", 0.2]]
const RUBBLE_SIZE := {"rubble_a": Vector3(0.8, 0.55, 0.6), "rubble_b": Vector3(0.9, 0.5, 0.55)}
## The tall braziers at the Temple Court's gates, at the temple's steps and at the south wall's middle, and at the Hippodrome's gates: a stand a man runs into (a pillar of its foot's width).
const TEMPLE_BRAZIERS := [Vector2(-13.3, 3.6), Vector2(13.3, -3.6), Vector2(-13.3, -3.6), Vector2(13.3, 3.6), Vector2(-5.6, 10.0), Vector2(5.6, 10.0), Vector2(-4.6, -10.3), Vector2(4.6, -10.3)]
const HIPPODROME_BRAZIERS := [Vector2(-16.8, 2.6), Vector2(-16.8, -2.6), Vector2(16.8, 2.6), Vector2(16.8, -2.6)]   # (clear of the scythes' 2.9 m by the race's lane at z -6.2)
const BRAZIER_FOOT := 0.4      # the stand's three legs at a man's knee and shin: the radius of its pillar (m)
const BRAZIER_HEIGHT := 3.5

## A pillar the footprint of which the bots steer round.
static func _pillar(holder: Node3D, obs: Array, at: Vector3, r: float, h: float) -> void:
	_column_body(holder, at, r, h)
	_rect(obs, at, r, r)

## A low rim round a fire pit (`n` boxes in a ring, the fire inside it open): a man comes at it from outside and steps over it into the fire.
static func _rim(holder: Node3D, centre: Vector3, r: float, thick: float, h: float, n: int) -> void:
	var seg := TAU * r / float(n) * 1.08
	for k in n:
		var a := TAU * float(k) / float(n)
		var b := _box_body(holder, Vector3(centre.x + cos(a) * r, h * 0.5, centre.z + sin(a) * r), Vector3(thick, h, seg))
		b.rotation.y = -a

## A solid footprint on the court (an `ax` yaw turns it): the collider, a footprint for the bots.
static func _block(holder: Node3D, obs: Array, at: Vector3, hx: float, hz: float, h: float, yaw := 0.0) -> void:
	var b := _box_body(holder, Vector3(at.x, h * 0.5, at.z), Vector3(hx * 2.0, h, hz * 2.0))
	b.rotation.y = yaw
	var c := absf(cos(yaw))
	var sn := absf(sin(yaw))
	_rect(obs, at, hx * c + hz * sn, hx * sn + hz * c)

## The precinct: three lengths of wall for each of the others. South: ten, mixed. East and west: three each side of the gate. North: two each side of the temple.
const TEMPLE_S := ["plain", "torch", "niche", "trophy", "panel", "panel", "niche", "window", "torch", "breach"]
const TEMPLE_E := [["torch", "niche", "plain"], ["plain", "trophy", "torch"]]   # each side of the gate (south, north), from the gate out
const TEMPLE_W := [["niche", "plain", "torch"], ["torch", "panel", "niche"]]
const TEMPLE_N := [["niche", "torch"], ["torch", "trophy"]]                     # west of the temple, east of it, from the temple out

static func _wall_run(holder: Node3D, half: Vector2) -> void:
	var n_s := int(round(2.0 * half.x / PITCH))
	for i in n_s:
		var x := -0.5 * n_s * PITCH + PITCH * (float(i) + 0.5)
		VoxelArt.place(holder, "tc_wall_" + String(TEMPLE_S[i % TEMPLE_S.size()]), Vector3(x, 0, -half.y - 0.5), 0.0)
	for side in 2:
		var sgn := -1.0 if side == 0 else 1.0     # west, east
		var lists: Array = TEMPLE_W if side == 0 else TEMPLE_E
		for part in 2:
			var zs := -1.0 if part == 0 else 1.0
			for k in 3:
				var z := zs * (GATE_HALF + PITCH * (float(k) + 0.5))
				VoxelArt.place(holder, "tc_wall_" + String(lists[part][k]), Vector3(sgn * (half.x + 0.5), 0, z), -sgn * PI / 2.0)
		VoxelArt.place(holder, "ludus_gate", Vector3(sgn * (half.x + 0.8), 0, 0), -sgn * PI / 2.0)
	# North of the temple's flanks: a length of wall each side, then a plain one (a hair nearer the court, so that the two faces are not one plane) out to the corner.
	for part in 2:
		var sgn := -1.0 if part == 0 else 1.0
		VoxelArt.place(holder, "tc_wall_" + String(TEMPLE_N[part][0]), Vector3(sgn * 12.4, 0, half.y + 0.5), PI)
		VoxelArt.place(holder, "tc_wall_plain", Vector3(sgn * 14.9, 0, half.y + 0.45), PI)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			VoxelArt.place(holder, "column", Vector3(sx * (half.x + 0.7), 0, sz * (half.y + 0.7)), 0.0)

## What stands round the court against the dusk: cypresses in rows beside the walls, umbrella pines, watch towers with their fires, the porticoes of the sanctuary, obelisks.
static func _backdrop_temple(arena: Arena, holder: Node3D, half: Vector2) -> void:
	var ring := Node3D.new()
	ring.name = "Backdrop"
	arena.add_child(ring)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4477
	# Cypresses: two rows along each wall, the near one close (3 to 6 m off the wall), the far one 11 to 17 m off, the trees different in height and a little in girth.
	for row in 2:
		var off0 := 3.0 if row == 0 else 11.0
		var off1 := 6.0 if row == 0 else 17.0
		for side in 4:
			var along := (2.0 * half.x if side < 2 else 2.0 * half.y) + 8.0
			var n := int(along / (4.2 if row == 0 else 5.5))
			for i in n:
				var t := -0.5 * along + along * (float(i) + rng.randf_range(0.1, 0.9)) / float(n)
				var o := rng.randf_range(off0, off1)
				var p := Vector3.ZERO
				match side:
					0: p = Vector3(t, 0, -half.y - o)
					1: p = Vector3(t, 0, half.y + o + (7.0 if absf(t) < 12.5 else 0.0))
					2: p = Vector3(-half.x - o, 0, t)
					3: p = Vector3(half.x + o, 0, t)
				if side == 1 and absf(t) < 13.0 and row == 0:
					continue   # (the temple's own ground)
				var tree := VoxelArt.place(ring, "cypress_a" if rng.randf() < 0.55 else "cypress_b", p, rng.randf() * TAU)
				if tree != null:
					tree.scale = Vector3(1.0, 1.0, 1.0) * rng.randf_range(0.8, 1.3)
					_no_shadow(tree)
	for p in [Vector2(-22.0, -17.0), Vector2(23.0, -19.0), Vector2(-27.0, 14.0), Vector2(28.0, 12.0), Vector2(-9.0, -26.0), Vector2(11.0, -27.0)]:
		var pine := VoxelArt.place(ring, "umbrella_pine", Vector3(p.x, 0, p.y), rng.randf() * TAU)
		if pine != null:
			pine.scale = Vector3.ONE * rng.randf_range(1.0, 1.4)
	# The watch towers, each with its fire, and the long porticoes of the sanctuary beyond them; the obelisks flank the temple.
	for p in [Vector2(-34.0, -25.0), Vector2(36.0, -23.0), Vector2(-36.0, 24.0), Vector2(37.0, 26.0)]:
		var tw := VoxelArt.place(ring, "tower", Vector3(p.x, 0, p.y), atan2(-p.x, -p.y))
		if tw != null:
			_no_shadow(tw)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.55, 0.2)
			l.light_energy = 3.0
			l.omni_range = 16.0
			ring.add_child(l)
			l.position = Vector3(p.x, 23.0, p.y)
	for st in [[0.0, -42.0, 0.0], [-52.0, 6.0, PI * 0.5], [54.0, -4.0, -PI * 0.5], [0.0, 52.0, PI]]:
		var so := VoxelArt.place(ring, "stoa", Vector3(st[0], 0, st[1]), st[2])
		if so != null:
			_no_shadow(so)
	for p in [Vector2(-19.0, 24.0), Vector2(19.0, 24.0), Vector2(0.0, -31.0)]:
		var ob := VoxelArt.place(ring, "obelisk", Vector3(p.x, 0, p.y), 0.0)
		if ob != null:
			_no_shadow(ob)

static func _hippodrome(arena: Arena, holder: Node3D, obs: Array, visuals: bool) -> void:
	var half := half_of("hippodrome")
	# The spina: its barrier 12.4 m long down the middle of the track with the obelisk, the two columns of the Victories and the metae at its ends; the track's lanes go round it.
	_box_body(holder, Vector3(0, 0.5, 0), Vector3(12.6, 1.0, 2.1))   # (to the drawn ends and sides of the barrier: 12.6 m by 2.1)
	_rect(obs, Vector3(0, 0, 0), 6.3, 1.05)
	_box_body(holder, Vector3(0, 20.0, 0), Vector3(1.5, 40.0, 1.5))
	for sx in [-1.0, 1.0]:
		_column_body(holder, Vector3(sx * 2.4, 0, 0), 0.34, 5.0)
		_column_body(holder, Vector3(sx * 5.7, 0, 0), 0.55, 4.2)
	# Cover on the court's ends and its aprons, none in the lanes the chariots take (z = -6.2, west to east) nor in the gladiators' gates (|z| under 2.4): a low wall each side of each gate, a broken column
	# at each corner of the apron, the horses' troughs and bales of hay by the long walls.
	for sx in [-1.0, 1.0]:
		# (A low wall by each gate, on the north side of it only: the south side is the race's lane, whose car and scythes sweep 3 m either side of z = -6.2.)
		_wall(holder, obs, sx * 16.0, 4.2, true, visuals)
		for sz in [-1.0, 1.0]:
			_broken_column(holder, obs, sx * 9.2, sz * 10.0, visuals)
			_prop_box(holder, obs, "water_trough", "wood", Vector3(sx * 3.0, 0, sz * 10.25), 0.0, 1.1, 0.4, 0.8, visuals)
			_prop_box(holder, obs, "hay_bale", "straw", Vector3(sx * 13.0, 0, sz * 10.0), 0.0, 1.0, 0.6, 0.9, visuals)
	for sx in [-1.0, 1.0]:
		_prop_box(holder, obs, "chariot_wreck", "wood", Vector3(sx * 16.7, 0, 8.9), 0.12 * sx, 1.35, 1.0, 1.1, visuals)
	for p in HIPPODROME_BRAZIERS:
		_pillar(holder, obs, Vector3(p.x, 0, p.y), BRAZIER_FOOT, BRAZIER_HEIGHT)
	if not visuals:
		return
	var arena_floor := arena.get_node_or_null("Sand")
	if arena_floor != null:
		arena_floor.visible = false
	_outside(arena, info("hippodrome").get("look", {}).get("ground", Color(0.62, 0.5, 0.36)))
	var floor_m := VoxelArt.place(holder, "circus_floor", Vector3.ZERO, 0.0)
	if floor_m != null:
		_no_shadow(floor_m)
	VoxelArt.place(holder, "spina2", Vector3.ZERO, 0.0)
	# The two ends: the starting gates on the west (turned to face east), the imperial box on the east (to face west); the gladiators' gate in the middle of each.
	VoxelArt.place(holder, "circus_carceres", Vector3(-half.x - 0.5, 0, 0), PI / 2.0)
	VoxelArt.place(holder, "circus_east", Vector3(half.x + 0.5, 0, 0), -PI / 2.0)
	for sx in [-1.0, 1.0]:
		VoxelArt.place(holder, "ludus_gate", Vector3(sx * (half.x + 0.8), 0, 0), -sx * PI / 2.0)
	# The stands along the two long walls, six bays of six metres each in the colours of the four factions, with an awning on every other bay, and the crowd on them.
	var south := ["red", "white", "blue", "green", "red", "white"]
	var north := ["blue", "green", "red", "white", "blue", "green"]
	for bay in 6:
		var cx := -15.0 + 6.0 * bay
		VoxelArt.place(holder, "circus_stand_" + String(south[bay]), Vector3(cx, 0, -half.y - 0.5), 0.0)
		VoxelArt.place(holder, "circus_stand_" + String(north[bay]), Vector3(cx, 0, half.y + 0.5), PI)
		if bay % 2 == 1:
			VoxelArt.place(holder, "circus_awning", Vector3(cx, 0, -half.y - 0.5), 0.0)
		else:
			VoxelArt.place(holder, "circus_awning", Vector3(cx, 0, half.y + 0.5), PI)
	_circus_crowd(arena, half)
	# The braziers at the gates and the posts of the factions' pennants; the flames in the towers are in the models.
	for p in HIPPODROME_BRAZIERS:
		_brazier(arena, holder, Vector3(p.x, 0, p.y), 111 + int(p.x + p.y * 3.0), "brazier_tall", 3.45)
	_backdrop_circus(arena, holder, half)

## The crowd of the circus: the colosseum's own spectators (Arena._spectator_mesh, the crowd shader, so that they cheer as the fight goes), six tiers in each of the twelve bays, each faction's bays in its colour.
static func _circus_crowd(arena: Arena, half: Vector2) -> void:
	var mesh: ArrayMesh = Arena._spectator_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crowd.gdshader")
	mat.set_shader_parameter("excitement", 0.2)
	mat.set_shader_parameter("fine", false)
	mesh.surface_set_material(0, mat)
	arena.crowd_mat = mat
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var skins := [Color(0.88, 0.71, 0.55), Color(0.78, 0.56, 0.37), Color(0.6, 0.39, 0.25), Color(0.43, 0.27, 0.16), Color(0.95, 0.79, 0.65)]
	var neutral := [Color(0.85, 0.82, 0.74), Color(0.62, 0.15, 0.12), Color(0.2, 0.3, 0.55), Color(0.75, 0.6, 0.3), Color(0.35, 0.45, 0.25), Color(0.5, 0.3, 0.55), Color(0.9, 0.9, 0.86)]
	var factions := [Color(0.7, 0.13, 0.1), Color(0.93, 0.91, 0.85), Color(0.16, 0.3, 0.72), Color(0.2, 0.52, 0.26)]
	var order_s := [0, 1, 2, 3, 0, 1]
	var order_n := [2, 3, 0, 1, 2, 3]
	var items := []
	for side in 2:
		var sgn := -1.0 if side == 0 else 1.0
		for bay in 6:
			var cx := -15.0 + 6.0 * bay
			var fac: int = order_s[bay] if side == 0 else order_n[bay]
			for tier in 6:
				var y := 3.4 + 0.55 * float(tier) + 0.02
				var lz := -1.2 - 1.1 * float(tier) - 0.5
				var n := int(5.0 / 0.62)
				for i in n:
					if rng.randf() < 0.13:
						continue
					var lx := -2.5 + (float(i) + 0.5) * 5.0 / float(n) + rng.randf_range(-0.04, 0.04)
					var wp: Vector3
					var yaw: float
					if side == 0:
						wp = Vector3(cx + lx, y, -(half.y + 0.5) + lz)
						yaw = 0.0
					else:
						wp = Vector3(cx - lx, y, (half.y + 0.5) - lz)
						yaw = PI
					var sc := 1.1 + rng.randf() * 0.15
					var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
					var tun: Color = factions[fac] if rng.randf() < 0.72 else neutral[rng.randi_range(0, neutral.size() - 1)]
					tun = tun.lerp(Color.from_hsv(rng.randf(), 0.4, 0.6), 0.1)
					tun.a = 0.5 if rng.randf() < 0.06 else 1.0
					var sk: Color = skins[rng.randi_range(0, skins.size() - 1)]
					items.append([Transform3D(basis, wp), tun, Color(sk.r, sk.g, sk.b, rng.randf())])
	arena._crowd_part(items, mesh, Vector3.ZERO, 0.0, 0.0)

## What stands round the circus: the blocks of flats of the city behind the stands in two rows, the palaces of the hill, the aqueduct, the Sun's colossus, towers and obelisks, cypresses between.
static func _backdrop_circus(arena: Arena, holder: Node3D, half: Vector2) -> void:
	var ring := Node3D.new()
	ring.name = "Backdrop"
	arena.add_child(ring)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	var kinds := ["insula_a", "insula_b", "insula_c", "insula_a", "insula_c"]
	for row in 2:
		var d0 := 26.0 + 17.0 * row
		for side in 4:
			var along := (2.0 * half.x if side < 2 else 2.0 * half.y) + 30.0
			var n := int(along / 11.0)
			for i in n:
				var t := -0.5 * along + along * (float(i) + 0.5 + rng.randf_range(-0.25, 0.25)) / float(n)
				var off := d0 + rng.randf_range(-3.0, 5.0)
				var p := Vector3.ZERO
				match side:
					0: p = Vector3(t, 0, -half.y - off)
					1: p = Vector3(t, 0, half.y + off)
					2: p = Vector3(-half.x - off - 4.0, 0, t * 0.7)
					3: p = Vector3(half.x + off + 4.0, 0, t * 0.7)
				var b := VoxelArt.place(ring, kinds[rng.randi_range(0, kinds.size() - 1)], p, atan2(-p.x, -p.z) + rng.randf_range(-0.2, 0.2))
				if b != null:
					_no_shadow(b)
	for pl in [[-16.0, 52.0], [16.0, 56.0], [0.0, 64.0]]:
		var pa := VoxelArt.place(ring, "palace", Vector3(pl[0], 0, pl[1]), PI)
		if pa != null:
			_no_shadow(pa)
	var aq := VoxelArt.place(ring, "aqueduct", Vector3(8.0, 0, -52.0), 0.0)
	if aq != null:
		_no_shadow(aq)
	var aq2 := VoxelArt.place(ring, "aqueduct", Vector3(-17.0, 0, -52.0), 0.0)
	if aq2 != null:
		_no_shadow(aq2)
	var sol := VoxelArt.place(ring, "sol_colossus", Vector3(-58.0, 0, -36.0), atan2(58.0, 36.0))
	if sol != null:
		_no_shadow(sol)
	for p in [Vector2(-30.0, -24.0), Vector2(32.0, -26.0), Vector2(-33.0, 25.0), Vector2(34.0, 27.0)]:
		var tw := VoxelArt.place(ring, "tower", Vector3(p.x, 0, p.y), atan2(-p.x, -p.y))
		if tw != null:
			_no_shadow(tw)
	for p in [Vector2(-24.0, 30.0), Vector2(24.0, 30.0), Vector2(0.0, -33.0)]:
		var ob := VoxelArt.place(ring, "obelisk", Vector3(p.x, 0, p.y), 0.0)
		if ob != null:
			_no_shadow(ob)
	for i in 34:
		var a := rng.randf() * TAU
		var d := rng.randf_range(31.0, 46.0)
		var tree := VoxelArt.place(ring, "cypress_a" if rng.randf() < 0.5 else "cypress_b", Vector3(sin(a) * d * 1.25, 0, cos(a) * d), rng.randf() * TAU)
		if tree != null:
			tree.scale = Vector3.ONE * rng.randf_range(0.8, 1.2)
			_no_shadow(tree)

# ---------------------------------------------------------------------------------------------------------
# What the map does in a fight. `tick` is the match's own (Match._physics_process, the host's and a solo bout's): each man the map has not yet marked is given its footing, and a man whose trunk stands in a
# brazier's fire is set alight at the foot.

static func tick(m, dt: float) -> void:
	if m.role == "guest" or m.arena == null or not m.arena.has_meta("map"):
		return
	var id := String(m.arena.get_meta("map"))
	var mods := mods_of(id)
	var pits := pits_of(id)
	var hz = m.hazards if "hazards" in m else null
	for e in m.entities:
		var f = e.f
		if not is_instance_valid(f) or not f.alive:
			continue
		if not f.has_meta("map_mods"):
			f.set_meta("map_mods", id)
			for k in mods:
				f.mods[k] = float(f.mods.get(k, 1.0)) * float(mods[k])
		if f.state == "dead":
			continue
		if hz != null and is_instance_valid(hz):
			# The god's fire: whatever of a man is in it when it burns, on the gold and low, is set alight (the same fire the pits burn with).
			var wt: float = float(f.get_meta("wrath_t", 0.0)) - dt
			f.set_meta("wrath_t", wt)
			if wt <= 0.0:
				var hot := _in_fire(f, func(q: Vector3) -> bool: return hz.wrath_hot(q))
				if not hot.is_empty():
					f.set_meta("wrath_t", 1.5)
					for part: VoxelPart in hot:
						m.add_spot(f, part, "fire", 4.0, null, part.global_position)
		if pits.is_empty():
			continue
		var t: float = float(f.get_meta("pit_t", 0.0)) - dt
		f.set_meta("pit_t", t)
		if t > 0.0:
			continue
		var in_pit := _in_fire(f, func(q: Vector3) -> bool:
			for pit in pits:
				if Vector2(q.x - pit.x, q.z - pit.z).length() < PIT_R:
					return true
			return false)
		if not in_pit.is_empty():
			f.set_meta("pit_t", 1.5)
			for part: VoxelPart in in_pit:
				m.add_spot(f, part, "fire", 4.0, null, part.global_position)

## Every part of `f` the fire `inside` (a point on the ground: is it burning there) reaches: in it, and no higher over the sand than FIRE_HIGH of a man (a giant's, as tall as he is). Both his
## legs, standing in it; all of him lying in it (user: the fire burnt only his left leg, whatever stood in it).
const FIRE_HIGH := 0.7
static func _in_fire(f, inside: Callable) -> Array:
	var out := []
	var high := FIRE_HIGH * maxf(1.0, float(f.S))
	for part: VoxelPart in f.parts:
		if part == null or not is_instance_valid(part) or part.severed or part.missing:
			continue
		var q := part.global_position
		if q.y < high and inside.call(q):
			out.append(part)
	return out

# ---------------------------------------------------------------------------------------------------------
# The bots' way round the cover. The court is a grid of CELL metres; a cell is shut when a footprint of the cover (grown by what a man's middle keeps from it, WAY_PAD) or the wall is in it; from the cell
# of the man a bot goes at, a search outward gives every free cell its steps to him (kept WAY_KEEP seconds, the same for every bot who goes at that cell), and a bot reads the steepest way down. `way` is
# the unit direction (x, z) of the next step, or ZERO when the straight line to him is clear (the bot goes at him as ever, and the colosseum has no cover at all).

const CELL := 0.5
const WAY_KEEP := 0.35   # s: how long a field of steps is kept for a man's cell
const WAY_PAD := 0.6     # m: how far from the cover a man's middle is kept
static var _grids := {}    # map id -> {blocked: PackedByteArray, w, h}
static var _fields := {}   # map id -> {cell: {t: when, d: PackedInt32Array}}

static func _grid_of(id: String, obs: Array) -> Dictionary:
	if _grids.has(id) and int(_grids[id].n) == obs.size():
		return _grids[id]
	var half := half_of(id)
	var w := int(ceil(2.0 * half.x / CELL)) + 1
	var h := int(ceil(2.0 * half.y / CELL)) + 1
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	for j in h:
		for i in w:
			var p := Vector2(-half.x + i * CELL, -half.y + j * CELL)
			var shut := absf(p.x) > half.x - 0.45 or absf(p.y) > half.y - 0.45
			if not shut:
				for o in obs:
					if p.x > o.min.x - WAY_PAD and p.x < o.max.x + WAY_PAD and p.y > o.min.y - WAY_PAD and p.y < o.max.y + WAY_PAD:
						shut = true
						break
			blocked[j * w + i] = 1 if shut else 0
	var g := {"blocked": blocked, "w": w, "h": h, "n": obs.size()}
	_grids[id] = g
	_fields[id] = {}
	return g

static func _cell(id: String, g: Dictionary, p: Vector3) -> int:
	var half := half_of(id)
	var i := clampi(int(round((p.x + half.x) / CELL)), 0, int(g.w) - 1)
	var j := clampi(int(round((p.z + half.y) / CELL)), 0, int(g.h) - 1)
	return j * int(g.w) + i

## Whether the straight line from `a` to `b` (x, z) runs clear of every footprint grown by WAY_PAD.
static func line_clear(obs: Array, a: Vector3, b: Vector3) -> bool:
	for o in obs:
		var lo := Vector2(o.min.x - WAY_PAD, o.min.y - WAY_PAD)
		var hi := Vector2(o.max.x + WAY_PAD, o.max.y + WAY_PAD)
		var t0 := 0.0
		var t1 := 1.0
		var d := Vector2(b.x - a.x, b.z - a.z)
		var s := Vector2(a.x, a.z)
		var hit := true
		for ax in 2:
			var da: float = d.x if ax == 0 else d.y
			var sa: float = s.x if ax == 0 else s.y
			var la: float = lo.x if ax == 0 else lo.y
			var ha: float = hi.x if ax == 0 else hi.y
			if absf(da) < 0.00001:
				if sa < la or sa > ha:
					hit = false
					break
			else:
				var ta := (la - sa) / da
				var tb := (ha - sa) / da
				t0 = maxf(t0, minf(ta, tb))
				t1 = minf(t1, maxf(ta, tb))
				if t0 > t1:
					hit = false
					break
		if hit:
			return false
	return true

static func way(id: String, obs: Array, from: Vector3, to: Vector3) -> Vector3:
	if obs.is_empty() or not has(id) or line_clear(obs, from, to):
		return Vector3.ZERO
	var g := _grid_of(id, obs)
	var w := int(g.w)
	var h := int(g.h)
	var blocked: PackedByteArray = g.blocked
	var target := _cell(id, g, to)
	var now := float(Engine.get_physics_frames()) / 120.0
	var fields: Dictionary = _fields[id]
	var f: Dictionary = fields.get(target, {})
	if f.is_empty() or now - float(f.t) > WAY_KEEP:
		# The steps to the target's cell (or to the nearest free one, where he stands against the cover itself), the search going out a ring at a time.
		var dist := PackedInt32Array()
		dist.resize(w * h)
		dist.fill(-1)
		var queue := PackedInt32Array()
		var start := target
		if blocked[start] == 1:
			var best := 1 << 30
			for r in range(1, 6):
				for dj in range(-r, r + 1):
					for di in range(-r, r + 1):
						var ci := target % w + di
						var cj := target / w + dj
						if ci < 0 or cj < 0 or ci >= w or cj >= h or blocked[cj * w + ci] == 1:
							continue
						var dd := di * di + dj * dj
						if dd < best:
							best = dd
							start = cj * w + ci
				if best < (1 << 30):
					break
		dist[start] = 0
		queue.append(start)
		var qi := 0
		while qi < queue.size():
			var c := queue[qi]
			qi += 1
			var ci := c % w
			var cj := c / w
			for k in 4:
				var ni := ci + (1 if k == 0 else (-1 if k == 1 else 0))
				var nj := cj + (1 if k == 2 else (-1 if k == 3 else 0))
				if ni < 0 or nj < 0 or ni >= w or nj >= h:
					continue
				var n := nj * w + ni
				if dist[n] >= 0 or blocked[n] == 1:
					continue
				dist[n] = dist[c] + 1
				queue.append(n)
		f = {"t": now, "d": dist}
		if fields.size() > 8:
			fields.clear()
		fields[target] = f
	var d: PackedInt32Array = f.d
	var here := _cell(id, g, from)
	var hi_ := here % w
	var hj := here / w
	# The free cell round him with the fewest steps to the target (of those as few, the one most toward the target); a cell he stands in that is shut (against the cover) has no steps of its own.
	# (Of the cells as near, the one most toward the target from the cell's own middle and not from where he stands in it: two ways round the cover that are as short, and a bot who chose between them by the
	# metre he was at in the cell went one way a step and the other the next, and stood there.)
	var half_c := half_of(id)
	var want := Vector2(to.x - (-half_c.x + float(hi_) * CELL), to.z - (-half_c.y + float(hj) * CELL)).normalized()
	var best_steps := d[here] if blocked[here] == 0 and d[here] >= 0 else 1 << 30
	var best_dir := Vector2.ZERO
	var best_dot := -2.0
	for dj in range(-1, 2):
		for di in range(-1, 2):
			if di == 0 and dj == 0:
				continue
			var ni := hi_ + di
			var nj := hj + dj
			if ni < 0 or nj < 0 or ni >= w or nj >= h:
				continue
			var n := nj * w + ni
			if blocked[n] == 1 or d[n] < 0:
				continue
			if di != 0 and dj != 0 and (blocked[hj * w + ni] == 1 or blocked[nj * w + hi_] == 1):
				continue   # (a corner is not cut)
			var dot := Vector2(di, dj).normalized().dot(want)
			if d[n] < best_steps or (d[n] == best_steps and dot > best_dot and best_dir != Vector2.ZERO):
				best_steps = d[n]
				best_dir = Vector2(di, dj)
				best_dot = dot
	if best_dir == Vector2.ZERO:
		return Vector3.ZERO
	var half := half_of(id)
	var step_to := Vector3(-half.x + float(hi_ + int(best_dir.x)) * CELL, 0, -half.y + float(hj + int(best_dir.y)) * CELL)
	var out := step_to - Vector3(from.x, 0, from.z)
	out.y = 0.0
	return out.normalized() if out.length() > 0.05 else Vector3.ZERO
