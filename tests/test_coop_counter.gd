extends Node
## AI fixtures. The whole ten-wave, real-input exercise lives in coop_clear.
const Kit := preload("res://tests/duel_c_kit.gd")
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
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


func _mother(m: DuelMatch) -> Creature:
	# Hold the normal first-wave gate while the tests drive the boss directly.
	m.coop_rules.due = m.clock + 10.0
	m.coop_rules.wave = 10
	var index: int = m.coop_rules._plan.find("moth_mother")
	return m.coop_rules.beasts._spawn(index+1, "moth_mother", Vector3(6.0, 1.7, 0.0), 0.0, false)


func test_mother_redirects_only_a_due_attack_and_the_writer_can_still_guard() -> void:
	var m := await _room(2)
	var d: Beasts = m.coop_rules.beasts
	var ci: CasterInput = m.inputs[1]
	var pen := Commands.new()
	var host := Commands.new()
	pen.press(ci.wand_hand())
	t.check(host.apply(m, pen.sample(1), 1), "accepted remote press")
	for i in 4:
		await Kit.steps(self, 20)
		pen.look(Vector2(32.0, 5.0))
		t.check(host.apply(m, pen.sample(1), 1), "server timestamps real pen movement")
	t.check(Beasts._long_line(ci), "one continuous visible line")
	var a := _mother(m)
	t.eq(d._target_slot(a, DT), 0, "the nearer seat stays the ordinary target during grace")
	var pos := ci.wizard.f.torso.global_position
	m.clock = a.next_attack
	d._drive(a, DT)
	var s := a.memory
	var end := float(s.warn_until)
	t.check(s.target_slot == 1 and s.aim == pos and s.started == m.clock, "redirect to a farther writer only when due")
	t.check(is_equal_approx(end-m.clock, a.cfg.windup+Beasts.FLIGHT_S), "full warning and flight")
	var rows := d.capture()
	t.check(d.valid_snapshot(rows) and rows[0].target_slot == 1 and rows[0].aim == pos and rows[0].warn_until == end,
		"same public aim and deadline on a legal wave snapshot")
	pen.cancel()
	pen.unpress(ci.wand_hand())
	t.check(host.apply(m, pen.sample(1), 1) and not ci.drawing, "release the pen before raising a Ward")
	var to := a.pos() - pos
	ci.cam.yaw = atan2(to.x, to.z)
	var ward := DuelWard.of(ci.wizard)
	ci.press(1-ci.wand_hand())
	await Kit.steps(self, 3)
	t.check(ward.up and ward.covers_dir(pos-a.pos()), "the writer can turn to face the attack")
	t.check(s.aim == pos and s.warn_until == end, "cancellation after commitment never moves the warning")
	m.clock = end + DT
	d._drive(a, DT)
	t.check(ward.strikes.size() == 1 and m.court.hits.size() == 0, "one Ward stops the ordinary vortex")
	await Kit.close(self, m)


# The following boundary fixtures advance only the server's input clock.
func _line(ci: CasterInput) -> void:
	ci.press(ci.wand_hand())
	for i in 3:
		ci._clock += 0.22
		ci.look(Vector2(30, 6))


func test_moth_timing_comma_cancellation_and_beam_priority() -> void:
	for level in [1, 3]:
		var m := await _room(level)
		var d: Beasts = m.coop_rules.beasts
		var a := _mother(m)
		var ci: CasterInput = m.inputs[1]
		a.next_attack = m.clock
		ci.press(ci.wand_hand())
		for gap in [0.21, 0.21, 0.20]:
			ci._clock += gap
			ci.look(Vector2(30, 6))
		t.check(not Beasts._long_line(ci), "exactly 0.62 s is safe")
		ci._clock += DT
		ci.look(Vector2(30, 6))
		t.eq(d._target_slot(a, DT), 0 if level == 1 else 1, "only hard prefers the writer in this pair")
		ci._clock += Tuning.f("casting.comma_pause_s")
		t.check(not Beasts._long_line(ci), "waiting on the comma already breaks the line")
		ci.look(Vector2(30, 6))
		t.check(not Beasts._long_line(ci), "resuming cannot count the previous glyph")
		for i in 3:
			ci._clock += 0.22
			ci.look(Vector2(30, 6))
		if level == 3:
			m.opts.replica = true
			t.eq(d._target_slot(a, DT), 0, "a replica cannot select the writer")
			m.opts.replica = false
			m.protected_until[1] = m.clock + 1.0
			t.eq(d._target_slot(a, DT), 0, "shielded writer excluded")
			m.protected_until[1] = 0.0
			t.eq(d._target_slot(a, DT), 1, "new long glyph can draw the next attack")
			for j in 5:
				m.clock = float(a.memory.born) + 0.5 + 0.1 * j
				_window(m, a, 0)
			t.eq(d._target_slot(a, DT), 0, "a live beam reply takes precedence")
			t.check(a.memory.reply_ready > m.clock, "the ordinary beam reaction still owns its cooldown")
		ci.cancel()
		t.check(not Beasts._long_line(ci), "no retained drawing after cancellation")
		await Kit.close(self, m)


func test_solo_moth_keeps_its_existing_target_and_schedule() -> void:
	var m := Kit.start(self, {"mode":"coop", "coop":true, "players":1, "arena":"courtyard",
		"difficulty":3, "seed":16, "probe":true, "clear_lane":true})
	m._fight()
	await Kit.steps(self, 42)
	var d: Beasts = m.coop_rules.beasts
	var a := _mother(m)
	var ci: CasterInput = m.inputs[0]
	ci.frame_clock = true
	_line(ci)
	m.clock = a.next_attack
	t.check(Beasts._long_line(ci) and d._moth_target(a) == -1, "solo keeps ordinary targeting")
	var due := a.next_attack
	t.check(d._target_slot(a, DT) == 0 and a.next_attack == due, "one ordinary target at the same deadline")
	await Kit.close(self, m)


func _screen(m: DuelMatch, point: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 4, 0.25)
	collider.shape = box
	wall.add_child(collider)
	m.court.add_child(wall)
	wall.global_position = point
	return wall


func test_moth_respects_cover_before_and_after_the_warning() -> void:
	var m := await _room(2)
	var d: Beasts = m.coop_rules.beasts
	var a := _mother(m)
	_line(m.inputs[1])
	a.next_attack = m.clock
	var middle := a.pos().lerp(m.wizard(1).f.torso.global_position, 0.5)
	var wall := _screen(m, middle)
	await Kit.steps(self, 2)
	t.eq(d._target_slot(a, DT), 0, "an occluded stroke cannot attract the vortex")
	wall.queue_free()
	await Kit.steps(self, 3)
	d._drive(a, DT)
	t.check(a.memory.target_slot == 1 and a.memory.warn_until > m.clock, "the visible writer is chosen")
	_screen(m, middle)
	await Kit.steps(self, 2)
	var before: float = m.casters[1].pool.mana
	m.clock = a.memory.warn_until + DT
	d._drive(a, DT)
	t.check(m.court.hits.size() == 0 and m.casters[1].pool.mana == before, "fresh cover absorbs the entire vortex")
	await Kit.close(self, m)
