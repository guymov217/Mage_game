extends RefCounted
## The book records results, never grants a spell or modifies a character.
## Save owns the profile, crash backup and throwaway files for tests/probes.
## Store JSON values only and translate the name when the page is opened.

const Endings := preload("res://scripts/ordan/book/ending_help.gd")
const SAVE_KEY := "grimoire"
const RIBBON_KEY := "grimoire_ribbons"
const RIBBONS := 4
const MAX_TRACE := 96
const MAX_ALIAS := 32
const STATES := ["seen", "tried", "known"]
## The signs drawn anew on 25 December (docs/tech/glyph_reading.md A16), and the set of signs a trace was drawn from. The page of a
## returning player still holds his old stroke, which the wand now reads as another school: it shows the new sign instead until he casts it.
const REDRAWN := ["space", "gravity", "beasts", "size"]
const SIGNS := 2
const FIELD_IDS := {"size+ice": "icicle_pin", "life+blood": "leech_flow", "lightning+water": "pulse_step"}
const FIELD_FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]


static func key_for(subject: String, payload: String, form: String) -> String:
	return "%s|%s|%s" % [subject, payload, form]


static func _key(row: Dictionary) -> String:
	var subject: Variant = row.get("subject")
	var payload: Variant = row.get("payload", "")
	var form: Variant = row.get("form")
	if not (subject is String and payload is String and form is String):
		return ""
	if Grammar.school(subject).is_empty() or Grammar.ending(form).is_empty():
		return ""
	if payload != "" and Grammar.school(payload).is_empty():
		return ""
	return key_for(subject, payload, form)


static func _text(value: Variant, limit: int) -> String:
	if not value is String:
		return ""
	return Net.clean_name(value.replace("\n", " ").replace("\r", " ").replace("\t", " "), limit, "")


static func _count(value: Variant) -> int:
	if (value is int or value is float) and is_finite(float(value)):
		return int(clampf(float(value), 0.0, 2147483647.0))
	return 0


## Fit the actual stroke in a square, preserving the glyph's proportions,
## the ending and the ordering of every turn. Time spent holding the pen
## still should not crowd out a short ending on a high-rate mouse.
static func trace_of(stroke: Stroke) -> PackedVector2Array:
	var path := PackedVector2Array()
	if stroke == null:
		return path
	var bounds := Rect2()
	for p in stroke.points:
		if not p.is_finite() or (not path.is_empty() and path[-1].is_equal_approx(p)):
			continue
		bounds = Rect2(p, Vector2.ZERO) if path.is_empty() else bounds.expand(p)
		path.append(p)
	var span := maxf(bounds.size.x, bounds.size.y)
	if span <= 0.0 or not is_finite(span):
		return PackedVector2Array()
	var centre := bounds.get_center()
	for i in path.size():
		path[i] = ((path[i] - centre) / span + Vector2.ONE * 0.5).clamp(Vector2.ZERO, Vector2.ONE)
	if path.size() <= MAX_TRACE:
		return path
	# Even spacing by travelled distance, with both original endpoints.
	var dist := 0.0
	for i in range(1, path.size()):
		dist += path[i - 1].distance_to(path[i])
	var out := PackedVector2Array([path[0]])
	var edge := 1
	var start := 0.0
	var length := path[0].distance_to(path[1])
	for i in range(1, MAX_TRACE - 1):
		var at := dist * i / (MAX_TRACE - 1)
		while start + length < at and edge < path.size() - 1:
			start += length
			edge += 1
			length = path[edge - 1].distance_to(path[edge])
		out.append(path[edge - 1].lerp(path[edge], clampf((at - start) / maxf(length, 1e-9), 0.0, 1.0)))
	out.append(path[-1])
	return out


## The save stores [x, y] pairs. Rebuild the arrays on read, so the UI can
## never rewrite a saved trace by editing a returned row.
static func _pairs(trace: Variant) -> Array:
	var result := []
	if not (trace is PackedVector2Array or trace is Array):
		return result
	var n := mini(trace.size(), MAX_TRACE)
	for i in n:
		var point: Variant = trace[roundi(float(i) * (trace.size() - 1) / maxi(n - 1, 1))]
		if point is Array and point.size() == 2 and (point[0] is float or point[0] is int) and (point[1] is float or point[1] is int):
			point = Vector2(point[0], point[1])
		if not point is Vector2 or not point.is_finite():
			continue
		var x := snappedf(clampf(point.x, 0.0, 1.0), 0.0001)
		var y := snappedf(clampf(point.y, 0.0, 1.0), 0.0001)
		result.append([x, y])
	return result


static func _saved() -> Array:
	var data: Variant = Save.get_value(SAVE_KEY, [])
	return data if data is Array else []


## A saved note is an ID tied to one ordered pair on one learned page.
## Never display arbitrary save strings or inherit a note from its reverse.
static func observations(row: Dictionary) -> Array:
	if row.get("state") != "known" or not row.get("observations") is Array or row.get("form") not in FIELD_FORMS:
		return []
	var key := _key(row)
	if key.is_empty() or not row.get("key") is String or row.key != key:
		return []
	var id := String(FIELD_IDS.get(row.subject + "+" + row.get("payload", ""), ""))
	if not id.is_empty():
		for value: Variant in row.observations:
			if value is String and value == id:
				return [id]
	return []


static func _row(source: Dictionary, key: String) -> Dictionary:
	var state: String = source.state
	var known := state == "known"
	var hits := maxi(1, _count(source.get("hits"))) if known else 0
	var attempts := maxi(maxi(1, hits), _count(source.get("attempts"))) if state != "seen" else 0
	return {"key": key, "subject": source.subject, "payload": source.get("payload", ""), "form": source.form,
		"state": state, "trace": _pairs(source.get("trace")), "attempts": attempts, "hits": hits,
		"observations": observations(source), "alias": _text(source.get("alias"), MAX_ALIAS) if known else "",
		"surface": _text(source.get("surface"), 48) if known else "",
		"effect": _text(source.get("effect"), 240) if known else "",
		"inverse": source.get("inverse") is bool and source.inverse, "signs": _count(source.get("signs"))}


## The school of `row` whose sign has been drawn anew since its stroke was kept ("" when the stroke still says what it said).
static func redrawn(row: Dictionary) -> String:
	if row.get("state") not in STATES or _count(row.get("signs")) >= SIGNS or not row.get("trace") is Array or row.trace.is_empty():
		return ""
	for school: String in [row.subject, row.payload]:
		if school in REDRAWN:
			return school
	return ""


static func entries() -> Array:
	var result := []
	var seen := {}
	for source: Variant in _saved():
		if not source is Dictionary or source.get("state") not in STATES:
			continue
		var key := _key(source)
		if key.is_empty() or not source.get("key") is String or source.key != key or seen.has(key):
			continue
		seen[key] = true
		result.append(_row(source, key))
	return result


## For the book in his hand, opened in the middle of a fight: the discoveries alone, named ones first and then the latest,
## the order of entries(), until `most` of them have been taken. Nothing is rebuilt for a page that is not shown.
static func handy(take: Callable, most: int) -> Array:
	var out := []
	var rows := _saved()
	for named: bool in [true, false]:
		var seen := {}
		for source: Variant in rows:
			if out.size() >= most:
				return out
			if not source is Dictionary or source.get("state") not in STATES or not source.get("key") is String or seen.has(source.key):
				continue
			seen[source.key] = true
			if source.state != "known":
				continue
			var alias: Variant = source.get("alias")
			if named != (alias is String and alias != "" and _text(alias, MAX_ALIAS) != "") or _key(source) != source.key:
				continue
			var got: Variant = take.call(_short(source))
			if got is Dictionary and not got.is_empty():
				out.append(got)
	return out


# ------------------------------------------------------------------------------------------------ four ribbons

## The spells he wants in his hand in battle: their keys, in the order of the ribbons. Read anew from the save and never trusted: a
## key that is no discovery of his (any more) has no ribbon, no spell has two, there are never more than four. A save from before
## the ribbons has none.
static func ribbons() -> Array:
	return _ribbons_of(Save.get_value(RIBBON_KEY, []))


static func _ribbons_of(keys: Variant) -> Array:
	var out := []
	if not keys is Array or keys.is_empty():
		return out
	var rows := _saved()
	for key: Variant in keys:
		if out.size() == RIBBONS:
			break
		if not key is String or key in out:
			continue
		var i := _find(rows, key)
		if i >= 0 and rows[i].state == "known":
			out.append(key)
	return out


## The same discoveries as rows, as handy() gives them.
static func ribboned() -> Array:
	var rows := _saved()
	return ribbons().map(func(key: String) -> Dictionary: return _short(rows[_find(rows, key)]))


## All of them at once, as the open book has them now; what may not have a ribbon is left out. Returns what was kept.
static func set_ribbons(keys: Array) -> Array:
	var kept := _ribbons_of(keys)
	Save.set_value(RIBBON_KEY, kept.duplicate())
	return kept


## What a page in his hand needs of a saved row.
static func _short(source: Dictionary) -> Dictionary:
	return {"key": source.key, "subject": source.subject, "payload": source.get("payload", ""), "form": source.form,
		"state": "known", "alias": _text(source.get("alias"), MAX_ALIAS), "inverse": is_same(source.get("inverse"), true)}


static func _find(rows: Array, key: String) -> int:
	for i in rows.size():
		var source: Variant = rows[i]
		if source is Dictionary and source.get("key") is String and source.key == key and source.get("state") in STATES and _key(source) == key:
			return i
	return -1


## One call for a resolved cast. A sighting is not a personal attempt.
## A miss after discovery updates the count but keeps the working drawing.
static func record(attempt: Dictionary) -> Dictionary:
	var key := _key(attempt)
	if key.is_empty() or attempt.get("outcome") not in STATES:
		return {}
	var outcome: String = attempt.outcome
	var rows := _saved().duplicate()
	var i := _find(rows, key)
	var row: Dictionary
	if i >= 0:
		row = _row(rows[i], key)
		if outcome == "seen" and (row.state != "seen" or not row.trace.is_empty()):
			return row
		rows.remove_at(i)
	else:
		row = {"key": key, "subject": attempt.subject, "payload": attempt.get("payload", ""), "form": attempt.form,
			"state": "seen", "attempts": 0, "hits": 0, "trace": [], "observations": [], "alias": "", "surface": "", "effect": "", "inverse": false, "signs": SIGNS}
	if outcome != "seen":
		row.attempts += 1
	if outcome == "known":
		row.hits += 1
		row.surface = _text(attempt.get("surface"), 48)
		row.effect = _text(attempt.get("effect"), 240)
	if row.state != "known" or outcome == "known":
		row.state = outcome
		row.inverse = attempt.get("inverse") is bool and attempt.inverse
		var trace := _pairs(attempt.get("trace"))
		if not trace.is_empty():
			row.trace = trace
			row.signs = SIGNS
	rows.push_front(row)
	Save.set_value(SAVE_KEY, rows, true)
	return row.duplicate(true)


## A delayed reaction belongs to a cast already counted. It cannot count
## again, replace the working example, or turn a sighting into a discovery.
static func observe(subject: String, payload: String, form: String, id: String) -> bool:
	if id.is_empty() or FIELD_IDS.get(subject + "+" + payload) != id or form not in FIELD_FORMS:
		return false
	var key := key_for(subject, payload, form)
	var rows := _saved().duplicate()
	var i := _find(rows, key)
	if i < 0 or rows[i].state != "known":
		return false
	var row := _row(rows[i], key)
	if not row.observations.is_empty():
		return false
	row.observations = [id]
	rows[i] = row
	Save.set_value(SAVE_KEY, rows, true)
	return true


## Only a discovery has a name. Clearing an alias restores the translated name.
static func rename_spell(key: String, alias: String) -> bool:
	var rows := _saved().duplicate()
	var i := _find(rows, key)
	if i < 0 or rows[i].state != "known":
		return false
	var clean := _text(alias, MAX_ALIAS)
	if clean == "?" or (clean.is_empty() and not alias.strip_edges().is_empty()):
		return false
	var row := _row(rows[i], key)
	if row.alias != clean:
		row.alias = clean
		rows[i] = row
		Save.set_value(SAVE_KEY, rows)
	return true


## Where the grammar has one name for both orders of two schools ("Steam": fire then water, water then fire), a book would show two
## different drawings under it. Those pairs go by what they really do, in words that are translated already. (Shared and still without
## such words: tests/test_book_names.gd, WAITING.)
const OWN_NAMES := {"fire+water": "Steam Cloud", "water+fire": "Steam Lane"}
const BETWEEN := " · "


static func title(row: Dictionary) -> String:
	if row.get("state") != "known" or _key(row).is_empty():
		return "?"
	var custom := _text(row.get("alias"), MAX_ALIAS)
	if not custom.is_empty():
		return custom
	var inverse: bool = row.get("inverse") is bool and row.inverse
	var own := String(OWN_NAMES.get("%s+%s" % [row.subject, row.get("payload", "")], ""))
	if own != "":
		return Loc.t(own) + BETWEEN + (SpellNames.part("Inverse") + " " if inverse else "") + Endings.form_name(row.form)
	return SpellNames.render(Grammar.name_parts(row.subject, row.get("payload", ""), row.form, inverse))


# Only the first glyph's polarity survives in the book. For Size last,
# describe possibilities without guessing which way the target changed.
static func _ap_effect(pair: String, form: String, inverse: bool) -> String:
	if form not in FIELD_FORMS:
		return ""
	var flight := form in ["bolt", "burst", "beam"]
	match pair:
		"metal+animation":
			return Loc.t("The glove hits twice. The second punch can launch a wizard.")
		"metal+chaos":
			if form == "bolt":
				return Loc.t("A Bolt can bank off nearby metal before its surprise hit.")
			return Loc.t("The iron reveals its trick when it sticks.")
		"alchemy+sound":
			if form not in ["nova", "rune"]: return Loc.t("Keep running and the bell will fling you forward. Stop to brake.")
			return Loc.t("The bell shatters on contact and leaves a shard.")
		"sound+alchemy":
			return Loc.t("Run across the keys and they kick you sideways. Cross slowly.")
		"necromancy+size":
			if form == "nova":
				return Loc.t("Shrinks nearby foes without raising bones.")
			if form == "imbue":
				return Loc.t("Shrinks your attacker and can break their grip.")
			return Loc.t("Bones can hold a grown foe or carry a shrunken one.")
		"size+necromancy":
			if form == "imbue":
				return Loc.t("Knocks your attacker back without raising a walker.")
			if flight and not inverse:
				return Loc.t("Aim at distant bones with room for a stomping giant.")
			return Loc.t("A bone walker needs nearby bones and room to rise.")
		"size+blades":
			if form == "imbue":
				return Loc.t("A blade cuts and pushes back your attacker.")
			if flight and not inverse:
				return Loc.t("At full range the blade can cut through an old wound.")
			return Loc.t("Larger blades make wider cuts.")
		"lightning+size":
			if form == "imbue":
				return Loc.t("Shocks your attacker and changes their size.")
			return Loc.t("If a shocked foe grows, they can topple onto another.")
		"size+lightning":
			if form == "imbue":
				return Loc.t("Shocks your attacker without jumping to others.")
			return Loc.t("Larger sparks jump farther to metal and wet foes.")
		"levitation+size":
			if form == "beam":
				return Loc.t("Tow the lens with your Ray. Release to leave it in place.")
			return Loc.t("The lens resizes targets and shots from either side.")
	return ""


static func effect(row: Dictionary) -> String:
	if row.get("state") != "known" or _key(row).is_empty():
		return ""
	var observed := _text(row.get("effect"), 240)
	# Older and relayed entries can carry just a generic damage or
	# placement label. Keep real observations, especially blocked hits.
	var pair_key: String = row.subject + "+" + row.get("payload", "")
	if pair_key in ["metal+animation", "metal+chaos", "alchemy+sound", "sound+alchemy"]:
		if row.get("outcome", "known") != "known":
			return ""
		if row.get("surface") == "ward":
			return Loc.t("Ward")
		if observed in ["Wall raised", "Rune carved", "Ground reshaped", "Weapon imbued", String(Grammar.school(row.subject).get("damage", "")).capitalize()]:
			observed = ""
	if not observed.is_empty():
		return Loc.t(observed)
	var guide := _ap_effect(pair_key, row.form, row.get("inverse") is bool and row.inverse)
	if not guide.is_empty():
		if row.get("outcome", "known") != "known":
			return ""
		return Loc.t("Ward") if row.get("surface") == "ward" else guide
	# The ordinary hit must not explain a technique before it happens.
	if row.get("surface") == "body":
		match FIELD_IDS.get(pair_key, ""):
			"icicle_pin": return Loc.t("A spike of ice pierces the target.")
			"leech_flow": return Loc.t("A seed strikes the target.")
			"pulse_step": return Loc.t("A surge of water crackles with lightning.")
	if row.subject == "levitation" and row.get("payload") == "water" and row.form == "imbue":
		return Loc.t("Your water coat slows the first shot. It can still hit you.")
	var own := _own_line(row)
	if own != "":
		return Loc.t(own) if Loc.code() == "en" or Loc.t(own) != own else ""
	# (the matrix tells what the BOLT of a pair does: another ending must not be told its story)
	var pair := Grammar.matrix_entry(row.subject, row.get("payload", ""))
	if not pair.is_empty() and row.form == "bolt":
		var summary := String(pair.get("result", ""))
		var stop := summary.find(". ")
		if not summary.is_empty():
			return Loc.t(summary.left(stop + 1) if stop >= 0 else summary)
	return Loc.t(String(Grammar.school(row.subject).get("damage", "")).capitalize())


## What a pair does with an ending other than the Bolt, one short sentence each, read off the spell as it is built.
const LONGEST := 110
const ENDING_LINES := {
	"earth+fire wall": "Come near, and a molten boulder rolls at you."}


static func _own_line(row: Dictionary) -> String:
	return ENDING_LINES.get("%s+%s %s" % [row.subject, row.get("payload", ""), row.form], "")


## The one sentence for the open page: true for the ending it shows, in the reader's language, or nothing at all.
static func sentence(row: Dictionary) -> String:
	var line := effect(row)
	if line.length() > LONGEST:          # (a paragraph, written for whoever builds the spell)
		return ""
	if line.length() < 18 or not (line.ends_with(".") or line.ends_with("!") or line.ends_with("。")):
		if not (Loc.code() in ["ja", "zh_CN", "zh_TW", "th"] and line.length() >= 8):          # (one word is no sentence)
			return ""
	if Loc.code() != "en":          # (what has no translation is not shown in English)
		var was := row.duplicate()
		if line == _english(was):
			return ""
	return line


static func _english(row: Dictionary) -> String:
	var pair := Grammar.matrix_entry(row.subject, row.get("payload", ""))
	var summary := String(pair.get("result", "")) if not pair.is_empty() else ""
	var stop := summary.find(". ")
	return summary.left(stop + 1) if stop >= 0 else summary


## A shared grammar name (e.g. Steam Lance) is not enough to tell the
## two orders apart in a list. Lead with the confirmed reaction or alias.
static func caption(row: Dictionary) -> String:
	if row.get("state") == "known" and row.get("alias", "") == "" and row.get("payload", "") != "":
		var k := "%s+%s" % [row.subject, row.payload]
		var rule: Dictionary = Tuning.value("combo.duel_profiles").get(k, {})
		if not rule.is_empty() and row.get("effect") == String(rule.id).capitalize():
			return effect(row)
	return title(row)


## Count different launch payloads tried with this subject, across all forms.
## Seeing a spell or using its subject alone never ticks a box.
static func count_for(subject: String) -> int:
	var tried := {}
	for row: Variant in _saved():
		if not row is Dictionary or not row.get("subject") is String or row.subject != subject or row.get("state") not in ["tried", "known"]:
			continue
		var key := _key(row)
		if key.is_empty() or not row.get("key") is String or row.key != key or row.get("payload", "") == "":
			continue
		if not Grammar.school(row.payload).get("academy", false):
			tried[row.payload] = true
	return tried.size()
