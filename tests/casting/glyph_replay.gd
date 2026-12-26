extends RefCounted
## Replay one imperfect mouse gesture on an isolated, fully unlocked wizard.
## Both the standard test and the full matrix use the same button handler,
## held pen, recognition, grammar, charging and firing click as the game.
## No launches into the world: stop at the outgoing CastEvent.
const Hand := preload("res://tests/casting/human_hand.gd")
var court: Courtyard
var ci: CasterInput
var cs: Caster
var _motion := InputEventMouseMotion.new()
var _sent: CastEvent
var _count := 0
var _reason := ""
var sample_ring := false
var _frames := 0
var _peak := -1.0
var _full_at := -1.0


func _init(host: Node) -> void:
	court = Courtyard.open(host,true)
	ci = court.caster
	cs = court.casting
	ci.frame_clock = true
	ci.capture_mouse = false
	ci.swap_buttons = false
	cs.symbols = GlyphBank.launch_symbols()+GlyphBank.academy_symbols()
	cs.draw_then_aim = true
	cs.show_placeholder = false
	cs.cast.connect(_cast)
	cs.refused.connect(_refused)
	cs.fizzled.connect(_fizzled)


func close() -> void:
	court.queue_free()


func _cast(ev: CastEvent) -> void:
	_count += 1
	_sent = ev


func _refused(ev: CastEvent) -> void:
	_reason = "refused"
	_sent = ev


func _fizzled(_s: Stroke, _p: Vector3, why: String) -> void:
	_reason = why


func _button(down: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	ci._input(mb)


## Each mouse report is in counts. HumanHand already modeled the gain
## in its sample coordinates, so recover counts before applying settings.
func _move(st: Stroke, gain: float, offset: float, observe := false) -> void:
	# Leave the mouse reports exactly as they were. Only the optional probe
	# watches the live ring at intervals, including gaps between reports.
	var frame := maxf(0.0, st.released_at - 1.0)
	for i in range(1,st.size()):
		if observe:
			while frame < st.times[i]:
				_watch(offset + frame)
				frame += 1.0 / 16.0
		ci._clock = offset+st.times[i]
		_motion.relative = ((st.points[i]-st.points[i-1])/gain).round()
		ci._input(_motion)
	if observe:
		while frame < st.released_at:
			_watch(offset + frame)
			frame += 1.0 / 16.0
	ci._clock = offset+st.released_at


func _watch(now_s: float) -> void:
	ci._clock = now_s
	cs.clock = ci._clock
	cs._process(0.0)
	_frames += 1
	_peak = maxf(_peak, ci.hold_k)
	if _full_at < 0.0 and ci.hold_k >= 1.0:
		_full_at = ci.stroke_time()


## Paired strokes are joined as relative deltas, with no pen teleport or
## release at the comma. A hand keeps its gain and poll rate for both signs.
func draw(first: String, second: String, form: String, sample_seed: int, level: float, options := {}) -> Dictionary:
	ci.reset_life(court.wizards[0])
	cs.reset_life(court.wizards[0])
	cs.events.clear()
	cs._walls.clear()
	ci._clock = 0.0
	cs.clock = 0.0
	_sent = null
	_reason = ""
	_count = 0
	var hand := Hand.new(sample_seed)
	var spec := {"symbol":first, "ending":form, "level":level, "screen":ci.get_viewport().get_visible_rect().size}
	spec.merge(options,true)
	if second != "":
		spec.symbol = second
	var tail: Stroke = hand.draw(spec)
	var info: Dictionary = hand.last
	var gain := float(info.gain)
	var comma := 0.0
	var lead: Stroke
	var head := {}
	if second != "":
		var other := Hand.new(sample_seed ^ 0x5ca1ab1e)
		lead = other.draw({"symbol":first,"ending":"burst","level":level,"screen":spec.screen,
			"gain":gain,"poll_hz":info.poll_hz,"dwell_s":0.0})
		head = other.last
		comma = Tuning.f("casting.comma_pause_s")+other.rng.randf_range(0.05,0.22)
	ci.set_mouse_preferences({"mouse_draw_pct":roundi(gain*100.0)})
	var row := {"seed":sample_seed,"level":level,"first":first,"second":second,"form":form,
		"subject":GlyphBank.school_of(first),"payload":GlyphBank.school_of(second) if second!="" else "",
		"comma":comma,"lead":head,"tail":info,"sent":0,"read_ok":false,"delivered":false,"clean":false}
	_button(true)
	if not ci.drawing:
		_button(false)
		row.status = "no_press"
		return row
	if lead != null:
		_move(lead,gain,0.0)
		ci._clock += comma
		cs.clock = ci._clock
		cs._process(0.0)
	_frames = 0
	_peak = -1.0
	_full_at = -1.0
	_move(tail,gain,ci._clock,sample_ring and form in ["bolt","beam"])
	cs.clock = ci._clock
	# Observe the actual ring at release, before CasterInput clears it.
	cs._process(0.0)
	row.hold = ci.hold_k
	row.peak_hold = maxf(_peak, ci.hold_k)
	row.live_frames = _frames
	row.first_full = _full_at if _full_at >= 0.0 or ci.hold_k < 1.0 else ci.stroke_time()
	row.assisted = bool(options.get("beam_cue",false))
	row.samples = ci.stroke.size()
	row.duration = ci.stroke_time()
	_button(false)
	row.charged = ci.charged()
	if row.charged:
		ci._clock += 0.15
		cs.clock = ci._clock
		_button(true)
		_button(false)
	row.sent = _count
	row.status = _reason if _reason != "" else ("cast" if _count == 1 else "no_cast" if _count == 0 else "duplicate")
	if _sent == null:
		return row
	var r := _sent.result
	var s := _sent.spec
	row.read = [Grammar.school_of(r.subject()),Grammar.school_of(r.payload()),r.ending]
	row.actual = [s.subject,s.payload,s.form]
	row.quality = RecognitionResult.Quality.keys()[s.quality]
	row.name = _sent.name_local
	row.flick_confidence = r.ending_confidence
	row.read_hold = r.beam_hold_s
	row.glyphs = []
	for g: RecognitionResult.Glyph in r.glyphs:
		row.glyphs.append([g.symbol,g.confidence,g.runner_up])
	var wanted := [row.subject,row.payload,form]
	row.read_ok = row.read == wanted and r.glyphs.size() == (1 if second == "" else 2)
	row.delivered = row.status == "cast" and row.actual == wanted and not s.backfire and s.quality != RecognitionResult.Quality.CRUMBLE
	row.clean = row.delivered and s.quality == RecognitionResult.Quality.CLEAN
	return row
