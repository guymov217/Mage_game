extends OrdanTest
## Spell names in the 16 languages (docs/DESIGN.md "שפות ותרגום": "שמות קסמים מתורגמים מהחלקים"; CLAUDE.md: every line a
## player reads comes with its translation in ALL languages, built from translated parts, never whole; glyphs never). The
## Ordan equivalent of Wrecksmith's test_loc for the spell-name parts: it FAILS on any gap: a part the data can produce
## missing from the catalog or from any language, a form a language's rule needs (gender, combining form, Turkish compound
## form) missing, a name that renders with a hole or with English left in it, a letter of Hebrew, a glyph the name's face
## cannot draw.

const LANGS := ["en", "zh_CN", "ru", "es", "es_419", "pt_BR", "de", "ja", "fr", "pl", "ko", "zh_TW", "tr", "it", "uk", "th"]
## Scripts with no Latin letters in a spell name.
const NON_LATIN := ["zh_CN", "zh_TW", "ja", "ko", "th", "ru", "uk"]
## Words that are the same in English and in the language (cognates), allowed in a name there.
const COGNATES := {"fr": ["lance", "nova", "magma", "blizzard"], "it": ["nova", "magma"], "es": ["nova", "magma"],
	"es_419": ["nova", "magma"], "pt_BR": ["nova", "magma"], "de": ["nova", "magma", "chaos", "phantom", "portal", "frost", "wind"],
	"pl": [], "tr": ["nova", "magma"]}
## The matrix's reaction names that are the same word in the language (DESIGN "מטריצת השילובים").
const REACTION_COGNATES := {"de": ["meteor"], "es": ["eclipse"], "es_419": ["eclipse"], "pt_BR": ["bronze", "eclipse"],
	"fr": ["boomerang", "bronze", "cascade", "conduction", "cyclone", "glacier", "lotus", "mirage", "torrent", "transfusion"],
	"tr": ["gong"]}
const S := RecognitionResult.Size

## The names every language must show without a gap (the task's sample and the MVP combos).
## [subject, payload, form, reversed, third, size, the English canonical name]
const SAMPLES := [
	["fire", "", "bolt", false, "", S.MEDIUM, "Fire Lance"],
	["fire", "", "bolt", false, "", S.LARGE, "Great Fire Lance"],
	["earth", "", "raise", true, "", S.LARGE, "Great Stone Pit"],
	["fire", "", "bolt", true, "", S.MEDIUM, "Inverse Fire Lance"],
	["air", "fire", "burst", false, "", S.MEDIUM, "Firestorm Burst"],
	["fire", "air", "burst", false, "", S.MEDIUM, "Blastfire Burst"],
	["fire", "water", "bolt", false, "", S.MEDIUM, "Steam Lance"],
	["water", "ice", "wall", false, "", S.LARGE, "Great Freezing Wall"],
	["water", "earth", "rune", false, "", S.SMALL, "Mud Snare"],
	["earth", "telekinesis", "beam", false, "", S.MEDIUM, "Hurled Stone Ray"],
	["blades", "water", "bolt", false, "", S.MEDIUM, "Razor-Water Lance"],
	["water", "levitation", "bolt", false, "", S.MEDIUM, "Rain Veil Lance"],
	["levitation", "water", "bolt", false, "", S.MEDIUM, "Floating Water Lance"],
	["water", "", "wall", false, "", S.MEDIUM, "Water Wall"],
	["ice", "", "rune", false, "", S.SMALL, "Frost Snare"],
	["air", "", "beam", false, "", S.MEDIUM, "Wind Ray"],
	["telekinesis", "", "burst", false, "", S.LARGE, "Great Mind-Hand Burst"],
	["fire", "water", "bolt", true, "ice", S.LARGE, "Great Inverse Steam Frost Lance"],
	# the blades (DESIGN "אסכולת הלהבים"): the adjective, its two named pairs and an unnamed reverse order
	["blades", "", "bolt", false, "", S.MEDIUM, "Razor Lance"],
	["blades", "", "bolt", true, "", S.MEDIUM, "Inverse Razor Lance"],
	["blades", "fire", "bolt", false, "", S.MEDIUM, "Searing Lance"],
	["blades", "ice", "wall", false, "", S.LARGE, "Great Frostbite Wall"],
	["ice", "blades", "burst", false, "", S.MEDIUM, "Frost-Razor Burst"],
]


func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	return d if d is Dictionary else {}


## Every English part the data can put in a name: {english: kind}.
func _parts_from_data() -> Dictionary:
	var out := {}
	for e: Dictionary in _json("res://data/endings.json")["endings"]:
		out[String(e["noun"])] = "noun"
		if e.has("noun_reversed"):
			out[String(e["noun_reversed"])] = "noun"
	var inter := _json("res://data/interactions.json")
	for k: String in inter["subject_adjectives"]:
		out[String(inter["subject_adjectives"][k])] = "modifier"
	for p: Dictionary in inter["pairs"]:
		out[String(p["name"])] = "modifier"
	for r: Dictionary in inter["order_rules"]:
		out[String(r["name"])] = "modifier"
	for m: Dictionary in inter["matrix"]:
		if m.has("name"):
			out[String(m["name"])] = "modifier"
	for k: String in inter["size_words"]:
		if not k.begins_with("_"):
			out[String(inter["size_words"][k])] = "size"
	out["Inverse"] = "inverse"
	return out


func _parts(s: Array) -> Dictionary:
	return Grammar.name_parts(s[0], s[1], s[2], s[3], s[4], s[5])


func test_the_catalog_is_every_part_the_grammar_can_name() -> void:
	SpellNames.reload()
	var want := _parts_from_data()
	var cat := SpellNames.catalog()
	for k: String in want:
		check(cat.has(k), "the catalog has the part '%s' (%s)" % [k, want[k]])
		if cat.has(k):
			eq(String((cat[k] as Dictionary).get("kind", "")), String(want[k]), "'%s' kind" % k)
	for k: String in cat:
		check(want.has(k), "the catalog's '%s' is a part the data still makes" % k)
	report("spell-name parts: %d (the doc's ~60 words)" % cat.size())


func test_every_language_has_a_rule_and_every_part() -> void:
	SpellNames.reload()
	var rules: Dictionary = _json("res://data/spell_names.json")["languages"]
	var codes := rules.keys()
	codes.sort()
	var want := LANGS.duplicate()
	want.sort()
	eq(codes, want, "data/spell_names.json has exactly the 16 Steam languages")
	var cat := SpellNames.catalog()
	for c: String in LANGS:
		if c == "en":
			continue
		var r: Dictionary = rules[c]
		var lex := SpellNames.lexicon(c)
		check(not lex.is_empty(), "%s: i18n/spells/%s.json is there" % [c, c])
		var missing: Array = []
		var bad: Array = []
		var genders := ["m", "f"] if not ["ru", "uk", "pl", "de"].has(c) else ["m", "f", "n"]
		for k: String in cat:
			if not lex.has(k):
				missing.append(k)
				continue
			var e: Variant = lex[k]
			var kind := String((cat[k] as Dictionary)["kind"])
			var why := _entry_problem(e, kind, r, genders)
			if why != "":
				bad.append("%s (%s)" % [k, why])
		for k: String in lex:
			if not cat.has(k):
				bad.append("%s (not a part)" % k)
		if bool(r.get("pair_gen", false)):
			# an unnamed pair keeps its order through the school's genitive (SpellNames._keep_pair_order)
			for k: String in _json("res://data/interactions.json")["subject_adjectives"].values():
				var se: Variant = lex.get(k, null)
				if se is Dictionary and (se as Dictionary).has("m") and String((se as Dictionary).get("gen", "")).strip_edges() == "":
					bad.append("%s (no genitive (gen) for a mixed pair)" % k)
		check(missing.is_empty(), "%s: every one of the %d parts is translated (%d are not: %s)" % [c, cat.size(), missing.size(), ", ".join(missing.slice(0, 4))])
		check(bad.is_empty(), "%s: every entry has the forms its rule needs (%s)" % [c, ", ".join(bad.slice(0, 4))])


## What is wrong with a language's entry for a part ("" = nothing).
func _entry_problem(e: Variant, kind: String, r: Dictionary, genders: Array) -> String:
	var agree := bool(r.get("agree", false))
	if e is String:
		if (e as String).strip_edges() == "":
			return "empty"
		if kind == "noun" and agree:
			return "a noun needs its gender (g)"
		if kind == "noun" and bool(r.get("izafet", false)):
			return "a noun needs its compound form (of)"
		return ""
	if not (e is Dictionary):
		return "not a word"
	var d: Dictionary = e
	for v in d.values():
		if v is String and (v as String).strip_edges() == "":
			return "an empty form"
	if kind == "noun":
		if not d.has("text"):
			return "no text"
		if agree and not genders.has(String(d.get("g", ""))):
			return "gender '%s'" % d.get("g", "")
		if bool(r.get("izafet", false)) and not d.has("of"):
			return "no compound form"
		return ""
	if d.has("post") or d.has("pre") or d.has("adj") or d.has("stem"):
		return "" if kind == "modifier" else "only a modifier is placed"
	for g: String in genders:
		if not d.has(g):
			return "no %s form" % g
	if kind == "modifier" and String(r.get("combine", "")) == "comb" and not d.has("c"):
		return "no combining form (c)"
	return ""


func test_english_is_the_canonical_name() -> void:
	# The English render of the parts is the grammar's own name, for every subject x payload x form (and the samples).
	var ids: Array = []
	for s: Dictionary in _json("res://data/schools.json")["schools"]:
		ids.append(String(s["id"]))
	var n := 0
	var wrong: Array = []
	for subj: String in ids:
		for pay: String in [""] + ids:
			for form: String in Grammar.FORMS:
				var p := Grammar.name_parts(subj, pay, form, false, "", S.MEDIUM)
				var en := SpellNames.render(p, "en")
				n += 1
				if en != Grammar.spell_name(subj, pay, form, false, "", S.MEDIUM):
					wrong.append(en)
	check(wrong.is_empty(), "the English render is Grammar.spell_name (%d of %d differ: %s)" % [wrong.size(), n, ", ".join(wrong.slice(0, 3))])
	for s: Array in SAMPLES:
		eq(SpellNames.render(_parts(s), "en"), String(s[6]), "English")
		eq(Grammar.spell_name(s[0], s[1], s[2], s[3], s[4], s[5]), String(s[6]), "Grammar")


func test_the_sample_names_render_in_all_16_languages() -> void:
	for c: String in LANGS:
		var shown: Array = []
		for s: Array in SAMPLES:
			var nm := SpellNames.render(_parts(s), c)
			shown.append(nm)
			check(nm != "" and not nm.contains(SpellNames.MISSING_L), "%s: '%s' has no gap: %s" % [c, s[6], nm])
			check(not _hebrew(nm), "%s: no Hebrew in '%s'" % [c, nm])
			check(nm == nm.strip_edges() and not nm.contains("  "), "%s: no stray spaces in '%s'" % [c, nm])
			if c == "en":
				continue
			check(nm != String(s[6]), "%s: '%s' is not left in English" % [c, nm])
			if NON_LATIN.has(c):
				check(RegEx.create_from_string("[A-Za-z]").search(nm) == null, "%s: no Latin letters in '%s'" % [c, nm])
			else:
				var left := _english_left(nm, String(s[6]), COGNATES.get(c, []))
				check(left == "", "%s: no English word left in '%s' (%s)" % [c, nm, left])
		report("%-6s %s" % [c, " | ".join(shown.slice(0, 6))])
		report("%-6s %s" % [c, " | ".join(shown.slice(shown.size() - 5))])


func test_every_name_renders_in_every_language() -> void:
	# Every subject x payload (and none) x form, plain, reversed and large: a gap anywhere fails.
	var ids: Array = []
	for s: Dictionary in _json("res://data/schools.json")["schools"]:
		ids.append(String(s["id"]))
	for c: String in LANGS:
		var gaps: Array = []
		var n := 0
		for subj: String in ids:
			for pay: String in [""] + ids:
				for form: String in (Grammar.FORMS if pay == "" else ["bolt", "raise"]):
					for rev: bool in [false, true]:
						var nm := SpellNames.render(Grammar.name_parts(subj, pay, form, rev, "", S.LARGE if rev else S.MEDIUM), c)
						n += 1
						if nm.contains(SpellNames.MISSING_L) or nm.strip_edges() == "" or _hebrew(nm):
							gaps.append(nm)
		check(gaps.is_empty(), "%s: all %d names render whole (%d do not: %s)" % [c, n, gaps.size(), ", ".join(gaps.slice(0, 3))])


func test_rain_veil_and_floating_water_are_distinct_for_each_delivery() -> void:
	for c: String in LANGS:
		for form: String in Grammar.FORMS:
			var screen := SpellNames.render(Grammar.name_parts("water", "levitation", form, false), c)
			var globe := SpellNames.render(Grammar.name_parts("levitation", "water", form, false), c)
			for nm: String in [screen, globe]:
				check(not nm.strip_edges().is_empty() and not nm.contains(SpellNames.MISSING_L), "%s %s complete name" % [c, form])
			check(screen != globe, "%s %s distinguishes the rain screen and globe" % [c, form])


func test_every_ordered_pair_reads_differently_in_every_language() -> void:
	# Every one of the 784 combinations is its own spell ("מטריצת השילובים", Guy's decision: every combination unique; the
	# order matters): two different English names never read the same in a language, so no order and no reaction is lost
	# in translation (Russian Fire-Chaos and Chaos-Fire: копьё огня и хаоса, копьё хаоса и огня).
	var ids: Array = []
	for s: Dictionary in _json("res://data/schools.json")["schools"]:
		ids.append(String(s["id"]))
	for c: String in LANGS:
		var seen := {}
		var clash: Array = []
		for subj: String in ids:
			for pay: String in [""] + ids:
				var p := Grammar.name_parts(subj, pay, "bolt", false, "", S.MEDIUM)
				var en := SpellNames.render(p, "en")
				var nm := SpellNames.render(p, c)
				if seen.has(nm) and String(seen[nm]) != en:
					clash.append("%s = %s = %s" % [seen[nm], en, nm])
				seen[nm] = en
		check(clash.is_empty(), "%s: every combination reads as its own name (%d clash: %s)" % [c, clash.size(), ", ".join(clash.slice(0, 3))])


func test_every_reaction_name_reads_in_every_language() -> void:
	# Every named reaction and double of the matrix (data/interactions.json "matrix", DESIGN "מטריצת השילובים") in every
	# form, plain and reversed-large with a third glyph: no gap, no Hebrew, no stray space, no Latin letter in a non-Latin
	# script, no English word of the canonical name left (cognates aside), every letter drawn by the language's name face.
	var entries: Array = []
	for m: Dictionary in _json("res://data/interactions.json")["matrix"]:
		if m.has("name"):
			entries.append(m)
	var latin := RegEx.create_from_string("[A-Za-z]")
	for c: String in LANGS:
		var font := OrdanFonts.name_font(c)
		var bad: Array = []
		var n := 0
		for m: Dictionary in entries:
			for form: String in Grammar.FORMS:
				for rev: bool in [false, true]:
					var p := Grammar.name_parts(String(m["subject"]), String(m["payload"]), form, rev, "fire" if rev else "",
						S.LARGE if rev else S.MEDIUM)
					var nm := SpellNames.render(p, c)
					var en := SpellNames.render(p, "en")
					n += 1
					var why := ""
					if nm.contains(SpellNames.MISSING_L) or nm.strip_edges() == "":
						why = "gap"
					elif _hebrew(nm):
						why = "Hebrew"
					elif nm != nm.strip_edges() or nm.contains("  "):
						why = "spaces"
					elif not OrdanFonts.covers(font, nm):
						why = "font"
					elif c != "en" and NON_LATIN.has(c) and latin.search(nm) != null:
						why = "Latin"
					elif c != "en" and not NON_LATIN.has(c):
						var cog: Array = COGNATES.get(c, []) + REACTION_COGNATES.get(c, [])
						var left := _english_left(nm, en, cog)
						if left != "":
							why = "English '%s'" % left
					if why != "":
						bad.append("%s (%s)" % [nm, why])
		check(bad.is_empty(), "%s: all %d reaction names read whole (%d do not: %s)" % [c, n, bad.size(), ", ".join(bad.slice(0, 3))])


func test_word_order_and_agreement() -> void:
	var fire_lance := SAMPLES[0] as Array
	var great := SAMPLES[1] as Array
	var pit := SAMPLES[2] as Array
	var inverse := SAMPLES[3] as Array
	# a plain pair's combining forms (two school adjectives): the parts the matrix gives a plain pair, built directly since
	# frost then stone became the reaction Hailstone in the second pass of "מטריצת השילובים"
	var pair := {"size": "", "inverse": false, "main": ["Frost", "Stone"], "main_kind": "pair", "third": "", "noun": "Lance"}
	var want := [
		["ru", great, "Великое огненное копьё"], ["ru", pit, "Великая каменная яма"], ["ru", pair, "Ледяно-каменное копьё"],
		["uk", great, "Великий вогняний спис"], ["pl", great, "Wielka ognista włócznia"], ["pl", pit, "Wielka kamienna jama"],
		["de", great, "Große Feuerlanze"], ["de", pit, "Große Steingrube"], ["de", pair, "Frost-Stein-Lanze"],
		["fr", great, "Grande lance de feu"], ["fr", inverse, "Lance de feu inversée"], ["fr", pit, "Grande fosse de pierre"],
		["es", inverse, "Lanza de fuego inversa"], ["it", fire_lance, "Lancia di fuoco"], ["pt_BR", great, "Grande lança de fogo"],
		["tr", great, "Büyük Ateş Mızrağı"], ["tr", pit, "Büyük Taş Çukuru"],
		["ja", great, "大いなる炎の槍"], ["ja", inverse, "炎の槍・反転"], ["zh_CN", great, "巨型火焰之矛"], ["zh_TW", pit, "巨型岩石深坑"],
		["ko", great, "거대한 화염의 창"], ["ko", pair, "냉기와 암석의 창"], ["th", great, "มหาหอกเพลิง"], ["th", inverse, "หอกเพลิงพลิกกลับ"],
		# a pair that shares its preposition says it once (pair_shared); French repeats it, as French does
		["es", pair, "Lanza de escarcha y piedra"], ["es_419", pair, "Lanza de escarcha y piedra"], ["it", pair, "Lancia di gelo e pietra"],
		["pt_BR", pair, "Lança de geada e pedra"], ["fr", pair, "Lance de givre et de pierre"],
	]
	for w: Array in want:
		var parts: Dictionary = w[1] if w[1] is Dictionary else _parts(w[1])
		eq(SpellNames.render(parts, String(w[0])), String(w[2]), String(w[0]))
	# a mixed pair keeps the order rule's order (pair_gen): both schools after the noun, the adjective one as a genitive
	var fire_chaos := {"size": "", "inverse": false, "main": ["Fire", "Chaos"], "main_kind": "pair", "third": "", "noun": "Lance"}
	var chaos_fire := {"size": "", "inverse": false, "main": ["Chaos", "Fire"], "main_kind": "pair", "third": "", "noun": "Lance"}
	eq(SpellNames.render(fire_chaos, "ru"), "Копьё огня и хаоса", "ru fire then chaos")
	eq(SpellNames.render(chaos_fire, "ru"), "Копьё хаоса и огня", "ru chaos then fire")
	eq(SpellNames.render(chaos_fire, "uk"), "Спис хаосу і вогню", "uk chaos then fire")
	eq(SpellNames.render(fire_chaos, "pl"), "Włócznia ognia i chaosu", "pl fire then chaos")
	# Korean particle by the last syllable: 와 after a vowel (증기와), 과 after a final consonant (화염과)
	eq(SpellNames.render(Grammar.name_parts("water", "ice", "bolt", false, "", S.MEDIUM), "ko"), "빙결의 창", "ko combo")
	check(SpellNames._final_consonant("화염") and not SpellNames._final_consonant("증기"), "ko final consonant")


func test_no_hebrew_in_any_language_file() -> void:
	for c: String in LANGS:
		if c == "en":
			continue
		var f := FileAccess.open("res://i18n/spells/%s.json" % c, FileAccess.READ)
		check(f != null and not _hebrew(f.get_as_text()), "i18n/spells/%s.json has no Hebrew" % c)
	var rules: Dictionary = _json("res://data/spell_names.json")["languages"]
	check(not _hebrew(JSON.stringify(rules)), "the language rules have no Hebrew")


func test_the_name_face_draws_every_language() -> void:
	# The label's face (bold Alegreya Sans and its CJK / Thai fallbacks) has a glyph for every letter of every sample.
	for c: String in LANGS:
		var font := OrdanFonts.name_font(c)
		var lacking: Array = []
		for s: Array in SAMPLES:
			var nm := SpellNames.render(_parts(s), c)
			if not OrdanFonts.covers(font, nm):
				lacking.append(nm)
		check(lacking.is_empty(), "%s: the name font draws %s" % [c, ", ".join(lacking.slice(0, 2))])


func test_a_drawn_stroke_is_named_in_the_players_language() -> void:
	# Cast by drawing (StrokeSynth through the Recognizer): a large M flicked is a Great Fire Lance, in every language.
	var syn := StrokeSynth.new(11)
	var st := syn.draw({"symbol": "M", "ending": "bolt", "size": 0.45, "noise": 0.4})
	var r := Recognizer.new().recognize(st)
	var spec := Grammar.compose(r, CastContext.new())
	eq(spec.name, "Great Fire Lance", "the canonical name")
	eq(SpellNames.of(spec, "ru"), "Великое огненное копьё", "ru")
	eq(SpellNames.of(spec, "ja"), "大いなる炎の槍", "ja")
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("de")
	eq(SpellNames.of(spec), "Große Feuerlanze", "the player's language (the TranslationServer's, as Loc.apply sets it)")
	TranslationServer.set_locale("es_419")
	eq(SpellNames.of(spec), "Gran lanza de fuego", "Latin American Spanish")
	TranslationServer.set_locale(was)


static func _hebrew(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x0590 and c <= 0x05FF:
			return true
	return false


## An English word of the canonical name left standing in a translation (a whole word, not a cognate): "" if none.
static func _english_left(nm: String, english: String, cognates: Array) -> String:
	var words := RegEx.create_from_string("[\\p{L}]+").search_all(nm.to_lower())
	var have := {}
	for m in words:
		have[m.get_string()] = true
	for m in RegEx.create_from_string("[A-Za-z]+").search_all(english.to_lower()):
		var w := m.get_string()
		if have.has(w) and not cognates.has(w):
			return w
	return ""
