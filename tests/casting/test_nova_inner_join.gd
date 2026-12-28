extends OrdanTest
## The actual compressed, imperfect first draw of Telekinesis + Levitation.
## A wide outer Nova ring was swallowing the last turn of the second glyph.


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


## Paid Size + Telekinesis through the controller. The shallow join
## to the outer circle previously read as a single Air spiral and Raise.
func test_a_fast_hollow_arch_keeps_the_ring_separate() -> void:
	var packet := {"q": HOLLOW, "w": 1.0, "c": [0.5, 0.5], "b": [0.430568885803223, 0.817686996459961], "rel": 1517, "hand": 1, "dom": 1}
	var opts := {"symbols":GlyphBank.launch_symbols() + GlyphBank.academy_symbols(), "forms":Tuning.arr("duel.forms")}
	for h: float in [720.0, 900.0, 1600.0]:
		var result := Recognizer.new().recognize(Stroke.from_net(packet, h), opts)
		eq(result.glyphs.map(func(g): return g.symbol), ["less_than", "C"], "an arch inside the ring")
		check(result.glyphs.size() == 2 and result.glyphs[1].confidence >= Tuning.f("quality.clean_min"), "the second sign can be used")
		eq(result.ending, "nova", "the closing circle surrounds the arch")
		eq(result.quality, RecognitionResult.Quality.CLEAN, "an unambiguous cast")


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


const HOLLOW := [
	2048, 2048, 0, 1990, 2080, 17, 1923, 2123, 33, 1857, 2166, 50, 1823, 2187, 58,
	1756, 2227, 75, 1688, 2269, 92, 1622, 2312, 108, 1555, 2356, 117, 1519, 2385, 133,
	1586, 2428, 150, 1620, 2448, 167, 1690, 2488, 183, 1758, 2527, 200, 1824, 2571, 217,
	1889, 2616, 233, 1954, 2659, 242, 1988, 2679, 250, 2053, 2716, 275, 2028, 2685, 825,
	2000, 2659, 833, 1937, 2616, 858, 1866, 2589, 867, 1790, 2582, 883, 1715, 2593, 908,
	1645, 2621, 925, 1613, 2641, 933, 1557, 2692, 942, 1514, 2754, 958, 1488, 2824, 983,
	1481, 2898, 992, 1490, 2972, 1008, 1517, 3041, 1025, 1536, 3073, 1033, 1585, 3131, 1050,
	1645, 3176, 1075, 1714, 3205, 1092, 1788, 3217, 1108, 1864, 3211, 1117, 1935, 3189, 1133,
	1969, 3171, 1142, 2027, 3122, 1158, 2060, 3080, 1175, 2140, 2986, 1200, 2185, 2863, 1217,
	2190, 2724, 1233, 2144, 2580, 1242, 2102, 2515, 1250, 1962, 2429, 1267, 1792, 2392, 1283,
	1609, 2418, 1300, 1443, 2514, 1325, 1323, 2664, 1342, 1287, 2753, 1350, 1269, 2943, 1367,
	1321, 3127, 1375, 1439, 3278, 1392, 1604, 3373, 1408, 1791, 3402, 1425, 1975, 3359, 1450,
	2058, 3313, 1458, 2190, 3179, 1475, 2264, 3006, 1492, 2271, 2823, 1500,
]
