class_name MapProps
extends RefCounted
## The loose things of the arenas (the owner: "make sure there are things that can be destroyed and that the players can pick up, use and strike with"): an amphora, a stool, a chariot's
## wheel, a pitchfork, a marble bust, a bronze censer, a chunk of marble. Each is a weapon's design made of voxels as any weapon is (Weapon), so everything a weapon can do it can: it lies
## on the ground until a man picks it up, is swung and thrown, and comes apart voxel by voxel under the blows it gives and takes (Weapon.knock: the chips fly off, what is left in
## pieces falls as pieces). What it is made of decides how: baked clay shatters at the first hard blow (data/materials.json, `brittle`), marble cracks in a few, wood and bronze last.
##
## Where they lie is the map's (`PLACES`), and they are put there only in a game a player begins from the menu (`opts.props`, Menu.start): a fight set up by hand (a test, a tool, the
## replay check) is as it was unless it asks for them. The host's are told to the guests as every loose weapon is (Match._sync_loose). A bot takes one up only when he has lost the
## weapon he came with (Bot: a man sent in with his fists fights with them).

## What lies where, by arena: [kind, x, z, yaw]. Clear of the cover, the walls and what the map's own trap burns or runs down, and off the places the fighters come in at
## (tests/test_map_props.gd holds them to it).
const PLACES := {
	"colosseum": [["amphora", -12.0, -2.6, 0.4], ["amphora", 10.2, -5.4, 2.2], ["stool", -10.4, -8.6, 0.0], ["stool", 9.2, -9.8, 1.1], ["plank", -3.4, -12.0, 1.6]],
	"temple": [["amphora", -8.4, 9.3, 0.3], ["amphora", 7.2, -9.4, 1.9], ["amphora", -3.6, -8.7, 2.7], ["censer", -1.9, -5.0, 0.6], ["censer", 2.1, 5.2, 2.4], ["bust", 8.6, 9.2, 0.9], ["bust", -10.6, -6.2, 2.0],
		["chunk", -6.6, -1.9, 0.2], ["chunk", 6.9, 1.4, 1.3], ["stool", 1.4, -9.6, 0.5]],
	"hippodrome": [["wheel", 13.6, 9.6, 0.4], ["wheel", -13.4, 9.7, 2.0], ["pitchfork", -7.6, 9.7, 1.5], ["pitchfork", 6.4, -9.9, 0.2], ["plank", 10.9, -9.7, 0.8], ["plank", -14.3, -9.6, 2.4],
		["amphora", 0.6, 9.7, 1.0], ["amphora", -5.9, -9.8, 2.9], ["stool", 10.6, 9.7, 0.3], ["chunk", 7.4, 0.0, 0.7]],
}

## The kinds that stand where they are put (a stool on its legs, a bust on its plinth); the rest lie on their sides.
const UPRIGHT := ["stool", "bust"]
## How high above the ground one is let go as it is put there, lying (its widest half and a little) or standing.
const DROP_LYING := 0.24
const DROP_STANDING := 0.03

static var _made := {}

## The kinds there are.
static func kinds() -> Array:
	return ["amphora", "stool", "wheel", "pitchfork", "bust", "censer", "chunk", "plank"]

## The design of a kind (a weapon's: {name, kind, twoHanded, sharpness, voxels, prop}); the nail plank is the game's own. Empty for a kind nobody knows.
static func design(kind: String) -> Dictionary:
	if not _made.has(kind):
		var d := {}
		match kind:
			"amphora": d = _amphora()
			"stool": d = _stool()
			"wheel": d = _wheel()
			"pitchfork": d = _pitchfork()
			"bust": d = _bust()
			"censer": d = _censer()
			"chunk": d = _chunk()
			"plank": d = Data.preset("plank").duplicate(true)
		if not d.is_empty():
			d["prop"] = kind   # (what it is: told to the guests by this name, Match._sync_loose; and how a bot knows it for a thing of the arena's)
			d.erase("stats")   # (worked out from its voxels: Weapon.setup)
		_made[kind] = d
	return (_made[kind] as Dictionary).duplicate(true)

## The places of an arena's props: [{kind, pos, yaw}], none for a place nobody knows.
static func places(arena_id: String) -> Array:
	var out := []
	for r in PLACES.get(arena_id, []):
		out.append({"kind": String(r[0]), "pos": Vector3(float(r[1]), 0.0, float(r[2])), "yaw": float(r[3])})
	return out

# ---------------------------------------------------------------------------------------------- the shapes
# A voxel is [x, y, z, material, job]. The hand takes it at the column of `grip` voxels at x = z = 0 from y = 0 up; the thing itself is above and about it.

static func _put(vox: Array, seen: Dictionary, x: int, y: int, z: int, mat: String, job := "blunt") -> void:
	var k := Vector3i(x, y, z)
	if seen.has(k):
		return
	seen[k] = true
	vox.append([x, y, z, mat, job])

## A filled disc of radius `r` (voxels) about (cx, cz) at the height y.
static func _disc(vox: Array, seen: Dictionary, y: int, r: float, mat: String, cx := 0, cz := 0) -> void:
	var n := int(ceil(r))
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			if float(x * x + z * z) <= r * r + 0.3:
				_put(vox, seen, cx + x, y, cz + z, mat)

## An amphora held by its neck: the lip and the neck in the hand, two handles, the belly swelling out and drawing in to the foot. Baked clay: it bursts.
static func _amphora() -> Dictionary:
	var vox := []
	var seen := {}
	for y in 4:
		_put(vox, seen, 0, y, 0, "clay", "grip")
	_disc(vox, seen, 0, 1.6, "clay")                      # the lip
	for y in range(1, 5):
		_disc(vox, seen, y, 1.0, "clay")                  # the neck
	var belly := [1.8, 2.5, 3.0, 3.2, 3.2, 3.0, 2.6, 2.2, 1.8, 1.4, 1.0]
	for i in belly.size():
		_disc(vox, seen, 5 + i, float(belly[i]), "clay")
	for y in range(1, 6):                                 # the handles, neck to shoulder
		_put(vox, seen, 3 if y < 5 else 2, y, 0, "clay")
		_put(vox, seen, -3 if y < 5 else -2, y, 0, "clay")
	_put(vox, seen, 2, 1, 0, "clay")
	_put(vox, seen, -2, 1, 0, "clay")
	return {"name": "Amphora", "kind": "weapon", "twoHanded": false, "sharpness": 0.0, "voxels": vox}

## A three-legged stool held by a leg: the seat a round of wood at the far end.
static func _stool() -> Dictionary:
	var vox := []
	var seen := {}
	for y in 5:
		_put(vox, seen, 0, y, 0, "wood", "grip")
	for y in range(5, 11):
		_put(vox, seen, 0, y, 0, "wood")
	for y in range(0, 11):                                # the other two legs
		_put(vox, seen, 5, y, -3, "wood")
		_put(vox, seen, 5, y, 3, "wood")
	for y in [4, 5]:                                      # the stretchers between them
		for k in range(1, 5):
			_put(vox, seen, k, y, -1 if k < 3 else -2, "wood")
			_put(vox, seen, k, y, 1 if k < 3 else 2, "wood")
		for z in range(-2, 3):
			_put(vox, seen, 5, y, z, "wood")
	for y in [11, 12]:                                    # the seat
		_disc(vox, seen, y, 4.3, "wood", 3, 0)
	return {"name": "Stool", "kind": "weapon", "twoHanded": false, "sharpness": 0.0, "voxels": vox}

## A chariot's wheel, held by its rim: eight spokes, a hub, an iron tyre. Heavy: both hands.
static func _wheel() -> Dictionary:
	var vox := []
	var seen := {}
	var R := 8.0
	var cy := int(R)
	_put(vox, seen, 0, 0, 0, "wood", "grip")
	_put(vox, seen, 0, 1, 0, "wood", "grip")
	for x in range(-int(R) - 1, int(R) + 2):
		for y in range(-1, 2 * int(R) + 2):
			var d := sqrt(float(x * x + (y - cy) * (y - cy)))
			if d > R + 0.5:
				continue
			var a := atan2(float(y - cy), float(x))
			var spoke := false
			for k in 8:
				var sa := TAU * k / 8.0
				# (how far the cell lies from the spoke's line through the hub)
				if absf(sin(a - sa)) * d < 0.6 and cos(a - sa) > 0.0:
					spoke = true
			if d >= R - 0.5:
				_put(vox, seen, x, y, 0, "iron")          # the tyre
			elif d >= R - 2.0:
				_put(vox, seen, x, y, 0, "wood")          # the felloes
			elif d <= 1.6 or spoke:
				_put(vox, seen, x, y, 0, "wood")
	for x in range(-1, 2):                                 # the hub stands out on both faces
		for y in range(cy - 1, cy + 2):
			_put(vox, seen, x, y, 1, "wood")
			_put(vox, seen, x, y, -1, "wood")
	return {"name": "Chariot Wheel", "kind": "weapon", "twoHanded": true, "sharpness": 0.0, "voxels": vox}

## A stable's pitchfork: a long shaft, an iron head with three tines.
static func _pitchfork() -> Dictionary:
	var vox := []
	var seen := {}
	for y in 6:
		_put(vox, seen, 0, y, 0, "wood", "grip")
	for y in range(6, 33):
		_put(vox, seen, 0, y, 0, "wood")
	for x in range(-2, 3):
		_put(vox, seen, x, 33, 0, "iron")
	for x in [-2, 0, 2]:
		for y in range(34, 39):
			_put(vox, seen, x, y, 0, "iron", "point" if y >= 37 else "blunt")
	return {"name": "Pitchfork", "kind": "weapon", "twoHanded": true, "sharpness": 0.6, "voxels": vox}

## A marble bust on its stem: a head and shoulders. Heavy and brittle: both hands, and not for long.
static func _bust() -> Dictionary:
	var vox := []
	var seen := {}
	for y in 4:
		_put(vox, seen, 0, y, 0, "marble", "grip")
	for y in [0, 1]:                                      # the plinth it stands on
		for x in range(-2, 3):
			for z in range(-2, 3):
				_put(vox, seen, x, y, z, "marble")
	for y in [2, 3]:                                      # the stem
		_disc(vox, seen, y, 1.0, "marble")
	for y in range(4, 7):                                 # the shoulders
		var w := 3 if y < 6 else 2
		for x in range(-w, w + 1):
			for z in range(-1, 2):
				_put(vox, seen, x, y, z, "marble")
	for y in [7, 8]:                                      # the neck
		_disc(vox, seen, y, 1.0, "marble")
	for y in range(9, 14):                                # the head
		_disc(vox, seen, y, 2.3 if y > 9 and y < 13 else 1.7, "marble")
	_put(vox, seen, 0, 10, 3, "marble")                   # the nose
	return {"name": "Marble Bust", "kind": "weapon", "twoHanded": true, "sharpness": 0.0, "voxels": vox}

## A bronze censer on its stem: the bowl of the incense at the far end. A mace, near enough.
static func _censer() -> Dictionary:
	var vox := []
	var seen := {}
	for y in 6:
		_put(vox, seen, 0, y, 0, "bronze", "grip")
	for y in range(6, 12):
		_put(vox, seen, 0, y, 0, "bronze")
	_disc(vox, seen, 8, 1.0, "bronze")                    # a knop on the stem
	var bowl := [1.0, 1.6, 2.0]
	for i in bowl.size():
		_disc(vox, seen, 12 + i, float(bowl[i]), "bronze")
	for x in range(-2, 3):                                 # the rim, open in the middle
		for z in range(-2, 3):
			if (absi(x) == 2 or absi(z) == 2) and absi(x) + absi(z) < 4:
				_put(vox, seen, x, 15, z, "bronze")
	return {"name": "Bronze Censer", "kind": "weapon", "twoHanded": false, "sharpness": 0.0, "voxels": vox}

## A chunk of marble off a fallen column: a lump to throw, or to bring down on a head.
static func _chunk() -> Dictionary:
	var vox := []
	var seen := {}
	_put(vox, seen, 0, 0, 0, "marble", "grip")
	_put(vox, seen, 0, 1, 0, "marble", "grip")
	# An uneven lump about (0, 3, 0): a ball with its corners knocked off, by a fixed pattern (no dice: the same lump on every machine).
	for x in range(-3, 4):
		for y in range(0, 7):
			for z in range(-2, 3):
				var q := Vector3(float(x) / 2.9, float(y - 3) / 3.2, float(z) / 2.3)
				var rough := 0.12 * sin(float(x) * 2.1 + float(y) * 1.3) + 0.1 * cos(float(z) * 2.7 - float(y) * 0.9)
				if q.length() <= 1.0 + rough:
					_put(vox, seen, x, y, z, "marble")
	return {"name": "Marble Chunk", "kind": "weapon", "twoHanded": false, "sharpness": 0.0, "voxels": vox}
