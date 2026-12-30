extends OrdanTest
## Captured wand reports before network sampling, including simultaneous
## events and the time from the last motion to release. Both ending types
## use the caster projection and loadout recorded for that particular cast.
const Again := preload("res://tests/casting/drawn_again.gd")
const FREEFALL := ["X", "two_bars"]
const SHELL_GAME := ["question", "two_bars"]
const HOOK_FORMS := ["burst", "bolt", "beam", "wall", "nova", "rune", "raise", "imbue", "mark", "tether", "orbit"]
const WIDE := ["M", "wave", "square", "spiral", "triangle", "C", "barb", "Y", "heart", "plus",
	"horseshoe", "three_arcs", "three_loops", "hourglass", "T", "question", "two_bars", "X",
	"star", "eye", "crescent", "omega", "drop", "less_than", "Z"]
const RUNE_OPTIONS := {"symbols": WIDE, "forms": ["burst", "bolt", "beam", "wall", "nova", "rune"]}


func _read(events: Array, caster: Vector2, release: float, opts: Dictionary, expected: Array, form: String) -> void:
	var raw := Stroke.new()
	raw.screen_size = Vector2(1600, 1600)
	raw.crosshair = Vector2(800, 800)
	raw.caster_screen = caster
	for i in range(0, events.size(), 3):
		raw.add(Vector2(events[i], events[i + 1]) / 100.0, float(events[i + 2]) / 120.0)
	raw.released_at = release
	var client := Recognizer.new(opts.symbols)
	var server := Recognizer.new(opts.symbols)
	var local := client.recognize(raw, opts)
	var packet := raw.to_net()
	var wire := Stroke.from_net(packet, Recognizer.READ_H)
	var remote := server.recognize(wire, opts)
	eq(wire.size(), 64, "production sample budget")
	eq(wire.to_net().q, packet.q, "sending twice retains samples and timestamps")
	eq(wire.to_net().rel, packet.rel, "network release remains distinct from the final sample")
	eq(local.glyphs.map(func(g): return g.symbol), expected, "read both glyphs in order")
	eq(local.ending, form, "retain the intended ending")
	eq(local.quality, RecognitionResult.Quality.CLEAN, "usable cast")
	eq(remote.to_dict(), local.to_dict(), "server and client agree")


func test_freefall_imbue_keeps_both_glyphs() -> void:
	Again.read(self, FREEFALL, "imbue", {"symbols": FREEFALL, "forms": HOOK_FORMS}, "Freefall imbue")


func test_freefall_rune_keeps_both_glyphs() -> void:
	Again.read(self, FREEFALL, "rune", RUNE_OPTIONS, "Freefall rune")


func test_shell_game_imbue_keeps_both_glyphs() -> void:
	Again.read(self, SHELL_GAME, "imbue", {"symbols": SHELL_GAME, "forms": HOOK_FORMS}, "Shell game imbue")


func test_shell_game_rune_keeps_both_glyphs() -> void:
	Again.read(self, SHELL_GAME, "rune", RUNE_OPTIONS, "Shell game rune")



func test_raise_at_the_true_turn_in_the_wizard_book() -> void:
	_read(RAISE_WIZARD, Vector2(693.0507, 1293.552), 1.41666666666666,
		{"symbols": ["T", "M"], "forms": HOOK_FORMS}, ["T", "M"], "raise")


const RAISE_WIZARD := [
	80000, 80000, 0,  81642, 80000, 1,  83284, 80000, 2,  84925, 80000, 3,  86567, 80000, 4,
	88209, 80000, 5,  89851, 80000, 6,  91493, 80000, 7,  93134, 80000, 8,  94776, 80000, 9,
	96418, 80000, 10,  98060, 80000, 11,  99701, 80000, 12,  101343, 80000, 13,  102985, 80000, 14,
	104627, 80000, 14,  105774, 80000, 16,  104133, 80000, 16,  102491, 80000, 18,  100849, 80000, 18,
	99207, 80000, 20,  97566, 80000, 20,  95924, 80000, 22,  94282, 80000, 22,  93011, 80371, 24,
	93011, 81596, 24,  93011, 83238, 26,  93011, 84880, 26,  93011, 86521, 28,  93011, 88163, 28,
	93011, 89805, 29,  93011, 91447, 30,  93011, 93088, 32,  93011, 94730, 33,  93011, 96372, 33,
	93011, 98014, 34,  93011, 99656, 36,  93011, 101297, 37,  93011, 102939, 37,  93011, 104581, 38,
	93011, 106022, 40,  93276, 104365, 106,  93541, 102708, 107,  93806, 101051, 109,  94071, 99394, 110,
	94336, 97737, 111,  94601, 96080, 112,  94867, 94423, 112,  95132, 92766, 113,  95397, 91109, 114,
	95662, 89452, 115,  95927, 87795, 117,  96192, 86138, 118,  96457, 84481, 119,  96722, 82824, 119,
	96987, 81167, 120,  97391, 80446, 121,  97829, 81347, 122,  98562, 82857, 123,  99295, 84366, 124,
	100028, 85875, 125,  100761, 87385, 126,  101494, 88894, 128,  102227, 90404, 129,  102961, 91913, 130,
	103694, 93422, 131,  104427, 94932, 132,  105160, 96441, 133,  105893, 97951, 134,  106180, 97889, 134,
	106648, 96925, 135,  107381, 95415, 136,  108115, 93906, 137,  108848, 92396, 138,  109581, 90887, 139,
	110314, 89378, 140,  111047, 87868, 141,  111780, 86359, 143,  112513, 84849, 144,  113246, 83340, 145,
	113980, 81831, 146,  114713, 80321, 147,  114916, 80296, 148,  115071, 81266, 149,  115337, 82923, 149,
	115602, 84580, 150,  115867, 86237, 151,  116132, 87894, 152,  116397, 89551, 153,  116662, 91208, 154,
	116927, 92865, 155,  117192, 94522, 156,  117457, 96179, 158,  117723, 97836, 159,  117988, 99493, 160,
	118253, 101150, 161,  118518, 102807, 162,  118783, 104464, 163,  119032, 106022, 164,  118530, 102907, 164,
	117955, 99337, 165,  117282, 95159, 166,  116609, 90981, 167,  116139, 88063, 168,
]


func test_raise_at_the_true_turn_in_the_creature_book() -> void:
	var opts := {
		"symbols": [
			"M", "wave", "square", "spiral", "triangle", "Z", "C", "omega",
			"horseshoe", "eye", "crescent", "star", "heart", "drop", "infinity", "hourglass",
			"barb", "X", "two_bars", "S", "less_than", "question", "three_arcs", "Y",
			"plus", "T", "claws", "three_loops",
		], "forms": ["burst", "bolt", "beam", "wall", "nova", "rune", "raise", "imbue"]}
	_read(RAISE_CREATURE, Vector2(698.486, 1244.323), 1.41666666666666,
		opts, ["T", "M"], "raise")


const RAISE_CREATURE := RAISE_WIZARD
