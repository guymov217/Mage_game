class_name WizardLook
extends RefCounted
## THE ONE PLACE FOR THE WIZARD'S LOOK (docs/DESIGN.md "מראה: קוסמים, לא גלדיאטורים" and "לא מרובעים, ולא גלדיאטורים";
## CLAUDE.md: never blocky, never a gladiator). Everything here is drawing only: Wizard (scripts/ordan/wizard.gd) builds
## Wrecksmith's whole body (flesh, bones, organs) and always draws it in Physique "human" (FineBody / FineHead /
## FineSmooth); this file says WHO is drawn. Nothing here adds, removes or moves a voxel, an organ, a bone or a collider.
##
## A wizard is one of the identities of data/wizard_identities.json (the adept, the scholar, the master), each:
## - a body of its own, robe and all (tools/gen_wizard_body.py -> data/wizard_body.json): slender, no muscle drawn, the
##   robe as fine cloth voxels over him (fitted at the chest, sloped at the shoulders, a skirt falling loose to the shins,
##   wide bell sleeves, a sash, a collar, trim) and soft boots. His robe's colour is his own (FineBody.variant);
## - a head of its own (tools/gen_wizard_head.py -> data/fine_head_wizard_<identity>.json): an original face, his hair,
##   his beard; never the gladiator's head;
## - his hat (WizardHat): a tall pointed hat over that head, a plate that flies off on a hard blow.
## What a wound opens under the robe is the naked wizard's skin, fat, flesh and bone (the generator's `sub`): never hollow.
##
## Hooks Wizard calls, in order:
##   prepare(w)         before Fighter.build: his own head (Physique.head_of reads it), his skin
##   build_of(w)        -> String   the FineBody build to draw him in (Fighter.build opts "build")
##   kit(w)             -> Array    Data.armor ids he wears (his hat's plates: Fighter._add_armor)
##   dress(w)           after Fighter.build: his hat drawn

const FILE := "res://data/wizard_identities.json"
## Palette slots of the wizard builds (tools/gen_wizard_body.py P_*: a cell's paint - 1) that take his robe's colour.
const SLOT_ROBE := 1
const SLOT_LINING := 2
const LINING_K := 0.55        # (the generator's own: the lining is the robe this much as bright)
const CLOTH_KIND := 8

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var fa := FileAccess.open(FILE, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(fa.get_as_text()) if fa != null else null
		_data = parsed if parsed is Dictionary else {"order": [], "identities": {}}
	return _data


## The identities, in their order (the adept, the scholar, the master).
static func identities() -> Array:
	return data().get("order", [])


static func identity(id: String) -> Dictionary:
	return (data().get("identities", {}) as Dictionary).get(id, {})


static func hex(h: String) -> Color:
	return Color.html(h)


static func _id_of(w: Node) -> String:
	var id := String(w.get("identity"))
	return id if identity(id).size() > 0 else String(identities()[0])


## His own head, and his skin's colour, set before his body is built (Fighter.build reads both).
static func prepare(w: Node) -> void:
	var fi: Fighter = w.get("f")
	fi.set_meta("own_head", "wizard_" + _id_of(w))


static func skin_of(w: Node) -> int:
	return int(hex(String(identity(_id_of(w)).get("skin_hex", "#d8b49a"))).to_rgba32() >> 8)


## The build he is drawn in: his identity's, in his robe's colour (w.robe).
static func build_of(w: Node) -> String:
	var robe_: Color = w.get("robe")
	var pal := {
		SLOT_ROBE: [robe_.r, robe_.g, robe_.b, CLOTH_KIND, 0],
		SLOT_LINING: [robe_.r * LINING_K, robe_.g * LINING_K, robe_.b * LINING_K, CLOTH_KIND, 0],
	}
	return FineBody.variant(_id_of(w), pal)


static func hat_id(id: String) -> String:
	return "hat_wizard_" + id


## His hat's plates, put in Data.armor once (the head's coarse cells it covers: tools/gen_wizard_head.py "plates").
## A hat_ piece: cosmetic (Fighter._cosmetic: it stops nothing, weighs nothing), but knocked off by a blow as a plate is.
static func kit(w: Node) -> Array:
	var id := _id_of(w)
	var hid := hat_id(id)
	if not Data.armor.has(hid):
		var t := FineHead.giant_template("wizard_" + id)
		var plates: Array = (t.get("hat", {}) as Dictionary).get("plates", [])
		if plates.is_empty():
			return []
		Data.armor[hid] = {"name": "Pointed hat", "mat": "leather", "color": hat_color(w).to_rgba32() >> 8, "parts": {"head": plates}}
	return [hid]


## The hat's felt: the robe's colour, darker (docs/style: the hat is the robe's).
static func hat_color(w: Node) -> Color:
	var robe_: Color = w.get("robe")
	return robe_.darkened(Tuning.f("wizard.hat_darken"))


static func dress(w: Node) -> void:
	var id := _id_of(w)
	var band := hex(String((identity(id).get("hat", {}) as Dictionary).get("band_hex", "#8f8a76")))
	var h := WizardHat.put_on(w, id, hat_color(w), band)
	w.set("hat", h)
