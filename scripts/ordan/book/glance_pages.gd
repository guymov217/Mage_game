extends RefCounted
## Read-only snapshots for the local duel HUD. Refresh on opening, never
## per frame. A player-given name is the book's explicit preference.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const LIMIT := 4


static func pages(caster: Caster) -> Array:
	if not is_instance_valid(caster):
		return []
	var symbols := caster.symbols if not caster.symbols.is_empty() else GlyphBank.launch_symbols()
	var named := []
	var recent := []
	# Grimoire.entries() validates and deduplicates in most-recent-first
	# order. Keep that order within each group, including reversed pairs.
	for row: Dictionary in Book.entries():
		if row.state != "known" or not caster.form_allowed(row.form):
			continue
		var one := String(row.subject)
		var two := String(row.payload)
		if one in caster.schools_banned or (two != "" and two in caster.schools_banned):
			continue
		var a := String(Grammar.school(one).get("symbol", ""))
		var b := String(Grammar.school(two).get("symbol", "")) if two != "" else ""
		if a not in symbols or (two != "" and b not in symbols):
			continue
		if caster.open_magic.is_valid() and not load("res://scripts/duel/friends_magic.gd").page_open(one, two, String(row.form)):
			continue
		if GlyphBank.canonical_path(a).is_empty() or (two != "" and GlyphBank.canonical_path(b).is_empty()):
			continue
		var target := named if row.alias != "" else recent
		if target.size() < LIMIT:
			target.append({"name": Book.title(row), "form": String(row.form), "a": a, "b": b,
				"school_a": one, "school_b": two})
		if named.size() == LIMIT:
			break
	# A blank or fully restricted book has no learned combat pages.
	return (named + recent).slice(0, LIMIT)
