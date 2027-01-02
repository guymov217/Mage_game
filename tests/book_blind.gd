extends RefCounted
## The blind test of the spellbook: twelve spells whose cloths are photographed without a word or a name, on the page and in the hand, for
## somebody who has never seen the game to draw (book_look_open.gd "blind", book_round.gd "hand", tools/read_blind.gd).
## The first nine are of the twelve hard pairs; the last three bring the endings those have not.
const PAIRS := [["earth", "fire", "wall"], ["air", "shadow", "wall"], ["ice", "psychic", "beam"], ["lightning", "light", "raise"],
	["water", "earth", "rune"], ["psychic", "arcane", "bolt"], ["gravity", "necromancy", "raise"], ["fire", "blades", "imbue"], ["sound", "chaos", "orbit"],
	["levitation", "size", "nova"], ["telekinesis", "metal", "mark"], ["alchemy", "life", "tether"]]
## (Not the same order twice: a page must not answer for the hand.)
const ORDER := {"page": [7, 2, 9, 4, 0, 11, 6, 3, 10, 1, 8, 5], "hand": [4, 10, 1, 6, 8, 3, 0, 9, 5, 2, 11, 7],
	"market": [11, 5, 8, 0, 2, 7, 10, 4, 1, 9, 3, 6], "library": [3, 8, 6, 11, 9, 1, 5, 2, 7, 0, 10, 4]}


static func of(kind: String, n: int) -> Array:
	return PAIRS[ORDER[kind][n]]


static func name_of(kind: String, n: int) -> String:
	return "%s_%02d" % [kind, n + 1]
