extends Node
## The hold ring of a held flick (docs/tech/glyph_reading.md A1): drawn through a real pen in a duel, it fills at the
## wand's line and at the player's own pen, closes exactly when the release becomes a Beam, and never shows for a glyph
## that is only being held.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
var t


func _start() -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "probe":true, "clear_lane":true, "round_s":90.0, "final_test_at_s":80.0})
	t.check(await Kit.fight(self, m), "fight open")
	await Kit.steps(self, 52)
	for slot in 2:
		m.inputs[slot].frame_clock = true
		m.inputs[slot].cam.frame_clock = true
		m.inputs[slot].human = false
	return m


## Draws a wave with `ending`'s movement and rests `hold_s` at its end. Returns the ring's progress at every step of the rest.
func _hold(m: DuelMatch, ending: String, hold_s: float) -> Array:
	var ci: CasterInput = m.inputs[0]
	var s := StrokeSynth.new(4).draw({"symbol":"wave", "ending":ending, "noise":0.0, "charge_s":0.0, "beam_hold_s":0.0,
			"size":0.25, "events":true})
	ci.begin(ci.wand_hand())
	var origin := ci.pen
	var unit := ci.stroke.screen_height() / s.screen_height()
	var seen := []
	var j := 1
	while j < s.size():
		while j < s.size() and s.times[j] <= ci.stroke_time():
			ci.pen_to(origin + (s.points[j] - s.points[0]) * unit)
			j += 1
		await Kit.steps(self, 1)
	var from := ci.stroke_time()
	while ci.stroke_time() < from + hold_s:
		await Kit.steps(self, 1)
		m.casters[0]._process(0.0)
		seen.append(ci.hold_k)
	return seen


func test_the_ring_fills_and_the_release_is_a_beam() -> void:
	var m := await _start()
	var ci: CasterInput = m.inputs[0]
	var closed := [0]
	ci.hold_committed.connect(func() -> void: closed[0] += 1)
	var seen := await _hold(m, "bolt", Tuning.f("casting.beam_hold_s") + 0.1)
	var shown := seen.filter(func(k: float) -> bool: return k >= 0.0)
	t.check(shown.size() > 30 and shown[0] < 0.6 and shown[-1] == 1.0, "it fills: %s .. %s" % [shown.front(), shown.back()])
	for k in range(1, shown.size()):
		t.check(shown[k] >= shown[k - 1], "and never goes back")
	t.eq(closed[0], 1, "it closes once")
	t.check(ci.trace.ring != null and ci.trace.ring.visible and ci.cam.overlay.hold == 1.0, "in the world and at the pen")
	# what a guest is sent draws the same ring
	var line: Array = bytes_to_var(var_to_bytes(Pose.new().capture(m))).fighters[0].line
	t.eq(line[8], 1.0, "and on the foe's machine")
	var tr := ci.trace
	var broke := [0]
	ci.hold_broken.connect(func(_k: float) -> void: broke[0] += 1)
	ci.release()
	t.eq(m.casters[0].last_event.spec.form, "beam", "released: a Beam")
	t.check(broke[0] == 0 and ci.cam.overlay.cut < 0.0, "a ring that closed does not break")
	t.check(not tr.ring.visible and ci.cam.overlay.hold < 0.0 and ci.hold_k < 0.0, "the ring goes with the pen")
	await Kit.close(self, m)


func test_a_release_before_it_closes_is_a_bolt() -> void:
	var m := await _start()
	var ci: CasterInput = m.inputs[0]
	var seen := await _hold(m, "bolt", Tuning.f("casting.beam_hold_s") - 0.15)
	t.check(seen[-1] > 0.4 and seen[-1] < 1.0, "part full: %.2f" % seen[-1])
	var broke := [0.0]
	ci.hold_broken.connect(func(k: float) -> void: broke[0] = k)
	ci.release()
	t.eq(m.casters[0].last_event.spec.form, "bolt", "released: a Bolt")
	t.check(absf(broke[0] - seen[-1]) < 0.05, "the ring breaks, as full as it was")
	t.check(ci.cam.overlay.cut >= 0.0, "at the pen")
	var shards := m.find_children("HoldRingBroken", "", true, false)
	t.eq(shards.size(), 1, "and in the world")
	await Kit.steps(self, int(ceil((Tuning.f("trace.hold_cut_s") + 0.2) * Engine.physics_ticks_per_second)))
	await get_tree().process_frame
	t.check(ci.cam.overlay.cut < 0.0 and m.find_children("HoldRingBroken", "", true, false).is_empty(), "then it is gone")
	# a quick release is an ordinary Bolt: nothing breaks
	broke[0] = 0.0
	if m.casters[0].charge != null:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
		await Kit.steps(self, 60)
	seen = await _hold(m, "bolt", Tuning.f("casting.beam_hold_s") * Tuning.f("casting.hold_cut_min_frac") - 0.08)
	ci.release()
	t.eq(m.casters[0].last_event.spec.form, "bolt", "a quick Bolt")
	t.eq(broke[0], 0.0, "breaks no ring")
	await Kit.close(self, m)


func test_a_held_glyph_shows_no_ring() -> void:
	var m := await _start()
	var ci: CasterInput = m.inputs[0]
	var seen := await _hold(m, "burst", 0.8)
	t.check(seen.max() < 0.0, "a Burst being charged is no Beam")
	ci.release()
	t.eq(m.casters[0].last_event.spec.form, "burst", "released: a Burst")
	await Kit.close(self, m)


func test_the_caster_tells_the_reader_what_has_power() -> void:
	var cs := Caster.new()
	t.check(cs.forms_here().is_empty(), "everywhere: every form")
	cs.forms_allowed = Tuning.arr("duel.forms").duplicate()
	t.eq(cs.forms_here().size(), Tuning.arr("duel.forms").size(), "a duel: its own forms")
	t.check("raise" not in cs.forms_here() and "bolt" in cs.forms_here(), "no Raise")
	cs.earth_spring = true
	t.check("raise" in cs.forms_here(), "but where a party gives it power")
	cs.forms_allowed = []
	cs.unavailable_forms = Grammar.DESIGNED_FORMS.duplicate()
	t.check("mark" not in cs.forms_here() and "raise" in cs.forms_here(), "a trial without the designed forms")
	cs.free()
