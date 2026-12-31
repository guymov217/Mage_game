extends OrdanTest
## The actual compressed, imperfect first draw of Telekinesis + Levitation.
## A wide outer Nova ring was swallowing the last turn of the second glyph.
const Again := preload("res://tests/casting/drawn_again.gd")


func test_the_inner_turn_survives_the_outer_ring() -> void:
	var packet := {"q": JOIN, "w": 1.0, "c": [0.5, 0.5], "b": [0.430553894, 0.817790833], "rel": 1617, "hand": 1, "dom": 1}
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	for h: float in [720.0, 900.0, 1600.0]:
		var read := Recognizer.new().recognize(Stroke.from_net(packet, h), {"symbols":book})
		eq(read.glyphs.map(func(g): return g.symbol), ["C", "omega"], "the second glyph keeps its feet")
		eq(read.ending, "nova", "enclosing loop is still a Nova")


func test_nearby_curls_and_double_glyphs_stay_distinct() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var reader := Recognizer.new()
	for pair: Array in [["C", "C"], ["C", "omega"], ["spiral", "spiral"]]:
		for i in 3:
			var pen := StrokeSynth.new(12 + 12 * i)
			var st := pen.draw({"symbols":pair, "ending":"nova", "size":0.21 + 0.02 * i,
				"noise":0.16 + 0.12 * i, "speed":1.12 + 0.12 * i, "comma_s":0.55,
				"events":true, "hz":120, "screen":Vector2(1600, 1600)})
			var read := reader.recognize(st, {"symbols":book})
			eq(read.glyphs.map(func(g): return g.symbol), pair, "a second curl has its own turn")
			eq(read.ending, "nova", "the ring surrounds the glyph")


## Size + Telekinesis: the shallow join to the outer circle once read as a single Air spiral and a Raise.
func test_a_fast_hollow_arch_keeps_the_ring_separate() -> void:
	Again.read(self, ["less_than", "C"], "nova", {"symbols": GlyphBank.launch_symbols() + GlyphBank.academy_symbols(),
		"forms": Tuning.arr("duel.forms")}, "an arch inside the ring")


func test_a_real_spiral_keeps_its_own_tail() -> void:
	var opts := {"symbols":GlyphBank.launch_symbols() + GlyphBank.academy_symbols(), "forms":Tuning.arr("duel.forms")}
	var reader := Recognizer.new()
	for form: String in ["raise", "nova"]:
		for i in 3:
			var pen := StrokeSynth.new(12 + 12 * i)
			var st := pen.draw({"symbols":["less_than", "spiral"], "ending":form, "size":0.21 + 0.02 * i,
				"noise":0.16 + 0.12 * i, "speed":1.12 + 0.12 * i, "comma_s":0.55,
				"events":true, "hz":120, "screen":Vector2(1600, 1600)})
			var result := reader.recognize(st, opts)
			eq(result.glyphs.map(func(g): return g.symbol), ["less_than", "spiral"], "a real spiral still winds inside")
			eq(result.ending, form, "keep the intended tail")


const JOIN := [
	2048, 2048, 0, 1985, 1986, 17, 1906, 1947, 33, 1817, 1926, 50, 1724, 1923, 67,
	1633, 1938, 83, 1546, 1970, 100, 1475, 2028, 117, 1421, 2106, 133, 1387, 2193, 150,
	1373, 2288, 167, 1397, 2430, 183, 1449, 2508, 200, 1524, 2571, 217, 1612, 2616, 233,
	1706, 2646, 250, 1801, 2654, 275, 1894, 2635, 283, 1977, 2589, 308, 2047, 2524, 317,
	2088, 2464, 342, 2141, 2465, 892, 2194, 2467, 908, 2249, 2452, 925, 2243, 2373, 933,
	2164, 2322, 950, 2105, 2250, 975, 2065, 2162, 992, 2049, 2068, 1000, 2054, 1972, 1017,
	2081, 1884, 1033, 2129, 1805, 1050, 2198, 1746, 1075, 2328, 1706, 1100, 2419, 1714, 1117,
	2505, 1744, 1125, 2582, 1796, 1142, 2644, 1863, 1158, 2687, 1943, 1175, 2707, 2035, 1200,
	2705, 2129, 1217, 2679, 2219, 1233, 2633, 2301, 1242, 2564, 2365, 1258, 2529, 2432, 1275,
	2553, 2486, 1292, 2654, 2479, 1317, 2641, 2535, 1333, 2483, 2621, 1350, 2290, 2648, 1367,
	2083, 2601, 1375, 1908, 2461, 1392, 1803, 2244, 1408, 1838, 1856, 1442, 2002, 1645, 1458,
	2242, 1527, 1475, 2507, 1527, 1492, 2744, 1643, 1500, 2905, 1848, 1517, 2963, 2101, 1533,
	2905, 2352, 1550, 2748, 2555, 1575, 2523, 2670, 1592, 2386, 2689, 1608,
]

