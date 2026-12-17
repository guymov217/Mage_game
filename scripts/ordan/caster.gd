class_name Caster
extends Node
## The casting pipeline of one wizard (docs/DESIGN.md "מערכת ההטלה: ההנפה היא הקלט", "מהלך הטלה", "דקדוק הקסמים"):
## build steps 3 and 4 wired into the game. One per wizard, on his stroke source (CasterInput for the player; a bot will
## draw through the same signals).
##   While drawing (stroke_started .. release): every casting.live_read_s, when the pen has moved, Recognizer.live() reads
##   the part drawn since the last comma (~0.6 ms). Once the same school leads casting.live_stable_reads times in a row above
##   casting.color_confidence (or once above casting.live_sure_confidence), the trace's current part takes that school's
##   colour (data/schools.json); white-gold before.
##   The trace is in the world: the foe sees the same colour. A stop of casting.comma_pause_s blinks the line (trace.flash)
##   and starts a new part (the next glyph of a chain, or the ending after a charge): a chain reads in two colours; a part
##   that is still a straight flick keeps the previous part's colour (an ending is its glyph's own).
##   At the release (stroke_released): the whole stroke is one cast (glyph, dots, comma, second glyph, loops, charge,
##   ending, beam hold: the recognizer's stroke anatomy). Recognizer.recognize reads it, Grammar.cast composes the SpellSpec
##   (paying the ManaPool, remembering it in the CastContext), the trace's parts take their final glyphs' colours, and
##   `cast` is emitted with a CastEvent (spec, the RecognitionResult(s), the lock point, the wand's tip, the aim) for the
##   spell's execution (build step 5). Until then the release shows a placeholder: a flash at the wand's tip in the school
##   colour (CastFlash, no damage) and the spell's name above the caster in the player's language (SpellLabel, SpellNames).
##   A cancelled stroke casts nothing (CasterInput greys its trace). An Echo with nothing to repeat `fizzles`.
## Deterministic on the physics clock: the same strokes give the same specs (tests/test_ordan_casting.gd).

signal cast(ev: CastEvent)
signal fizzled(stroke: Stroke, lock_point: Vector3)
signal live_read(part: int, reading: Dictionary)

var wizard: Wizard
var input: CasterInput
var recognizer: Recognizer
var ctx: CastContext
var pool: ManaPool
var show_placeholder := true        ## the flash and the name (off for silent tests)
var language := ""                  ## the name's language ("" = the player's, Loc.code())
var last_event: CastEvent
var events: Array[CastEvent] = []   ## every cast of this wizard (tests, replays)
var clock := 0.0                    ## physics time since attached
# live reading
var part := 0                       ## the trace part being drawn (0 = the first glyph)
var part_schools: Array[String] = []   ## the school each part was coloured with ("" = not yet)
var live_reads := 0
var live_us_total := 0
var live_us_max := 0
var last_reading: Dictionary = {}
var _lead := ""
var _lead_n := 0
var _next_read := 0.0
var _read_size := 0
var _paused := false


## A caster for `ci`'s wizard: listens to its strokes.
static func attach(ci: CasterInput) -> Caster:
	var c := Caster.new()
	c.name = "Caster_" + ci.wizard.name
	c.input = ci
	c.wizard = ci.wizard
	c.recognizer = Recognizer.new()
	c.ctx = CastContext.new()
	c.pool = ManaPool.new()
	ci.stroke_started.connect(c._on_started)
	ci.stroke_released.connect(c._on_released)
	ci.stroke_cancelled.connect(c._on_cancelled)
	ci.add_child(c)
	return c


func _physics_process(dt: float) -> void:
	clock += dt
	pool.drawing = input != null and input.drawing
	pool.step(dt)


func _process(_dt: float) -> void:
	if input != null and input.drawing and input.stroke != null and input.trace != null and is_instance_valid(input.trace):
		_live()


func _on_started(_hand: int, _lock: Vector3) -> void:
	part = 0
	part_schools = [""]
	_lead = ""
	_lead_n = 0
	_next_read = 0.0
	_read_size = 0
	_paused = false
	pool.begin_draw()


## The live reading and the comma's blink, once a frame while drawing.
func _live() -> void:
	var s := input.stroke
	var tr := input.trace
	var t := input.stroke_time()
	var last_t := s.times[s.times.size() - 1]
	# a stop of a comma's length: the line blinks and what comes next is a new part
	if t - last_t >= Tuning.f("casting.comma_pause_s"):
		if not _paused:
			_paused = true
			tr.flash()
			var np := tr.mark_part()
			if np != part:
				part = np
				part_schools.append("")
				_lead = ""
				_lead_n = 0
	else:
		_paused = false
	if t < _next_read or s.size() <= _read_size:
		return
	# the part drawn so far (the trace's own samples, screen px): long enough to read, and is it still a straight flick?
	var from: int = tr.part_starts[mini(part, tr.part_starts.size() - 1)]
	var length := 0.0
	for k in range(from + 1, tr.pts.size()):
		length += tr.pts[k].distance_to(tr.pts[k - 1])
	if length < Tuning.f("casting.live_min_len_frac") * s.screen_height():
		return
	_next_read = t + Tuning.f("casting.live_read_s")
	_read_size = s.size()
	var chord := tr.pts[tr.pts.size() - 1].distance_to(tr.pts[from])
	var straight := chord >= Tuning.f("casting.live_tail_straightness") * length
	if straight:
		# a flick (or the first stroke of a Z, a square's side): not a glyph yet; after a comma it is its glyph's ending
		if part > 0 and part_schools[part] == "" and part_schools[part - 1] != "":
			tr.set_part_color(part, tr.part_color(part - 1))
		return
	var t0 := Time.get_ticks_usec()
	var r := recognizer.live(s)
	var us := Time.get_ticks_usec() - t0
	live_reads += 1
	live_us_total += us
	live_us_max = maxi(live_us_max, us)
	last_reading = r
	live_read.emit(part, r)
	var sch := String(r.get("school", ""))
	if sch != "" and float(r.get("confidence", 0.0)) >= Tuning.f("casting.color_confidence"):
		if sch == _lead:
			_lead_n += 1
		else:
			_lead = sch
			_lead_n = 1
	else:
		_lead_n = 0
	var sure := _lead_n >= 1 and float(r.get("confidence", 0.0)) >= Tuning.f("casting.live_sure_confidence")
	if (_lead_n >= Tuning.i("casting.live_stable_reads") or sure) and part_schools[part] != _lead:
		part_schools[part] = _lead
		tr.set_part_color(part, school_color(_lead))


## A school's colour (data/schools.json; colour-blind safe: tools/palette_check.py).
static func school_color(id: String) -> Color:
	var c := String(Grammar.school(id).get("color", ""))
	return Color.html(c) if c != "" else Color.WHITE


func _on_cancelled(_s: Stroke, _lock: Vector3) -> void:
	pool.drawing = false


## The release: the stroke is one cast.
func _on_released(s: Stroke, lock: Vector3) -> void:
	pool.drawing = false
	var t0 := Time.get_ticks_usec()
	var r := recognizer.recognize(s)
	var us := Time.get_ticks_usec() - t0
	var tip := wizard.tip()
	var aim := lock - tip
	aim = aim.normalized() if aim.length() > 0.01 else Vector3(sin(wizard.face_yaw), 0.0, cos(wizard.face_yaw))
	ctx.now = clock
	ctx.hand = s.hand
	ctx.dominant_hand = s.dominant_hand
	ctx.aim_dir = aim
	var repeated := ctx.last_result
	var spec := Grammar.cast(r, ctx, pool)
	if spec == null:
		fizzled.emit(s, lock)
		return
	var ev := CastEvent.new()
	ev.caster = wizard
	ev.slot = wizard.slot
	ev.spec = spec
	ev.result = r
	ev.results = [r]
	if r.echo and repeated != null:
		ev.results.append(repeated)
	ev.stroke = s
	ev.lock_point = lock
	ev.lock_normal = input.lock_normal
	ev.tip = tip
	ev.aim_dir = aim
	ev.hand = s.hand
	ev.time = clock
	ev.recognize_us = us
	ev.name_local = SpellNames.of(spec, language)
	_final_colors(r)
	last_event = ev
	events.append(ev)
	if show_placeholder and wizard.get_parent() != null:
		CastFlash.spawn(wizard.get_parent(), tip, spec.color, spec.size_class, aim)
		SpellLabel.spawn(wizard, ev.name_local, spec.color, language)
	cast.emit(ev)


## The release shows what was read: each part of the trace in its glyph's colour (a part past the last glyph, the
## ending after a charge, in the last glyph's).
func _final_colors(r: RecognitionResult) -> void:
	var tr := input.last_trace
	if tr == null or not is_instance_valid(tr) or r.glyphs.is_empty():
		return
	for i in tr.part_count():
		var g: RecognitionResult.Glyph = r.glyphs[mini(i, r.glyphs.size() - 1)]
		var sch := Grammar.school_of(g)
		if sch != "":
			tr.set_part_color(i, school_color(sch))
