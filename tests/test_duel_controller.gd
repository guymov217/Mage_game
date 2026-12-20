extends "res://tests/duel_a_kit.gd"
## The virtual controller (docs/tech/duel_core.md 4.1, package A): one case per row of the input table, checked in its
## order (bow, hold, ward, drawing, charged, grace, idle): what the wand hand's press and release, the empty hand's,
## the middle button, Esc, J, Shift, Space and the mouse's motion do in each state. The click a frame after an
## auto-fire is consumed (no Echo, no mana), the middle click while charged does nothing, J while charged is blocked;
## a stroke drawn through press / look / unpress is the same CastEvent as through the real mouse; a bot's input
## (human = false) ignores the real mouse.


## What the input and the Caster sent: ward_button downs and ups, dodges, jumps, bows, strokes begun / released /
## cancelled, and the Caster's casts.
func _rec(c: Courtyard) -> Dictionary:
	var ci := c.caster
	var r := {"ward": [], "dodge": 0, "jump": 0, "bow": 0, "began": 0, "released": 0, "cancelled": 0, "cast": []}
	ci.ward_button.connect(func(down: bool) -> void: r.ward.append(down))
	ci.dodge_pressed.connect(func(_d: Vector3) -> void: r.dodge += 1)
	ci.jump_pressed.connect(func() -> void: r.jump += 1)
	ci.bow_pressed.connect(func() -> void: r.bow += 1)
	ci.stroke_started.connect(func(_h: int, _p: Vector3) -> void: r.began += 1)
	ci.stroke_released.connect(func(_s: Stroke, _p: Vector3) -> void: r.released += 1)
	ci.stroke_cancelled.connect(func(_s: Stroke, _p: Vector3) -> void: r.cancelled += 1)
	c.casting.cast.connect(func(ev: CastEvent) -> void: r.cast.append(ev))
	return r


## Wait out the grace after a charge left (and the Echo's window), back to idle.
func _settle() -> void:
	await frames(int((Tuning.f("casting.fire_grace_s") + Tuning.f("casting.echo_preview_s")) * 120.0) + 10)


func test_idle_row() -> void:
	var c := court()
	await frames(60)
	var ci := c.caster
	var r := _rec(c)
	t.eq(ci.state(), "idle", "idle at the start")
	# motion turns the camera
	var yaw0 := c.magister.yaw
	ci.look(turn_px(20.0))
	await frames(1)
	t.check(absf(angle_difference(yaw0, c.magister.yaw)) > deg_to_rad(10.0), "idle: the mouse turns the camera")
	# the empty hand raises and lowers the Ward's button
	ci.press(L)
	ci.unpress(L)
	t.eq(r.ward, [true, false], "idle: the empty hand's press / release is ward_button down / up")
	# Shift, Space
	ci.dodge()
	ci.jump()
	t.check(r.dodge == 1 and r.jump == 1, "idle: Shift dodges, Space jumps")
	# the wand hand begins a stroke; its release releases it
	ci.press(R)
	t.check(ci.drawing and r.began == 1 and ci.state() == "drawing", "idle: the wand hand's press begins a stroke")
	ci.look(Vector2(40, 30))
	await frames(2)
	ci.unpress(R)
	await frames(1)
	t.check(not ci.drawing and r.released == 1, "idle: its release releases the stroke")
	await _settle()
	# J swaps the wand to the other hand, and back
	t.check(ci.swap_hand(), "idle: J begins the swap")
	await frames(int(Tuning.f("casting.hand_swap_s") * 120.0) + 20)
	t.eq(ci.wand_hand(), L, "idle: the wand went over to the left hand")
	t.check(ci.swap_hand(), "idle: J again")
	await frames(int(Tuning.f("casting.hand_swap_s") * 120.0) + 20)
	t.eq(ci.wand_hand(), R, "and back to the right")
	done(c)


func test_drawing_row() -> void:
	var c := court()
	await frames(60)
	var ci := c.caster
	var r := _rec(c)
	ci.press(R)
	await frames(1)
	t.eq(ci.state(), "drawing", "drawing")
	# the mouse moves the pen, the camera stays
	var yaw0 := c.magister.yaw
	var pen0 := ci.pen
	ci.look(Vector2(30, 0))
	await frames(1)
	t.check(ci.pen != pen0 and is_equal_approx(yaw0, c.magister.yaw), "drawing: the mouse moves the pen, not the camera")
	# the other hand raises no Ward mid-stroke; its release does nothing
	ci.press(L)
	ci.unpress(L)
	t.check(r.ward.is_empty() and ci.drawing, "drawing: the empty hand is consumed (no Ward mid-stroke)")
	# J is refused mid-stroke
	t.check(not ci.swap_hand() and ci.drawing, "drawing: J refused")
	# Shift and Space are sent (package B decides: the dash cancels free)
	ci.jump()
	t.eq(r.jump, 1, "drawing: Space is sent")
	# the middle button cancels (the real mouse)
	await button_ev(MOUSE_BUTTON_MIDDLE, true)
	await button_ev(MOUSE_BUTTON_MIDDLE, false)
	t.check(not ci.drawing and r.cancelled == 1 and ci.cancel_reason == "button", "drawing: the middle button cancels")
	await _settle()
	# Esc cancels at the cancel's price
	ci.press(R)
	ci.look(Vector2(10, 10))
	await frames(1)
	await key_ev(KEY_ESCAPE, true)
	await key_ev(KEY_ESCAPE, false)
	t.check(not ci.drawing and r.cancelled == 2 and ci.cancel_reason == "esc", "drawing: Esc cancels")
	ci.unpress(R)
	t.eq(r.released, 0, "nothing released")
	done(c)


func test_charged_row() -> void:
	var c := court()
	await frames(60)
	var ci := c.caster
	var cs := c.casting
	var r := _rec(c)
	await charge_bolt(c)
	t.eq(ci.state(), "charged", "charged")
	var began: int = r.began
	# the mouse turns the camera (free aim)
	var yaw0 := c.magister.yaw
	ci.look(turn_px(15.0))
	await frames(1)
	t.check(absf(angle_difference(yaw0, c.magister.yaw)) > deg_to_rad(8.0), "charged: the mouse turns the camera")
	# the middle click does nothing (nothing is drawn; the charge waits)
	await button_ev(MOUSE_BUTTON_MIDDLE, true)
	await button_ev(MOUSE_BUTTON_MIDDLE, false)
	t.check(cs.charge != null and r.cancelled == 0 and r.cast.is_empty(), "charged: the middle click does nothing")
	# J blocked
	t.check(not ci.swap_hand() and ci.swap_t < 0.0, "charged: J is blocked")
	await key_ev(KEY_J, true)
	await key_ev(KEY_J, false)
	t.check(ci.swap_t < 0.0 and ci.wand_hand() == R, "charged: the J key is blocked too")
	# Shift and Space keep the charge
	ci.dodge()
	ci.jump()
	await frames(1)
	t.check(r.dodge == 1 and r.jump == 1 and cs.charge != null, "charged: Shift and Space are sent, the charge kept")
	# the empty hand: the Ward's button goes down, the charge waits
	ci.press(L)
	t.check(r.ward == [true] and cs.charge != null, "charged: the empty hand raises the Ward, the charge waits")
	ci.unpress(L)
	t.eq(r.ward, [true, false], "and lowers it")
	# the wand hand fires, consumed until its release: no stroke
	ci.press(R)
	t.check(r.cast.size() == 1 and cs.charge == null and ci.fire_held, "charged: the wand hand's press fires")
	t.eq(ci.state(), "grace", "then the grace")
	await frames(2)
	ci.unpress(R)
	await frames(1)
	t.check(r.began == began and not ci.drawing and not ci.fire_held, "its release begins nothing")
	done(c)


func test_grace_row_the_click_a_frame_after_an_auto_fire() -> void:
	var c := court()
	await frames(60)
	var ci := c.caster
	var cs := c.casting
	var r := _rec(c)
	await charge_bolt(c)
	var waited := 0
	while r.cast.is_empty() and waited < 400:
		await frames(1)
		waited += 1
	t.check(r.cast.size() == 1 and (r.cast[0] as CastEvent).auto_fired, "the charge left by itself")
	t.eq(ci.state(), "grace", "grace")
	var began: int = r.began
	var mana0 := cs.pool.mana
	var n_ev := cs.events.size()
	await frames(1)
	await tap(c)
	t.check(r.began == began and not ci.drawing, "grace: the click a frame late begins no stroke")
	t.check(not cs.echo_pending() and cs.events.size() == n_ev, "grace: no Echo")
	t.check(cs.pool.mana >= mana0 - 1e-4 and r.cast.size() == 1, "grace: no mana paid (%.3f -> %.3f), nothing cast" % [mana0, cs.pool.mana])
	# the empty hand's button still reaches the Ward
	ci.press(L)
	ci.unpress(L)
	t.eq(r.ward, [true, false], "grace: the empty hand is the Ward's")
	# after the grace a tap is an Echo again
	await frames(int(Tuning.f("casting.fire_grace_s") * 120.0) + 5)
	t.eq(ci.state(), "idle", "the grace ends")
	done(c)


func test_ward_row() -> void:
	var c := court()
	await frames(60)
	var ci := c.caster
	var cs := c.casting
	var r := _rec(c)
	var ward := DuelWard.attach(c.wizards[0], ci, cs.pool)
	ci.press(L)
	await frames(1)
	t.check(ward.up, "the empty hand raises the Ward")
	t.eq(ci.state(), "ward", "ward")
	ci.press(R)
	t.check(not ci.drawing and r.began == 0, "ward: the wand hand begins no stroke")
	ci.unpress(R)
	t.check(not ci.swap_hand(), "ward: J blocked")
	ci.unpress(L)
	await frames(1)
	await charge_bolt(c)
	ci.press(L)
	await frames(1)
	t.eq(ci.state(), "ward", "ward over a charge (the order of the table)")
	ci.press(R)
	t.check(r.cast.is_empty() and cs.charge != null, "ward: the wand hand fires nothing (the charge waits)")
	ci.unpress(R)
	var yaw0 := c.magister.yaw
	ci.look(turn_px(15.0))
	await frames(1)
	t.check(absf(angle_difference(yaw0, c.magister.yaw)) > deg_to_rad(8.0), "ward: the mouse turns the camera")
	ci.unpress(L)
	await frames(1)
	ci.press(R)
	t.eq(r.cast.size(), 1, "the Ward down: the click fires")
	ci.unpress(R)
	done(c)


func test_hold_row() -> void:
	var c := court()
	await frames(60)
	var ci := c.caster
	var cs := c.casting
	var r := _rec(c)
	ci.holds["round_end"] = true
	t.eq(ci.state(), "hold", "hold")
	ci.press(R)
	ci.unpress(R)
	ci.press(L)
	ci.unpress(L)
	ci.dodge()
	ci.jump()
	t.check(not ci.drawing and r.began == 0 and r.ward.is_empty(), "hold: neither hand does anything")
	t.check(r.dodge == 0 and r.jump == 0, "hold: no Shift, no Space")
	t.check(not ci.swap_hand(), "hold: J blocked")
	ci.holds.erase("round_end")
	await charge_bolt(c)
	ci.holds["round_end"] = true
	ci.press(R)
	t.check(r.cast.is_empty() and cs.charge != null, "hold: a charge is not fired by the click")
	ci.unpress(R)
	ci.holds.erase("round_end")
	done(c)


func test_bow_row() -> void:
	var c := court()
	await frames(60)
	var ci := c.caster
	var r := _rec(c)
	ci.holds["bow"] = true
	t.eq(ci.state(), "bow", "bow")
	ci.press(R)
	ci.unpress(R)
	ci.press(L)
	ci.unpress(L)
	t.eq(r.bow, 2, "bow: either hand's press is the bow")
	t.check(not ci.drawing and r.began == 0 and r.ward.is_empty(), "bow: no stroke, no Ward")
	ci.dodge()
	ci.jump()
	t.check(r.dodge == 0 and r.jump == 0 and not ci.swap_hand(), "bow: no Shift, Space or J")
	ci.holds.erase("bow")
	done(c)


## The same stroke through the virtual controller and through the real mouse is the same spell.
func test_press_look_unpress_is_the_mouse() -> void:
	var dicts := []
	for via: String in ["controller", "mouse"]:
		var c := court()
		await frames(60)
		var r := _rec(c)
		c.casting.pool.mana = Tuning.f("mana.max")
		var st := stroke("M", "bolt")
		if via == "controller":
			await draw(c, st)
		else:
			await mouse_draw(st)
			await frames(1)
		t.check(c.casting.charge != null, "%s: charged" % via)
		if c.casting.charge != null:
			var ev: CastEvent = c.casting.charge.ev
			dicts.append({"spec": ev.spec.to_dict(), "result": ev.result.to_dict(), "mana": [snappedf(ev.mana_before, 0.001), snappedf(ev.mana_after, 0.001)], "hand": ev.hand})
		t.check(r.began == 1 and r.released == 1, "%s: one stroke begun and released" % via)
		done(c)
		await frames(2)
	if dicts.size() == 2:
		t.eq(JSON.stringify(dicts[0]), JSON.stringify(dicts[1]), "press / look / unpress gives the same CastEvent as the mouse")


## A bot's input (human = false) never reads the real mouse or keys.
func test_a_bot_input_ignores_the_real_mouse() -> void:
	var c := court()
	await frames(60)
	var b: Wizard = c.wizards[1]
	var bcam := MagisterCam.attach(b, false)
	var bot := CasterInput.attach(b, bcam, false)
	await frames(2)
	var yaw0 := bcam.yaw
	var began := [0]
	bot.stroke_started.connect(func(_h: int, _p: Vector3) -> void: began[0] += 1)
	var dodged := [0]
	bot.dodge_pressed.connect(func(_d: Vector3) -> void: dodged[0] += 1)
	await button_ev(MOUSE_BUTTON_RIGHT, true)
	motion_ev(Vector2(80, 0))
	await frames(2)
	await button_ev(MOUSE_BUTTON_RIGHT, false)
	motion_ev(Vector2(120, 0))
	await key_ev(KEY_SHIFT, true)
	await key_ev(KEY_SHIFT, false)
	await frames(2)
	t.check(began[0] == 0 and not bot.drawing, "the bot began no stroke from the real mouse")
	t.check(is_equal_approx(yaw0, bcam.yaw), "the real mouse never turned the bot's camera")
	t.eq(dodged[0], 0, "the real Shift never dashed the bot")
	# while the bot's own controller works
	bot.press(R)
	t.check(bot.drawing and began[0] == 1, "the bot's own press begins its stroke")
	bot.cancel()
	bot.queue_free()
	bcam.queue_free()
	done(c)
