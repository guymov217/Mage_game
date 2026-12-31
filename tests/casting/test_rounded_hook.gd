extends OrdanTest
## Fixed wire packets from StrokeSynth, kept independent of later generator
## changes. Rounded turns should not become downward stabs. Short curls at
## the edge of a glyph must still leave a Bolt or Rune free to launch.

const Hand := preload("res://tests/casting/human_hand.gd")


func _expect(q: Array, release: int, symbol: String, form: String) -> void:
	var packet := {"q": q, "rel": release, "w": 16.0 / 9.0, "c": [8.0 / 9.0, 0.5], "b": [8.0 / 9.0, 0.845]}
	for h: float in [720.0, 1440.0]:
		var st := Stroke.from_net(packet, h)
		var result := Recognizer.new().recognize(st)
		eq(result.glyphs.map(func(g): return g.symbol), [symbol], "preserve the whole glyph")
		eq(result.ending, form, "shape after " + symbol)


func test_rounded_outbound_leg() -> void:
	_expect(WAVE_IMBUE, 313, "wave", "imbue")
	_expect(SQUARE_IMBUE, 438, "square", "imbue")


func test_short_exit_on_a_curl() -> void:
	_expect(SPIRAL_BOLT, 663, "spiral", "bolt")
	_expect(SPIRAL_RUNE, 629, "spiral", "rune")


func test_clean_hook_wins_over_a_second_possible_cut() -> void:
	_expect(BARB_IMBUE, 429, "barb", "imbue")


## A hook whose way back is three quarters of the sign, the longest there is: with its rounded tip its box is over the limit, its
## legs are not (Recognizer._long_hook). Before, a third of these fell to a Burst or a Rune of another sign.
func test_a_hook_after_a_second_sign_beside_the_wizard() -> void:
	# The second sign ends level with the wizard and to his right: down the screen is no longer the way to his body.
	var all: Array = GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(all)
	for first: String in ["X", "question", "three_arcs"]:
		for back: float in [0.55, 0.75]:
			var good := 0
			var said := PackedStringArray()
			for sd in range(36, 48):
				var spec := {"symbol": "two_bars", "ending": "imbue", "level": 0.0, "screen": Vector2(1600, 1600), "gain": 1.0, "size": 0.23,
					"poll_hz": 125.0, "blend": false, "end_curl": false, "imbue_out": 0.38, "imbue_back": back}
				var st: Stroke = Hand.new(sd).draw({"symbol": first, "ending": "burst", "level": 0.0, "screen": spec.screen, "gain": 1.0,
					"size": 0.23, "poll_hz": 125.0, "dwell_s": 0.0})
				var tail: Stroke = Hand.new(sd).draw(spec)
				var step := st.points[-1] - tail.points[0]
				var later := st.times[-1] + Tuning.f("casting.comma_pause_s") + 0.12
				for j in range(1, tail.size()):
					st.points.append(tail.points[j] + step)
					st.times.append(later + tail.times[j])
				st.released_at = later + tail.released_at
				var r := rec.recognize(st, {"symbols": all})
				var got: Array = r.glyphs.map(func(g: Variant) -> String: return g.symbol)
				if got == [first, "two_bars"] and r.ending == "imbue":
					good += 1
				else:
					said.append("%d %s %s" % [sd, "+".join(PackedStringArray(got)), r.ending])
			check(good >= 10, "%s and Space, a hook %.2f back: %d of 12, %s" % [first, back, good, "; ".join(said)])


func test_a_full_length_hook_is_still_a_hook() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(book)
	for symbol: String in ["X", "two_bars", "less_than", "claws", "M", "wave"]:
		var good := 0
		for i in 12:
			var read := rec.recognize(Hand.new(500 + i).draw({"symbol": symbol, "ending": "imbue", "level": 0.0, "gain": 1.0, "size": 0.23, "poll_hz": 125.0,
				"blend": false, "end_curl": false, "imbue_out": 0.38, "imbue_back": 0.75, "screen": Vector2(1152, 648)}), {"symbols": book})
			good += int(read.subject() != null and read.subject().symbol == symbol and read.ending == "imbue")
		check(good >= 10, "%s with a full hook: %d of 12" % [symbol, good])


const WAVE_IMBUE := [
	3741, 1821, 0, 3751, 1855, 8, 3727, 1883, 17, 3700, 1905, 25, 3665, 1937, 33,
	3633, 1959, 42, 3599, 1989, 50, 3563, 2010, 58, 3526, 2025, 67, 3484, 2034, 75,
	3442, 2022, 83, 3412, 1999, 92, 3373, 1975, 100, 3341, 1937, 108, 3318, 1906, 117,
	3296, 1862, 125, 3270, 1819, 133, 3243, 1787, 142, 3206, 1749, 150, 3168, 1732, 158,
	3118, 1724, 167, 3077, 1725, 175, 3030, 1737, 183, 2984, 1755, 192, 2944, 1791, 200,
	2905, 1822, 208, 2872, 1864, 217, 2838, 1901, 225, 2814, 1917, 233, 2822, 1837, 242,
	2824, 1747, 250, 2821, 1645, 258, 2900, 1583, 267, 2956, 1678, 275, 2968, 1797, 283,
	2988, 1916, 292, 3002, 2040, 300, 3017, 2140, 308,
]

const SQUARE_IMBUE := [
	3267, 1960, 0, 3228, 1943, 8, 3206, 1908, 17, 3197, 1859, 25, 3205, 1816, 33,
	3212, 1766, 42, 3217, 1715, 50, 3221, 1669, 58, 3229, 1618, 67, 3235, 1574, 75,
	3241, 1527, 83, 3245, 1479, 92, 3253, 1436, 100, 3252, 1389, 108, 3281, 1383, 117,
	3320, 1395, 125, 3369, 1406, 133, 3412, 1417, 142, 3455, 1430, 150, 3502, 1442, 158,
	3552, 1448, 167, 3592, 1452, 175, 3638, 1458, 183, 3688, 1459, 192, 3728, 1476, 200,
	3755, 1499, 208, 3764, 1540, 217, 3766, 1585, 225, 3757, 1630, 233, 3755, 1685, 242,
	3750, 1732, 250, 3743, 1784, 258, 3736, 1836, 267, 3731, 1887, 275, 3720, 1941, 283,
	3684, 1964, 292, 3643, 1960, 300, 3592, 1948, 308, 3539, 1934, 317, 3487, 1918, 325,
	3432, 1913, 333, 3375, 1919, 342, 3322, 1917, 350, 3265, 1916, 358, 3234, 1904, 367,
	3220, 1824, 375, 3200, 1738, 383, 3178, 1629, 392, 3095, 1671, 400, 3113, 1791, 408,
	3122, 1914, 417, 3141, 2031, 425, 3152, 2133, 433,
]

const SPIRAL_BOLT := [
	3477, 1702, 0, 3434, 1704, 8, 3364, 1617, 25, 3319, 1576, 33, 3276, 1541, 42,
	3226, 1509, 50, 3125, 1455, 67, 3068, 1437, 75, 3018, 1425, 83, 2957, 1424, 92,
	2846, 1445, 108, 2801, 1472, 117, 2754, 1507, 125, 2712, 1544, 133, 2642, 1635, 150,
	2625, 1679, 158, 2598, 1734, 167, 2593, 1785, 175, 2589, 1896, 192, 2598, 1944, 200,
	2619, 1991, 208, 2644, 2038, 217, 2716, 2099, 233, 2759, 2117, 242, 2812, 2130, 250,
	2859, 2138, 258, 2953, 2139, 275, 3002, 2128, 283, 3054, 2115, 292, 3099, 2096, 300,
	3181, 2057, 317, 3219, 2024, 325, 3252, 1996, 333, 3273, 1959, 342, 3300, 1871, 358,
	3303, 1837, 367, 3291, 1786, 375, 3270, 1751, 383, 3202, 1689, 400, 3165, 1670, 408,
	3114, 1659, 417, 3075, 1643, 425, 2973, 1642, 442, 2927, 1651, 450, 2883, 1665, 458,
	2845, 1698, 467, 2795, 1784, 483, 2798, 1828, 492, 2814, 1878, 500, 2845, 1916, 508,
	2934, 1961, 525, 2979, 1961, 533, 3038, 1944, 542, 3074, 1906, 550, 3069, 1808, 567,
	3025, 1782, 575, 2966, 1785, 583, 2926, 1822, 592, 2991, 1888, 608, 3078, 1946, 617,
	3184, 2007, 625, 3280, 2075, 633, 3492, 2208, 650, 3555, 2247, 658,
]

const SPIRAL_RUNE := [
	4077, 1891, 0, 4085, 1842, 8, 4082, 1789, 17, 4046, 1688, 33, 4023, 1643, 42,
	3987, 1606, 50, 3942, 1568, 58, 3899, 1539, 67, 3791, 1493, 83, 3737, 1481, 92,
	3688, 1474, 100, 3631, 1472, 108, 3571, 1482, 117, 3519, 1490, 125, 3428, 1543, 142,
	3387, 1580, 150, 3363, 1626, 158, 3336, 1681, 167, 3330, 1727, 175, 3326, 1830, 192,
	3344, 1881, 200, 3366, 1927, 208, 3398, 1965, 217, 3434, 1997, 225, 3521, 2045, 242,
	3568, 2060, 250, 3617, 2062, 258, 3664, 2062, 267, 3711, 2044, 275, 3798, 2014, 292,
	3834, 1989, 300, 3870, 1959, 308, 3894, 1922, 317, 3916, 1883, 325, 3929, 1847, 333,
	3931, 1754, 350, 3921, 1717, 358, 3900, 1679, 367, 3869, 1644, 375, 3834, 1625, 383,
	3754, 1594, 400, 3714, 1592, 408, 3669, 1593, 417, 3626, 1603, 425, 3582, 1619, 433,
	3510, 1678, 450, 3490, 1713, 458, 3472, 1758, 467, 3470, 1806, 475, 3484, 1840, 483,
	3556, 1907, 500, 3599, 1925, 508, 3644, 1926, 517, 3694, 1906, 525, 3735, 1881, 533,
	3763, 1841, 542, 3734, 1748, 558, 3683, 1735, 567, 3642, 1747, 575, 3619, 1760, 583,
	3621, 1879, 592, 3629, 2167, 608, 3637, 2321, 617, 3637, 2407, 625,
]

const BARB_IMBUE := [
	3131, 1372, 0, 3099, 1323, 8, 3057, 1281, 17, 3016, 1239, 25, 2974, 1201, 33,
	2932, 1165, 42, 2881, 1129, 50, 2827, 1098, 58, 2792, 1065, 67, 2760, 1032, 75,
	2817, 1044, 83, 2872, 1053, 92, 2921, 1061, 100, 2979, 1079, 108, 3014, 1106, 117,
	3061, 1134, 125, 3095, 1170, 133, 3135, 1211, 142, 3170, 1243, 150, 3210, 1279, 158,
	3248, 1313, 167, 3284, 1342, 175, 3327, 1369, 183, 3368, 1390, 192, 3414, 1413, 200,
	3455, 1432, 208, 3488, 1469, 217, 3516, 1504, 225, 3533, 1544, 233, 3557, 1589, 242,
	3573, 1631, 250, 3590, 1671, 258, 3611, 1719, 267, 3621, 1764, 275, 3638, 1811, 283,
	3653, 1853, 292, 3668, 1893, 300, 3666, 1829, 308, 3666, 1755, 317, 3663, 1678, 325,
	3666, 1594, 333, 3626, 1512, 342, 3532, 1524, 350, 3520, 1620, 358, 3537, 1725, 367,
	3552, 1830, 375, 3573, 1937, 383, 3595, 2039, 392, 3614, 2152, 400, 3635, 2259, 408,
	3656, 2366, 417, 3665, 2423, 425,
]
