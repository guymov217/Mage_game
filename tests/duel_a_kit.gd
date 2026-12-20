extends Node
## Shared by package A's gate suites (test_duel_charge, test_duel_aim, test_duel_controller; docs/tech/duel_core.md 5A):
## the courtyard with draw-then-aim on, strokes DRAWN by a player's hand model (StrokeSynth) through the virtual controller
## (CasterInput.press / look / unpress, the bot's path) or the real mouse (Input.parse_input_event), and what was cast.
## Not a suite (no test_ prefix): the suites extend it.

var t

const R := Stroke.Hand.RIGHT     # the wand's hand (the right button)
const L := Stroke.Hand.LEFT      # the empty hand (the left button: the Ward's)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## The courtyard with the player's caster set for the duel: draw-then-aim on, the physics clock, no placeholder.
func court(dta := true, look := false) -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	c.casting.show_placeholder = look
	c.casting.draw_then_aim = dta
	return c


func done(c: Courtyard) -> void:
	DuelWard.remove_hooks()
	if c.caster != null and c.caster.drawing:
		c.caster.cancel()
	if c.casting != null:
		c.casting.drop_charge("dropped")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	c.queue_free()
	Physique.forced = ""


## A player's stroke for `symbol` ending in `ending` (seeded: the same every run), sized as a share of this screen's height.
func stroke(symbol: String, ending: String, size := 0.25, noise := 0.4, seed_v := -1, extra := {}) -> Stroke:
	var syn := StrokeSynth.new(seed_v if seed_v >= 0 else (hash(symbol + ending) & 0xffff))
	var spec := {"symbol": symbol, "ending": ending, "noise": noise, "size": size, "events": true, "hz": 120,
		"screen": get_viewport().get_visible_rect().size}
	spec.merge(extra, true)
	return syn.draw(spec)


## `st` drawn through the virtual controller with hand `h`: press, each sample's motion in the frame its time falls in
## (120 a second), unpress at its release time. Leaves the stroke released (or charged) on return.
func draw(c: Courtyard, st: Stroke, h := R) -> void:
	var ci := c.caster
	ci.press(h)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while true:
		fr += 1
		var tt := float(fr) / 120.0
		while i < st.size() and st.times[i] <= tt:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await frames(1)
		if tt >= end_t and i >= st.size():
			break
	ci.unpress(h)
	await frames(1)


## The same through the real mouse (the wand hand's button and relative motion).
## (Parsed events reach the game at the next frame's flush: the press is parsed with the first motions, unawaited, so the
## samples fall in the same frames after the press as through draw().)
func mouse_draw(st: Stroke, button := MOUSE_BUTTON_RIGHT) -> void:
	_button(button, true)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while true:
		fr += 1
		var tt := float(fr) / 120.0
		while i < st.size() and st.times[i] <= tt:
			motion_ev(st.points[i] - st.points[i - 1])
			i += 1
		await frames(1)
		if tt >= end_t and i >= st.size():
			break
	await button_ev(button, false)


func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0


func button_ev(b: int, down: bool) -> void:
	_button(b, down)
	await frames(1)


func _button(b: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(800, 450)
	Input.parse_input_event(ev)


func key_ev(code: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	await frames(1)


func motion_ev(rel_vp: Vector2) -> void:
	if rel_vp.length_squared() < 1e-10:
		return
	var ev := InputEventMouseMotion.new()
	ev.relative = rel_vp * _win_k()
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)


## A quick clean fire Bolt (an M flicked) drawn and released: it waits charged on return (draw-then-aim on).
func charge_bolt(c: Courtyard, ending := "bolt", extra := {}) -> void:
	c.casting.pool.mana = Tuning.f("mana.max")
	await draw(c, stroke("M", ending, 0.25, 0.4, -1, extra))


## A click of the wand hand (press and release in one frame: a tap).
func tap(c: Courtyard, h := R) -> void:
	c.caster.press(h)
	c.caster.unpress(h)
	await frames(1)


## The camera turned `deg` to the right (through look: px by camera.sensitivity_deg_per_px).
func turn_px(deg: float) -> Vector2:
	return Vector2(deg / Tuning.f("camera.sensitivity_deg_per_px"), 0.0)


## The script of a global class when the project has it (a class another branch brings: DuelSpells), else null.
static func class_script(nm: String) -> Script:
	for cl: Dictionary in ProjectSettings.get_global_class_list():
		if String(cl.get("class", "")) == nm:
			return load(String(cl.path))
	return null
