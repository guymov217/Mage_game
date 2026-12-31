extends OrdanTest
const Hand := preload("res://tests/casting/human_hand.gd")
## Four deliberately imperfect mouse strokes passed through the same cast
## input as play. A short and a held release share each captured wire path.
## Preserve the awarded school AND quality: a weak M used to deliver
## Fire+Space even when Fire had been the recognizer's first choice.
func test_fire_keeps_its_school_and_flick() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var reader := Recognizer.new(book)
	for row: Array in [SHALLOW, EARLY_TURN, NARROW_DEEP, TILT_SLOW]:
		for form: String in ["bolt", "beam"]:
			var packet := {"q": row[3], "w": 1.0, "hand": 1, "dom": 1, "c": [0.5, 0.5],
				"b": [0.429642028808594, 0.830620193481445], "rel": row[1] if form == "bolt" else row[2]}
			var read := reader.recognize(Stroke.from_net(packet), {"symbols": book})
			var label := "%s %s" % [row[0], form]
			eq(read.glyphs.map(func(g): return g.symbol), ["M"], label + " school")
			eq(read.ending, form, label + " ending")
			eq(read.quality, RecognitionResult.Quality.CLEAN, label + " quality")


## The stairs as a typical hand draws them. A reader that may not answer Space must not.
func test_space_keeps_the_cast_and_the_exit() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var reader := Recognizer.new(book)
	var restricted := book.duplicate()
	restricted.erase("two_bars")
	for form: String in ["bolt", "beam"]:
		var good := 0
		for i in 20:
			var st: Stroke = Hand.new(500 + i).draw({"symbol": "two_bars", "ending": form, "level": 0.5, "beam_cue": true})
			var read := reader.recognize(st, {"symbols": book})
			good += int(read.glyphs.map(func(g): return g.symbol) == ["two_bars"] and read.ending == form and read.quality == RecognitionResult.Quality.CLEAN)
			var limited := reader.recognize(st, {"symbols": restricted})
			eq(limited.glyphs.any(func(g): return g.symbol == "two_bars"), false, form + " obey allowed schools")
		check(good >= 18, "%s: Space, clean, with its exit %d of 20" % [form, good])


func test_other_signs_keep_their_school() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var reader := Recognizer.new(book)
	for symbol: String in ["two_bars", "X", "claws", "horseshoe", "omega", "three_loops", "eye"]:
		for form: String in ["bolt", "beam"]:
			var pen := StrokeSynth.new(20261228)
			var st := pen.draw({"symbols": [symbol], "ending": form, "size": 0.23, "noise": 0.0,
				"speed": 1.2, "events": true, "hz": 120, "screen": Vector2(1600, 900)})
			var read := reader.recognize(st, {"symbols": book})
			var label := "%s %s" % [symbol, form]
			eq(read.glyphs.map(func(g): return g.symbol), [symbol], label + " school")
			eq(read.ending, form, label + " ending")
			eq(read.quality, RecognitionResult.Quality.CLEAN, label + " quality")


const SHALLOW := ["shallow", 903, 1454, [
	2048, 2048, 0, 2053, 2015, 108, 2058, 1992, 116, 2063, 1956, 128, 2068, 1920, 140, 2074, 1894, 148,
	2079, 1859, 160, 2084, 1823, 172, 2089, 1784, 184, 2094, 1761, 192, 2099, 1725, 204, 2107, 1687, 216,
	2109, 1664, 224, 2115, 1628, 236, 2122, 1590, 248, 2125, 1567, 256, 2130, 1531, 268, 2138, 1492, 280,
	2143, 1459, 292, 2145, 1446, 300, 2153, 1449, 312, 2179, 1475, 324, 2196, 1492, 332, 2222, 1518, 344,
	2250, 1544, 356, 2266, 1562, 364, 2294, 1587, 376, 2319, 1613, 388, 2342, 1636, 400, 2353, 1646, 408,
	2373, 1626, 420, 2401, 1597, 432, 2417, 1582, 440, 2445, 1554, 452, 2470, 1528, 464, 2488, 1510, 472,
	2514, 1485, 484, 2540, 1459, 496, 2555, 1444, 508, 2560, 1446, 516, 2565, 1477, 528, 2570, 1516, 540,
	2575, 1539, 548, 2580, 1574, 560, 2586, 1613, 572, 2591, 1636, 580, 2596, 1672, 592, 2601, 1710, 604,
	2609, 1746, 616, 2611, 1769, 624, 2616, 1807, 636, 2624, 1843, 648, 2627, 1866, 656, 2634, 1905, 668,
	2639, 1940, 680, 2642, 1964, 688, 2650, 2002, 700, 2655, 2038, 712, 2670, 2035, 728, 2711, 1994, 736,
	2811, 1892, 748, 2921, 1782, 760, 2972, 1733, 768, 2998, 1708, 780]]


const EARLY_TURN := ["early_turn", 900, 1728, [
	2048, 2048, 0, 2058, 2017, 52, 2071, 1979, 64, 2086, 1943, 76, 2099, 1905, 88, 2109, 1879, 96,
	2122, 1841, 108, 2135, 1802, 120, 2143, 1779, 132, 2153, 1789, 144, 2171, 1828, 156, 2189, 1864, 168,
	2207, 1900, 180, 2225, 1935, 192, 2235, 1961, 200, 2253, 1997, 212, 2271, 2033, 224, 2289, 2068, 236,
	2307, 2107, 248, 2324, 2143, 260, 2342, 2179, 272, 2350, 2199, 284, 2363, 2176, 296, 2376, 2153, 304,
	2394, 2117, 316, 2412, 2079, 328, 2427, 2043, 340, 2445, 2007, 352, 2463, 1971, 364, 2481, 1935, 376,
	2499, 1897, 388, 2516, 1861, 400, 2529, 1838, 408, 2547, 1800, 420, 2557, 1779, 432, 2560, 1789, 444,
	2568, 1828, 456, 2573, 1869, 468, 2580, 1910, 480, 2586, 1948, 492, 2593, 1989, 504, 2598, 2015, 512,
	2604, 2056, 524, 2611, 2094, 536, 2616, 2135, 548, 2624, 2176, 560, 2629, 2214, 572, 2637, 2255, 584,
	2642, 2296, 596, 2650, 2335, 608, 2652, 2363, 616, 2657, 2381, 632, 2668, 2371, 644, 2693, 2345, 656,
	2737, 2301, 668, 2796, 2243, 680, 2867, 2171, 692, 2944, 2094, 704, 3018, 2020, 716, 3064, 1974, 724,
	3123, 1917, 736, 3164, 1874, 748, 3187, 1851, 760, 3197, 1843, 776]]


const NARROW_DEEP := ["narrow_deep", 770, 1373, [
	2048, 2048, 0, 2051, 2015, 88, 2058, 1961, 96, 2066, 1879, 108, 2071, 1825, 116, 2076, 1772, 124,
	2081, 1718, 132, 2089, 1638, 144, 2097, 1585, 152, 2102, 1531, 160, 2107, 1477, 168, 2112, 1423, 176,
	2120, 1347, 188, 2122, 1324, 196, 2132, 1364, 204, 2145, 1418, 212, 2163, 1498, 224, 2173, 1549, 232,
	2186, 1603, 240, 2199, 1654, 248, 2212, 1708, 256, 2230, 1787, 268, 2243, 1838, 276, 2253, 1892, 284,
	2266, 1943, 292, 2278, 2002, 304, 2286, 1974, 312, 2299, 1923, 320, 2312, 1869, 328, 2324, 1815, 336,
	2342, 1738, 348, 2353, 1684, 356, 2365, 1633, 364, 2378, 1580, 372, 2396, 1500, 384, 2409, 1449, 392,
	2422, 1395, 400, 2432, 1347, 408, 2437, 1324, 416, 2445, 1393, 428, 2450, 1446, 436, 2455, 1500, 444,
	2460, 1554, 452, 2470, 1633, 464, 2476, 1687, 472, 2481, 1741, 480, 2486, 1795, 488, 2491, 1848, 496,
	2499, 1930, 508, 2506, 1984, 516, 2511, 2038, 524, 2514, 2045, 536, 2527, 2033, 548, 2547, 2012, 556,
	2573, 1987, 564, 2609, 1951, 572, 2650, 1910, 580, 2714, 1846, 592, 2757, 1802, 600, 2796, 1766, 608,
	2826, 1733, 616, 2857, 1702, 628, 2870, 1692, 636, 2872, 1687, 644]]


const TILT_SLOW := ["tilt_slow", 1464, 2301, [
	2048, 2048, 0, 2048, 2045, 162, 2048, 2033, 168, 2043, 1984, 189, 2040, 1946, 205, 2035, 1897, 227,
	2033, 1859, 243, 2028, 1810, 265, 2025, 1772, 281, 2020, 1723, 303, 2017, 1687, 319, 2012, 1636, 341,
	2010, 1600, 357, 2004, 1549, 378, 2002, 1513, 395, 1997, 1462, 416, 1997, 1441, 432, 2012, 1454, 454,
	2035, 1482, 470, 2066, 1521, 492, 2092, 1549, 508, 2122, 1587, 530, 2148, 1615, 546, 2179, 1654, 568,
	2212, 1692, 589, 2235, 1720, 605, 2268, 1759, 627, 2289, 1784, 643, 2301, 1789, 665, 2307, 1756, 681,
	2317, 1708, 703, 2324, 1669, 719, 2337, 1620, 741, 2345, 1585, 757, 2355, 1536, 778, 2363, 1500, 795,
	2373, 1452, 816, 2381, 1413, 832, 2391, 1364, 854, 2396, 1341, 870, 2404, 1354, 892, 2419, 1388, 908,
	2440, 1434, 930, 2458, 1480, 951, 2473, 1513, 968, 2493, 1559, 989, 2506, 1595, 1005, 2527, 1641, 1027,
	2542, 1674, 1043, 2563, 1720, 1065, 2575, 1756, 1081, 2596, 1800, 1103, 2611, 1836, 1119, 2629, 1882, 1141,
	2639, 1900, 1157, 2662, 1876, 1184, 2706, 1833, 1200, 2803, 1736, 1222, 2895, 1644, 1238, 3028, 1510, 1259,
	3121, 1418, 1276, 3218, 1321, 1297, 3264, 1275, 1314, 3287, 1252, 1335]]
