extends RefCounted
## Where the social rooms' furniture stands. Called once by DuelMatch when a party court is built, on the host, a server
## that draws nothing and every guest, in this order: the pieces take the same place in the world's list of props
## (DuelWorld) and in the room's fingerprint (DuelArenas.layout). Ranked, cup, exam and campaign courts never come here.
##
## Places are said from a seat, not from the map: every starting seat has the same thing in the same place behind it, so
## nobody has more, or closer, to fly into. A table stands a throw's length behind the start, to one side of the way back
## (a miss with the same force meets the court's edge or the masonry beside it); on the lake for four four tea tables stand
## each before one flat face of a beacon, and who goes through one of those meets the stone behind it and comes back off it.
const Smash := preload("res://scripts/duel/party_smash.gd")
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
## arena -> [kind, metres further out than the start, metres to its side (the left hand of who faces the middle)].
const BEHIND := {
	"courtyard": [["tea", 1.75, -1.95], ["study", 1.75, 1.95]],
	"lake": [["catch", 2.4, 1.95]],
	"alchemy_lab": [["still", 2.6, -1.7]],
	"greenhouse": [["pots", 2.6, 1.7]],
	"graveyard": [["casket", 2.4, -1.5]],
	"bell_market": [["stall", 2.7, 1.6]],
}
## A duel for two has room for a second one on its other side.
const PAIRED := {
	"lake": [["tea", 2.4, -1.95]],
	"alchemy_lab": [["study", 2.6, 1.7]],
	"greenhouse": [["tea", 2.6, -1.7]],
	"graveyard": [["casket", 2.4, 1.5]],
}
## And in the court itself, where the foe stands, hides and runs (PartyHeave: a Telekinesis Bolt lifts it): arena -> how many
## seats -> [kind, metres in from the start, metres to its side]. Clear of the straight lines between the seats, no nearer than
## 2.5 m to a start, and left out where a court has no such place (tests/probe_furniture_map). The lake has the ice cutters' things
## for it (ICE_*), and a public line has none of either: its rooms are the old ones.
const WITHIN := {
	"courtyard": {2: [["tea", 6.0, 3.9], ["study", 1.1, 3.9]]},
	"library": {2: [["tea", 2.5, 2.0]]},
	"greenhouse": {2: [["tea", 2.5, -4.0]], 3: [["tea", 1.5, -4.0]], 4: [["tea", 1.5, -4.0]]},
	"graveyard": {2: [["casket", 5.5, -7.5]], 3: [["casket", 0.5, -8.0]], 4: [["casket", 0.5, -8.0]]},
	"alchemy_lab": {2: [["still", 4.0, -6.5]]},
	"bell_market": {2: [["stall", 0.5, 7.5]]},
}
## A beacon's table is turned this share of a quarter away from the wooden screen beside it: who is thrown straight at the
## table from its front, within its own width, has a man's breadth and more to spare on both sides of the way.
const BEACON_TURN := 0.42
## Out on the ice, where people are: the ice cutters' sled and bench, [kind, foot, where its front looks]. Four metres round the
## middle stay free (the lake's own thing stands there; for two it stands at 0, 3.2, so nothing of this is near that either).
## For two the sled stands at the same distance from both, behind the lane, and each has the bench across from his parapet.
const ICE_TWO := [["sled", Vector3(0, 0, -4.5), Vector3.BACK], ["bench", Vector3(5.2, 0, 2.9), Vector3(-0.4, 0, -1)], ["bench", Vector3(-5.2, 0, -2.9), Vector3(0.4, 0, 1)]]
## From the middle towards a seat (share of its distance), and metres aside: the sled lies along the way, the bench looks across it.
const ICE_FOUR := {"sled": [4.75, 1.75], "bench": [4.6, -1.75]}
## Three sit closer and have the beacons themselves near the middle: each has the bench past his screen, and a sled stands behind
## each beacon, between two seats. Eight have four of each in turn on the ring inside the relay screens.
const ICE_THREE := {"sled": 7.8, "bench": [5.0, 4.5]}
const ICE_OPEN := 7.2
## The library's seats follow its nave and not a ring, and there is no one ring round them. For a duel both pieces stand at each
## end of the hall ([kind, foot, yaw in degrees], and the same again half a turn on). For more, each seat has its own, as far
## from it as from any other seat; eight have one cabinet each, since there is no room in the nave for more.
const LIBRARY_TWO := [["study", Vector3(8.2, 0, -2.3), -90.0], ["tea", Vector3(8.2, 0, 2.3), -90.0]]
## From a seat: metres further out along the hall, metres aside (away from the middle of the nave; its own way where it has none).
const LIBRARY_TEA := Vector2(1.9, 1.75)
const LIBRARY_STUDY := Vector2(2.5, -2.35)
const LIBRARY_OPEN := Vector2(2.58, 0.0)


## The specs of one room: [[kind, foot, yaw in radians], ...]. `open`: the public casual party queue, with nothing out in its courts
## (and no lifting: PartyHeave).
static func places(court: Courtyard, arena: String, open := false) -> Array:
	var out := []
	var seats := court.spawns.size()
	if arena == "library":
		return _library(court) + ([] if open else _within(court, arena))
	var specs: Array = BEHIND.get(arena, []).duplicate()
	if seats == 2:
		specs.append_array(PAIRED.get(arena, []))
	for spec: Array in specs:
		for marker: Marker3D in court.spawns:
			var n := marker.position.normalized()
			var side := Vector3(-n.z, 0, n.x)
			out.append([spec[0], n * (marker.position.length() + float(spec[1])) + side * float(spec[2]), atan2(-n.x, -n.z)])
	if arena == "lake" and seats == 4:
		for post: Breakable in court.columns:
			var n := Vector3(post.position.x + post.position.z, 0, post.position.z - post.position.x).normalized()   # (one flat face of it, a quarter turn on from the last)
			var away := (post.position - n * post.position.dot(n)).normalized()   # (from the screen that stands beside the way there)
			var front := n.rotated(Vector3.UP, n.signed_angle_to(away, Vector3.UP) * BEACON_TURN)
			out.append(["tea", post.position + n * 0.33 + front * 0.7, atan2(front.x, front.z)])
	if arena == "lake" and not open:
		out.append_array(_ice(court, seats))
	return out + ([] if open else _within(court, arena))


static func _ice(court: Courtyard, seats: int) -> Array:
	var out := []
	if seats == 2:
		for spec: Array in ICE_TWO:
			out.append([spec[0], spec[1], atan2(spec[2].x, spec[2].z)])
	elif seats in [3, 4, 8]:
		for marker: Marker3D in court.spawns:
			var n := marker.position.normalized()
			var side := Vector3(-n.z, 0, n.x)
			var mid := n.rotated(Vector3.UP, PI / seats)
			match seats:
				4:
					var at: Array = ICE_FOUR.sled
					out.append(["sled", n * at[0] + side * at[1], atan2(-side.x, -side.z)])
					at = ICE_FOUR.bench
					out.append(["bench", n * at[0] + side * at[1], atan2(side.x, side.z)])
				3:
					out.append(["sled", mid * ICE_THREE.sled, atan2(-mid.x, -mid.z)])
					out.append(["bench", n * ICE_THREE.bench[0] + side * ICE_THREE.bench[1], atan2(-n.x, -n.z)])
				8:
					out.append(["sled" if roundi(fposmod(atan2(mid.z, mid.x), TAU) / TAU * 8.0 - 0.5) % 2 == 0 else "bench", mid * ICE_OPEN, atan2(-mid.x, -mid.z)])
	return out


static func _within(court: Courtyard, arena: String) -> Array:
	var out := []
	if not preload("res://scripts/duel/party_rules.gd").gag("heave"):
		return out
	for spec: Array in (WITHIN.get(arena, {}) as Dictionary).get(court.spawns.size(), []):
		for marker: Marker3D in court.spawns:
			var n := marker.position.normalized()
			var side := Vector3(-n.z, 0, n.x)
			out.append([spec[0], n * (marker.position.length() - float(spec[1])) + side * float(spec[2]), atan2(-n.x, -n.z)])
	return out


static func _library(court: Courtyard) -> Array:
	var out := []
	if court.spawns.size() == 2:
		for spec: Array in LIBRARY_TWO:
			for turn in 2:
				var foot: Vector3 = spec[1]
				out.append([spec[0], foot if turn == 0 else Vector3(-foot.x, foot.y, -foot.z), deg_to_rad(float(spec[2])) + PI * turn])
		return out
	for marker: Marker3D in court.spawns:
		var at := marker.position
		var end := signf(at.x)
		var aside := signf(at.z) if absf(at.z) > 0.5 else -end
		var set_ := [["tea", Vector3(end * LIBRARY_TEA.x, 0, aside * LIBRARY_TEA.y)], ["study", Vector3(end * LIBRARY_STUDY.x, 0, aside * LIBRARY_STUDY.y)]]
		if court.spawns.size() > 4:
			var off := LIBRARY_OPEN.x
			if absf(at.x) > 5.0 and absf(at.z) > 0.5:
				set_ = [["study", Vector3(end * LIBRARY_TEA.x, 0, aside * LIBRARY_TEA.y).normalized() * off]]
			else:
				set_ = [["study", Vector3(end * off, 0, 0)]]
		for spec: Array in set_:
			out.append([spec[0], at + spec[1], atan2(-spec[1].x, -spec[1].z)])
	return out


static func populate(court: Courtyard, arena: String, open := false) -> Array:
	var out := []
	for spec: Array in places(court, arena, open):
		var foot: Vector3 = spec[1]
		var b := Furniture.build(court, spec[0], foot, spec[2], not court.headless)
		_stands_on(court, foot, b)
		lit(court, b, arena)
		if court.open_arena and b.has_node(^"Lamp"):
			b.get_node(^"Lamp").queue_free()   # (eight more lamps in the widest courts would cost more than they show)
		out.append(b)
	# The courts' own benches, urns and lecterns break under a thrown man too: their pieces' shapes (a third of a second for an
	# urn) are worked out here, once, behind the curtain.
	for b: Breakable in Breakable.all:
		if b.model != "" and not b.masonry and court.is_ancestor_of(b):
			Breakable.warm(b.model, true)
	Smash.read_ahead(court)
	return out


## The court's own light, without the key that picks out the wizards (CourtyardDressing, the library's hall). Where the
## scenery has no layer of its own the furniture stays in the common one.
static func lit(_court: Courtyard, b: Breakable, arena: String) -> void:
	var layers := 1 << (Tuning.i("env.scene_layer") - 1) if arena in ["courtyard", "library"] else 1
	b.set(&"light_layers", layers)
	if b.visual != null:
		for g: GeometryInstance3D in b.visual.find_children("*", "GeometryInstance3D", true, false):
			g.layers = layers


## Its floor can go from under it like any other prop's: a flagstone broken, or the ice under its middle thawed.
static func _stands_on(court: Courtyard, foot: Vector3, b: Breakable) -> void:
	var id := b.get_instance_id()   # (it may be long gone when the floor goes)
	var ice := court.get_node_or_null(^"LakeIce")
	if ice != null:
		var cell: Vector2i = ice.cell_at(foot)
		b.set_meta(&"stands_on", cell)
		ice.changed.connect(func(at: Vector2i, frozen: bool) -> void:
			if at == cell and not frozen:
				_undermined(cell, id))
		return
	var tile := court.block_at(foot, ["floor"])
	if tile != null:
		b.set_meta(&"stands_on", tile.get_instance_id())
		tile.broke.connect(func(at: Breakable) -> void: _undermined(at.get_instance_id(), id), CONNECT_ONE_SHOT)


## It loses its stand and falls apart where it is (not when it was lifted off it: PartyHeave).
static func _undermined(from: Variant, id: int) -> void:
	var b := instance_from_id(id) as Breakable
	if b != null and not is_same(b.get_meta(&"stands_on", from), from):
		return
	if b != null and not b.broken and b.is_inside_tree() and not b.has_meta(&"walked"):   # (woken, it stands elsewhere now)
		var m := DuelMatch.current
		if is_instance_valid(m) and m.opts.get("replica", false):
			return   # (the host says when)
		b.struck(b.global_position + Vector3.UP * 0.4, b.hp_max, Vector3.DOWN)
