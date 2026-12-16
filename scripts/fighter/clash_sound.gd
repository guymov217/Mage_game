class_name ClashSound
extends RefCounted
## Which of the metal-on-metal sounds a touch of steel is (the owner, #445: the first clashes "sound like bells and not like weapons striking each other"; "build the new sounds into the game to
## fit every situation and weapon they were made for"). The sounds are files, art/audio/clash/<key>_<take>.ogg, three takes of each, made by tools/make_clashes.py from a model of the steel (a blade's
## and a plate's modes, the rattle of two edges grinding, the crack of the touch: short and rough, no sustained ring) and played by Sfx as the kind "clash_<key>". Which key a contact is, is decided
## here, from what met what: each weapon's kind as a sound (`weapon_class`), the material at the very spot (only metal on metal: a haft, a shield's board or a leather cap does not ring like it),
## how far along each weapon the touch was (the hilt, the tip, the flat of the blade) and how hard (a tap of a parry, a full blow), and for a blow on armour which plate it was (a helmet, a
## breastplate, a bracer or a greave). Pure logic: no scene and no sound, so a test can look at it (tests/test_clash_sounds.gd).

## Every sound there is a file of. The first group are two weapons meeting; then a weapon on a shield, a helmet, a plate or a limb's armour; then the two that are not a single touch.
const KEYS := ["sword_sword", "sword_sword_hard", "parry_light", "sword_hilt", "tips_ting", "flat_slap", "great_great", "great_sword", "dagger", "spear_sword", "axe_sword", "axe_shield",
		"sword_helm", "sword_plate", "blunt_plate", "anvil", "sword_boss", "shield_shield", "sword_limb", "slide_shing", "bind_drag"]
const PREFIX := "clash_"
## What rings: the materials (data/materials.json) of steel, iron, bronze and gold. A haft (wood), a grip (leather), a stone head or a lead weight does not, nor does ice, a gem or a fish.
const METALS := ["steel", "iron", "bronze", "gold"]
## The clash's impulse (Combat._clang's J: the touches and parries of two blades lie at 1.3 to 2.4, the blows that were meant at 6 to 43).
const LIGHT_J := 2.6
const HARD_J := 14.0
## How far along a weapon, from its hilt end (0) to its far end (1), a touch is "at the hilt" and "at the tip".
const HILT := 0.28
const TIP := 0.86
## A run of clashes of the same two weapons this close together (s), this many, soft: they are held against each other and dragged, not struck.
const BIND_GAP := 0.3
const BIND_RUN := 4
const BIND_J := 6.0

static func kind_of(key: String) -> String:
	return PREFIX + key

## Whether a sound kind (a hit's "sn" list, a guest's message) is one of ours.
static func is_kind(kind: String) -> bool:
	return kind.begins_with(PREFIX) and KEYS.has(kind.substr(PREFIX.length()))

static func is_metal(mat: String) -> bool:
	return METALS.has(mat)

## What a weapon is as a sound, from its data: its `kind` ("weapon" or "shield"), its stats (the voxels typed edge and point, the voxel count, its reach in m, its mass in kg) and the share of
## it that is wood. "shield"; "spear" (a pole with a small head: a spear, a trident, a javelin: long, light and mostly wood); "dagger" (short and sharp); "blunt" (nothing on it that cuts: a mace, a
## hammer, a flail's head); "axe" (a heavy head with little edge to it against the whole); "great" (a long or heavy blade: a longsword, a falx, a greatsword); "sword" (the rest).
static func weapon_class(kind: String, st: Dictionary, wood_share: float, chain := false) -> String:
	if kind == "shield":
		return "shield"
	if chain:
		return "blunt"   # (a flail, a meteor hammer: the haft's is the wood's, what strikes is the iron ball on its chain)
	var vc := maxf(1.0, float(st.get("voxelCount", 1)))
	var edge := float(st.get("edge", 0))
	var sharp := edge + float(st.get("point", 0))
	var reach := float(st.get("reach", 0.6))
	var mass := float(st.get("mass", 1.0))
	if wood_share >= 0.45 and reach >= 0.95 and mass <= 1.8:
		return "spear"
	if sharp > 0.0 and reach < 0.55:
		return "dagger"
	if edge == 0.0:
		return "blunt"
	if edge / vc <= 0.2 and mass >= 1.0:
		return "axe"
	if reach >= 1.15 or mass >= 3.5:
		return "great"
	return "sword"

## What a blow that a held shield took says of the weapon that struck it, when the weapon itself is not at hand: its type ("edge", "point", "blunt") and its mass.
static func striker_of_blow(type: String, mass: float) -> String:
	if type == "blunt":
		return "blunt" if mass >= 2.4 else "sword"   # (a light weapon's blunt part, the flat of a gladius or its pommel, is a sword's; a mace, a hammer, a shield's bash have the weight)
	if type == "point":
		return "spear" if mass < 1.2 else "sword"
	return "great" if mass >= 3.2 else "sword"

## The key of a blow that a held shield took, `shield_mat` being the material of the shield where it was struck: the weapon itself is not at hand, only the blow's type, mass and hardness (steel, iron
## and bronze are 0.7 and over; wood, leather, stone and bone are not).
static func for_block(shield_mat: String, type: String, mass: float, hardness: float) -> String:
	if not is_metal(shield_mat) or hardness < 0.7:
		return ""
	return _on_shield(striker_of_blow(type, mass))

## One side of a contact, as the decision wants it: {"cls": weapon_class, "metal": bool (the material at the spot), "zone": 0 hilt .. 1 far end, "type": the box's type (edge, point, blunt, grip)}.
static func side(cls: String, mat: String, zone: float, type: String) -> Dictionary:
	return {"cls": cls, "metal": is_metal(mat), "zone": zone, "type": type}

## The key of two weapons meeting at impulse `j` ("" when it is not steel on steel: the clang made on the fly then).
static func for_clash(a: Dictionary, b: Dictionary, j: float) -> String:
	if not (bool(a.get("metal", false)) and bool(b.get("metal", false))):
		return ""
	var ca := String(a.get("cls", "sword"))
	var cb := String(b.get("cls", "sword"))
	if ca == "shield" and cb == "shield":
		return "shield_shield"
	if ca == "shield" or cb == "shield":
		return _on_shield(cb if ca == "shield" else ca)
	if ca == "dagger" or cb == "dagger":
		return "dagger"
	if ca == "great" and cb == "great":
		return "great_great"
	if ca == "great" or cb == "great":
		return "great_sword"
	if ca == "blunt" and cb == "blunt":
		return "blunt_plate"
	if ca == "axe" or cb == "axe" or ca == "blunt" or cb == "blunt":
		return "axe_sword"
	if ca == "spear" or cb == "spear":
		return "spear_sword"
	# Two blades: where along them, how flat, how hard.
	if float(a.get("zone", 0.5)) <= HILT or float(b.get("zone", 0.5)) <= HILT:
		return "sword_hilt"
	if float(a.get("zone", 0.5)) >= TIP and float(b.get("zone", 0.5)) >= TIP:
		return "tips_ting"
	if String(a.get("type", "")) == "blunt" and String(b.get("type", "")) == "blunt":
		return "flat_slap"
	if j >= HARD_J:
		return "sword_sword_hard"
	if j < LIGHT_J:
		return "parry_light"
	return "sword_sword"

## What a weapon of class `striker` on a shield (of metal at the spot) sounds as: the blade on the boss or the rim, the axe's head on an iron shield, the mace on the plate of it.
static func _on_shield(striker: String) -> String:
	match striker:
		"axe", "great":
			return "axe_shield"
		"blunt":
			return "blunt_plate"
		_:
			return "sword_boss"

## The key of a weapon of class `striker` striking a plate of metal on the part `part` (the VoxelPart's part_name: "head", "torso", an arm's or a leg's) of a man or beast of metal or not (Talos).
## "" for what is not metal on metal. A blunt weapon is the weight of it whatever the plate; the others ring by what the plate is: a helmet, a breastplate, a bracer or a greave.
static func for_armor(striker: String, striker_mat: String, plate_mat: String, part: String) -> String:
	if not (is_metal(striker_mat) and is_metal(plate_mat)) or striker == "shield":
		return ""
	if striker == "blunt":
		return "blunt_plate"
	var p := part.to_lower()
	if p.begins_with("head") or p == "helmet":
		return "sword_helm"
	if p.begins_with("torso") or p.begins_with("belly") or p.begins_with("chest") or p.begins_with("pelvis") or p.begins_with("hip"):
		return "sword_plate"
	return "sword_limb"
