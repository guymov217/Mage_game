extends RefCounted
## A single blind choice per seat. The authority sends only reveal(), once
## both players have locked in. The same school may be chosen twice.

var _picks := ["", ""]


static func _schools() -> Array:
	var ids := []
	for symbol: String in GlyphBank.mvp_symbols():
		ids.append(GlyphBank.school_of(symbol))
	return ids


func pick(slot: int, school: String) -> bool:
	if slot not in [0, 1] or _picks[slot] != "" or school not in _schools():
		return false
	_picks[slot] = school
	return true


func ready() -> bool:
	return _picks[0] != "" and _picks[1] != ""


func reveal() -> Array:
	return _picks.duplicate() if ready() else []


static func valid(picks: Variant) -> bool:
	if not picks is Array or picks.size() != 2 or not picks[0] is String or not picks[1] is String:
		return false
	var schools := _schools()
	return picks[0] in schools and picks[1] in schools


static func allowed(picks: Array) -> Array:
	var schools := _schools()
	if valid(picks):
		for school: String in picks:
			schools.erase(school)
	return schools


## Called at court setup for each seat. Keep all glyphs in recognition:
## deleting a banned glyph would turn it into the nearest legal symbol.
static func apply(caster: Caster, picks: Array) -> void:
	if picks.is_empty() or valid(picks):
		caster.schools_banned = picks.duplicate()
