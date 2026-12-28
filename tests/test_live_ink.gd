extends Node
## Preview before release. Send motion through the real viewport and read the
## actual ribbon, including the case where a frame missed the last movement.
var t


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _button(down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = get_viewport().get_visible_rect().size * 0.5
	ev.pressed = down
	get_viewport().push_input(ev,true)


func _glyph(id: String, span: float) -> void:
	var points := GlyphBank.canonical_path(Grammar.school(id).symbol)
	var h := get_viewport().get_visible_rect().size.y
	for i in range(1,points.size()):
		await get_tree().physics_frame
		var ev := InputEventMouseMotion.new()
		ev.relative = (points[i]-points[i-1])*span*h
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(ev,true)


func _open() -> Courtyard:
	var c := Courtyard.open(self,true)
	c.caster.frame_clock = true
	c.caster.capture_mouse = false
	c.casting.symbols = GlyphShapes.all_symbols()
	c.casting.show_placeholder = false
	await _ticks(60)
	return c


func _close(c: Courtyard) -> void:
	if c.caster.drawing:
		c.caster.cancel("round")
	_button(false)
	c.queue_free()
	await get_tree().process_frame
	Physique.forced = ""


func test_space_can_be_the_first_live_read_even_after_calibration() -> void:
	var rec := Recognizer.new(["M"])
	rec.add_player_template("M",GlyphBank.canonical_path("M"))
	var s := Stroke.new()
	s.screen_size = Vector2(1600,900)
	s.crosshair = s.screen_size*0.5
	var pts := GlyphBank.canonical_path("two_bars")
	for i in pts.size():
		s.add(s.crosshair+(pts[i]-pts[0])*240.0,float(i)/120.0)
	var got := rec.live(s,{"symbols":["M","two_bars"]})
	t.eq(got.school,"space","an academy glyph has ink before any release or estimate")
	t.check(float(got.confidence)>=Tuning.f("casting.color_confidence"),"strong live Space")
	t.check(rec.live(s,{"symbols":["M"]}).school!="space","a warm bank still honours restrictions")


func test_a_wait_before_fire_does_not_displace_the_space_segment() -> void:
	var c := await _open()
	var ci := c.caster
	_button(true)
	var wait := ceili(Tuning.f("casting.comma_pause_s")*Engine.physics_ticks_per_second)+8
	await _ticks(wait)
	var tr := ci.trace
	if not t.check(ci.drawing and is_instance_valid(tr),"pen down"):
		await _close(c)
		return
	t.eq(tr.part_count(),1,"waiting at the crosshair never makes a blank first part")
	await _glyph("fire",0.47)
	await _ticks(wait)
	t.check(ci.drawing and tr.part_count()==2 and tr.part_color(0).is_equal_approx(Caster.school_color("fire")),"orange first shape at pause")
	t.check(ci.cam.overlay.pen_fit<1.0 and ci.cam.overlay._ink_trace==tr,"scaled overlay follows this same ribbon")
	await _glyph("space",0.25)
	await _ticks(ceili(Tuning.f("casting.hold_look_s")*Engine.physics_ticks_per_second)+8)
	t.check(ci.drawing and tr.part_color(0).is_equal_approx(Caster.school_color("fire")) and tr.part_color(1).is_equal_approx(Caster.school_color("space")),"Fire and Space before button-up")
	var reads := c.casting.live_reads
	await _ticks(wait)
	t.check(tr.line_color(tr.pts.size()-1).is_equal_approx(Caster.school_color("space")),"waiting for another shape keeps the last visible tip teal")
	t.eq(c.casting.live_reads,reads,"no repeated search on a still pen")
	t.check(c.casting.events.is_empty(),"no spell paid or launched for a preview")
	ci.cancel("round")
	t.check(ci.cam.overlay._ink_trace==null,"cancel releases scaled ink")
	await _close(c)


func test_a_delayed_preview_recovers_the_single_visible_part_without_releasing() -> void:
	var c := await _open()
	var ci := c.caster
	for school: String in ["fire","space"]:
		# Simulate a delayed render callback. The input and clock continue
		# normally, but the first Caster read sees an already-settled pen.
		c.casting.set_process(false)
		_button(true)
		await _glyph(school,0.26)
		await _ticks(ceili(Tuning.f("casting.comma_pause_s")*Engine.physics_ticks_per_second)+8)
		c.casting.set_process(true)
		for frame in 3:
			await get_tree().process_frame
		var tr := ci.trace
		if t.check(ci.drawing and is_instance_valid(tr),school+" pen still down"):
			t.check(tr.part_color(0).is_equal_approx(Caster.school_color(school)),school+" recovered before release")
			t.check(tr.part_count()==2 and c.casting.part_schools[1].is_empty(),"future glyph remains unclaimed")
			ci.cancel("round")
		_button(false)
		await _ticks(10)
	await _close(c)
