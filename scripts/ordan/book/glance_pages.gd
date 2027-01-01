extends RefCounted
## Which pages the book in the empty hand holds: the one place that chooses them. Read when the book is got ready, never per frame.
##   1. The spells that have a ribbon in the academy's book (Grimoire.ribbons), in the ribbons' order.
##   2. Pages left over: spells he has really cast, those he gave a name of his own first, then the latest.
##   3. Still left over: the symbols he has been taught, each as a plain Bolt, the last taught first.
##   4. A book with nothing in it at all: the four symbols of the first lessons.
## Otherwise never a symbol he was not taught, and never one this room has banned or this caster cannot read.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Taught := preload("res://scripts/ordan/hub/story_glyphs.gd")
const Guide := preload("res://scripts/creatures/trial_guide.gd")
const LIMIT := 4
static var _titles := {}


static func pages(caster: Caster) -> Array:
	if not is_instance_valid(caster):
		return []
	var page_of := func(row: Dictionary) -> Dictionary:
		return _card(caster, String(row.subject), String(row.payload), String(row.form), _title(row), row.inverse)
	var out := []
	var tied := Book.ribboned()
	for row: Dictionary in tied:
		var card: Dictionary = page_of.call(row)
		if not card.is_empty():          # (this room has banned it, or this caster cannot read it: the next one moves up)
			out.append(card)
	var keys := tied.map(func(row: Dictionary) -> String: return row.key)
	out.append_array(Book.handy(func(row: Dictionary) -> Dictionary: return {} if row.key in keys else page_of.call(row), LIMIT - out.size()))
	if out.size() == LIMIT:
		return out
	var known := _shown(Taught.known())
	var order := []
	for chapter: Array in Taught.CHAPTERS:
		order.append_array(chapter)
	order.reverse()
	_single(caster, order.filter(func(s: String) -> bool: return known.has(s)), out)
	# Nothing cast and nothing taught yet: the first lessons' own symbols, which are the first he will be taught.
	for chapter: Array in Taught.CHAPTERS:
		if not out.is_empty():
			break
		_single(caster, chapter, out)
	return out


## A name is composed once (it walks the whole table of pairs): opening the book must not cost a frame.
static func _title(row: Dictionary) -> String:
	if row.alias != "":
		return row.alias
	var key := "%s %s %s" % [row.key, row.inverse, Loc.code()]
	if not _titles.has(key):
		_titles[key] = Book.title(row)
	return _titles[key]


static func _single(caster: Caster, schools: Array, out: Array) -> void:
	for school: String in schools:
		if out.size() == LIMIT:
			return
		if out.any(func(c: Dictionary) -> bool: return c.school_a == school and c.school_b == "" and c.form == "bolt"):
			continue
		var card := _card(caster, school, "", "bolt", SpellNames.render(Grammar.name_parts(school, "", "bolt", false)))
		if not card.is_empty():
			out.append(card)


## The first chapter explains a symbol beside the creature that needs it before he has ever cast it (TrialGuide): that is
## teaching too, and the one he is most likely to look up.
static func _shown(known: Dictionary) -> Dictionary:
	var read: Variant = Save.get_value(Guide.READ, {})
	if read is Dictionary:
		for key: Variant in read:
			if key is String and key.begins_with("read ") and key.contains(">"):
				var pair: PackedStringArray = key.trim_prefix("read ").get_slice("/", 0).split(">", false)
				for school in pair:
					if Taught.LINES.has(school):
						known[school] = true
	return known


## One page, or nothing when this caster could not cast it here.
static func _card(caster: Caster, one: String, two: String, form: String, title: String, inverse := false) -> Dictionary:
	if not caster.form_allowed(form) or one in caster.schools_banned or (two != "" and two in caster.schools_banned):
		return {}
	var symbols := caster.symbols if not caster.symbols.is_empty() else GlyphBank.launch_symbols()
	var a := String(Grammar.school(one).get("symbol", ""))
	var b := String(Grammar.school(two).get("symbol", "")) if two != "" else ""
	if a not in symbols or (two != "" and b not in symbols):
		return {}
	if GlyphBank.canonical_path(a).is_empty() or (two != "" and GlyphBank.canonical_path(b).is_empty()):
		return {}
	return {"name": title, "form": form, "a": a, "b": b, "school_a": one, "school_b": two, "inverse": inverse}
