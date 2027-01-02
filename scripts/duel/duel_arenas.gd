extends RefCounted
## All network arena IDs are data, never resource paths supplied by a peer.
## First-time lake play is casual while the environmental rule is playtested.
const VERSION := 21 # Joined: a friends' room plays with the academy's book (friends_wire.gd), and the lake has the ice cutters' sled and benches (PartyFurnish), and whose head met a wall sees stars ("stars" on the wire; 19 and 20 were single branches). 18: whole things that spells move and bring ("whole" on the wire, DuelWorld), furniture in a telekinetic grip ("heave"). 17: the harder crash of an aimed throw, how a broken bone is bent and the man alive in the air (the pose's body flags, DuelPose._bent), the torn portals, and the graveyard's tombs and angel ("grave"). 16: a market bell tells how hard, which way and how high a body rang it, an aimed throw smashes ("smash" on the wire, DuelWorld; 15), and each social map has its special thing (maps/map_things.gd, "things" in the pose; 14). 11 to 15 were single branches: an older room would refuse them.
const COOP_WAVES := 10
const COLLEGES := ["alchemy_lab", "greenhouse", "graveyard"]
const EXHIBITS := COLLEGES + ["bell_market"]
const GROUP := ["lake", "library"] + EXHIBITS
const CASUAL := ["courtyard", "library", "lake"] + COLLEGES
const SOCIAL := ["courtyard", "library", "lake"] + EXHIBITS
const EVAL_PAIRS := ["lake", "library"] + COLLEGES
const RANKED := ["courtyard", "library"]
const RANKED_DOUBLES := ["library"]


## A separate, mutually opted-in test league can exercise the candidates.
## Do not expand valid(id, true), which also governs approved cup vetoes.
static func ranked_pool(doubles := false, evaluate_maps := false) -> Array:
	if doubles:
		return EVAL_PAIRS if evaluate_maps else RANKED_DOUBLES
	return CASUAL if evaluate_maps else RANKED


## Size alone is ambiguous. Four seats can play four different rulesets.
static func valid_room(players: Variant, teams: Variant, open_arena: Variant = false, coop: Variant = false) -> bool:
	if not players is int or not teams is bool or not open_arena is bool or not coop is bool:
		return false
	if coop:
		return not teams and not open_arena and players >= 1 and players <= 4
	if open_arena:
		return not teams and players >= 4 and players <= 8
	return players in [4, 6] if teams else players in [2, 3, 4]


static func valid(id: Variant, ranked := false) -> bool:
	return id is String and id in (RANKED if ranked else SOCIAL)


static func make(id: String) -> Courtyard:
	if id in EXHIBITS:
		var arena: Courtyard = load("res://scripts/ordan/maps/college_arena.gd").new()
		arena.set("theme", id)
		return arena
	match id:
		"library": return load("res://scripts/ordan/maps/library_duel.gd").new()
		"lake": return load("res://scripts/ordan/maps/frozen_lake.gd").new()
		_: return Courtyard.new()


static func score(id: String) -> String:
	# Reuse the outdoor Ordan arrangement until the lake has its own score.
	return "library" if id in ["library", "alchemy_lab", "graveyard"] else "courtyard"


static func from_args(args: PackedStringArray) -> String:
	var i := args.find("--duel-map")
	if i < 0:
		return "lake" if args.has("--duel-party") else "courtyard"
	if i + 1 < args.size() and valid(args[i + 1]):
		return args[i + 1]
	return ""


## A cheap compatibility check at the round barrier. The order here must
## match DuelWorld's prop IDs on rendered and headless builds alike.
static func layout(c: Courtyard) -> int:
	var values := [c.build_seed, c.ward.x0, c.ward.x1, c.ward.z0, c.ward.z1]
	if c.relics != null:
		values.append(c.relics.layout)
	if c.things != null:
		values.append(c.things.layout())
	# Only co-op rooms with a different wave roster need a new fingerprint.
	if c.has_meta(&"coop_boss_roster"):
		values.append(c.get_meta(&"coop_boss_roster"))
	for point: Marker3D in c.spawns:
		values.append(point.position)
	for prop: Breakable in Breakable.all:
		if c.is_ancestor_of(prop):
			values.append([prop.model, prop.kind, prop.node, prop.global_position.snappedf(0.001)])
	return hash(values)


static func apply_ice(c: Courtyard, data: Dictionary) -> bool:
	var ice: Variant = c.get_node_or_null("LakeIce")
	if not is_instance_valid(ice) or not data.get("cell") is Vector2i or not data.get("frozen") is bool:
		return false
	if not ice.valid_cell(data.cell):
		return false
	return ice.apply_cell(data.cell, data.frozen)


## Only the lake carries a divergent initial state on private-room rejoin.
## Restore both directions, including cells refrozen while the peer was away.
static func restore_ice(c: Courtyard, thawed: Variant) -> bool:
	var ice: Variant = c.get_node_or_null("LakeIce")
	if not is_instance_valid(ice) or not thawed is Array or thawed.size() > 1024:
		return false
	var target := {}
	for v in thawed:
		if not v is Vector2i or not ice.valid_cell(v) or target.has(v):
			return false
		target[v] = true
	ice.set_replica()
	for cell: Vector2i in ice.snapshot():
		if not target.has(cell):
			ice.apply_cell(cell, true)
	for cell: Vector2i in target:
		if ice.frozen(cell) and not ice.apply_cell(cell, false):
			return false
	return true
