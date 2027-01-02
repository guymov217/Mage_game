extends RefCounted
## How large his own book is held before him (Guy, 2 January 2027: a choice in the settings). His own screen alone: everybody
## else sees the same book in everybody's hand. Saved by its word; anything unknown is Medium, the size it was drawn for.
const STEPS := ["small", "medium", "large"]
const LABELS := ["Small", "Medium", "Large"]
const TIMES := [0.85, 1.0, 1.2]      # of tuning's book.size: looked at in the market, at 1920 x 1080 and 1280 x 800


static func read(prefs: Variant) -> String:
	var kept: Variant = prefs.get("book_size") if prefs is Dictionary else null
	return kept if kept is String and kept in STEPS else "medium"


static func label(prefs: Variant) -> String:
	return LABELS[STEPS.find(read(prefs))]


static func next(prefs: Variant) -> String:
	return STEPS[(STEPS.find(read(prefs)) + 1) % STEPS.size()]


static func times(prefs: Variant) -> float:
	return TIMES[STEPS.find(read(prefs))]
