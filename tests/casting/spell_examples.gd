extends RefCounted
## The 12 strokes of docs/DESIGN.md "דוגמאות לקסמים משולבים", each built BY HAND as the RecognitionResult the recognizer
## would produce (grammar unit tests are the one place allowed to skip drawing). Shared by tests/casting/test_grammar.gd
## and tools/dump_spells.gd. Every example is a clean, non-perfect cast (accuracy 0.8) unless it says otherwise.

const CLEAN_ACC := 0.8
const S := RecognitionResult.Size
const V := RecognitionResult.Speed
const P := RecognitionResult.Polarity


static func glyph(symbol: String, school: String, polarity: int = RecognitionResult.Polarity.NORMAL, dots: int = 0,
		loops: int = 0, confidence: float = CLEAN_ACC, runner_up: String = "", runner_up_confidence: float = 0.0) -> RecognitionResult.Glyph:
	var g := RecognitionResult.Glyph.new()
	g.symbol = symbol
	g.school = school
	g.polarity = polarity
	g.dots = dots
	g.loops = loops
	g.confidence = confidence
	g.runner_up = runner_up
	g.runner_up_confidence = runner_up_confidence
	return g


static func result(glyphs: Array, ending: String, size: int = RecognitionResult.Size.MEDIUM,
		speed: int = RecognitionResult.Speed.MEDIUM, charge_s: float = 0.0) -> RecognitionResult:
	var r := RecognitionResult.new()
	for g: RecognitionResult.Glyph in glyphs:
		r.glyphs.append(g)
	r.ending = ending
	r.size_class = size
	r.size_ratio = [0.1, 0.25, 0.45][size]
	r.speed_class = speed
	r.speed = [0.8, 1.6, 2.6][speed]
	r.charge_s = charge_s
	r.duration_s = 0.6 + charge_s
	r.quality = RecognitionResult.Quality.CLEAN
	r.accuracy = glyphs[0].confidence if glyphs.size() > 0 else 0.0
	r.perfect = false
	return r


## [{id, stroke, expect, r}] in the doc's order.
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"id": 1, "stroke": "small M, flick", "expect": "fast fire bolt",
		"r": result([glyph("M", "fire")], "bolt", S.SMALL, V.FAST)})
	out.append({"id": 2, "stroke": "big M, 1 s hold, flick", "expect": "heavy slow fireball, wide explosion",
		"r": result([glyph("M", "fire")], "bolt", S.LARGE, V.MEDIUM, 1.0)})
	out.append({"id": 3, "stroke": "wave , Z, horizontal line", "expect": "electrified water wall",
		"r": result([glyph("wave", "water"), glyph("Z", "lightning")], "wall")})
	out.append({"id": 4, "stroke": "square, raise", "expect": "stone pillar that launches",
		"r": result([glyph("square", "earth")], "raise")})
	out.append({"id": 5, "stroke": "reversed square, raise", "expect": "a pit opens (the ground sinks)",
		"r": result([glyph("square", "earth", P.REVERSED)], "raise")})
	out.append({"id": 6, "stroke": "spiral , M, no ending", "expect": "firestorm cone in front",
		"r": result([glyph("spiral", "air"), glyph("M", "fire")], "burst")})
	out.append({"id": 7, "stroke": "triangle with two dots, flick", "expect": "three ice shards in a fan",
		"r": result([glyph("triangle", "ice", P.NORMAL, 2)], "bolt", S.SMALL)})
	out.append({"id": 8, "stroke": "star, raise", "expect": "a skeleton from each corpse or limb in range",
		"r": result([glyph("star", "necromancy")], "raise")})
	out.append({"id": 9, "stroke": "star , square, raise", "expect": "bone and stone golem",
		"r": result([glyph("star", "necromancy"), glyph("square", "earth")], "raise")})
	var beam := result([glyph("infinity", "arcane")], "beam")
	beam.beam_hold_s = 0.5
	out.append({"id": 10, "stroke": "infinity, stay aimed (beam)", "expect": "pure force beam that pushes",
		"r": beam})
	out.append({"id": 11, "stroke": "wave, circle around, two loops", "expect": "water aura for 8 s",
		"r": result([glyph("wave", "water", P.NORMAL, 0, 2)], "nova")})
	out.append({"id": 12, "stroke": "triangle, stab down", "expect": "ice snare that freezes",
		"r": result([glyph("triangle", "ice")], "rune", S.SMALL)})
	return out
