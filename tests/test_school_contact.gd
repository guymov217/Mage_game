extends "res://tests/duel_a_kit.gd"
## Levitation and Lightning drawn in the Lab, in both orders: the Sprite and the Static Drift own the cast (scripts/duel/pairs). The
## Lab's mixed reply (school_contact.gd) is still played by Fire, then Beasts: test_mixed_floor_live.
const Takeover := preload("res://tests/lab_pair_kit.gd")


func _path(m: DuelMatch, symbols: Array, form: String) -> Stroke:
	var cs: Caster = m.casters[0]
	var pen := StrokeSynth.new(643)
	for _i in 48:
		var sample := pen.draw({"symbols":symbols, "ending":form, "noise":0.0, "size":0.23,
			"speed":1.2, "comma_s":0.60, "events":true})
		var rec := cs.recognizer.recognize(sample, cs.read_opts())
		if rec.ending == form and rec.quality == RecognitionResult.Quality.CLEAN and rec.glyphs.size() == 2 \
				and rec.subject().symbol == symbols[0] and rec.payload().symbol == symbols[1] \
				and rec.subject().polarity == RecognitionResult.Polarity.NORMAL:
			return sample
	return null


func test_live_forms_are_the_sprite_and_the_static_drift() -> void:
	var lab: Node = Takeover.with(self, t)
	for form: String in ["bolt", "raise", "rune"]:
		var ball: Dictionary = await lab.owned("sprite", form, func(told: Dictionary) -> bool: return told.has("pressure") and (told.has("brush") or told.has("shocked")))
		t.check(not ball.is_empty() and ball.hits > 0 and ball.hits <= 2, "the drifting ball touches him, " + form)
		var drift: Dictionary = await lab.owned("static_drift", form, func(told: Dictionary) -> bool: return told.has("floating"))
		t.check(not drift.is_empty() and drift.lift > 0.1, "charged and weightless, he leaves the floor, " + form)
	lab.queue_free()
