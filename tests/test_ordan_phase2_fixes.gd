extends Node
## Phase 2's verifier findings, fixed and held (every stroke DRAWN through the real input path into CasterInput):
## - an Echo shows its glyph in the world for casting.echo_preview_s before it goes out (DESIGN "מהירות בלי לאבד את
##   הקסם": "לפני שהוא יוצא, הסמל המקורי מופיע מעל השרביט ל-0.3 שניות, כדי שהיריב יקרא אותו");
## - a cancel right after the press (nothing drawn yet) costs no mana, only the cancel's focus;
## - a new name replaces his last one, and a new stroke takes the old name away (no stale name over a cancel);
## - the live trace colour reads only the symbols he may cast (the MVP's), never a school he cannot cast;
## - a ringing head blurs the line ("מכה בראש: הקו מטושטש");
## - mana reads at the wand's tip ("המאנה נראית כזוהר בקצה השרביט").

var t


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	c.casting.show_placeholder = true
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

func _key(code: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	await _frames(1)

func _motion(rel_vp: Vector2) -> void:
	if rel_vp.length_squared() < 1e-10:
		return
	var ev := InputEventMouseMotion.new()
	ev.relative = rel_vp * _win_k()
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)

## A stroke drawn through the real input with `button` (the wand's hand), each sample in the frame its time falls in.
## `upto` < 1: stop drawing at that share of the samples and leave the button down (a cancel follows).
func _play(st: Stroke, button := MOUSE_BUTTON_LEFT, upto := 1.0) -> void:
	await _button(button, true)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var last_i := int(float(st.size() - 1) * upto)
	var i := 1
	var fr := 0
	while true:
		fr += 1
		var tt := float(fr) / 120.0
		while i <= last_i and i < st.size() and st.times[i] <= tt:
			_motion(st.points[i] - st.points[i - 1])
			i += 1
		await _frames(1)
		if upto < 1.0 and i > last_i:
			return
		if tt >= end_t and i >= st.size():
			break
	await _button(button, false)

## A player's stroke for `symbol` ending in `ending`, from the hand model seeded `seed_v` (noise 0.4 a clean hand, 2.8 a
## crooked one), sized as a share of this screen's height (headless: 1600 x 1600).
func stroke(symbol: String, ending: String, size: float, noise: float, seed_v: int, extra := {}) -> Stroke:
	var syn := StrokeSynth.new(seed_v)
	var spec := {"symbol": symbol, "ending": ending, "noise": noise, "size": size, "events": true, "hz": 120,
		"screen": get_viewport().get_visible_rect().size}
	spec.merge(extra, true)
	return syn.draw(spec)

func clean(symbol: String, ending := "bolt") -> Stroke:
	return stroke(symbol, ending, 0.25, 0.4, hash(symbol + ending) & 0xffff)

func _cast(c: Courtyard, st: Stroke, button := MOUSE_BUTTON_LEFT) -> CastEvent:
	var n := c.casting.events.size()
	await _play(st, button)
	await _frames(2)
	if c.casting.events.size() == n + 1:
		return c.casting.last_event
	return null


func _near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps

func _col_near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03

func _labels(c: Courtyard) -> Array:
	return c.wizards[0].get_parent().get_children().filter(func(n: Node) -> bool: return n is SpellLabel and not n.is_queued_for_deletion())

func _traces(c: Courtyard) -> Array:
	return c.wizards[0].get_parent().get_children().filter(func(n: Node) -> bool: return n is WandTrace and not n.is_queued_for_deletion())


func test_an_echo_shows_its_glyph_before_it_goes_out() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var out: Array = []
	cs.cast.connect(func(ev: CastEvent) -> void: out.append([ev, cs.clock]))
	var ev := await _cast(c, clean("M"))
	t.check(ev != null and out.size() == 1 and out[0][0] == ev, "a Fire Lance goes out at its release")
	await _frames(30)
	var n := cs.events.size()
	var traces0 := _traces(c).size()
	await _button(MOUSE_BUTTON_LEFT, true)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	var echo: CastEvent = cs.last_event if cs.events.size() == n + 1 else null
	t.check(echo != null and echo.result.echo, "the tap is an Echo, paid and recorded at the tap")
	t.check(out.size() == 1 and cs.echo_pending(), "it has not gone out yet")
	var shown := _traces(c).filter(func(tr: WandTrace) -> bool: return not tr.released and tr.pts.size() > 10)
	t.check(_traces(c).size() > traces0 and shown.size() == 1 and _col_near((shown[0] as WandTrace).part_color(0), Caster.school_color("fire")), "the repeated M shows in the world in fire's colour, where the foe reads it")
	# a second tap while it shows: no Echo twice
	await _button(MOUSE_BUTTON_LEFT, true)
	await _button(MOUSE_BUTTON_LEFT, false)
	var waited := 0
	while out.size() < 2 and waited < 120:
		await get_tree().physics_frame
		waited += 1
	t.check(out.size() == 2 and out[1][0] == echo, "then it goes out")
	if echo != null and out.size() == 2:
		var dt: float = float(out[1][1]) - echo.time
		t.check(_near(dt, Tuning.f("casting.echo_preview_s"), 0.03) and _near(echo.out_time - echo.time, Tuning.f("casting.echo_preview_s"), 1e-4), "after casting.echo_preview_s (%.3f s)" % dt)
		t.check(echo.spec.subject == "fire" and _near(echo.spec.power, ev.spec.power * 0.6, 0.02) if ev != null else false, "at 60%% of the power (%.2f of %.2f)" % [echo.spec.power, ev.spec.power if ev != null else 0.0])
	t.check(shown.size() == 1 and is_instance_valid(shown[0]) and (shown[0] as WandTrace).released, "the shown glyph fades as it goes out")
	await _frames(10)
	t.check(out.size() == 2, "the second tap during the preview did not cast")
	_done(c)


func test_a_cancel_right_after_the_press_costs_no_mana() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var p := cs.pool
	await _cast(c, stroke("M", "bolt", 0.4, 0.4, 4747))
	await _frames(60)
	p.mana = Tuning.f("mana.max")
	p.focus = Tuning.f("focus.max")
	await _button(MOUSE_BUTTON_LEFT, true)
	await _frames(3)
	var m0 := p.mana
	var f0 := p.focus
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	t.check(cs.last_cancel.get("estimate") == null and _near(m0 - p.mana, 0.0, 1e-3), "nothing drawn: no mana (%.2f)" % (m0 - p.mana))
	t.check(_near(float(cs.last_cancel.get("focus_cost", 0.0)), Tuning.f("casting.cancel_focus_cost"), 1e-3) and f0 > p.focus, "every cancel costs focus (%.1f)" % float(cs.last_cancel.get("focus_cost", 0.0)))
	# a real feint still pays 70% of what was drawn
	p.mana = Tuning.f("mana.max")
	await _play(clean("wave", "wall"), MOUSE_BUTTON_LEFT, 0.7)
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	var est: SpellSpec = cs.last_cancel.get("estimate")
	t.check(est != null and float(cs.last_cancel["mana_lost"]) > 0.0 and _near(float(cs.last_cancel["mana_lost"]), est.mana_cost * (1.0 - Tuning.f("casting.cancel_mana_refund")), 0.05), "a wave drawn and cancelled pays 70%% of its price")
	_done(c)


func test_one_name_over_his_hat_and_it_steps_back_while_he_draws_again() -> void:
	var c := _court()
	await _frames(60)
	await _cast(c, clean("M"))
	await _frames(10)
	await _cast(c, clean("wave", "wall"))
	await _frames(2)
	var ls := _labels(c)
	t.check(ls.size() == 1 and (ls[0] as SpellLabel).text == c.casting.last_event.name_local, "two casts: one name, the last (%d)" % ls.size())
	await _play(clean("triangle"), MOUSE_BUTTON_LEFT, 0.5)
	await _frames(1)
	ls = _labels(c)
	t.check(ls.is_empty() or (ls.size() == 1 and (ls[0] as SpellLabel).dimmed), "the last name steps back while he draws again")
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	t.check(_labels(c).all(func(l: Node) -> bool: return (l as SpellLabel).text == c.casting.last_event.name_local), "a cancel shows no new name")
	_done(c)


func test_the_live_colour_reads_only_the_symbols_he_may_cast() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var mvp: Array = []
	for sym: String in Caster.mvp_symbols():
		mvp.append(GlyphBank.school_of(sym))
	var seen := {}
	cs.live_read.connect(func(_p: int, r: Dictionary) -> void: seen[String(r.get("school", ""))] = true)
	# glyphs of schools outside the MVP (levitation's omega, metal's horseshoe: they led the live read before) and clean MVP ones
	var non_mvp: Array = []
	for sym: String in GlyphBank.launch_symbols():
		if not Caster.mvp_symbols().has(sym):
			non_mvp.append(sym)
	for sym: String in non_mvp.slice(0, 4) + ["M", "wave", "C"]:
		cs.pool.mana = Tuning.f("mana.max")
		await _cast(c, stroke(sym, "bolt", 0.3, 0.4, 3300 + sym.length()))
		await _frames(10)
	var bad := seen.keys().filter(func(s: String) -> bool: return s != "" and not mvp.has(s))
	t.check(cs.live_reads > 10 and bad.is_empty(), "%d live reads, schools %s: none outside the MVP %s" % [cs.live_reads, str(seen.keys()), str(bad)])
	_done(c)


func test_a_ringing_head_blurs_the_line() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	await _play(clean("M"), MOUSE_BUTTON_LEFT, 0.6)
	var tr: WandTrace = c.caster.trace
	t.check(is_instance_valid(tr) and is_zero_approx(tr.blur), "a sound head draws a sharp line")
	await _button(MOUSE_BUTTON_LEFT, false)
	await _frames(30)
	cs.head_hit_until = cs.clock + Tuning.f("injury.head_hit_s")
	await _play(clean("M"), MOUSE_BUTTON_LEFT, 0.6)
	tr = c.caster.trace
	t.check(is_instance_valid(tr) and is_equal_approx(tr.blur, 1.0), "while the head rings the line is blurred")
	if is_instance_valid(tr) and tr.core != null and tr.core.mesh != null:
		var ab := tr.core.mesh.get_aabb()
		t.check(ab.size.length() > 0.0, "and still drawn")
	await _button(MOUSE_BUTTON_LEFT, false)
	_done(c)


func test_mana_reads_at_the_wand_tip() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var w: Wizard = c.wizards[0]
	cs.pool.mana = Tuning.f("mana.max")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var full: float = w.mana_glow
	cs.pool.mana = 0.25 * Tuning.f("mana.max")
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(_near(full, 1.0, 0.02) and _near(w.mana_glow, 0.25, 0.02), "the wand-tip glow follows his mana (%.2f full, %.2f at a quarter)" % [full, w.mana_glow])
	_done(c)
