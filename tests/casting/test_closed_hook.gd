extends OrdanTest
## Recorded moving samples of the final part of two paid drawings. One has
## a short exit before the turn, one goes straight down from the tip. The
## first and second legs share the caster direction in both recordings.
const RETURN := [
		Vector2(449.12,448.24), Vector2(449.12,448.24), Vector2(448.73,449.34), Vector2(444.31,460.22), Vector2(437.85,470.69),
		Vector2(430.64,481.28), Vector2(417.82,498), Vector2(409.13,510.64), Vector2(405.62,518.12), Vector2(402.1,525.59),
		Vector2(398.69,535.5), Vector2(397.71,554.42), Vector2(400.34,568.21), Vector2(406.68,577.91), Vector2(413.99,586.83),
		Vector2(424.1,592.73), Vector2(434.7,597.38), Vector2(446.26,599.41), Vector2(451.82,599.03), Vector2(458.93,597.27),
		Vector2(469.64,592.33), Vector2(478.32,585.72), Vector2(484.5,576.23), Vector2(489.6,566.11), Vector2(491.31,551.43),
		Vector2(490.35,533.44), Vector2(487.15,522.38), Vector2(483.4,511.52), Vector2(477.54,500.72), Vector2(471.34,490.64),
		Vector2(466.56,483.14), Vector2(463.2,478.23), Vector2(457.91,468.35), Vector2(452.71,457.4), Vector2(451.98,447.13),
		Vector2(456.37,436.83), Vector2(464.18,422.46), Vector2(486.47,386.72), Vector2(502.8,399.08), Vector2(502.02,425.7),
		Vector2(501.22,453.16), Vector2(500.61,480.55), Vector2(500.1,507.57), Vector2(499.97,515.71), Vector2(499.88,521.41)]
const STAB := [
		Vector2(448.9,448.02), Vector2(448.9,448.02), Vector2(448.9,448.02), Vector2(447.45,452.09), Vector2(445.39,457.91),
		Vector2(439.31,468.77), Vector2(432.59,479.62), Vector2(424.35,490.47), Vector2(416.75,500.9), Vector2(411.06,508.58),
		Vector2(405.79,515.61), Vector2(400.12,524.03), Vector2(393.53,535.71), Vector2(388.84,547.53), Vector2(384.96,559.42),
		Vector2(384.31,571.7), Vector2(387.19,593.91), Vector2(392.4,605.58), Vector2(399.85,615.14), Vector2(408.25,623.8),
		Vector2(418.98,629.49), Vector2(430.2,634.38), Vector2(440.33,635.84), Vector2(448.24,635.76), Vector2(456.15,635.67),
		Vector2(466.88,631.79), Vector2(477.15,626.65), Vector2(486.35,618.54), Vector2(493.38,609.62), Vector2(501.42,589.75),
		Vector2(502.06,578.24), Vector2(502.06,566.52), Vector2(500.55,554.3), Vector2(497.47,542.94), Vector2(493.73,531.96),
		Vector2(491.53,526.66), Vector2(488.14,519.74), Vector2(481.96,509.02), Vector2(475.58,498.84), Vector2(469.12,488.89),
		Vector2(463.04,478.94), Vector2(453.75,459.97), Vector2(450.87,449.26), Vector2(451.81,457.35), Vector2(454.39,473.51),
		Vector2(457.88,493.67), Vector2(461.65,514.79), Vector2(464.99,533.94), Vector2(467.27,548.88), Vector2(469.56,563.82),
		Vector2(471.75,577.52), Vector2(473.29,587.11)]


class WithoutNeighbor extends Recognizer:
	func _closed_hook(_hyps: Array, _pts: PackedVector2Array, _back: int, _caster: Vector2, _syms: Array, _opts: Dictionary, _strict: float) -> void:
		pass


func _trace(points: Array) -> Stroke:
	var s := Stroke.new()
	s.screen_size = Vector2(775, 900)
	s.crosshair = s.screen_size * 0.5
	s.caster_screen = Vector2(387.5, 736.0)
	for i in points.size():
		s.add(points[i], i / StrokeFeatures.HZ)
	s.released_at = s.times[-1]
	return s


func test_one_sample_later_the_full_exit_and_return_fit_the_closed_glyph() -> void:
	var reader := Recognizer.new(["heart", "drop"])
	var st := _trace(RETURN)
	var f := StrokeFeatures.new(st)
	var path := f.path(f.first_k, f.last_k)
	var k := reader._return_to_start(path.pts, path.cum, path.len)
	if not check(k > 0, "the drawn outline closed"):
		return
	var glyph: PackedVector2Array = path.pts.slice(0, k + 1)
	var first := reader._classify_tail(path.pts.slice(k), glyph, Recognizer._bbox(glyph), st.caster_screen, {"stop": false})
	check(first.get("ending", "") != "imbue", "the original split is not a valid hook")
	var r := reader.recognize(st, {"full_resolution": true})
	eq(r.subject().symbol, "drop", "the whole outline stays a drop")
	eq(r.ending, "imbue", "the neighboring cut completes the return")
	eq(reader.last_parts.tail[0], path.pts[k + 1], "the hook starts at a real sample, not a fabricated point")


func test_the_same_outline_with_a_stab_stays_a_rune_and_aim_still_matters() -> void:
	var reader := Recognizer.new(["heart", "drop"])
	var straight := _trace(STAB)
	var r := reader.recognize(straight, {"full_resolution": true})
	eq(r.subject().symbol, "drop")
	eq(r.ending, "rune", "the rising side of the drop is not a separate outward leg")
	var s := _trace(RETURN)
	s.caster_screen = Vector2(165, 285)
	check(reader.recognize(s, {"full_resolution": true}).ending != "imbue", "a return missing the caster cannot bind")
	s = _trace(RETURN)
	check(reader.recognize(s, {"forms": ["bolt", "rune"], "full_resolution": true}).ending != "imbue", "the recovery is disabled when Imbue has no power")


func test_real_runes_keep_their_previous_scores_and_wire_reading() -> void:
	var syms := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var reader := Recognizer.new(syms)
	var server := Recognizer.new(syms)
	var prior := WithoutNeighbor.new(syms)
	var hand := StrokeSynth.new(945)
	for sym: String in ["drop", "square", "heart", "triangle", "hourglass", "M", "wave", "eye", "spiral"]:
		for noise: float in [0.0, 0.22, 0.40, 0.60]:
			var s := hand.draw({"symbol": sym, "ending": "rune", "events": true, "hz": 120, "size": 0.22, "noise": noise})
			var r := reader.recognize(s)
			eq(r.to_dict(), prior.recognize(s).to_dict(), "no new hook on a %s stab at %.2f" % [sym, noise])
			var wire := server.recognize(Stroke.from_net(s.to_net(), Recognizer.READ_H))
			eq(r.to_dict(), wire.to_dict(), "the wire repeats the reading")
