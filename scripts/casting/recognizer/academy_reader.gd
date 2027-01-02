extends Recognizer
## The reader of a wand that knows the academy's glyphs as well: the School Lab and friends' rooms.


# The two crossing bars of Light can match the mirrored template just as
# closely. A clear bottom stem distinguishes the original from a reversal.
func recognize(stroke: Stroke, opts: Dictionary = {}) -> RecognitionResult:
	var result := super.recognize(stroke, opts)
	for i in result.glyphs.size():
		var g: RecognitionResult.Glyph = result.glyphs[i]
		if g.symbol != "plus" or g.bbox.size.y <= 0.0 or opts.get("habit_winding", {}).has("plus"):
			continue
		var path: PackedVector2Array = last_parts.glyphs[i]
		if path.size() < 2:
			continue
		var start := (path[0].y - g.bbox.position.y) / g.bbox.size.y
		var end := (path[-1].y - g.bbox.position.y) / g.bbox.size.y
		if absf(start - 0.5) <= 0.2 and end > 0.8:
			g.polarity = RecognitionResult.Polarity.NORMAL
		elif absf(end - 0.5) <= 0.2 and start > 0.8:
			g.polarity = RecognitionResult.Polarity.REVERSED
	return result
