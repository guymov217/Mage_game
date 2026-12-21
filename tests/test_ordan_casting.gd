extends Node
## Build steps 3 and 4 in the game (docs/DESIGN.md "מערכת ההטלה: ההנפה היא הקלט": "מהלך הטלה", "פרמטרי התנועה", "הסיומים";
## "דקדוק הקסמים"; "שפות ותרגום"): strokes DRAWN through the real input path (Input.parse_input_event of the wand
## hand's button and relative mouse motion, into CasterInput, the way a mouse draws: no samples while the pen is still)
## are read by the Recognizer and composed by the Grammar into a SpellSpec at the release (Caster). Every MVP school x
## every MVP ending; a large stroke is a Great spell; the trace takes the school's colour while it is drawn (white-gold
## before; a chain in two colours, the comma blinking); the release shows the placeholder flash and the name in the
## player's language; a cancel casts nothing; the same strokes cast the same spells.

var t

const SCHOOLS := [["fire", "M"], ["water", "wave"], ["earth", "square"], ["air", "spiral"], ["ice", "triangle"], ["telekinesis", "C"]]
const ENDINGS := ["burst", "bolt", "beam", "wall", "rune"]

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	return c

func _done(c: Courtyard) -> void:
	if c.caster != null and c.caster.drawing:
		c.caster.cancel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	c.queue_free()
	Physique.forced = ""

func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0

func _button(b: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(800, 450)
	Input.parse_input_event(ev)
	await _frames(1)

func _motion(rel_vp: Vector2) -> void:
	if rel_vp.length_squared() < 1e-10:
		return
	var ev := InputEventMouseMotion.new()
	ev.relative = rel_vp * _win_k()
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)

## A player's stroke (StrokeSynth: a hand's shape, speed, pauses and tremor; a mouse that reports only motion) drawn
## through the real input: the left button (the wand's hand) down, each sample's movement in the frame its time falls
## in (120 a second), held still where the hand holds still, the button up at its release time. `each(u)` runs every
## frame with u = the share of the stroke drawn (0..1).
func _play(st: Stroke, each: Callable = Callable()) -> void:
	await _button(MOUSE_BUTTON_LEFT, true)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while true:
		fr += 1
		var tt := float(fr) / 120.0
		while i < st.size() and st.times[i] <= tt:
			_motion(st.points[i] - st.points[i - 1])
			i += 1
		await _frames(1)
		if each.is_valid():
			each.call(clampf(tt / end_t, 0.0, 1.0))
		if tt >= end_t and i >= st.size():
			break
	await _button(MOUSE_BUTTON_LEFT, false)

## The stroke a player draws for `symbol` ending in `ending` (seeded per pair: the same every run), on this screen (sizes
## are shares of its height: headless, the viewport is 1600 x 1600).
func stroke_for(symbol: String, ending: String, size: float, noise := 0.6, extra := {}) -> Stroke:
	var syn := StrokeSynth.new(hash(symbol + ending) & 0xffff)
	var spec := {"symbol": symbol, "ending": ending, "noise": noise, "size": size, "events": true, "hz": 120,
		"screen": get_viewport().get_visible_rect().size}
	spec.merge(extra, true)
	return syn.draw(spec)

func _col(hex: String) -> Color:
	return Color.html(hex)


func test_every_mvp_school_and_ending_is_cast_by_drawing() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	t.check(cs != null and cs.input == c.caster, "the courtyard's player has a Caster on his input")
	cs.show_placeholder = false
	var got := []
	var n0 := cs.events.size()
	var drawn_s := 0.0
	for sc: Array in SCHOOLS:
		for e: String in ENDINGS:
			# the Bolt drawn large (a Great spell), the others medium
			# (0.4 of the height: headless, the viewport is 1600 tall and as wide, so a larger wave's flick would run off the
			# screen's edge from the crosshair, where every stroke starts)
			var st := stroke_for(String(sc[1]), e, 0.4 if e == "bolt" else 0.25)
			var before := cs.events.size()
			drawn_s += st.released_at
			await _play(st)
			await _frames(30)
			var ok := cs.events.size() == before + 1
			t.check(ok, "%s %s: one cast at the release" % [sc[1], e])
			if not ok:
				continue
			var ev: CastEvent = cs.events[cs.events.size() - 1]
			var sp := ev.spec
			got.append("%s/%s=%s" % [sc[0], e, sp.name])
			t.check(sp.subject == String(sc[0]) and sp.form == e, "%s + %s reads as %s %s (got %s %s, '%s')" % [sc[1], e, sc[0], e, sp.subject, sp.form, sp.name])
			if e == "bolt":
				t.check(sp.size_class == RecognitionResult.Size.LARGE and sp.name.begins_with("Great "), "a large %s flicked is a Great spell ('%s', size %.2f)" % [sc[1], sp.name, ev.result.size_ratio])
			else:
				t.check(sp.size_class != RecognitionResult.Size.LARGE and not sp.name.begins_with("Great "), "a medium %s keeps the plain name ('%s')" % [sc[1], sp.name])
			t.check(ev.result != null and ev.results.size() >= 1 and ev.result.glyphs.size() >= 1, "the event carries the RecognitionResult")
			t.check(ev.lock_point.is_equal_approx(c.caster.lock_point) and ev.aim_dir.is_normalized() and ev.tip.distance_to(c.wizards[0].tip()) < 0.5, "the event carries the lock point, the aim and the wand's tip")
			t.check(ev.spec.color.is_equal_approx(Caster.school_color(String(sc[0]))), "its colour is the school's")
	t.check(cs.events.size() == n0 + 30, "30 casts (%d)" % (cs.events.size() - n0))
	print("   casts: ", ", ".join(got))
	var mean_us := cs.live_us_total / maxi(1, cs.live_reads)
	print("   live reads: %d, mean %d us, max %d us" % [cs.live_reads, mean_us, cs.live_us_max])
	# The rate is deterministic: at most one read per casting.live_read_s of drawing (plus one per stroke).
	var cap := int(drawn_s / Tuning.f("casting.live_read_s")) + 30
	t.check(cs.live_reads > 30 and cs.live_reads <= cap, "the live reading runs at a sane rate (%d reads in %.1f s of drawing, cap %d)" % [cs.live_reads, drawn_s, cap])
	# The cost is wall time (about 0.9 ms a read on a quiet machine, the 1 ms target): this guard only catches a
	# pathological regression, since a loaded test machine easily doubles it.
	t.check(mean_us < 4000, "the live reading stays cheap (mean %d us)" % mean_us)
	_done(c)


func test_the_trace_turns_the_school_colour_while_drawing() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var gold := Color.hex((Tuning.i("trace.color_hex") << 8) | 0xff)
	var fire := Caster.school_color("fire")
	var seen := {"early": Color.BLACK, "mid": Color.BLACK, "mid_u": -1.0}
	var st := stroke_for("M", "bolt", 0.3, 0.4, {"speed": 0.9})
	await _play(st, func(u: float) -> void:
		var tr: WandTrace = c.caster.trace
		if tr == null:
			return
		if u > 0.05 and u < 0.12 and seen["early"] == Color.BLACK:
			seen["early"] = tr.part_color(0)
		if c.caster.drawing and tr.part_color(0).is_equal_approx(fire) and float(seen["mid_u"]) < 0.0:
			seen["mid_u"] = u
			seen["mid"] = tr.part_color(0))
	t.check((seen["early"] as Color).is_equal_approx(gold), "white-gold at the start of the M (%s)" % seen["early"])
	t.check(float(seen["mid_u"]) > 0.0 and float(seen["mid_u"]) < 0.97, "the trace is fire's orange while still drawn, before the release (at %.0f%% of the stroke)" % (float(seen["mid_u"]) * 100.0))
	var tr2: WandTrace = c.caster.last_trace
	t.check(is_instance_valid(tr2) and tr2.get_parent() == c.wizards[0].get_parent() and tr2.core.layers == 1, "the trace is in the world: the foe sees the same colour")
	# A chain: wave, comma, M (water then fire: Steam): two parts, blue then orange, the comma blinking.
	var flashed := {"k": 0.0, "blue": false, "orange": false}
	var water := Caster.school_color("water")
	var chain := stroke_for("wave", "bolt", 0.25, 0.4, {"symbols": ["wave", "M"]})
	await _frames(40)
	await _play(chain, func(_u: float) -> void:
		var tr: WandTrace = c.caster.trace
		if tr == null:
			return
		flashed["k"] = maxf(float(flashed["k"]), tr.flash_k)
		if tr.part_count() >= 1 and tr.part_color(0).is_equal_approx(water):
			flashed["blue"] = true
		if tr.part_count() >= 2 and tr.part_color(0).is_equal_approx(water) and tr.part_color(1).is_equal_approx(fire):
			flashed["orange"] = true)
	await _frames(10)
	t.check(float(flashed["k"]) > 0.5, "the line blinks at the comma (%.2f)" % flashed["k"])
	t.check(bool(flashed["blue"]), "the wave turns water's blue while drawn")
	t.check(bool(flashed["orange"]), "and the M after the comma fire's orange, the wave staying blue")
	var ev: CastEvent = cs.last_event
	t.check(ev != null and ev.spec.subject == "water" and ev.spec.payload == "fire" and ev.spec.combo == "Steam" and ev.spec.name == "Steam Lance", "wave, M, flick casts a Steam Lance (%s)" % (ev.spec.name if ev != null else "nothing"))
	_done(c)


func test_the_release_shows_the_flash_and_the_name_in_the_players_language() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	cs.language = "ru"
	var st := stroke_for("M", "bolt", 0.45, 0.4)
	await _play(st)
	await _frames(2)
	var flash: CastFlash = null
	var label: SpellLabel = null
	for n in c.wizards[0].get_parent().get_children():
		if n is CastFlash:
			flash = n
		elif n is SpellLabel:
			label = n
	var ev: CastEvent = cs.last_event
	t.check(ev != null and ev.spec.name == "Great Fire Lance", "a large M flicked: Great Fire Lance (%s)" % (ev.spec.name if ev else "-"))
	t.check(flash != null and flash.color.is_equal_approx(Caster.school_color("fire")) and flash.global_position.distance_to(ev.tip) < 0.3, "a flash at the wand's tip in fire's colour")
	t.check(flash != null and flash.get_children().all(func(n: Node) -> bool: return not (n is CollisionObject3D)), "the placeholder has no body (no damage)")
	t.check(label != null and label.text == "Великое огненное копьё" and ev.name_local == label.text, "the name above him in the player's language (%s)" % (label.text if label else "-"))
	t.check(label != null and label.global_position.y > c.wizards[0].f.head.global_position.y + 0.3, "over his head")
	t.check(label != null and OrdanFonts.covers(label.font, label.text), "its face draws every letter")
	if flash != null:
		var other := CastFlash.spawn(c, ev.tip, Color.BLUE, 0, ev.aim_dir)
		t.check(flash.core.mesh == other.core.mesh and flash.sparks.mesh == other.sparks.mesh,
			"simultaneous flashes reuse the same geometry")
		var before := flash._core_mat.albedo_color
		other._pose(Tuning.f("cast_fx.flash_s"))
		t.check(flash._core_mat.albedo_color == before and other._core_mat.albedo_color.a < before.a,
			"each spell keeps an independent colour and fade")
		other.queue_free()
	await _frames(int((Tuning.f("name_label.show_s") + 0.3) * 120.0))
	t.check(not is_instance_valid(flash) and not is_instance_valid(label), "both gone after name_label.show_s")
	# Japanese and Thai too (the face's CJK and Thai fallbacks)
	for code: String in ["ja", "th", "ko", "zh_CN"]:
		var nm := SpellNames.of(ev.spec, code)
		t.check(OrdanFonts.covers(OrdanFonts.name_font(code), nm), "%s: the face draws '%s'" % [code, nm])
	_done(c)


func test_a_cancelled_stroke_casts_nothing() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var n := cs.events.size()
	var st := stroke_for("M", "bolt", 0.3, 0.4)
	await _button(MOUSE_BUTTON_LEFT, true)
	for i in 40:
		_motion(st.points[i + 1] - st.points[i])
		await _frames(1)
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _frames(10)
	t.check(cs.events.size() == n and not c.caster.drawing, "the middle button drops the stroke: no spell")
	_done(c)


## The cast of a sequence of strokes, as numbers and names.
func _cast_all(strokes: Array) -> Array:
	var c := _court()
	await _frames(60)
	c.casting.show_placeholder = false
	var out := []
	for st: Stroke in strokes:
		await _play(st)
		await _frames(20)
		var ev: CastEvent = c.casting.last_event
		out.append(JSON.stringify(ev.spec.to_dict()) + "|" + JSON.stringify(ev.result.to_dict()) + "|" + ev.spec.name)
	_done(c)
	await _frames(5)
	return out


func test_the_same_strokes_cast_the_same_spells() -> void:
	var strokes := [stroke_for("M", "bolt", 0.45), stroke_for("wave", "wall", 0.25), stroke_for("square", "rune", 0.25),
		stroke_for("wave", "bolt", 0.25, 0.4, {"symbols": ["wave", "M"]})]
	var a: Array = await _cast_all(strokes)
	var b: Array = await _cast_all(strokes)
	t.check(a.size() == 4 and a == b, "two courtyards, the same four strokes: the same SpellSpecs and readings")
	var c2: Array = await _cast_all([stroke_for("M", "bolt", 0.45)])
	t.check(c2.size() == 1 and c2[0] == a[0], "and the first again alone: the same spell")
