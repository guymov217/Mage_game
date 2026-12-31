extends StrokeSynth
## The hand that draws a sign the other way it may be drawn (GlyphShapes.TWO_WAYS). HumanHand borrows its shapes from here:
## hand.synth = OtherWay.new(seed).


func glyph_path(symbol: String, size_frac: float, noise: float, polarity: String, h: float) -> Dictionary:
	GlyphShapes.other_way = true
	var out := super.glyph_path(symbol, size_frac, noise, polarity, h)
	GlyphShapes.other_way = false
	return out
