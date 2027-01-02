extends OrdanTest
## Every line a player can read is in every language (CLAUDE.md, Wrecksmith's i18n workflow): i18n/catalog.json lists
## the English lines (with where they are used), i18n/<code>.json holds each language's; a gap anywhere fails. The game
## holds no Hebrew. The academy's scripts: every player-facing literal is a catalog line.

## Where the academy's player-facing lines are written.
const HUB_SOURCES := ["res://scripts/ordan/hub", "res://scripts/ordan/maps/academy_hub.gd", "res://scripts/ordan/title",
	"res://scripts/ordan/look"]
## Literals in those scripts that are not lines a player reads: node names, key caps, ids.
const NOT_LINES := ["A", "B", "M", "E", "F", "Esc", "Moon", "Bedrock", "Lectern", "HallPortal", "ArrivalArch", "WardPlane",
	"AcademyHub", "AcademySession", "AcademyWard", "PracticeBolt", "HubRepair", "BookCam", "MagisterUI", "Wizard",
	"TitleScreen", "TitleCam", "TitleLogo", "Theme", "LookMaker", "MakerCam", "Column", "NameEdit", "RobingDais",
	"RobingProbe", "Aldric", "Venn", "Aldric Venn", "Net", "MenuShade", "PauseHints", "CurrentLanguage",
	# node names, and the keys and pad buttons shown before a line
	"InkHint", "Glyphs", "DoorScript", "TowerReaders", "B  ›  ", "A   ", "B   ", "X   ", "Y   ", "T   ", "F2   ", "Esc   ",
	"Enter   ", "Solid", "F5", "RB   ", "R   "]
## Scripts that hold no player lines (font family names).
const NOT_LINE_FILES := ["hub_fonts.gd"]
## Steam's 16 most played languages (scripts/autoload/loc.gd LANGS), English first.
const CODES := ["en", "zh_CN", "ru", "es", "es_419", "pt_BR", "de", "ja", "fr", "pl", "ko", "zh_TW", "tr", "it", "uk", "th"]


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _codes() -> Array[String]:
	var out: Array[String] = []
	for c: String in CODES:
		if c != "en":
			out.append(c)
	return out


func test_sixteen_languages_as_the_game_has_them() -> void:
	# (Loc itself needs the Save autoload, absent here: its LANGS are read from its source.)
	var f := FileAccess.open("res://scripts/autoload/loc.gd", FileAccess.READ)
	check(f != null, "loc.gd")
	if f == null:
		return
	var text := f.get_as_text()
	for c: String in CODES:
		check(text.contains("[\"%s\"," % c), "%s is one of Loc.LANGS" % c)
	eq(CODES.size(), 16, "16 languages")


func test_every_line_in_every_language() -> void:
	var cat = _json("res://i18n/catalog.json")
	check(cat is Dictionary and (cat as Dictionary).size() > 0, "i18n/catalog.json parses")
	if not (cat is Dictionary):
		return
	for c in _codes():
		var tr_ = _json("res://i18n/%s.json" % c)
		check(tr_ is Dictionary, "i18n/%s.json parses" % c)
		if not (tr_ is Dictionary):
			continue
		var missing: Array[String] = []
		for en: String in cat:
			if en.begins_with("_"):
				continue
			var v = (tr_ as Dictionary).get(en, "")
			if not (v is String) or String(v).strip_edges() == "":
				missing.append(en)
		check(missing.is_empty(), "%s lacks %d lines: %s" % [c, missing.size(), missing.slice(0, 5)])
		# Format slots survive translation (a "%d" line keeps its "%d").
		for en: String in cat:
			var v2 = (tr_ as Dictionary).get(en, "")
			if v2 is String and en.count("%") != String(v2).count("%"):
				check(false, "%s: the slots of '%s' differ" % [c, en])


func test_no_hebrew_in_the_game() -> void:
	var files: Array[String] = ["res://i18n/catalog.json"]
	for c in _codes():
		files.append("res://i18n/%s.json" % c)
	files.append_array(_hub_files())
	for p in files:
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var text := f.get_as_text()
		if p.ends_with(".gd"):
			text = _strip_comments(text)
		var heb := 0
		for i in text.length():
			var u := text.unicode_at(i)
			if u >= 0x0590 and u <= 0x05FF:
				heb += 1
		check(heb == 0, "%s holds %d Hebrew letters" % [p, heb])


func test_the_academy_lines_are_all_in_the_catalog() -> void:
	var cat = _json("res://i18n/catalog.json")
	if not (cat is Dictionary):
		check(false, "no catalog")
		return
	var re := RegEx.create_from_string("\"([A-Z][^\"%_/:\\\\]*)\"")
	var lines := 0
	var missing: Array[String] = []
	for p in _hub_files():
		if NOT_LINE_FILES.has(p.get_file()):
			continue
		var f := FileAccess.open(p, FileAccess.READ)
		var n := 0
		for raw in f.get_as_text().split("\n"):
			n += 1
			var line := raw.strip_edges()
			if line.begins_with("#") or line.begins_with("##") or "Fx.current.burst" in line or "Sfx." in line:
				continue
			for m in re.search_all(line):
				var s := m.get_string(1)
				if NOT_LINES.has(s) or s.begins_with("Dais") or s.begins_with("Spot") or s.begins_with("Slot"):
					continue
				lines += 1
				if not (cat as Dictionary).has(s):
					missing.append("%s:%d '%s'" % [p.get_file(), n, s])
	at_least(lines, 30, "player-facing literals found in the academy's scripts")
	check(missing.is_empty(), "lines not in i18n/catalog.json: %s" % [missing])
	report("academy lines checked: %d" % lines)


## The code without its comments (the doc's section names in comments are Hebrew; the game's strings never are).
func _strip_comments(text: String) -> String:
	var out := PackedStringArray()
	for line in text.split("\n"):
		var in_str := false
		var cut := line.length()
		for i in line.length():
			var ch := line[i]
			if ch == "\"":
				in_str = not in_str
			elif ch == "#" and not in_str:
				cut = i
				break
		out.append(line.left(cut))
	return "\n".join(out)


func _hub_files() -> Array[String]:
	var out: Array[String] = []
	for p: String in HUB_SOURCES:
		if p.ends_with(".gd"):
			out.append(p)
			continue
		var d := DirAccess.open(p)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".gd"):
				out.append(p + "/" + f)
	return out
