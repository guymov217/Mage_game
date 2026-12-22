extends Node
## AI fixtures. The whole ten-wave, real-input exercise lives in coop_clear.
const Kit := preload("res://tests/duel_c_kit.gd")
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
const DT := 1.0 / 120.0
var t


func _room(level: int) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "coop":true, "arena":"courtyard", "difficulty":level,
		"players":2, "dedicated":true, "seed":16, "probe":true, "clear_lane":true})
	m._fight()
	await Kit.steps(self, 42)
	return m


func _lecturer(m: DuelMatch) -> Creature:
	var index: int = m.coop_rules._plan.find("forgotten_lecturer")
	return m.coop_rules.beasts._spawn(index+1, "forgotten_lecturer", Vector3(6.0, 1.7, 0.0), 0.0, false)


# Explicitly supply the same contact records as the referee receives.
func _window(m: DuelMatch, a: Creature, seat: int, form := "beam", dmg := 1.0) -> void:
	var ev := HitEvent.new()
	ev.spell_name = form
	ev.school = "earth"
	ev.velocity = Vector3.FORWARD * 20.0
	ev.mass_kg = 0.025
	ev.caster_id = seat
	m.coop_rules.beasts._landed(ev, a, a.torso, {"dmg":dmg})


func test_step_gap_and_recovery_end_a_hold() -> void:
	var s := {"warn_until":0.0}
	Beasts._note_beam(s, 0, Vector3.ZERO, 0.0)
	Beasts._note_beam(s, 0, Vector3.UP * 0.8, 0.1)
	Beasts._note_beam(s, 1, Vector3.RIGHT, 0.1)
	t.eq(s.channels[0].start, 0.0, "vertical wobble leaves the same ground spot")
	t.eq(s.channels[1].start, 0.1, "a teammate has a separate clock")
	Beasts._note_beam(s, 0, Vector3.RIGHT * 0.8, 0.2)
	t.eq(s.channels[0].start, 0.2, "a step breaks the streak")
	Beasts._note_beam(s, 0, Vector3.RIGHT * 0.8, 0.5)
	t.eq(s.channels[0].start, 0.5, "an interrupted beam must start over")
	s.channels.clear()
	s.reply_ready = 5.0
	Beasts._note_beam(s, 0, Vector3.ZERO, 3.0)
	s.warn_until = 8.0
	Beasts._note_beam(s, 0, Vector3.ZERO, 6.0)
	t.check(s.channels.is_empty(), "recovery and current tell cannot bank another answer")


func test_normal_boss_answers_the_shooter_with_one_full_wardable_warning() -> void:
	var m := await _room(2)
	var d: Beasts = m.coop_rules.beasts
	var a := _lecturer(m)
	var due := a.next_attack
	var w := m.wizard(1)
	var pos := w.f.torso.global_position
	t.eq(d._target_slot(a, DT), 0, "ordinary nearest seat is not the shooter")
	_window(m, a, 1, "bolt")
	_window(m, a, 1, "beam", 0.0)
	t.check(not a.memory.has("channels"), "bolts and harmless glances create no pressure")
	for j in 7:
		m.clock = float(a.memory.born) + 0.5 + 0.1 * j
		_window(m, a, 1)
		if j==4:
			t.eq(d._beam_target(a), -1, "normal gives more time than hard")
	t.eq(d._beam_target(a), 1, "long beam from farther seat")
	m.protected_until[1] = m.clock+1.0
	t.eq(d._beam_target(a), -1, "protected ally is never a pressure target")
	m.protected_until[1] = 0.0
	d._drive(a, DT)
	var s := a.memory
	var end := float(s.warn_until)
	t.check(s.target_slot==1 and s.aim==pos and s.started < due, "early aim is the actual shooter")
	t.check(is_equal_approx(end-m.clock, float(a.cfg.windup)+Beasts.FLIGHT_S), "full tell and flight")
	t.check(float(s.reply_ready) >= m.clock+Beasts.REPLY_GAP_S and s.channels.is_empty(), "one cooldown per boss")
	var rows := d.capture()
	t.check(d.valid_snapshot(rows) and rows[0].aim==pos and rows[0].warn_until==end, "peers receive the same warning")
	t.check(not rows[0].has("channels") and not rows[0].has("reply_ready"), "no new peer authority or payload")
	var ci: CasterInput = m.inputs[1]
	var to := a.pos()-pos
	ci.cam.yaw = atan2(to.x, to.z)
	var guard := DuelWard.of(w)
	var hand := 1-ci.wand_hand()
	ci.press(hand)
	await Kit.steps(self, 3)
	_window(m, a, 0)
	t.check(s.aim==pos and s.warn_until==end and s.channels.is_empty(), "another caster cannot alter a warning")
	t.check(guard.up and guard.covers_dir(pos-a.pos()), "the stationary player's Ward faces the boss")
	m.clock = end+DT
	d._drive(a, DT)
	t.eq(guard.strikes.size(), 1, "one ordinary Ward payment stops the response")
	t.check(m.court.hits.size()==0 and s.warn_until==0.0, "no extra hit through a Ward")
	ci.unpress(hand)
	await Kit.close(self, m)


func test_easy_and_hard_and_slot_order() -> void:
	for level in [1, 3]:
		var m := await _room(level)
		var d: Beasts = m.coop_rules.beasts
		var a := _lecturer(m)
		for j in 5:
			m.clock = float(a.memory.born)+0.5+0.1*j
			_window(m, a, 1)
			_window(m, a, 0)
		if level==1:
			t.check(not a.memory.has("channels"), "no tracking even in a two-player easy room")
			d._drive(a, DT)
			t.check(a.memory.warn_until==0.0 and a.next_attack>m.clock, "easy keeps the full initial grace")
		else:
			t.eq(d._beam_target(a), 0, "hard answers a 0.4s hold, tied sample counts resolve by seat")
			m.clock += 0.3
			t.eq(d._beam_target(a), -1, "stale contacts expire before commitment")
		await Kit.close(self, m)
