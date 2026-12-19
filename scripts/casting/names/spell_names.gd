class_name SpellNames
extends RefCounted
## A spell's name in the player's language (docs/DESIGN.md "שפות ותרגום": "שמות קסמים מתורגמים מהחלקים"). The grammar
## names a spell in English from its parts (Grammar.name_parts: size word, inverse, the school adjective or the combo or
## order name, a third glyph's word, the form's noun); that English name stays the canonical key. Here the same parts are
## put together again in another language: each part's words from i18n/spells/<code>.json (one entry per English part of
## i18n/spells/catalog.json), the way they go together from the language's rule in data/spell_names.json (word order,
## gender agreement, compounds, particles, spacing). Never a whole name translated; glyphs are never translated.
##
## Entries of i18n/spells/<code>.json (by the part's English):
##   a noun:      "text" or {"text", "g": m|f|n (agreeing languages), "of": its compound form (Turkish Mızrağı)}
##   a modifier:  "words" (placed by the rule's mod_place; German: a stem fused with the noun)
##                {"m", "f", "n"?, "c"?, "gen"?}  an adjective that agrees with the noun (c: its combining form, огненно-;
##                                        gen: the school as a genitive noun, огня, for a pair_gen language's mixed pair)
##                {"post": "words"}       after the noun, whatever the language's default (Russian genitive: копьё хаоса)
##                {"pre": "words"}        before it
##                {"adj": "words"}        Turkish: an adjective, so the noun keeps its plain form (Gizemli Mızrak)
##                {"stem", "hyphen"}      German: a stem joined to the noun with a hyphen (Feuersturm-Stoß)
##   size, inverse: "words" or {"m", "f", "n"?} (agreeing)
## English is the identity (every part is its own English). A part missing from a language renders as ⟦part⟧, never as
## its English word, so a gap shows (and tests/casting/test_spell_names.gd fails on it).

const RULES_PATH := "res://data/spell_names.json"
const DIR := "res://i18n/spells"
const MISSING_L := "⟦"
const MISSING_R := "⟧"

static var _rules: Dictionary = {}
static var _lex: Dictionary = {}       ## code -> {english part: entry}
static var _catalog: Dictionary = {}


static func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## The English parts (i18n/spells/catalog.json): {english: {kind, from}}.
static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var d := _json(DIR + "/catalog.json")
		d.erase("_about")
		_catalog = d
	return _catalog


## The language's rule (data/spell_names.json); English's for an unknown code.
static func rules(code: String) -> Dictionary:
	if _rules.is_empty():
		_rules = _json(RULES_PATH).get("languages", {})
	return _rules.get(code, _rules.get("en", {}))


static func has_language(code: String) -> bool:
	rules("en")
	return _rules.has(code)


## The language's words: {english part: entry}. English: every part is itself.
static func lexicon(code: String) -> Dictionary:
	if not _lex.has(code):
		var d: Dictionary = {}
		if code == "en":
			for k: String in catalog():
				d[k] = k
		else:
			d = _json("%s/%s.json" % [DIR, code])
		_lex[code] = d
	return _lex[code]


## Forget what was read (tests that edit the files).
static func reload() -> void:
	_rules = {}
	_lex = {}
	_catalog = {}


## The player's language: the one Loc.apply put in the TranslationServer (Loc.code()), read from there so that pure-logic
## tools without the autoloads can name spells too; English for a language without spell words.
static func current_code() -> String:
	var l := TranslationServer.get_locale()
	if has_language(l):
		return l
	var lang := l.get_slice("_", 0)
	if has_language(lang):
		return lang
	return "en"


## The spell's name in language `code` (default: the player's, Loc.code()): from the parts the grammar stored on it, or
## its canonical English name when it has none (a spec the grammar did not make).
static func of(spec: SpellSpec, code: String = "") -> String:
	if spec == null:
		return ""
	var parts: Dictionary = Grammar.extras(spec).get("name_parts", {})
	if parts.is_empty():
		return spec.name
	return render(parts, code)


## One part's words alone (as a list or the grimoire would show it), in its base form.
static func part(english: String, code: String = "") -> String:
	var c := code if code != "" else current_code()
	var e: Variant = lexicon(c).get(english, null)
	if e == null:
		return MISSING_L + english + MISSING_R
	if e is String:
		return e
	var d: Dictionary = e
	for k in ["text", "m", "post", "pre", "adj", "stem"]:
		if d.has(k):
			return String(d[k])
	return MISSING_L + english + MISSING_R


## The name of `parts` (Grammar.name_parts) in language `code` (default: the player's).
static func render(parts: Dictionary, code: String = "") -> String:
	var c := code if code != "" else current_code()
	var r := rules(c)
	var lex := lexicon(c)
	var sep := String(r.get("sep", " "))
	var agree := bool(r.get("agree", false))
	# the noun and its gender
	var noun_key := String(parts.get("noun", ""))
	var ne: Variant = lex.get(noun_key, null)
	var noun := MISSING_L + noun_key + MISSING_R
	var noun_of := noun
	var g := "m"
	if ne is String:
		noun = ne
		noun_of = ne
	elif ne is Dictionary:
		noun = String(ne.get("text", noun))
		noun_of = String(ne.get("of", noun))
		g = String(ne.get("g", "m"))
	# the modifiers in order: the main one (or both schools of an unnamed pair), then a third glyph's word
	var mods: Array = []   # {text, comb, place, kind ("noun" | "adj"), join (before it), hyphen}
	var main: Array = parts.get("main", [])
	for i in main.size():
		mods.append(_mod(String(main[i]), lex, r, g, agree, "" if i == 0 else _pair_join(r)))
	_keep_pair_order(mods, main, lex, r)
	if String(parts.get("third", "")) != "":
		mods.append(_mod(String(parts["third"]), lex, r, g, agree, String(r.get("third_join", _pair_join(r)))))
	var pre: Array = []
	var post: Array = []
	for m: Dictionary in mods:
		(pre if String(m["place"]) == "pre" else post).append(m)
	# slots
	var slots := {}
	if String(parts.get("size", "")) != "":
		slots["size"] = _agreeing(String(parts["size"]), lex, g, agree)
	if bool(parts.get("inverse", false)):
		slots["inverse"] = _agreeing("Inverse", lex, g, agree)
	if bool(r.get("compound", false)):
		slots["compound"] = _compound(pre, noun)
	else:
		if not pre.is_empty():
			slots["pre"] = _join_pre(pre, r) + String(r.get("linker", ""))
		var izafet := bool(r.get("izafet", false)) and not pre.is_empty() and String((pre[pre.size() - 1] as Dictionary)["kind"]) == "noun"
		slots["noun"] = noun_of if izafet else noun
		if not post.is_empty():
			slots["post"] = _join_plain(post, r)
	var out: Array[String] = []
	for s: String in r.get("order", ["size", "inverse", "pre", "noun"]):
		if slots.has(s) and String(slots[s]) != "":
			out.append(String(slots[s]))
	var out_s := sep.join(PackedStringArray(out))
	if String(r.get("case", "keep")) == "first" and out_s.length() > 0:
		out_s = out_s.substr(0, 1).to_upper() + out_s.substr(1)
	return out_s


## The order rule ("מטריצת השילובים": the subject is the body, the payload the contact, and the order matters) must read in
## every language. An unnamed pair whose one school word stands before the noun and the other after it would lose it
## (Russian Fire-Chaos and Chaos-Fire would both be "огненное копьё хаоса"). Languages with pair_gen put both after the
## noun then, in order, the adjective school in its genitive ("gen"): копьё огня и хаоса, копьё хаоса и огня.
static func _keep_pair_order(mods: Array, main: Array, lex: Dictionary, r: Dictionary) -> void:
	if not bool(r.get("pair_gen", false)) or main.size() != 2 or String(mods[0]["place"]) == String(mods[1]["place"]):
		return
	for i in 2:
		var m: Dictionary = mods[i]
		if String(m["place"]) == "post":
			continue
		var e: Variant = lex.get(String(main[i]), null)
		var gen := ""
		if e is Dictionary:
			gen = String((e as Dictionary).get("gen", ""))
		m["text"] = gen if gen != "" else MISSING_L + String(main[i]) + MISSING_R
		m["place"] = "post"
		m["kind"] = "noun"
		m["comb"] = ""


static func _pair_join(r: Dictionary) -> String:
	return String(r.get("pair_join", " "))


## A modifier part resolved for noun gender `g`.
static func _mod(key: String, lex: Dictionary, r: Dictionary, g: String, agree: bool, join: String) -> Dictionary:
	var e: Variant = lex.get(key, null)
	var m := {"text": MISSING_L + key + MISSING_R, "comb": "", "place": String(r.get("mod_place", "pre")), "kind": "noun",
		"join": join, "hyphen": false}
	if e is String:
		m["text"] = e
	elif e is Dictionary:
		var d: Dictionary = e
		if d.has("post"):
			m["text"] = String(d["post"])
			m["place"] = "post"
		elif d.has("pre"):
			m["text"] = String(d["pre"])
			m["place"] = "pre"
		elif d.has("adj"):
			m["text"] = String(d["adj"])
			m["kind"] = "adj"
		elif d.has("stem"):
			m["text"] = String(d["stem"])
			m["hyphen"] = bool(d.get("hyphen", false))
		elif d.has("m"):
			m["text"] = _form(d, g) if agree else String(d["m"])
			m["comb"] = String(d.get("c", ""))
			m["kind"] = "adj"
	return m


static func _form(d: Dictionary, g: String) -> String:
	return String(d.get(g, d.get("m", "")))


## A size or inverse word, in the noun's gender where the language agrees.
static func _agreeing(key: String, lex: Dictionary, g: String, agree: bool) -> String:
	var e: Variant = lex.get(key, null)
	if e is String:
		return e
	if e is Dictionary:
		return _form(e, g) if agree else String((e as Dictionary).get("m", ""))
	return MISSING_L + key + MISSING_R


## The modifiers before the noun. Languages that fuse adjectives (combine: comb): all but the last in their combining
## form, hyphen-joined (огненно-ледяное); Korean: 과/와 by the last syllable (화염과 냉기); else each with its joiner.
static func _join_pre(pre: Array, r: Dictionary) -> String:
	if String(r.get("combine", "")) == "comb" and pre.size() > 1:
		var all_adj := pre.all(func(m: Dictionary) -> bool: return String(m["comb"]) != "")
		if all_adj or pre.slice(0, pre.size() - 1).all(func(m: Dictionary) -> bool: return String(m["comb"]) != ""):
			var s := ""
			for i in pre.size():
				var m: Dictionary = pre[i]
				s += (String(m["comb"]) + "-") if i < pre.size() - 1 else String(m["text"])
			return s
	var parts: Array = r.get("pair_particle", [])
	var out := ""
	for i in pre.size():
		var m: Dictionary = pre[i]
		if i > 0:
			if parts.size() == 2 and String(m["join"]) == _pair_join(r):
				out += (String(parts[0]) if _final_consonant(out) else String(parts[1])) + _pair_join(r)
			else:
				out += String(m["join"])
		out += String(m["text"])
	return out


## The modifiers after the noun, each with its joiner. A pair that shares its preposition says it once
## (rule "pair_shared": "de " -> "de viento y piedra", not "de viento y de piedra").
static func _join_plain(ms: Array, r: Dictionary) -> String:
	var shared := String(r.get("pair_shared", ""))
	var out := ""
	for i in ms.size():
		var m: Dictionary = ms[i]
		var text := String(m["text"])
		if i > 0:
			var j := _pair_join(r) if String(m["join"]) == "" else String(m["join"])
			if shared != "" and j == _pair_join(r) and text.begins_with(shared) \
					and String((ms[i - 1] as Dictionary)["text"]).begins_with(shared):
				text = text.substr(shared.length())
			out += j
		out += text
	return out


## German: one plain stem fuses with the noun (Feuer + Lanze = Feuerlanze); several, or a stem marked hyphen, are joined
## by hyphens, the noun keeping its capital (Feuer-Frost-Lanze, Feuersturm-Stoß).
static func _compound(pre: Array, noun: String) -> String:
	if pre.is_empty():
		return noun
	if pre.size() == 1 and not bool((pre[0] as Dictionary)["hyphen"]):
		return String((pre[0] as Dictionary)["text"]) + noun.substr(0, 1).to_lower() + noun.substr(1)
	var bits: Array[String] = []
	for m: Dictionary in pre:
		bits.append(String(m["text"]))
	bits.append(noun)
	return "-".join(PackedStringArray(bits))


## Whether a Korean word ends in a syllable with a final consonant (받침): 과 follows it, else 와.
static func _final_consonant(s: String) -> bool:
	var t := s.strip_edges()
	if t.is_empty():
		return false
	var c := t.unicode_at(t.length() - 1)
	if c < 0xAC00 or c > 0xD7A3:
		return false
	return (c - 0xAC00) % 28 != 0
