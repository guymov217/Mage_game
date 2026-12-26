extends Node
## The same diagonal shot can be a Bolt or a Beam ("Ray" in spell
## names). Only the time held at its tip should separate the two.
var t
var reader := Recognizer.new(GlyphBank.mvp_symbols())


func _stroke(hz: int, after: float, hand: String, before := 0.0, symbol := "M") -> Stroke:
	var s := StrokeSynth.new(12).draw({"symbol":symbol, "ending":"bolt",
		"size":0.23, "speed":1.2, "events":true, "hz":hz, "noise":0.0, "charge_s":before})
	var tip := s.points[-1]
	var at := s.times[-1]
	s.released_at = at + after
	match hand:
		"twitch":
			# A device that sends one final correction just before button up.
			s.add(tip + s.screen_height()*Vector2(0.007,-0.002), s.released_at-0.017)
		"still", "jitter":
			for k in range(1, int(floor(after*hz))+1):
				var dt := float(k)/hz
				var drift := Vector2.ZERO
				if hand=="jitter":
					# A few pixels of tremor continuing directly from the
					# flick, without a perfectly stationary first frame.
					drift = Vector2(0.004*sin(TAU*6.0*dt),0.0035*sin(TAU*4.5*dt))*s.screen_height()
				s.add(tip+drift, at+dt)
	return s


func _read(s: Stroke, expected: String, why: String, symbol := "M") -> RecognitionResult:
	var r := reader.recognize(s)
	var got := r.subject().symbol if r.subject()!=null else ""
	t.eq([got,r.glyphs.size(),r.ending],[symbol,1,expected],
		"%s (measured hold %.3f s, pre-charge %.3f s)" % [why,r.beam_hold_s,r.charge_s])
	return r


func test_flick_and_release_with_or_without_stationary_samples() -> void:
	for hz: int in [30,60,120]:
		for style: String in ["events","still"]:
			var note := "%s at %d Hz" % [style,hz]
			_read(_stroke(hz,0.31,style),"bolt","short "+note)
			_read(_stroke(hz,0.38,style),"beam","long "+note)


func test_release_boundary_and_a_deliberate_second_line() -> void:
	for hz: int in [30,60,120]:
		var s := _stroke(hz,0.35,"events")
		var at := roundf(s.times[-1]*1000.0)/1000.0
		s.released_at = at + 0.349
		_read(s,"bolt","last millisecond before the Ray")
		s.released_at = at + 0.350
		_read(s,"beam","first millisecond of the Ray")
		var start := s.points[-1]
		s.add(start+Vector2(0.12,0.0)*s.screen_height(),at+0.48)
		s.released_at = at+0.50
		var features := StrokeFeatures.new(s)
		t.check(features.final_hold<0.10,"the hold cannot swallow a deliberate second line")


func test_settling_at_the_flick_tip_preserves_the_spell() -> void:
	for hz: int in [30,60,120]:
		_read(_stroke(hz,0.21,"jitter"),"bolt","quick release %d Hz" % hz)
		_read(_stroke(hz,0.57,"jitter"),"beam","quivering hold %d Hz" % hz)
		var s := _stroke(hz,0.54,"twitch")
		_read(s,"beam","one late correction %d Hz" % hz)
		_read(Stroke.from_net(s.to_net(),720.0),"beam","same correction on guest %d Hz" % hz)


func test_charge_before_the_flick_does_not_count_as_channel_time() -> void:
	var r := _read(_stroke(120,0.09,"events",2.1),"bolt","held the glyph, then flicked")
	t.check(is_equal_approx(r.charge_s,Tuning.f("casting.full_charge_s")),"the charge remains full")
	_read(_stroke(120,0.54,"twitch",2.1),"beam","held both before and after the flick")
	_read(_stroke(120,0.54,"twitch",0.0,"wave"),"beam","water with a late correction","wave")
