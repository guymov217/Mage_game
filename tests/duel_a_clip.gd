extends "res://tests/duel_a_kit.gd"
## Package A's check clip (main.gd --probe duel_a_clip; docs/tech/duel_core.md 5A "acceptance demo"): the player's view
## with draw-then-aim on. Every stroke DRAWN through the virtual controller (CasterInput.press / look / unpress). A fire
## Bolt charged, the camera turned freely to the foe, the click; a Bolt left to fire by itself at casting.charge_max_s with
## the empty hand's button (the Ward) held; a Burst leaving at its release; three Walls (the third's ghost marks the first);
## a Rune's ground circle; a Beam held and swept. Quits when done. Not a suite (no test_ prefix).
##   VK_ICD_FILENAMES=... xvfb-run -a ... <godot> --path . --resolution 1600x900 --fixed-fps 30 --write-movie x.avi -- --probe duel_a_clip


func _ready() -> void:
	seed(11)
	_run()


var _fdt := 1.0 / 120.0   # one rendered frame's seconds (1/30 under --fixed-fps 30; the gate's 1/120)


## Frames for `s` seconds at this run's frame rate.
func _f(s: float) -> int:
	return maxi(1, int(round(s / _fdt)))


## `st` drawn through the virtual controller at its own timing whatever the frame rate (the kit's draw assumes 120 a second).
func draw(c: Courtyard, st: Stroke, h := R) -> void:
	var ci := c.caster
	ci.press(h)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var tt := 0.0
	while true:
		tt += _fdt
		while i < st.size() and st.times[i] <= tt:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await frames(1)
		if tt >= end_t and i >= st.size():
			break
	ci.unpress(h)
	await frames(1)


func _say(s: String) -> void:
	print("CLIP t=%.2f %s" % [Time.get_ticks_msec() / 1000.0, s])


## Turn the camera `deg` (yaw) and `pitch_px` over `n` frames: the free aim while a spell waits.
func _turn(c: Courtyard, deg: float, n: int, pitch_px := 0.0) -> void:
	var step := turn_px(deg) / float(n) + Vector2(0.0, pitch_px / float(n))
	for i in n:
		c.caster.look(step)
		await frames(1)


func _run() -> void:
	var c := court(true, true)
	DuelWard.attach(c.wizards[0], c.caster, c.casting.pool)
	c.caster.capture_mouse = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await frames(30)
	_fdt = maxf(get_process_delta_time(), 1e-3)
	await frames(_f(0.8))
	var cs := c.casting
	cs.cast.connect(func(ev: CastEvent) -> void: _say("cast %s %s auto=%s" % [ev.spec.subject, ev.spec.form, ev.auto_fired]))
	cs.charge_ended.connect(func(_ev: CastEvent, how: String) -> void: _say("charge ended: " + how))
	# 1. a fire Bolt: drawn, the glyph into the tip, the orb waits; the camera turns off and back to the foe; the click
	_say("bolt drawn")
	await charge_bolt(c)
	await _turn(c, 25.0, _f(0.35))
	await _turn(c, -25.0, _f(0.35))
	await frames(_f(0.1))
	await tap(c)
	await frames(_f(0.8))
	# 2. a Bolt left to fire by itself with the Ward's button held
	_say("bolt, ward held, auto-fire")
	await charge_bolt(c)
	c.caster.press(L)
	await frames(_f(Tuning.f("casting.charge_max_s") + 0.3))
	c.caster.unpress(L)
	await frames(_f(0.5))
	# 3. a Burst: leaves at its release
	_say("burst")
	cs.pool.mana = Tuning.f("mana.max")
	await draw(c, stroke("triangle", "burst"))
	await frames(_f(1.0))
	# 4. three Walls: the ghost turns with the view; the third's marks the first that will fall
	for k in 3:
		_say("wall %d" % k)
		cs.pool.mana = Tuning.f("mana.max")
		await draw(c, stroke("wave", "wall"))
		await _turn(c, 12.0 if k % 2 == 0 else -12.0, _f(0.4), 10.0)
		await frames(_f(0.15))
		await tap(c)
		await frames(_f(0.5))
	# 5. a Rune: its ground circle where it will be carved
	_say("rune")
	cs.pool.mana = Tuning.f("mana.max")
	await draw(c, stroke("square", "rune"))
	await _turn(c, -15.0, _f(0.5), 20.0)
	await frames(_f(0.15))
	await tap(c)
	await frames(_f(0.7))
	# 6. a Beam: held and swept
	_say("beam")
	cs.pool.mana = Tuning.f("mana.max")
	await draw(c, stroke("spiral", "beam"))
	await frames(_f(0.15))
	c.caster.press(R)
	await _turn(c, 40.0, _f(1.0))
	c.caster.unpress(R)
	await frames(_f(1.0))
	_say("done")
	get_tree().quit(0)
