extends Node
## --fixed-fps 120 -- --probe duel_acceptance
## Five short rounds through the real controller, then the mouse route on
## slot zero. Each round logs the state before its courtyard is freed.

const Kit := preload("res://tests/duel_c_kit.gd")
const LEGAL := ["decap", "bisect", "brain", "heart", "bleed", "wounds", "ko", "hands", "ring_out", "time", "draw"]

var failures := 0
var mouse_casts := 0


func _ready() -> void:
	await _match(false)
	await _match(true)
	print("duel_acceptance: mouse casts %d, failures %d" % [mouse_casts, failures])
	get_tree().quit(0 if failures == 0 and mouse_casts > 0 else 1)


func _match(mouse: bool) -> void:
	var n := 1 if mouse else 5
	var sd := 17
	var hz := Engine.physics_ticks_per_second
	var m := DuelMatch.start(self, {"seed": sd, "foe": "bot", "bot_tier": 2, "headless": true,
		"max_rounds": n, "rounds_to_win": n, "round_s": 6.0, "final_test_at_s": 4.0, "between_s": 0.1})
	for i in range(1, n + 1):
		if not await Kit.wait_round(self, m, i, hz * 5):
			failures += 1
			break
		if mouse:
			await _player(m)
		else:
			DuelBot.drive(m.court, m.casters[0], 3, DuelMatch.round_seed(sd, i))
		if not await Kit.wait_phase(self, m, "over", hz * 12):
			failures += 1
			break
		var mana := []
		var ward := []
		for s in 2:
			var cs: Caster = m.casters[s]
			mana.append(cs.pool.mana)
			ward.append(DuelWard.of(m.wizard(s)).hp)
			if not (0.0 <= mana[s] and mana[s] <= Tuning.f("mana.max") and 0.0 <= ward[s] and ward[s] <= Tuning.f("defense.ward_durability")):
				failures += 1
		if not m.bowed[0] or not m.bowed[1] or m.last.cause not in LEGAL:
			failures += 1
		print("duel_acceptance %s vs Student round %d: %s, mana %s Ward %s" % [
			"mouse" if mouse else "Scholar", i, m.last, mana, ward])
	if m.rounds.size() != n or not await Kit.wait_phase(self, m, "match_over", hz * 2):
		failures += 1
	await Kit.close(self, m)


func _button(ci: CasterInput, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT if ci.wand_hand() == Stroke.Hand.RIGHT else MOUSE_BUTTON_LEFT
	event.pressed = down
	ci._input(event)


func _move(ci: CasterInput, delta: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = delta
	ci._input(event)


func _player(m: DuelMatch) -> void:
	var ci: CasterInput = m.inputs[0]
	ci.capture_mouse = false
	ci.frame_clock = true
	ci.caster.cast.connect(_count)
	_button(ci, true)
	_button(ci, false)
	if not ci.human or not await Kit.wait_phase(self, m, "fight", Engine.physics_ticks_per_second * 4):
		failures += 1
		return
	var synth := StrokeSynth.new(35)
	for glyph: String in ["M", "triangle", "square"]:
		if m.phase not in ["fight", "final_test"]:
			break
		var st := synth.draw({"symbol": glyph, "ending": "bolt", "noise": 0.35, "size": 0.25,
			"screen": get_viewport().get_visible_rect().size, "events": true, "hz": Engine.physics_ticks_per_second})
		_button(ci, true)
		var k := 1
		while ci.drawing and ci.stroke_time() < st.duration():
			await get_tree().physics_frame
			while k < st.size() and st.times[k] <= ci.stroke_time() + 1e-6:
				_move(ci, st.points[k] - st.points[k - 1])
				k += 1
		_button(ci, false)
		if ci.charged():
			_move(ci, Vector2(-20, 8))
			_button(ci, true)
			_button(ci, false)
		await Kit.steps(self, int(ceil(Tuning.f("casting.fire_grace_s") * Engine.physics_ticks_per_second)) + 1)


func _count(ev: CastEvent) -> void:
	mouse_casts += 1
	print("mouse cast %s %s, %d points over %.3f s" % [ev.spec.subject, ev.spec.form, ev.stroke.size(), ev.stroke.duration()])
