extends OrdanTest
## Unedited wire packet captured from CasterInput.last_stroke after
## the noisy Shadow + Size Nova controller release at 120 Hz.


func test_open_angle_inside_an_independent_ring() -> void:
	var packet := {"q":ANGLE, "w":1.0, "c":[0.5,0.5], "b":[0.430568923950195,0.817686996459961],
		"rel":1575, "hand":1, "dom":1}
	var reader := Recognizer.new()
	for h: float in [720.0, 900.0, 1600.0]:
		_expect(reader, Stroke.from_net(packet, h), ["crescent", "less_than"], "nova")


func test_air_keeps_its_outer_turn_and_can_take_a_separate_ring() -> void:
	var reader := Recognizer.new()
	for symbol: String in ["spiral", "less_than", "C", "omega"]:
		for form: String in ["burst", "nova"]:
			for i in 3:
				var pair := ["crescent", symbol]
				var stroke := StrokeSynth.new(12 + 12 * i).draw({"symbols":pair, "ending":form,
					"size":0.21 + 0.02 * i, "noise":0.16 + 0.12 * i, "speed":1.12 + 0.12 * i,
					"comma_s":0.55, "events":true, "hz":120, "screen":Vector2(1600,1600)})
				_expect(reader, stroke, pair, form)


func test_remote_ring_does_not_enclose_air() -> void:
	var rings := preload("res://tests/casting/test_nova_ring.gd").new()
	var stroke := rings._ringed("spiral", 1.3, 1.0, 370.0, Vector2(3.0, 0.0))
	eq(Recognizer.new().recognize(stroke).ending == "nova", false, "remote loop")


func _expect(reader: Recognizer, stroke: Stroke, pair: Array, form: String) -> void:
	var got := reader.recognize(stroke, {"symbols":GlyphBank.launch_symbols() + GlyphBank.academy_symbols(),
		"forms":Tuning.arr("duel.forms")})
	var label := str(pair) + " " + form
	eq(got.glyphs.map(func(g): return g.symbol), pair, label)
	eq(got.ending, form, label)
	eq(got.quality, RecognitionResult.Quality.CLEAN, label)


const ANGLE := [
	2048, 2048, 0, 1960, 2003, 17, 1865, 1985, 33, 1765, 1992, 50, 1670, 2018, 67,
	1585, 2068, 83, 1513, 2138, 100, 1466, 2223, 117, 1446, 2319, 133, 1447, 2420, 150,
	1471, 2517, 167, 1512, 2608, 183, 1568, 2689, 200, 1640, 2753, 217, 1725, 2795, 233,
	1818, 2811, 242, 1865, 2808, 250, 1957, 2789, 275, 2018, 2761, 283, 1989, 2730, 308,
	1916, 2668, 317, 1849, 2601, 342, 1791, 2527, 350, 1752, 2445, 367, 1743, 2357, 392,
	1769, 2272, 400, 1822, 2198, 425, 1891, 2137, 433, 1967, 2083, 458, 2047, 2038, 467,
	2015, 2038, 1025, 1973, 2056, 1033, 1893, 2098, 1050, 1817, 2149, 1075, 1744, 2205, 1092,
	1669, 2261, 1108, 1590, 2310, 1117, 1504, 2351, 1133, 1450, 2406, 1150, 1523, 2457, 1167,
	1601, 2516, 1192, 1675, 2578, 1208, 1749, 2643, 1225, 1821, 2712, 1242, 1894, 2779, 1250,
	1971, 2838, 1267, 2085, 2823, 1283, 2237, 2706, 1300, 2296, 2628, 1317, 2373, 2430, 1333,
	2365, 2206, 1350, 2239, 2001, 1367, 2032, 1847, 1375, 1769, 1785, 1392, 1506, 1834, 1408,
	1286, 1983, 1425, 1143, 2205, 1450, 1100, 2464, 1467, 1162, 2716, 1483, 1315, 2924, 1492,
	1533, 3057, 1508, 1786, 3095, 1525, 2032, 3033, 1542, 2193, 2927, 1567,
]
