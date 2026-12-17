extends OrdanTest
## The hand's shake on the line (docs/DESIGN.md "מאנה, ריכוז וסיכון": ריכוז נמוך מוסיף רעידה; "פציעות משנות את ההטלה":
## רעידה קלה / חזקה; "בדיקת חורים": המזהה מסנן חצי מהרעד): HandTremor is seeded and pure, its RMS is the amplitude asked
## for, it sits in the physiological band, and the injury levels are ordered.


func _rms(h: HandTremor, amp: float) -> Vector2:
	var sx := 0.0
	var sy := 0.0
	var n := 2400
	for k in n:
		var o := h.offset(float(k) / 240.0, amp)
		sx += o.x * o.x
		sy += o.y * o.y
	return Vector2(sqrt(sx / n), sqrt(sy / n))


func test_seeded_and_pure() -> void:
	var a := HandTremor.new(42)
	var b := HandTremor.new(42)
	var c := HandTremor.new(43)
	var same := true
	var differs := false
	for k in 200:
		var tt := float(k) * 0.013
		same = same and a.offset(tt, 5.0) == b.offset(tt, 5.0)
		differs = differs or a.offset(tt, 5.0) != c.offset(tt, 5.0)
	check(same, "the same seed shakes the same")
	check(differs, "another seed shakes differently")
	eq(a.offset(0.3, 0.0), Vector2.ZERO, "no amplitude, no shake")
	eq(a.offset(NAN, 4.0), Vector2.ZERO, "a broken time reads as no shake")


func test_rms_is_the_amplitude() -> void:
	for sd in [1, 7, 99]:
		var r := _rms(HandTremor.new(sd), 6.0)
		near(r.x, 6.0, 1.2, "x RMS (seed %d)" % sd)
		near(r.y, 6.0, 1.2, "y RMS (seed %d)" % sd)


func test_in_the_tremor_band() -> void:
	# zero crossings of one axis over 10 s: a 7..11 Hz shake crosses 140..220 times
	var h := HandTremor.new(5)
	var prev := h.offset(0.0, 1.0).x
	var crossings := 0
	for k in range(1, 10000):
		var x := h.offset(float(k) / 1000.0, 1.0).x
		if (x > 0.0) != (prev > 0.0):
			crossings += 1
		prev = x
	var band := Tuning.arr("injury.tremor_hz")
	at_least(float(crossings), float(band[0]) * 2.0 * 10.0 * 0.8, "crossings")
	at_most(float(crossings), float(band[1]) * 2.0 * 10.0 * 1.2, "crossings")


func test_injury_levels_are_ordered() -> void:
	check(Tuning.f("injury.broken_tremor_frac") > Tuning.f("injury.cracked_tremor_frac") and Tuning.f("injury.cracked_tremor_frac") > 0.0, "a broken bone shakes more than a cracked one (רעידה חזקה / קלה)")
	near(Tuning.f("injury.tremor_filter"), 0.5, 1e-9, "the recognizer filters half the tremor (doc)")
	near(Tuning.f("injury.head_hit_s"), 15.0, 1e-9, "a head blow lasts 15 s (doc)")
