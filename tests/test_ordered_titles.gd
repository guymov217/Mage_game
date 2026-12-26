extends Node
## The grammar's English reference names, translated names and book keys
## stay intact. The local wand alone disambiguates shared order names.
const Readout := preload("res://scripts/ordan/cast_readout.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
var t


func test_784_ordered_bolts_in_each_locale_keep_their_reference_names() -> void:
	var ids := PackedStringArray()
	for glyph: String in GlyphShapes.all_symbols():
		ids.append(GlyphBank.school_of(glyph))
	var cases := []
	var references := {}
	var by_order := {}
	for a: String in ids:
		for b: String in ids:
			var parts := Grammar.name_parts(a, b, "bolt", false)
			var ref := Grammar.name_from_parts(parts)
			references[ref] = int(references.get(ref, 0)) + 1
			by_order[a + "|" + b] = ref
			cases.append({"a":a, "b":b, "parts":parts, "ref":ref})
	t.eq(cases.size(), 784, "all inputs including doubles")
	t.eq(by_order.size(), 784, "each order tested exactly once")
	# Rain Veil split from Floating Water. Bonesetter replaced a generic
	# name without merging with Lifeline. Neither pair needs a suffix.
	t.eq(by_order["water|levitation"], "Rain Veil Lance", "rain screen")
	t.eq(by_order["levitation|water"], "Floating Water Lance", "suspended globe")
	t.eq(by_order["telekinesis|life"], "Bonesetter Lance", "the new name")
	t.eq(by_order["life|telekinesis"], "Lifeline Lance", "the reverse keeps its name")
	t.eq(references.size(), 756, "English reference names")
	for row: Dictionary in cases:
		if int(references[row.ref]) > 1:
			t.eq(references[row.ref], 2, "only two orders may share " + String(row.ref))
			t.eq(by_order[row.b + "|" + row.a], row.ref, "only mirrored orders may share a name")
	var old := Loc.code()
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var selected := {}
		var changed := 0
		var bad := []
		for row: Dictionary in cases:
			var original := SpellNames.render(row.parts, lang[0])
			var shown := Readout.ordered_title(original, row.a, row.b)
			if int(references[row.ref]) > 1:
				var direction := Loc.t(String(row.a).capitalize()) + " › " + Loc.t(String(row.b).capitalize())
				if not shown.begins_with(original) or not shown.ends_with(direction) \
						or Readout.ordered_title(shown, row.a, row.b) != shown:
					bad.append(row.ref)
				changed += 1
			elif shown != original:
				bad.append(row.ref)
			selected[shown] = true
		t.eq(changed, 56, "only 28 mirrored pairs in " + str(lang[0]))
		t.eq(selected.size(), 784, "unique local labels in " + str(lang[0]))
		t.check(bad.is_empty(), "original title retained and order appears once " + str(bad.slice(0, 4)))
	Loc.apply(old)


func test_live_receipt_adapts_to_form_and_language_without_touching_the_book() -> void:
	var old := Loc.code()
	var line := Readout.new()
	add_child(line)
	var ev := CastEvent.new()
	ev.spec = SpellSpec.new()
	ev.spec.subject = "ice"
	ev.spec.payload = "alchemy"
	for code in ["en", "ja", "de", "en"]:
		Loc.apply(code)
		var order := Loc.t("Ice") + " › " + Loc.t("Alchemy")
		for ending in ["bolt", "burst", "beam", "wall", "nova", "raise", "rune", "imbue", "mark", "tether", "orbit"]:
			ev.spec.form = ending
			var parts := Grammar.name_parts("ice", "alchemy", ending, false)
			ev.spec.name = Grammar.name_from_parts(parts)
			ev.name_local = SpellNames.render(parts, code)
			var original := ev.name_local
			line._charged(ev)
			t.eq(line.title, order, "one order while aiming")
			line.released(ev)
			t.check(line.title.begins_with(original) and line.title.ends_with(order), "release carries actual ending " + ending)
			t.check(line._display.contains(Loc.t("Ice")) and line.size.x <= line.get_viewport_rect().size.x * 0.55 + 1.0,
				"resolved within the readout width in " + code)
			t.check(ev.name_local == original and ev.spec.name == Grammar.name_from_parts(parts), "cast remains unchanged")
	var page := {"subject":"ice","payload":"alchemy","form":"bolt","state":"known","alias":"Winter coat"}
	t.eq(Book.caption(page), "Winter coat", "custom discovery name")
	t.eq(Book.key_for("ice","alchemy","bolt"), "ice|alchemy|bolt", "stable spell ID")
	t.eq(Readout.ordered_title("", "ice", "alchemy"), "", "no invented name")
	t.eq(Readout.ordered_title("?", "ice", "alchemy"), "?", "no discovery leak")
	t.eq(Readout.ordered_title("Fire Lance", "fire", ""), "Fire Lance", "single school")
	Loc.apply(old)
	line.queue_free()
