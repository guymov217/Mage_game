class_name MonsterLook
## The giants of myth, not big men: the Cyclops (and Polyphemus) with the one eye in the middle
## of the brow, the Minotaur's bull head, the troll's tusks, ears and great nose, the Titan's
## bronze skin, crown and burning eyes. Only how they look: cosmetic pieces on the head (cells
## on the body's coarse grid, worn like a hat) and a repaint of the face. DOM-free.

## The look for each campaign enemy type that has one.
const LOOKS := {"cyclops": "cyclops", "giant": "cyclops", "minotaur": "minotaur", "troll": "troll", "titan": "titan", "medusa": "medusa", "talos": "talos"}

## Skin by look (0xRRGGBB).
const SKIN := {"cyclops": 0xb88a68, "minotaur": 0x6a4430, "troll": 0x6f8458, "titan": 0xb98a4a, "medusa": 0x93ad88, "talos": 0xa5683a}

## The pieces each look wears.
const WEARS := {"cyclops": [], "minotaur": ["mon_horns", "mon_muzzle", "mon_ring"], "troll": ["mon_troll_nose", "mon_troll_ears", "mon_tusks", "mon_moss"], "titan": ["hat_crown", "beard_braided"], "medusa": ["mon_snakes", "mon_snakes_b", "mon_snake_eyes"], "talos": []}

## What covers a man's head with metal: a look whose head is its own (Medusa's snakes) is left bare of these.
const HELMS := ["helmet", "ironJaw", "skullPlate", "goldHelmet", "murmilloHelm"]

## The head is 5 wide (x), 6 high (y), 5 deep (z, the face at z = 4).
const PIECES := {
	"mon_horns": {"name": "Bull horns", "mat": "bone", "color": 0xe6d8b8, "parts": {"head": [[-1, 4, 2], [-2, 5, 2], [-3, 6, 2], [-3, 7, 3], [5, 4, 2], [6, 5, 2], [7, 6, 2], [7, 7, 3]]}},
	"mon_muzzle": {"name": "Bull muzzle", "mat": "leather", "color": 0x9a7660, "parts": {"head": [[1, 1, 5], [2, 1, 5], [3, 1, 5], [1, 2, 5], [2, 2, 5], [3, 2, 5], [2, 1, 6]]}},
	"mon_ring": {"name": "Nose ring", "mat": "gold", "color": 0xd8b040, "parts": {"head": [[2, 0, 6]]}},
	"mon_troll_nose": {"name": "Troll nose", "mat": "leather", "color": 0x5d7048, "parts": {"head": [[2, 2, 5], [2, 3, 5], [2, 2, 6]]}},
	"mon_troll_ears": {"name": "Troll ears", "mat": "leather", "color": 0x5d7048, "parts": {"head": [[-1, 3, 2], [-2, 4, 2], [5, 3, 2], [6, 4, 2]]}},
	"mon_tusks": {"name": "Tusks", "mat": "bone", "color": 0xe8e0c8, "parts": {"head": [[1, 0, 5], [3, 0, 5], [1, 1, 5], [3, 1, 5]]}},
	"mon_moss": {"name": "Moss hair", "mat": "feather", "color": 0x3e5a2a, "parts": {"head": [[1, 6, 1], [2, 6, 2], [3, 6, 1], [2, 6, 0], [0, 5, 0], [4, 5, 0]]}},
	# Medusa's hair: snakes, in two greens, rising off the crown and hanging down the sides and the back, their heads gold-eyed at the tips.
	"mon_snakes": {"name": "Snakes", "mat": "feather", "color": 0x3f6d36, "parts": {"head": [[0, 6, 1], [2, 6, 0], [2, 6, 4], [4, 6, 3], [1, 7, 1], [3, 7, 3], [2, 8, 2], [-1, 5, 1], [-1, 4, 1], [-1, 3, 2], [-2, 2, 2], [5, 5, 3], [5, 4, 3], [5, 3, 2], [6, 2, 2], [1, 5, -1], [1, 4, -1], [1, 3, -1], [1, 2, -1], [2, 1, -2], [3, 5, -1], [3, 4, -1], [3, 3, -2], [3, 2, -2]]}},
	"mon_snakes_b": {"name": "Snakes (pale)", "mat": "feather", "color": 0x8aa63c, "parts": {"head": [[1, 6, 3], [3, 6, 1], [2, 6, 2], [0, 7, 3], [4, 7, 1], [2, 7, 2], [-1, 4, 3], [-1, 3, 3], [-2, 3, 3], [5, 4, 1], [5, 3, 1], [6, 3, 1], [2, 5, -1], [2, 4, -2], [2, 3, -2], [2, 2, -2]]}},
	"mon_snake_eyes": {"name": "Snake eyes", "mat": "gold", "color": 0xe8c838, "parts": {"head": [[2, 9, 2], [0, 8, 3], [4, 8, 1], [-2, 1, 2], [6, 1, 2], [2, 0, -2]]}},
}

static func look_of(enemy_type: String) -> String:
	return LOOKS.get(enemy_type, "")

## Repaints the face for a look (the fighter is built; the head's voxels are on the fine grid,
## twice the coarse one).
static func paint_face(f, look: String) -> void:
	var head: VoxelPart = f.head
	if head == null:
		return
	var res := int(Data.body_res)
	var front := head.dims.z * res - 1
	var changed := []
	for i in head.fx.size():
		if head.fz[i] != front:
			continue
		var x: int = head.fx[i]
		var y: int = head.fy[i]
		var c = null
		match look:
			"cyclops":
				# The two eyes closed over with skin; one great eye in the middle of the brow.
				if y >= 6 and y <= 7 and (x <= 3 or x >= 6):
					c = f.skin.darkened(0.08)
				if x >= 3 and x <= 6 and y >= 5 and y <= 8:
					c = Color(0.93, 0.91, 0.84)
				if x >= 4 and x <= 5 and y >= 6 and y <= 7:
					c = Color(0.35, 0.05, 0.04)
				if x >= 2 and x <= 7 and y == 9:
					c = f.skin.darkened(0.45)   # one heavy brow over it
			"titan":
				if y >= 6 and y <= 7 and ((x >= 2 and x <= 3) or (x >= 6 and x <= 7)):
					c = Color(1.0, 0.78, 0.25)   # eyes that burn like the forge
			"minotaur":
				if y >= 6 and y <= 7 and ((x >= 2 and x <= 3) or (x >= 6 and x <= 7)):
					c = Color(0.75, 0.08, 0.05)
			"troll":
				if y >= 6 and y <= 7 and ((x >= 2 and x <= 3) or (x >= 6 and x <= 7)):
					c = Color(0.95, 0.85, 0.2)
			"medusa":
				if y >= 6 and y <= 7 and ((x >= 2 and x <= 3) or (x >= 6 and x <= 7)):
					c = Color(0.86, 1.0, 0.22)   # eyes lit like her stare
			"talos":
				if y >= 6 and y <= 7 and ((x >= 2 and x <= 3) or (x >= 6 and x <= 7)):
					c = Color(1.0, 0.93, 0.62)   # a furnace's white
		if c != null:
			head.colors[i] = c
			changed.append(i)
	if not changed.is_empty():
		head.refresh_colors(changed)

## Talos' heel: the bronze nail that holds his ichor in. Where it is on the part named by `mods.plug`, as a box of the part's fine
## voxels (x0, x1, y0, y1, z0, z1; the back of the ankle: the part's z = 0 is its back), and how it is painted.
const PLUG_BOX := [2, 5, 0, 2, 0, 2]
const PLUG_COLOR := Color(0.98, 0.82, 0.2)

## The indices of the nail's voxels still in the part (none once it is out).
static func plug_cells(part: VoxelPart) -> Array:
	var out := []
	for i in part.fx.size():
		if part.alive[i] != 0 and part.fx[i] >= PLUG_BOX[0] and part.fx[i] <= PLUG_BOX[1] and part.fy[i] >= PLUG_BOX[2] and part.fy[i] <= PLUG_BOX[3] and part.fz[i] >= PLUG_BOX[4] and part.fz[i] <= PLUG_BOX[5]:
			out.append(i)
	return out

## What the look paints on the body: Talos' nail, gold on the bronze, and the line of gold that leads down the back of the shin to it. At the fighter's
## build for the classic look (which draws the voxels' own colours); for the new look, which draws a flesh voxel painted before it was built in the skin's
## own colour, once the fine body is built (`built`, from Physique.dress): the voxels then differ from what they were built as, and show, on the skin
## itself and bent with the foot as it is.
static func paint_body(f, look: String, built := false) -> void:
	if look != "talos":
		return
	if not built and Physique.applies(f):
		return   # (the finished fine body is painted: Physique.dress)
	var shin: VoxelPart = f.by_name.get(String(f.mods.get("plug", "shinR")))
	if shin == null:
		return
	var orig: Dictionary = shin.get_meta("plug_orig", {})
	var changed := []
	for i in shin.fx.size():
		if shin.alive[i] != 0 and shin.fz[i] == 0 and shin.fx[i] >= 3 and shin.fx[i] <= 4 and shin.fy[i] <= 10:
			if not orig.has(i):
				orig[i] = shin.colors[i]
			shin.colors[i] = PLUG_COLOR.darkened(0.25)
			changed.append(i)
	for i in plug_cells(shin):
		if not orig.has(i):
			orig[i] = shin.colors[i]
		shin.colors[i] = PLUG_COLOR
		if not changed.has(i):
			changed.append(i)
	shin.set_meta("plug_orig", orig)
	if not changed.is_empty():
		shin.refresh_colors(changed)

## The gold taken off again, the voxels the colour they were (a body to be built anew: Physique.dress).
static func unpaint_body(f, look: String) -> void:
	if look != "talos":
		return
	var shin: VoxelPart = f.by_name.get(String(f.mods.get("plug", "shinR")))
	if shin == null or not shin.has_meta("plug_orig"):
		return
	var orig: Dictionary = shin.get_meta("plug_orig")
	for i in orig:
		if int(i) < shin.colors.size():
			shin.colors[int(i)] = orig[i]
	shin.remove_meta("plug_orig")
