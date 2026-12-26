extends RefCounted
## Run only synchronous, archived mouse captures with their original book.
## Never register aliases. Swap the four changed entries by school ID and
## give this one read private template caches. All scoring and wire sampling
## still go through the same Recognizer the current caster uses.
const FIXTURE := "res://tests/casting/archived_glyphs.json"


static func run(suite: OrdanTest, read_capture: Callable) -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if not suite.check(raw is Dictionary and raw.get("symbols", {}).size() == 4
			and raw.get("schools", []).size() == 4, "missing original glyph data"):
		return
	var fixture: Dictionary = raw
	GlyphBank._load()
	var live_glyphs := GlyphBank._glyphs
	var live_schools := GlyphBank._schools
	var live_index := GlyphBank._school_by_symbol
	var live_q := GlyphBank._q
	var live_built := GlyphBank._built
	var live_rules := GlyphStructure._t
	var live_profiles := GlyphStructure._profiles
	var glyphs := live_glyphs.duplicate()
	var schools := live_schools.duplicate()
	var index := live_index.duplicate()
	for old: Dictionary in fixture.schools:
		var symbol := String(old.symbol)
		var slot := schools.find_custom(func(entry: Dictionary) -> bool: return entry.id == old.id)
		if not suite.check(slot >= 0 and fixture.symbols.has(symbol) and not glyphs.has(symbol),
				"archived entry must replace one current school " + symbol):
			return
		var current := String(schools[slot].symbol)
		glyphs.erase(current)
		index.erase(current)
		glyphs[symbol] = fixture.symbols[symbol]
		index[symbol] = old
		schools[slot] = old
	# No yields or early exits in the swap. Suite assertions accumulate
	# failures and return normally, so restore before inspecting outcomes.
	GlyphBank._glyphs = glyphs
	GlyphBank._schools = schools
	GlyphBank._school_by_symbol = index
	GlyphBank._q = null
	GlyphBank._built = {}
	GlyphStructure._t = {}
	GlyphStructure._profiles = {}
	read_capture.call()
	GlyphBank._glyphs = live_glyphs
	GlyphBank._schools = live_schools
	GlyphBank._school_by_symbol = live_index
	GlyphBank._q = live_q
	GlyphBank._built = live_built
	GlyphStructure._t = live_rules
	GlyphStructure._profiles = live_profiles
	for symbol: String in fixture.symbols:
		suite.check(not GlyphBank.has(symbol) and GlyphBank.school_of(symbol).is_empty()
				and not GlyphBank._built.has(symbol), "no archived template leaked " + symbol)
