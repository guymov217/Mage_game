class_name WizardLook
extends RefCounted
## THE ONE PLACE FOR THE WIZARD'S LOOK (docs/DESIGN.md "מראה: קוסמים, לא גלדיאטורים"; CLAUDE.md: never blocky, never a
## gladiator). Everything here is drawing only: Wizard (scripts/ordan/wizard.gd) builds Wrecksmith's whole body (flesh, bones,
## organs) in Physique "human" (FineBody / FineHead / FineSmooth) and then calls the hooks below. Nothing in this file may
## add, remove or move a voxel, an organ, a bone or a collider.
##
## BUILD STEP 1 STATE: PROVISIONAL. The wizard's real look (a slender build of its own, original heads, a loose robe to the
## shins with wide sleeves, a tall pointed hat, boots) is the next agent's job and replaces the bodies of these functions.
## What is here now: the leanest Wrecksmith build and robe paint on the shell voxels of trunk, arms and legs (the fine body
## takes its colours from them, so he reads as robed in the robe's colour; hands and face bare, boots dark).
## Carried over from the first (classic-blocks) attempt but NOT worn: a pointed hat, a beard, a hem and sleeves as coarse
## armour plates (wardrobe()). On the detailed body they are drawn as loose stacked slabs (seen in the step-1 draft), so
## kit() wears none of them; the wizard's own hat, beard and robe cloth must be made for the fine body.
##
## Hooks Wizard calls, in order:
##   build_of(w)        -> String   the FineBody build to draw him in (Fighter.build opts "build")
##   kit(w)             -> Array    Data.armor ids he wears (plates: Fighter._add_armor)
##   dress(w)           -> void     after Fighter.build: paint, extra meshes

## Until the wizard's own slender build exists in data/fine_body.json: the leanest of Wrecksmith's three builds.
const BUILD := "champion"

## Body parts the robe covers (paint on their shell). The head and the hands stay bare.
const ROBED := ["torso", "upperArmR", "upperArmL", "forearmR", "forearmL", "thighR", "thighL", "shinR", "shinL"]


static func build_of(_w: Node) -> String:
	return BUILD


static func kit(_w: Node) -> Array:
	return []


static func dress(w: Node) -> void:
	var fi: Fighter = w.get("f")
	w.set("robe_painted", paint_robe(fi, w.get("robe")))


## The wizard's wardrobe, put in Data.armor (Fighter._add_armor reads it): plates on the coarse grid of each part. The hat and
## the robe's trim take the robe's colour (docs/style: the hat is the robe's), so each robe colour has its own ids.
static func wardrobe(robe_: Color, beard: bool) -> Array:
	var key := robe_.to_html(false)
	var hat_id := "ordan_hat_" + key
	var trim_id := "ordan_robe_" + key
	if not Data.armor.has(hat_id):
		Data.armor[hat_id] = {"name": "Pointed hat", "mat": "leather", "color": robe_.darkened(Tuning.f("wizard.hat_darken")).to_rgba32() >> 8, "parts": {"head": hat_cells()}}
	if not Data.armor.has(trim_id):
		Data.armor[trim_id] = {"name": "Robe", "mat": "leather", "color": robe_.darkened(Tuning.f("wizard.trim_darken")).to_rgba32() >> 8, "parts": robe_trim_cells()}
	var kit := [hat_id, trim_id]
	if beard:
		if not Data.armor.has("ordan_beard"):
			Data.armor["ordan_beard"] = {"name": "Long beard", "mat": "feather", "color": Tuning.i("wizard.beard_hex"), "parts": {"head": beard_cells()}}
		kit.append("ordan_beard")
	return kit


## A long beard on the head's coarse grid (the face is at z = 4): over the chin and the jaw, and hanging below the head in
## front of the chest, narrowing to a point.
static func beard_cells() -> Array:
	var cells := []
	for y in range(0, 2):
		for x in range(0, 5):
			cells.append([x, y, 5])
		for z in range(2, 5):
			cells.append([-1, y, z])
			cells.append([5, y, z])
	for x in [0, 1, 3, 4]:
		cells.append([x, 2, 5])            # the moustache, either side of the mouth
	var widths := [[0, 4], [0, 4], [1, 3], [1, 3], [2, 2]]
	for k in widths.size():
		var lo: int = widths[k][0]
		var hi: int = widths[k][1]
		for x in range(lo, hi + 1):
			cells.append([x, -1 - k, 5])
			if k < 3:
				cells.append([x, -1 - k, 4])
	return cells


## The tall pointed hat on the head's coarse grid (the head is 5 x 6 x 5; y 6 is the top of the skull): a wide brim, a band,
## then a cone that narrows to a point bent back a little, about 0.6 m in all, so it reads from 20 m.
static func hat_cells() -> Array:
	var cells := []
	var band := Tuning.i("wizard.hat_band_hex")
	# The brim: a disc of radius 4.3 cells round the middle of the head (x, z = 2), one cell thick, at the brow.
	for x in range(-3, 8):
		for z in range(-3, 8):
			var r := Vector2(x - 2, z - 2).length()
			if r <= 4.3 and r > 2.2:
				cells.append([x, 5, z])
	# The crown and the cone: a round section narrowing each row, the tip bent back (toward -z) as it rises.
	var rows := Tuning.i("wizard.hat_rows")
	for k in rows:
		var y := 6 + k
		var rr: float = lerpf(2.7, 0.4, float(k) / float(rows - 1))
		var cz: float = 2.0 - pow(float(k) / float(rows - 1), 2.0) * 1.6
		for x in range(-2, 7):
			for z in range(-3, 7):
				if Vector2(x - 2, z - cz).length() <= rr:
					if k <= 1:
						cells.append([x, y, z, band])   # the band round the crown
					else:
						cells.append([x, y, z])
	return cells


## The robe's cloth that stands off the body: a hem round each shin that widens toward the ankle (the two legs' hems
## nearly meet, so the robe reads as one long garment, not trousers), skirts round the thighs, and wide sleeves at the forearm.
static func robe_trim_cells() -> Dictionary:
	var out := {}
	for side in ["R", "L"]:
		var shin := []
		for y in range(1, 8):
			var off := 1 if y >= 3 else 2            # the hem flares out at the bottom
			for x in range(-off, 4 + off):
				for z in range(-off, 4 + off):
					if x < 0 or x > 3 or z < 0 or z > 3:
						shin.append([x, y, z])
		out["shin" + side] = shin
		var thigh := []
		for y in range(0, 8):
			for x in range(-1, 5):
				for z in range(-1, 5):
					if x == -1 or x == 4 or z == -1 or z == 4:
						thigh.append([x, y, z])
		out["thigh" + side] = thigh
		var fore := []
		for y in range(3, 7):
			var off2 := 1 if y >= 4 else 2              # the sleeve's mouth, wide, above the wrist
			for x in range(-off2, 3 + off2):
				for z in range(-off2, 3 + off2):
					if x < 0 or x > 2 or z < 0 or z > 2:
						fore.append([x, y, z])
		out["forearm" + side] = fore
	return out


## Robe paint on the shell of the robed parts: a shell voxel (one of its 6 neighbours is missing) of skin, cloth or leather
## that is no organ and no bone becomes robe cloth (kind 1); the hands (the forearm's lower rows) and the head stay bare,
## and the feet get dark boots. Nothing under the shell is touched. Returns how many voxels were painted.
static func paint_robe(fi: Fighter, robe_: Color) -> int:
	var total := 0
	var hand_rows := Tuning.i("wizard.bare_hand_rows")
	var boot_rows := Tuning.i("wizard.boot_rows")
	var boot := Color.hex(Tuning.i("wizard.boot_hex") << 8 | 0xff)
	for p: VoxelPart in fi.parts:
		if not ROBED.has(p.part_name):
			continue
		var at := {}
		for i in p.fx.size():
			at[Vector3i(p.fx[i], p.fy[i], p.fz[i])] = i
		var idx := PackedInt32Array()
		for i in p.fx.size():
			if p.organ[i] != 0 or p.bone[i] != 0:
				continue
			var k := int(p.kinds[i])
			if not (k == 0 or k == 1 or k == 2):
				continue
			if p.part_name.begins_with("forearm") and p.fy[i] < hand_rows:
				continue
			var c := Vector3i(p.fx[i], p.fy[i], p.fz[i])
			if not (at.has(c + Vector3i.RIGHT) and at.has(c + Vector3i.LEFT) and at.has(c + Vector3i.UP) and at.has(c + Vector3i.DOWN) and at.has(c + Vector3i.FORWARD) and at.has(c + Vector3i.BACK)):
				if p.part_name.begins_with("shin") and p.fy[i] < boot_rows:
					p.colors[i] = boot.darkened(0.12 * float((p.fx[i] + p.fz[i]) % 2))
					p.kinds[i] = 2
				else:
					# A faint weave and long folds down the cloth (drawing only).
					var fold := 0.03 * float((p.fx[i] + p.fz[i]) % 2) + 0.05 * float((p.fx[i] / 2) % 2)
					p.colors[i] = robe_.darkened(fold)
					p.kinds[i] = 1
				idx.append(i)
		p.refresh_colors(idx)
		p.refresh_kinds(idx)
		total += idx.size()
	return total


