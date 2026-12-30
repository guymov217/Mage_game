extends "res://tests/casting/human_hand.gd"
## The human hand whose first or last part was never drawn: the button pressed late, or let go early. spec.lost is the
## share of the glyph that is missing, spec.lost_start says which end (docs/tech/glyph_reading.md A16).


func _glyph(sym: String, size_frac: float, level: float, h: float, spec: Dictionary, errors: Array) -> PackedVector2Array:
	var pts := super._glyph(sym, size_frac, level, h, spec, errors)
	var keep := 1.0 - float(spec.get("lost", 0.0))
	if bool(spec.get("lost_start", false)):
		pts.reverse()
		pts = _trim(pts, keep)
		pts.reverse()
		return pts
	return _trim(pts, keep)
