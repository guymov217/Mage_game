extends RefCounted
## Shared visual data. Keep mesh construction usable without combat autoloads.
const NATIVE := ["fire","water","earth","air","ice","telekinesis","blades"]
const PALETTE := {
	"fire": ["ff531b", "ffd665"], "water": ["1777ea", "96ecff"], "earth": ["a76635", "ffc779"],
	"air": ["80d9ba", "f3fff3"], "ice": ["2dc9eb", "defaff"], "lightning": ["ffb413", "ffffac"],
	"telekinesis": ["9536eb", "ffc0ff"], "levitation": ["bc83f9", "fff0ff"], "metal": ["7293bb", "ebf5ff"],
	"psychic": ["f13e9d", "ffb5e8"], "shadow": ["37205d", "ad78ff"], "necromancy": ["36c789", "efffd3"],
	"life": ["74d538", "fff191"], "blood": ["ca143b", "ff6971"], "arcane": ["557dff", "bffbff"],
	"time": ["ed9c23", "fff5b4"], "blades": ["a1b5dd", "ffffff"], "gravity": ["6138c2", "bd9aff"],
	"space": ["0dadaa", "9ffff4"], "alchemy": ["65c137", "f6ff6a"], "size": ["ed8023", "ffeab0"],
	"illusion": ["7558ef", "ffd0ff"], "sound": ["10bab8", "d6ffef"], "nature": ["288f4d", "c4fb79"],
	"light": ["ffcf33", "fffbd3"], "animation": ["b36f40", "ffc98d"], "beasts": ["c35018", "ffce70"],
	"chaos": ["e12f9b", "ffef3c"]
}


static func definition(id: String) -> Array:
	return (Tuning.value("lab.contact").schools as Dictionary)[id]
