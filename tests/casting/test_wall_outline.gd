extends OrdanTest
## A complete Eye with a pupil and a leftward sweep once read as the top
## of the Eye (Water) with the rest taken as an Orbit. Use the actual book.
const OPTIONS := {
	"symbols": [
		"M", "wave", "square", "spiral", "triangle", "C", "barb", "Y", "heart", "plus",
		"horseshoe", "three_arcs", "eye", "omega", "Z", "three_loops", "hourglass", "T",
		"question", "two_bars", "X", "star", "crescent", "drop", "less_than",
	],
	"forms": ["burst", "bolt", "beam", "wall", "nova", "rune"],
}


func test_sweep_out_of_a_completed_outline() -> void:
	var st := Stroke.new()
	st.screen_size = Vector2(1600, 1600)
	st.crosshair = Vector2(800, 800)
	st.caster_screen = Vector2(688.8567, 1308.683)
	for i in range(0, EARTH_EYE.size(), 3):
		st.add(Vector2(EARTH_EYE[i], EARTH_EYE[i + 1]) / 100.0, float(EARTH_EYE[i + 2]) / 120.0)
	st.released_at = 1.69166666666666
	var local := Recognizer.new(OPTIONS.symbols).recognize(st, OPTIONS)
	var wire := Stroke.from_net(st.to_net(), Recognizer.READ_H)
	var remote := Recognizer.new(OPTIONS.symbols).recognize(wire, OPTIONS)
	eq(wire.size(), 64, "real packet budget")
	eq(local.glyphs.map(func(g): return g.symbol), ["square", "eye"], "the full second symbol, including its pupil")
	eq(local.ending, "wall", "a wide sweep across a closed outline")
	eq(local.quality, RecognitionResult.Quality.CLEAN, "usable cast")
	eq(remote.to_dict(), local.to_dict(), "host and player read the same stroke")


func test_protect_real_rings_and_stops() -> void:
	var r := Recognizer.new(OPTIONS.symbols)
	var wall := {"cut": 8, "ending": "wall", "stop_cue": false, "cue": 0.82}
	var ring := {"cut": 2, "ending": "orbit", "stop_cue": false, "cue": 0.6}
	var cuts := [wall, ring]
	var pts := PackedVector2Array([Vector2(0, 50), Vector2(50, 0), Vector2(100, 50), Vector2(50, 100),
		Vector2(0, 50), Vector2(40, 50), Vector2(55, 45), Vector2(55, 55), Vector2(40, 50), Vector2(-50, 50)])
	check(r._wall_exits_outline(cuts, pts, 4), "the pen stayed inside until the sweep")
	check(not r._wall_exits_outline([wall], pts, 4), "leave a solo Wall reading unchanged")
	check(not r._wall_exits_outline(cuts, pts, -1), "there was no earlier return")
	ring.stop_cue = true
	check(not r._wall_exits_outline(cuts, pts, 4), "respect a charged Orbit")
	ring.stop_cue = false
	ring.cut = 5
	check(not r._wall_exits_outline(cuts, pts, 4), "a ring begun after the outline is independent")
	ring.cut = 2
	pts[9] = Vector2(0, 50)
	check(not r._wall_exits_outline(cuts, pts, 4), "a closed chord does not sweep past the rim")
	pts[9] = Vector2(-50, 50)
	pts[6] = Vector2(50, 122)
	check(not r._wall_exits_outline(cuts, pts, 4), "a loop below the glyph is outside it")


# Live wand events in hundredths of a pixel and absolute 120 Hz ticks.
const EARTH_EYE := [
	80000, 80000, 0,  81921, 80066, 1,  83810, 80029, 2,  85741, 80107, 3,  87718, 80104, 4,
	89659, 80146, 5,  91552, 80178, 6,  93525, 80110, 7,  95480, 80102, 8,  97437, 80107, 9,
	99429, 80094, 10,  101338, 80061, 11,  103294, 80083, 12,  105287, 80069, 13,  105379, 80304, 14,
	105337, 82118, 14,  105373, 84072, 16,  105403, 86037, 16,  105447, 88023, 18,  105566, 89939, 18,
	105606, 91878, 20,  105661, 93789, 20,  105705, 95722, 22,  105670, 97637, 22,  105555, 99548, 24,
	105450, 101424, 24,  105298, 103320, 26,  105173, 105232, 26,  104988, 107106, 28,  104526, 108112, 28,
	102770, 108149, 29,  100915, 108064, 30,  99005, 108042, 32,  97203, 108029, 33,  95402, 107956, 33,
	93578, 107871, 34,  91772, 107814, 36,  89935, 107766, 37,  88106, 107656, 37,  86331, 107560, 38,
	84519, 107451, 40,  82738, 107374, 41,  80930, 107304, 41,  79122, 107176, 42,  79025, 106899, 44,
	79089, 105300, 44,  79059, 103517, 45,  78976, 101759, 47,  78887, 99948, 48,  78834, 98204, 48,
	78832, 96480, 49,  78835, 94616, 51,  78834, 92854, 52,  78924, 91085, 52,  78994, 89306, 53,
	79123, 87491, 55,  79302, 85716, 56,  79438, 83934, 56,  79714, 82138, 57,  79880, 80299, 59,
	80015, 78896, 59,  81251, 78432, 126,  82622, 77118, 128,  84062, 75854, 129,  85577, 74643, 130,
	87247, 73586, 131,  88905, 72617, 132,  90725, 71844, 133,  92563, 71216, 134,  94493, 70872, 134,
	96412, 70763, 135,  98394, 70944, 136,  100385, 71343, 137,  102192, 71971, 138,  104041, 72799, 139,
	105800, 73820, 140,  107429, 74938, 141,  109138, 76235, 143,  110681, 77612, 144,  112175, 79059, 145,
	113650, 80591, 146,  114709, 81741, 147,  114985, 82536, 148,  113848, 83641, 149,  112245, 84959, 149,
	110569, 86212, 150,  108769, 87288, 151,  106901, 88204, 152,  104961, 88936, 153,  102970, 89497, 154,
	100947, 89760, 155,  98896, 89718, 156,  96832, 89552, 158,  94840, 89089, 159,  92877, 88372, 160,
	90987, 87543, 161,  89243, 86435, 162,  87527, 85281, 163,  85911, 83980, 164,  84391, 82585, 164,
	82944, 81168, 165,  82058, 80215, 166,  81467, 79590, 167,  81150, 79122, 168,  82373, 79180, 169,
	83581, 79328, 170,  85616, 79456, 171,  87699, 79630, 173,  89692, 79809, 174,  91773, 80004, 175,
	93363, 79865, 176,  93857, 78131, 177,  94871, 76765, 178,  96313, 75895, 179,  97982, 75623, 179,
	99555, 76088, 180,  100920, 77015, 181,  101883, 78435, 182,  102361, 80074, 183,  102269, 81736, 184,
	101740, 83348, 185,  100696, 84742, 186,  99359, 85657, 188,  97770, 86158, 189,  96090, 85944, 190,
	94605, 85188, 191,  93543, 83952, 192,  92857, 82405, 193,  92788, 80698, 194,  93028, 79260, 194,
	89481, 79542, 195,  85623, 79883, 196,  80868, 80255, 197,  75896, 80623, 198,  70812, 81061, 199,
	65777, 81547, 200,  63052, 81645, 201,
]
