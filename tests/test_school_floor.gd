extends "res://tests/duel_a_kit.gd"
const Takeover := preload("res://tests/lab_pair_kit.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const PairBook := preload("res://tests/pair_duel_kit.gd")
# This independent roster drives the paid pair suites. Do not ask the picker
# or its forms_of() helper which rows or forms the test should expect.
const ORDINARY := ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
const DUEL := ["burst", "bolt", "beam", "wall", "rune", "nova"]
const LAB := ["bolt", "rune", "raise"]
const FULL := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]
const EXTRA := ["burst", "beam", "wall", "nova", "imbue"]
# Keep the original advanced coverage even if a row disappears from both
# the executable registry and the paid suites. Fire first has five forms.
const ORIGINAL := ["nature+fire", "life+telekinesis", "telekinesis+life", "light+ice",
	"ice+light", "metal+fire", "sound+ice", "fire+nature"]


func test_real_gestures_create_an_armed_trap_and_a_live_raise() -> void:
	var lab: Node = Takeover.with(self, t)
	var twice: Dictionary = await lab.owned("double_strike", "rune", func(told: Dictionary) -> bool: return told.has("warning"))
	t.check(not twice.is_empty() and twice.hits >= 1, "the sprung rune strikes who stepped on it")
	var wood: Dictionary = await lab.owned("waking_wood", "raise", func(told: Dictionary) -> bool: return told.has("pressure"), 6.24, Vector3(-1.6, 0.0, -0.8))
	t.check(not wood.is_empty() and wood.hits == 1, "the raised front reaches him once")
	lab.queue_free()


func test_all_ordered_advanced_loadouts_have_a_real_rune_definition() -> void:
	var symbols := GlyphShapes.all_symbols()
	var rune_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/runes.json"))
	var school_rows: Dictionary = rune_data.runes
	var schools := {}
	t.eq(symbols.size(), 28, "every glyph in the design is exercised")
	t.eq(Tuning.arr("duel.forms"), DUEL, "ordinary duel gate and order")
	for symbol: String in symbols:
		var school := GlyphBank.school_of(symbol)
		t.check(not school.is_empty() and not schools.has(school), symbol + " identifies one school")
		schools[school] = true
		t.eq(GlyphBank.school_entry(symbol).get("mvp", false), school in ORDINARY, school + " school tier")
		var row := RuneTrap.row_of(school)
		if not t.check(school_rows.has(school) and not row.is_empty(), school + " has a physical rune"):
			continue
		t.eq(row, school_rows[school], school + " resolves its own rune")
		t.check(row.get("impl", false) and row.get("can_sever", true) == false, school + " is an implemented non-severing trap")
		var knock: Dictionary = row.get("knock", {})
		t.check(rune_data.dirs.has(knock.get("dir", "")) and float(knock.get("k", 0.0)) > 0.0, school + " has a defined impulse")
		for size in 3:
			var radius := RuneTrap.radius_of(school, size)
			t.check(is_finite(radius) and radius > 0.0, "%s trigger radius at size %d" % [school, size])
	t.eq(schools.size(), school_rows.size(), "every rune has a drawable glyph")

	var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/pairs.json"))
	var built := {}
	for recipe: Array in PairBook.BOOK.values():
		if not t.check(recipe.size() == 2, "one ordered glyph pair per paid recipe"):
			continue
		var key := GlyphBank.school_of(recipe[0]) + "+" + GlyphBank.school_of(recipe[1])
		t.check(not built.has(key), key + " occurs once in the paid suites")
		built[key] = true
		var entry: Dictionary = registry.get(key, {})
		t.eq(entry.get("forms", []), FULL, key + " implements the designed forms in order")
	for key: String in registry:
		# The single-symbol nature+ tether has its own lasso gate.
		if key != "_about" and key != "nature+":
			t.check(built.has(key), key + " is exercised by a paid pair suite")
	for key: String in ORIGINAL:
		t.check(built.has(key), key + " original advanced spell is retained")

	var picker := Picker.new()
	var advanced := 0
	var ordinary := 0
	var own := 0
	for a: String in symbols:
		for b: String in symbols:
			var first := GlyphBank.school_of(a)
			var second := GlyphBank.school_of(b)
			var id := first + "+" + second
			var want: Array
			if first in ORDINARY and second in ORDINARY:
				# Every distinct ordered ordinary pair owns all eight forms.
				# Repeated glyphs retain only the six ordinary duel forms.
				want = DUEL if first == second else DUEL + ["raise", "imbue"]
				t.eq(built.has(id), first != second, id + " ordinary ownership")
				if first != second:
					ordinary += 1
			else:
				advanced += 1
				want = LAB
				if built.has(id):
					want = LAB + EXTRA
			if built.has(id):
				own += 1
			picker._choices = [a, b]
			t.eq(picker._forms(), want, "%s: exactly its own forms" % id)
	t.eq(advanced, 735, "all ordered pairs containing an advanced glyph")
	t.eq(ordinary, ORDINARY.size() * (ORDINARY.size() - 1), "every distinct ordinary order")
	t.eq(own, PairBook.BOOK.size(), "every paid pair was checked through the picker")
	picker.free()
