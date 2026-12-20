class_name BotHand
extends RefCounted
## The pen uses time on the same physics clock as the human input adapter.
## The last movement can be before the release (a pause or a Beam ending).

var synth: StrokeSynth
var path: Stroke
var cursor := 1
var stretch := 1.0
var button := -1
var feint_at := INF


func _init(seed_: int) -> void:
	synth = StrokeSynth.new(seed_)


func start(ci: CasterInput, recipe: Dictionary, size_px: Vector2, feint_k: float) -> bool:
	button = ci.wand_hand()
	if button < 0 or not ci.can_begin(button):
		return false
	ci.press(button)
	if not ci.drawing:
		ci.unpress(button)
		return false
	var opts := recipe.duplicate()
	opts.merge({"hand": button, "events": true, "screen": size_px, "hz": Engine.physics_ticks_per_second})
	if recipe.echo:
		opts.ending = "echo"
	path = synth.draw(opts)
	path.released_at = maxf(path.duration(), 1e-6)
	stretch = maxf(1.0, Tuning.f("casting.cast_time_min_s") / maxf(path.duration(), 1e-6))
	cursor = 1
	feint_at = path.duration() * feint_k if recipe.feint else INF
	return true


## Returns a log entry when this stroke ends. A dash, arm loss or interruption
## can cancel it externally. Its matching button release must still be sent.
func advance(ci: CasterInput) -> String:
	if path == null:
		return ""
	var elapsed := ci.stroke_time() / stretch
	if ci.drawing:
		while cursor < path.size() and path.times[cursor] <= elapsed:
			ci.look(path.points[cursor] - path.points[cursor - 1])
			cursor += 1
		if elapsed >= feint_at:
			ci.cancel("button")
		elif elapsed < path.duration() or cursor < path.size():
			return ""
	var what := "release" if ci.drawing else "cancel"
	ci.unpress(button)
	path = null
	return what
