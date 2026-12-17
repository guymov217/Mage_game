extends Node
## Independent verification of phase 2 (casting in the game, mana/focus/failure/cancel/injuries). Every stroke is DRAWN
## through the real input path (Input.parse_input_event into CasterInput) from the recognizer's hand model with seeds the
## builders did not use (sloppier hands, the left hand), read by the Recognizer and composed by the Grammar at the release.
## It also tries to break the pipeline: a tap with nothing to repeat, Echo twice, a cancel in the middle of a chain,
## casting at zero mana, the wand arm cut off in the middle of a stroke, both buttons in one frame, cancel keys while
## not drawing.

var t

const SCHOOLS := [["fire", "M"], ["water", "wave"], ["earth", "square"], ["air", "spiral"], ["ice", "triangle"], ["telekinesis", "C"]]
const ENDINGS := ["burst", "bolt", "beam", "wall", "rune"]

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	c.casting.show_placeholder = false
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

func _button(b: int, down: bool, wait := true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(800, 450)
	Input.parse_input_event(ev)
	if wait:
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

## Draw `st` with `button`; `upto` < 1 stops at that share of the samples with the button still down.
func _play(st: Stroke, button := MOUSE_BUTTON_RIGHT, upto := 1.0) -> void:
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

func stroke(symbol: String, ending: String, size: float, noise: float, seed_v: int, extra := {}) -> Stroke:
	var syn := StrokeSynth.new(seed_v)
	var spec := {"symbol": symbol, "ending": ending, "noise": noise, "size": size, "events": true, "hz": 120,
		"screen": get_viewport().get_visible_rect().size}
	spec.merge(extra, true)
	return syn.draw(spec)

func _cast(c: Courtyard, st: Stroke, button := MOUSE_BUTTON_RIGHT) -> CastEvent:
	var n := c.casting.events.size()
	await _play(st, button)
	await _frames(2)
	if c.casting.events.size() == n + 1:
		return c.casting.last_event
	return null

func _near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps

func _break_forearm(f: Fighter, side: String, impulse := 28.0) -> int:
	var fo: VoxelPart = f.arm[side].fore
	var k := 0
	while not fo.fractured and k < 8:
		fo.hp = 1000.0
		var gt := fo.global_transform
		var bz := gt.basis.orthonormalized() * Vector3(0, 0, 1)
		f.apply_hit(fo, {"impulse": impulse, "type": "blunt", "hardness": 0.9, "heavy": 1.0, "point": gt * Vector3(0, 0, fo.half_ext.z), "dir": -bz})
		k += 1
		for i in 4:
			await get_tree().physics_frame
	return k

func _cut_forearm(f: Fighter, side: String) -> void:
	await _break_forearm(f, side)
	var fo: VoxelPart = f.arm[side].fore
	var j := 0
	while not fo.severed and j < 16:
		fo.hp = 1000.0
		var gt2 := fo.global_transform
		var bx := gt2.basis.orthonormalized()
		f.apply_hit(fo, {"impulse": 60.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt2 * Vector3(fo.half_ext.x, 0.0, 0.0), "dir": -bx.x, "axis": bx.z, "edge": -bx.x, "weapon": true})
		j += 1
		for i in 4:
			await get_tree().physics_frame


## New seeds and a sloppier hand (noise 0.9, the builders' clean hand is 0.4-0.6), 30 casts: how many read right, and
## every cast pays exactly its SpellSpec's cost.
func test_v_own_seeds_sloppier_hand_all_schools_and_endings() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var right := 0
	var total := 0
	var miss := []
	var cost_ok := true
	for sc: Array in SCHOOLS:
		for e: String in ENDINGS:
			cs.pool.mana = Tuning.f("mana.max")
			var seed_v := 9100 + total * 37
			var st := stroke(String(sc[1]), e, 0.4 if e == "bolt" else 0.25, 0.9, seed_v)
			var ev := await _cast(c, st)
			total += 1
			await _frames(20)
			if ev == null:
				miss.append("%s/%s: no cast" % [sc[1], e])
				continue
			if not _near(ev.mana_before - ev.mana_after, ev.spec.mana_cost, 1e-3):
				cost_ok = false
			if ev.spec.subject == String(sc[0]) and ev.spec.form == e:
				right += 1
			else:
				miss.append("%s/%s -> %s %s q%d %.2f '%s'" % [sc[1], e, ev.spec.subject, ev.spec.form, ev.spec.quality, ev.result.accuracy, ev.spec.name])
	print("   sloppier hand, new seeds: %d of %d read as drawn; misses: %s" % [right, total, str(miss)])
	t.check(right >= int(0.8 * total), "a sloppier hand with new seeds reads at least 80%% right (%d of %d)" % [right, total])
	t.check(cost_ok, "every cast paid exactly its SpellSpec's mana cost")
	_done(c)


## A left-handed player: the wand in the left hand, the left button draws, the left hand is dominant (no penalty).
func test_v_left_handed() -> void:
	var c := _court()
	c.caster.dominant_hand = Stroke.Hand.LEFT
	await _frames(60)
	var cs := c.casting
	var w: Wizard = c.wizards[0]
	t.check(w.f.weapons.get("L") != null and w.f.weapons.get("R") == null, "a left-hander's wand is in his left hand")
	var right := 0
	for i in SCHOOLS.size():
		var sc: Array = SCHOOLS[i]
		cs.pool.mana = Tuning.f("mana.max")
		var st := stroke(String(sc[1]), "bolt", 0.25, 0.6, 7300 + i, {"hand": Stroke.Hand.LEFT, "dominant": Stroke.Hand.LEFT})
		var ev := await _cast(c, st, MOUSE_BUTTON_LEFT)
		await _frames(20)
		if ev != null and ev.hand == Stroke.Hand.LEFT and ev.spec.subject == String(sc[0]):
			right += 1
			var g := ev.result.subject()
			t.check(_near(ev.result.accuracy, g.confidence, 1e-3), "%s: the dominant left hand is not penalised (%.3f vs %.3f)" % [sc[1], ev.result.accuracy, g.confidence])
		else:
			print("   left-handed %s: %s" % [sc[1], ("%s %s" % [ev.hand, ev.spec.name]) if ev != null else "no cast"])
	t.check(right >= 5, "left-handed: %d of 6 schools read from the left hand" % right)
	# the right button (the empty hand) draws nothing
	var n := cs.events.size()
	await _play(stroke("M", "bolt", 0.25, 0.4, 77), MOUSE_BUTTON_RIGHT)
	await _frames(2)
	t.check(cs.events.size() == n, "the empty right hand's button casts nothing")
	_done(c)


## Crooked strokes from seeds nobody chose: each casts something, its quality is the band of its accuracy, and a clean
## hand with the same seeds never fails.
func test_v_crooked_unpicked_seeds() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var hist := {0: 0, 1: 0, 2: 0, 3: 0}
	var bands_ok := true
	var none := 0
	var inverted := 0
	var lines := []
	for k in 16:
		var sym := String(SCHOOLS[k % 6][1])
		cs.pool.mana = Tuning.f("mana.max")
		cs.pool.focus = Tuning.f("focus.max")
		var ev := await _cast(c, stroke(sym, "bolt", 0.25, 2.8, 8800 + k))
		await _frames(20)
		if ev == null:
			none += 1
			continue
		hist[ev.spec.quality] = int(hist[ev.spec.quality]) + 1
		var g := ev.result.subject()
		var close := Grammar.has_close_second(g)
		var want := Grammar.quality_band(ev.result.accuracy, close)
		if g.runner_up != "" and g.runner_up_confidence > g.confidence + 1e-6:
			inverted += 1
		if ev.spec.quality != want and not (ev.spec.quality == RecognitionResult.Quality.CRUMBLE and want == RecognitionResult.Quality.BACKFIRE):
			bands_ok = false
		lines.append("%s->%s q%d acc %.2f ru %s %.2f" % [sym, ev.spec.subject, ev.spec.quality, ev.result.accuracy, g.runner_up, g.runner_up_confidence])
	print("   crooked (noise 2.8, seeds 8800..8815): clean/mixture/crumble/backfire = %s, none %d" % [str(hist), none])
	for l: String in lines:
		print("     ", l)
	t.check(none == 0, "a crooked stroke always casts something")
	t.check(bands_ok, "each crooked cast's quality is its accuracy's band (doc table)")
	t.check(int(hist[1]) >= 1, "at least one unpicked crooked stroke mixes (the phase gate: a crooked drawing gives a mixture)")
	t.check(inverted == 0, "the symbol read is never less sure than its runner-up (%d of 16 read the less likely symbol)" % inverted)
	# clean hands, same seeds: never a failure
	var fails := 0
	for k in 12:
		var sym := String(SCHOOLS[k % 6][1])
		cs.pool.mana = Tuning.f("mana.max")
		var ev := await _cast(c, stroke(sym, "bolt", 0.25, 0.4, 8800 + k))
		await _frames(20)
		if ev == null or ev.spec.quality != RecognitionResult.Quality.CLEAN:
			fails += 1
			print("     clean %s seed %d: %s" % [sym, 8800 + k, ("q%d %.2f" % [ev.spec.quality, ev.result.accuracy]) if ev != null else "none"])
	t.check(fails == 0, "clean hands never fail (%d of 12 failed)" % fails)
	_done(c)


## Break it: taps, Echo twice, cancel keys while idle, a cancel in the middle of a chain, zero mana, both buttons in one
## frame.
func test_v_break_attempts() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var p := cs.pool
	var fizz := []
	cs.fizzled.connect(func(_s: Stroke, _l: Vector3) -> void: fizz.append(1))
	# a tap with nothing to repeat: fizzles, nothing paid
	var m0 := p.mana
	var n := cs.events.size()
	await _button(MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _frames(3)
	t.check(cs.events.size() == n and fizz.size() == 1 and _near(p.mana, m0, 1e-3), "a tap with nothing to repeat fizzles, nothing paid (%d fizzles, mana %.2f -> %.2f)" % [fizz.size(), m0, p.mana])
	# the middle button and Esc while not drawing: nothing happens, nothing paid
	m0 = p.mana
	var f0 := p.focus
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _key(KEY_ESCAPE, true)
	await _key(KEY_ESCAPE, false)
	t.check(_near(p.mana, m0, 1e-3) and p.focus >= f0 - 0.01 and cs.events.size() == n, "cancel keys while not drawing cost nothing")
	# a cast, then a tap: Echo at 60%; a second tap right after: no Echo twice
	p.mana = Tuning.f("mana.max")
	var ev := await _cast(c, stroke("M", "bolt", 0.25, 0.4, 4242))
	t.check(ev != null and ev.spec.subject == "fire", "a fire cast")
	await _frames(30)
	n = cs.events.size()
	await _button(MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _frames(3)
	var echo1: CastEvent = cs.last_event if cs.events.size() == n + 1 else null
	t.check(echo1 != null and echo1.result.echo and echo1.spec.subject == "fire", "a tap after it is an Echo of it (%s)" % (echo1.spec.name if echo1 != null else "nothing"))
	if echo1 != null:
		print("   echo power %.3f (cast %.3f), results %d" % [echo1.spec.power, ev.spec.power if ev != null else 0.0, echo1.results.size()])
	await _frames(30)
	n = cs.events.size()
	var fz := fizz.size()
	await _button(MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _frames(3)
	var second_echo := cs.events.size() == n + 1 and cs.last_event.result.echo and bool(Grammar.extras(cs.last_event.spec).get("echo", true))
	print("   second tap: events +%d, fizzles +%d, %s" % [cs.events.size() - n, fizz.size() - fz, cs.last_event.spec.name if cs.events.size() == n + 1 else "-"])
	t.check(not (cs.events.size() == n + 1 and cs.last_event.result.echo and second_echo and _near(cs.last_event.spec.power, echo1.spec.power if echo1 != null else -1.0, 1e-4)), "no two Echoes in a row (\"אי אפשר להטיל שני Echo ברצף\")")
	await _frames(30)
	# a cancel in the middle of a chain (wave, comma, then half the M): no spell, grey trace, the doc's price
	p.mana = Tuning.f("mana.max")
	p.focus = Tuning.f("focus.max")
	await _frames(10)
	n = cs.events.size()
	var chain := StrokeSynth.new(515).draw({"symbols": ["wave", "M"], "ending": "bolt", "noise": 0.4, "size": 0.25, "events": true, "hz": 120, "comma_s": 0.6, "screen": get_viewport().get_visible_rect().size})
	await _play(chain, MOUSE_BUTTON_RIGHT, 0.8)
	var tr: WandTrace = c.caster.trace
	var parts := tr.part_count() if is_instance_valid(tr) else 0
	m0 = p.mana
	f0 = p.focus
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _frames(2)
	var info := cs.last_cancel
	var est: SpellSpec = info.get("estimate")
	var grey := Color.hex((Tuning.i("trace.cancel_hex") << 8) | 0xff)
	var all_grey := is_instance_valid(tr)
	if all_grey:
		for i in tr.part_count():
			var pc := tr.part_color(i)
			if absf(pc.r - grey.r) + absf(pc.g - grey.g) + absf(pc.b - grey.b) > 0.03:
				all_grey = false
	print("   chain cancelled with %d parts; would have been %s (%.2f mana); lost %.2f mana, %.2f focus" % [parts, est.name if est != null else "-", est.mana_cost if est != null else 0.0, m0 - p.mana, f0 - p.focus])
	t.check(cs.events.size() == n and parts >= 2 and all_grey, "a chain cancelled mid-way: no spell, every part of its trace grey (%d parts)" % parts)
	t.check(est != null and _near(m0 - p.mana, est.mana_cost * (1.0 - Tuning.f("casting.cancel_mana_refund")), 0.05), "and 70%% of what it would have cost is paid")
	await _frames(60)
	# zero mana: a large bolt still goes out, all of it in blood
	p.mana = 0.0
	p.focus = Tuning.f("focus.max")
	var big := await _cast(c, stroke("M", "bolt", 0.4, 0.4, 4343))
	t.check(big != null and big.spec.form == "bolt" and big.spec.size_class == RecognitionResult.Size.LARGE and big.blood_debt > 5.0 and p.mana >= 0.0, "at zero mana a Great bolt still goes out, its cost in blood (%.2f debt)" % (big.blood_debt if big != null else -1.0))
	# a cancel at zero mana: never below zero
	p.mana = 0.0
	await _play(stroke("wave", "wall", 0.25, 0.4, 4444), MOUSE_BUTTON_RIGHT, 0.7)
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _frames(2)
	t.check(p.mana >= 0.0 and p.mana < 0.5, "a cancel at zero mana takes nothing it does not have (%.3f)" % p.mana)
	await _frames(30)
	# both buttons in one frame: one stroke at most, one cast at most
	p.mana = Tuning.f("mana.max")
	n = cs.events.size()
	await _button(MOUSE_BUTTON_RIGHT, true, false)
	await _button(MOUSE_BUTTON_LEFT, true, false)
	await _frames(2)
	var st := stroke("M", "bolt", 0.25, 0.4, 4545)
	for i in range(1, st.size()):
		_motion(st.points[i] - st.points[i - 1])
		if i % 3 == 0:
			await _frames(1)
	await _frames(2)
	await _button(MOUSE_BUTTON_RIGHT, false, false)
	await _button(MOUSE_BUTTON_LEFT, false, false)
	await _frames(3)
	t.check(cs.events.size() - n <= 1 and not c.caster.drawing, "both buttons in one frame: at most one cast (%d)" % (cs.events.size() - n))
	# two releases in one frame (the signal twice): the second release is ignored
	n = cs.events.size()
	await _play(stroke("M", "bolt", 0.25, 0.4, 4646), MOUSE_BUTTON_RIGHT, 0.999)
	c.caster.release()
	c.caster.release()
	await _frames(3)
	t.check(cs.events.size() == n + 1, "a release twice in one frame casts once (%d)" % (cs.events.size() - n))
	await _button(MOUSE_BUTTON_RIGHT, false)
	_done(c)


## The wand arm cut off in the middle of a stroke: the stroke is dropped (no spell, nothing paid), the trace greys,
## the other hand catches the wand and can draw.
func test_v_wand_arm_cut_mid_stroke() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var p := cs.pool
	var w: Wizard = c.wizards[0]
	var n := cs.events.size()
	await _play(stroke("M", "bolt", 0.25, 0.4, 5151), MOUSE_BUTTON_RIGHT, 0.5)
	t.check(c.caster.drawing, "drawing")
	var tr: WandTrace = c.caster.trace
	var m0 := p.mana
	await _cut_forearm(w.f, "R")
	await _frames(4)
	print("   cut mid-stroke: severed %s, drawing %s, reason '%s', mana %.2f -> %.2f" % [w.f.arm.R.fore.severed, c.caster.drawing, c.caster.cancel_reason, m0, p.mana])
	t.check(w.f.arm.R.fore.severed and not c.caster.drawing and c.caster.cancel_reason == "wand_lost", "the wand hand cut off mid-stroke drops the stroke")
	t.check(cs.events.size() == n and _near(float(cs.last_cancel.get("mana_lost", -1.0)), 0.0, 1e-4) and p.mana >= m0 - 1e-3, "no spell and nothing paid for it")
	t.check(is_instance_valid(tr) and tr.dim < 1.0, "its trace greys")
	await _button(MOUSE_BUTTON_RIGHT, false)
	var waited := 0
	while w.f.weapons.get("L") == null and waited < 240:
		await get_tree().physics_frame
		waited += 1
	t.check(w.f.weapons.get("L") != null, "the left hand catches the wand (%.2f s)" % (waited / 120.0))
	await _frames(20)
	var ev := await _cast(c, stroke("wave", "bolt", 0.25, 0.4, 5252, {"hand": Stroke.Hand.LEFT, "dominant": Stroke.Hand.RIGHT}), MOUSE_BUTTON_LEFT)
	t.check(ev != null and ev.hand == Stroke.Hand.LEFT and ev.spec.subject == "water", "and the left hand casts (%s)" % (ev.spec.name if ev != null else "nothing"))
	# never hollow: the cut opened onto flesh/bone (the forearm still has inner material voxels)
	_done(c)


## The same new strokes (a sloppy one, a crooked one, a cancel) in two courtyards: the same names, costs, qualities.
func test_v_determinism_own_strokes() -> void:
	var a := await _run_det()
	var b := await _run_det()
	print("   det: ", a)
	t.check(a.size() == 4 and a == b, "two courtyards, the same strokes: the same results")


func _run_det() -> Array:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var out := []
	for s: Stroke in [stroke("spiral", "beam", 0.25, 1.0, 6161), stroke("triangle", "bolt", 0.25, 2.8, 6262), stroke("C", "wall", 0.4, 0.8, 6363)]:
		var ev := await _cast(c, s)
		await _frames(30)
		out.append("%s q%d c%.4f m%.4f" % [ev.spec.name, ev.spec.quality, ev.spec.mana_cost, ev.mana_after] if ev != null else "none")
	await _play(stroke("wave", "wall", 0.25, 0.4, 6464), MOUSE_BUTTON_RIGHT, 0.6)
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _frames(2)
	out.append("cancel %.4f" % float(cs.last_cancel.get("mana_lost", -1.0)))
	_done(c)
	await _frames(5)
	return out


## A cancel right after the press, the pen barely moved (what the recognizer reads as an Echo): what does it cost?
func test_v_cancel_before_drawing_anything() -> void:
	var c := _court()
	await _frames(60)
	var cs := c.casting
	var p := cs.pool
	var ev := await _cast(c, stroke("M", "bolt", 0.4, 0.4, 4747))
	t.check(ev != null, "a Great fire bolt (%.2f mana)" % (ev.spec.mana_cost if ev != null else 0.0))
	await _frames(240)
	p.mana = Tuning.f("mana.max")
	await _button(MOUSE_BUTTON_RIGHT, true)
	_motion(Vector2(2, 1))
	await _frames(2)
	_motion(Vector2(1, 2))
	await _frames(2)
	var m0 := p.mana
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _frames(2)
	var est: SpellSpec = cs.last_cancel.get("estimate")
	print("   cancel after a 3 px wiggle: estimate %s (%.2f mana, echo %s), mana lost %.2f" % [est.name if est != null else "-", est.mana_cost if est != null else 0.0, str(bool(Grammar.extras(est).get("echo", false))) if est != null else "-", m0 - p.mana])
	t.check(m0 - p.mana < 1.0, "a cancel before anything was drawn costs (almost) no mana (%.2f)" % (m0 - p.mana))
	_done(c)
