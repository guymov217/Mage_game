extends OrdanTest
## The forms' own directions (docs/tech/glyph_reading.md A6, D2): a crooked diagonal is a Bolt, a clear vertical or a clear
## level line is its own form, the left hand reads as the right one, and a form with no power where the stroke is drawn
## is read only when it is drawn plainly.

var reader := Recognizer.new()


func _read(deg: float, forms: Array = [], symbols: Array = ["eye", "spiral", "wave", "C"]) -> Dictionary:
	var got := {}
	var synth := StrokeSynth.new(12)
	for symbol: String in symbols:
		var st := synth.draw({"symbol": symbol, "ending": "burst", "noise": 0.0, "charge_s": 0.0})
		var box := Rect2(st.points[0], Vector2.ZERO)
		for p in st.points:
			box = box.expand(p)
		var from := st.points[st.size() - 1]
		var t := st.duration()
		var way := Vector2(cos(deg_to_rad(deg)), -sin(deg_to_rad(deg))) * box.size.length() * 0.8
		for k in range(1, 13):
			st.add(from + way * float(k) / 12.0, t + 0.008 * float(k))
		st.released_at = st.times[st.size() - 1]
		var e := reader.recognize(st, {"forms": forms} if not forms.is_empty() else {}).ending
		got[e] = int(got.get(e, 0)) + 1
	return got


func test_a_crooked_diagonal_is_a_bolt() -> void:
	for deg: float in [25.0, 35.0, 45.0, 55.0, 62.0]:
		for turned: float in [deg, 180.0 - deg, -deg]:
			var got := _read(turned, [], ["eye", "spiral", "C"])
			at_least(float(got.get("bolt", 0)), 2.0, "%.0f deg, of 3: %s" % [turned, got])


func test_clear_directions_keep_their_forms() -> void:
	var up := 0
	var down := 0
	for off: float in [-15.0, 0.0, 15.0]:
		up += int(_read(90.0 + off).get("raise", 0))
		down += int(_read(-90.0 + off).get("rune", 0))
	at_least(float(up), 10.0, "Raises within 15 degrees of straight up, of 12")
	at_least(float(down), 8.0, "Runes within 15 degrees of straight down, of 12")


func test_a_form_without_power_is_read_only_from_its_core() -> void:
	var duel := Tuning.arr("duel.forms")
	var lean := _read(72.0, duel, ["eye", "spiral", "C"])
	at_least(float(lean.get("bolt", 0)), 2.0, "a steep flick in a duel is a Bolt, not a refused Raise: %s" % lean)
	eq(int(lean.get("raise", 0)), 0, "never the Raise")
	var plain := _read(90.0, duel, ["eye", "spiral", "C"])
	at_least(float(plain.get("raise", 0)), 2.0, "straight up is still read, and refused by name: %s" % plain)
