extends BotBrain
## A single optional practice round. The pupil picks from the chapter's
## spells, then uses the normal hand, recognizer, timing and mana rules.
const LESSONS := [
	["library",     1, ["fire","air"]],                  # dry ink, unfold paper
	["greenhouse",  2, ["telekinesis","earth","fire"]],  # lift, break, burn
	["lake",        2, ["fire","water","ice"]],          # steam and frost
	["library",     2, ["ice","earth","telekinesis"]],   # pin the snake, move the stars
	["alchemy_lab", 3, ["ice","earth","water"]],         # freeze the pool, strike on surfacing
	["graveyard",   3, ["fire","earth","water"]],        # burn the moth, open its guard
	["courtyard",   3, ["ice","fire","earth"]],          # change schools against a reflection
	["bell_market", 3, ["telekinesis","blades","air"]],  # pull and cut the clapper
]
var schools: Array
var _next := 0
var _steam := false


static func options(chapter: int) -> Dictionary:
	var lesson: Array = LESSONS[chapter]
	return {"arena":lesson[0],"bot_tier":lesson[1],"rounds_to_win":1,"max_rounds":1,"full_replay":false,"campaign":true}


static func caption(chapter: int) -> String:
	var names := PackedStringArray()
	for school: String in LESSONS[chapter][2]:
		names.append(Loc.t(school.capitalize()))
	return OS.get_keycode_string(KEY_T) + "  ·  " + Loc.t("Optional duel") + "    " + " / ".join(names)


func _init(original: BotBrain, chapter: int) -> void:
	super(original.rank,original.rules,original.rng.seed)
	schools = LESSONS[chapter][2]
	_steam = chapter == 2


func attack(me: Dictionary, foe: Dictionary, symbols: Array) -> Dictionary:
	# Restrict choices only. Both recognizers still see the full vocabulary.
	var choices := symbols.filter(func(glyph): return GlyphBank.school_of(glyph) in schools)
	if choices.is_empty():
		return {}
	var recipe := super.attack(me,foe,choices)
	# Show the sequence once before improvising. Let the usual bot rest on
	# low mana or choose a close-range answer without consuming a lesson.
	if _next >= schools.size() or recipe.is_empty() or recipe.ending == "burst" or me.mana < rules.reserve:
		return recipe
	var pair := _steam and _next == 0
	if pair and me.mana < rules.surplus:
		return recipe
	var line := []
	for i in range(_next,_next + (2 if pair else 1)):
		var glyph: String = Grammar.school(schools[i]).symbol
		if glyph not in choices:
			return recipe
		line.append(glyph)
	_next += line.size()
	recipe.merge({"symbols":line,"ending":"bolt","echo":false,"feint":false,"comma_s":0.55},true)
	return recipe
