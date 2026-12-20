extends "res://tests/duel_a_kit.gd"
## A host fires a drawn fire Bolt down a clear 12 m lane. Advance the
## authority in whole physics steps, then deliver the remote hand press.

const Kit := preload("res://tests/duel_c_kit.gd")


func _match_ms(ms: float, mode := "net", local := 0) -> DuelMatch:
	var m := Kit.start(self, {"mode": mode, "local_slot": local, "probe": true,
		"clear_lane": true, "round_s": 30.0, "final_test_at_s": 25.0})
	m.court.caster.frame_clock = true
	t.check(await Kit.fight(self, m), "fight under way")
	await Kit.steps(self, 36)
	DuelWard.of(m.wizard(1)).set_host_rtt_ms(ms)
	return m


func _fire(m: DuelMatch) -> SolidPieces.Piece:
	var c := m.court
	await draw(c, stroke("M", "bolt", 0.23, 0.25, 2))
	t.check(c.casting.fire({"point": m.wizard(1).f.torso.global_position}), "release the charged spell")
	for i in 160:
		await get_tree().physics_frame
		for p: SolidPieces.Piece in c.solid.pieces + c.solid.spent:
			if p.form == "bolt" and (p.state == SolidPieces.WAIT_WARD or p.contacts > 0):
				return p
	t.check(false, "swept the defender")
	return null


func _guard(m: DuelMatch) -> void:
	var ci: CasterInput = m.inputs[1]
	ci.press(1 - ci.wand_hand())


func test_remote_press_inside_half_rtt_catches_one_bolt_without_a_refund() -> void:
	var m := await _match_ms(120.0)
	var ward := DuelWard.of(m.wizard(1))
	var p := await _fire(m)
	if t.check(p != null and p.state == SolidPieces.WAIT_WARD, "the contact waits before committing"):
		t.eq(ward.bolt_grace_ticks, floori(0.06 * Engine.physics_ticks_per_second), "measured half RTT")
		await Kit.steps(self, ward.bolt_grace_ticks - 1)
		t.check(p.contacts == 0 and m.court.hits.landed_n == 0 and ward.strikes.is_empty(), "no provisional damage or Ward cost")
		_guard(m)
		await Kit.steps(self, 24)
		t.check(p.ward_hit and p.contacts == 1 and ward.strikes.size() == 1, "the ordinary pane takes exactly one blow")
		t.eq(m.court.hits.landed_n, 0, "no body hit to undo")
		t.check(ward.hp < Tuning.f("defense.ward_durability"), "normal durability cost")
	await Kit.close(self, m)


func test_150_ms_limit_and_late_press_leave_one_committed_body_hit() -> void:
	var m := await _match_ms(5000.0)
	var ward := DuelWard.of(m.wizard(1))
	var cap := floori(0.15 * Engine.physics_ticks_per_second)
	t.eq(ward.bolt_grace_ticks, cap, "absolute 150 ms bound")
	var p := await _fire(m)
	if t.check(p != null and p.state == SolidPieces.WAIT_WARD, "the pending hit exists"):
		await Kit.steps(self, cap - 1)
		t.eq(p.contacts, 0, "still pending before the cap")
		await Kit.steps(self, 1)
		t.check(p.contacts == 1 and m.court.hits.landed_n == 1, "one real impact on the deadline")
		_guard(m)
		await Kit.steps(self, 24)
		t.check(not p.ward_hit and ward.strikes.is_empty() and m.court.hits.landed_n == 1, "no retrospective Ward debit")
	await Kit.close(self, m)


func test_rear_contact_and_local_wizard_have_no_window() -> void:
	var m := await _match_ms(120.0)
	var local := DuelWard.of(m.wizard(0))
	local.set_host_rtt_ms(500.0)
	t.eq(local.bolt_grace_ticks, 0, "no compensation for the local slot")
	m.cams[1].yaw += PI
	var p := await _fire(m)
	t.check(p != null and p.contacts == 1 and not p.ward_hit, "a rear hit never waits")
	await Kit.close(self, m)


func test_no_compensation_offline_on_guest_or_with_invalid_rtt() -> void:
	for options: Array in [["bot", 0, 120.0], ["net", 1, 120.0], ["net", 0, NAN]]:
		var m := await _match_ms(options[2], options[0], options[1])
		t.check(not m.court.solid.ward_window.is_valid(), "no contact delay installed")
		await Kit.close(self, m)
