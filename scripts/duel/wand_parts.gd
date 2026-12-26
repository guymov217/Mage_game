extends RefCounted
## Six bits on the wire, never client-supplied multipliers. Empty slots are
## the standard academy wand. No part changes timing of input or hit areas.
const KEY := "academy_wand_v1"
const NAMES := [
	["Oak", "Feather", "Lead", "Icewood"],
	["Plain", "Griffin quill", "Salamander", "River pearl"],
	["Quartz", "Ruby", "Sapphire", "Emerald"]
]
const NOTES := [
	["Standard speed and force", "Bolts 12% faster, 8% less force", "Bolts 14% slower, 8% more force", "Ice bolts 10% stronger, others 5% weaker"],
	["No affinity", "Air bolts 15% faster, other spells cost 4% more", "Fire costs 9% less, other spells cost 4% more", "Water costs 9% less, other spells cost 4% more"],
	["Standard power", "Fire", "Water & ice", "Earth & life"]
]
const PAINT := [
	["c68750", "ebddac", "75839b", "946376"],
	["b68a4f", "84edc7", "ffa044", "48b8ff"],
	["f1e5bd", "ff563d", "48caff", "41ec9c"]
]
const AFFINITY := [[], ["fire"], ["water","ice"], ["earth","life"]]


static func clean(value: Variant) -> int:
	return int(value) if value is int and value >= 0 and value < 64 else 0


static func saved(profile: Node) -> int:
	# JSON decodes whole numbers as floats. Never accept floats over the wire.
	var value: Variant = profile.get_value(KEY, 0)
	if value is float and value >= 0 and value < 64 and value == floorf(value):
		return int(value)
	return clean(value)


static func part(code: int, slot: int) -> int:
	return (code >> (slot * 2)) & 3


## Only a plain core in the heavy lead shaft has an iron mounting pin.
## A different core has its own mount. The gem never changes the pin.
static func iron_pin(code: int) -> bool:
	return clean(code) == code and part(code, 0) == 2 and part(code, 1) == 0


static func cycle(code: int, slot: int, direction: int) -> int:
	var shift := slot * 2
	return (code & ~(3 << shift)) | (posmod(part(code, slot) + direction, 4) << shift)


static func traits(code: int, school: String, bolt: bool) -> Vector3:
	# Force goes through the common power cap. A quicker bolt carries less
	# mass for the same impulse. Gem synergy cannot erase a shaft penalty.
	var shaft := part(code, 0) if bolt else 0
	var core := part(code, 1)
	var tip := part(code, 2)
	var speed := float([1.0, 1.12, 0.86, 1.0][shaft])
	var power := float([1.0, 0.92, 1.08, 1.10 if school == "ice" else 0.95][shaft])
	var price := 1.0
	if core > 0:
		if school != ["", "air", "fire", "water"][core]:
			price = 1.04
		elif core == 1:
			if bolt:
				speed *= 1.15
		else:
			price = 0.91
	if tip != 0:
		power *= 1.06 if school in AFFINITY[tip] else 0.96
	return Vector3(clampf(power, 0.81, 1.12), clampf(speed, 0.86, 1.22), price)
