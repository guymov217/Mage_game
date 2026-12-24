class_name RecognitionResult
extends RefCounted
## CONTRACT: what the recognizer read from one Stroke (docs/DESIGN.md "פרמטרי התנועה", "איך מזהים סמל").
## The recognizer fills it; the grammar (Grammar.compose) turns it into a SpellSpec. The host re-runs recognition on
## the stroke it receives and trusts only its own result ("לקוח שמשקר").

enum Quality { CLEAN, MIXTURE, CRUMBLE, BACKFIRE }        ## by confidence: >=0.65 / 0.45-0.65 with a close second / 0.3-0.45 / <0.3
enum Size { SMALL, MEDIUM, LARGE }                        ## bbox diagonal / screen height: <0.15 / 0.15-0.35 / >0.35
enum Polarity { NORMAL, REVERSED, MIRRORED }              ## the glyph drawn the other way round / in a mirror
enum Speed { SLOW, MEDIUM, FAST }

const UNCLEAR_GLYPH := 1                                  ## bits of `unclear`: two symbols read almost alike (a mixture) ...
const UNCLEAR_ENDING := 2                                 ## ... or two forms: the likelier one comes out, crumbled, and is named so

## One glyph of the chain (the first is the subject, the second the payload, a third only after mastery).
class Glyph:
	var symbol: String = ""          ## a symbol id from data/glyphs.json ("M", "wave", "square"...)
	var school: String = ""          ## the school that symbol belongs to (data/schools.json)
	var confidence: float = 0.0      ## the $Q match score mapped to 0..1 (this is the "accuracy")
	var runner_up: String = ""       ## the second-best symbol
	var runner_up_confidence: float = 0.0
	var polarity: int = Polarity.NORMAL
	var loops: int = 0               ## closed loops drawn after the glyph and before the ending (not the glyph's own)
	var dots: int = 0                ## short stops inside the glyph's line (0..3) -> copies
	var bbox: Rect2 = Rect2()        ## screen px
	func to_dict() -> Dictionary:
		return {"symbol": symbol, "school": school, "confidence": snappedf(confidence, 0.001), "runner_up": runner_up,
			"runner_up_confidence": snappedf(runner_up_confidence, 0.001), "polarity": polarity, "loops": loops, "dots": dots}

var glyphs: Array[Glyph] = []      ## in drawing order; separated by "commas" (a stop >= 0.4 s); empty = nothing readable
var ending: String = "burst"       ## an ending id from data/endings.json
var ending_confidence: float = 1.0
var ending_runner_up: String = ""  ## the form it could as well have been ("": no other came near)
var ending_margin: float = 1.0     ## by how much that one lost (0..1; below ending.unclear_margin: UNCLEAR_ENDING)
var unclear: int = 0               ## UNCLEAR_* bits: what the reader was not sure of
var size_ratio: float = 0.0        ## bbox diagonal of the whole stroke / screen height
var size_class: int = Size.SMALL
var speed: float = 0.0             ## mean pen speed in screen heights per second
var speed_class: int = Speed.MEDIUM
var charge_s: float = 0.0          ## the hold before the ending (or at the end, for a Burst), capped at casting.full_charge_s
var beam_hold_s: float = 0.0       ## the hold after a Bolt flick (>= casting.beam_hold_s makes it a Beam)
var duration_s: float = 0.0
var arc: bool = false              ## released above the crosshair -> the missile flies in an arc
var echo: bool = false             ## a press and release without drawing (moved < 3% of the screen height)
var quality: int = Quality.CLEAN
var perfect: bool = false
var accuracy: float = 0.0          ## the subject glyph's confidence after hand/injury penalties
var tremor: float = 0.0            ## measured jitter (anti-macro, injuries)
var ending_direction: Vector2 = Vector2.ZERO


func subject() -> Glyph:
	return glyphs[0] if glyphs.size() > 0 else null


func payload() -> Glyph:
	return glyphs[1] if glyphs.size() > 1 else null


func to_dict() -> Dictionary:
	var g: Array = []
	for x in glyphs:
		g.append(x.to_dict())
	return {"glyphs": g, "ending": ending, "ending_confidence": snappedf(ending_confidence, 0.001),
		"ending_runner_up": ending_runner_up, "ending_margin": snappedf(ending_margin, 0.001), "unclear": unclear, "size_ratio": snappedf(size_ratio, 0.001),
		"size_class": size_class, "speed": snappedf(speed, 0.001), "speed_class": speed_class, "charge_s": snappedf(charge_s, 0.001),
		"beam_hold_s": snappedf(beam_hold_s, 0.001), "duration_s": snappedf(duration_s, 0.001), "arc": arc, "echo": echo,
		"quality": quality, "perfect": perfect, "accuracy": snappedf(accuracy, 0.001)}
