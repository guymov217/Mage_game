extends Node
## Only local presentation advances in these guest tests. All seats,
## controllers and cameras are the actual instances created by DuelMatch.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
var t


func _arrow(key: Key = KEY_RIGHT) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	return event


func _wheel(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = button
	return event


func _guest(pose: Pose, count: int, seat: int, kind: String) -> DuelMatch:
	var m := Kit.start(self, {"arena":"lake", "mode":"net", "players":count, "party":kind != "coop",
		"teams":kind == "teams", "coop":kind == "coop", "open_arena":kind == "open", "replica":true, "local_slot":seat})
	pose.freeze(m,seat)
	await Kit.steps(self,3)
	m._set_phase("fight")
	return m


func test_only_two_allies_are_available_in_trios_and_drops_recover() -> void:
	var pose := Pose.new()
	var m := await _guest(pose,6,5,"teams")
	var hud := m.court.hud
	var r: Variant = hud.roster
	var snap := pose.capture(m,5)
	var old_mask := int(m.cams[3].cull_mask)
	var old_overlay := bool(m.cams[3].overlay.visible)
	var yaw := float(m.cams[4].yaw)
	t.check(not r._watch_event(_arrow(),true), "the live wizard never enters watch controls")
	snap.fighters[5].out = true
	t.check(pose.apply(m,snap), "elimination arrives in an ordinary snapshot")
	r.refresh()
	t.eq(r._choices(), [3,4], "seat F can choose D or E only")
	t.check(r.watching == 3 and m.cams[3].current, "retain automatic first survivor")
	t.check((m.cams[3].cull_mask & MagisterCam.caster_layer(3)) == 0 and not m.cams[3].overlay.visible, "no private aim ghost or drawing reticle")
	r.markers[4] = Vector2.ONE
	r._clear[4] = m.wizard(4).f.head
	t.check(r._watch_event(_arrow(),true) and r.watching == 4 and m.cams[4].current, "right arrow follows E")
	t.check(r.markers.is_empty() and r._clear.is_empty(), "clear previous-camera visibility until a fresh obstruction test")
	t.check(m.cams[3].cull_mask == old_mask and m.cams[3].overlay.visible == old_overlay, "D's presentation was restored")
	pose.apply(m,snap)
	r.refresh()
	t.check(r.watching == 4 and m.cams[4].current and m.cams[4].yaw == yaw, "the next packet keeps the choice and view direction")
	t.check(hud.slot == 5 and hud.caster == m.casters[5] and m.inputs[5].wizard == m.wizard(5), "no reassignment of caster or controller")
	t.check(r._watch_event(_arrow(),true) and r.watching == 3, "wrap around opponents")
	t.check(r._watch_event(_arrow(KEY_LEFT),true) and r.watching == 4, "reverse wraps to E")
	snap.fighters[4].out = true
	pose.apply(m,snap)
	r.refresh()
	t.check(r.watching == 3 and not r._watch_event(_arrow(),true), "only survivor keeps the view and leaves keys untouched")
	snap.fighters[3].out = true
	pose.apply(m,snap)
	r.refresh()
	t.check(r.watching == -1 and m.cams[5].current, "no enemy camera after the last ally leaves")
	await Kit.close(self,m)


func test_coop_wheel_cycles_allies_then_returns_to_a_fresh_body() -> void:
	var pose := Pose.new()
	var m := await _guest(pose,4,1,"coop")
	var r: Variant = m.court.hud.roster
	var snap := pose.capture(m,1)
	snap.fighters[1].out = true
	t.check(pose.apply(m,snap), "co-op spectator snapshot")
	r.refresh()
	t.check(r.watching == 2 and r._choices() == [0,2,3], "three live companions")
	t.check(r._watch_event(_wheel(MOUSE_BUTTON_WHEEL_UP),true) and r.watching == 0, "wheel up follows previous seat")
	t.check(r._watch_event(_wheel(MOUSE_BUTTON_WHEEL_DOWN),true) and r.watching == 2, "wheel down reverses the change")
	var before := m.wizard(1).get_instance_id()
	# A full snapshot after the first wave replaces the local body. Missing
	# the transition itself must not leave the player in somebody else's view.
	snap.coop = {"wave":1, "cleared":1, "stage":"rest", "due":5.0, "sent":m.coop_rules._ends[1], "level":m.opts.difficulty}
	snap.score.fill(1)
	snap.fighters[1].life = 1
	snap.fighters[1].out = false
	snap.fighters[1].protected_until = 2.0
	t.check(pose.apply(m,snap),"a new life arrives")
	r.refresh()
	t.check(m.wizard(1).get_instance_id() != before and m.inputs[1].wizard == m.wizard(1),"new body owns the original input")
	t.check(r.watching == -1 and m.cams[1].current and not r._watch_event(_arrow(),true), "playing again with no stale camera")
	t.check((m.cams[2].cull_mask & MagisterCam.caster_layer(2)) != 0, "the last borrowed view is restored")
	await Kit.close(self,m)


func test_open_arena_choice_survives_rank_changes_and_excludes_departures() -> void:
	var pose := Pose.new()
	var m := await _guest(pose,8,7,"open")
	var r: Variant = m.court.hud.roster
	var snap := pose.capture(m,7)
	snap.fighters[7].out = true
	snap.fighters[7].return_at = 5.0
	snap.fighters[1].out = true
	t.check(pose.apply(m,snap), "late open-arena KO")
	r.refresh()
	t.check(r._watch_event(_arrow(),true) and r.watching == 2, "skip disconnected B")
	var notice: String = r.life_notice()
	snap.score[6] = 9
	pose.apply(m,snap)
	r.refresh()
	t.check(r.watching == 2 and r._order[0] == 6 and r.life_notice() == notice, "leaderboard changes do not move the camera or reset the countdown")
	t.check(r._watch_event(_arrow(KEY_LEFT),true) and r.watching == 0, "step back in stable letter order")
	t.check(r._watch_event(_arrow(KEY_LEFT),true) and r.watching == 6, "wrap to the last live seat")
	snap.fighters[6].out = true
	pose.apply(m,snap)
	r.refresh()
	t.check(r.watching == 0 and m.cams[0].current, "a lost spectator target advances to the next live wizard")
	await Kit.close(self,m)


func test_input_is_local_and_yields_to_focus_menus_and_other_cameras() -> void:
	var pose := Pose.new()
	var m := await _guest(pose,4,3,"party")
	var r: Variant = m.court.hud.roster
	var snap := pose.capture(m,3)
	snap.fighters[3].out = true
	pose.apply(m,snap)
	r.refresh()
	t.check(not r._watch_event(_arrow(),false), "a released pointer or unfocused window owns input")
	var key := _arrow()
	key.echo = true
	t.check(not r._watch_event(key,true), "ignore key repeat")
	key.echo = false
	key.pressed = false
	t.check(not r._watch_event(key,true), "ignore key release")
	key.pressed = true
	key.ctrl_pressed = true
	t.check(not r._watch_event(key,true), "preserve shortcuts")
	t.check(not r._watch_event(_arrow(KEY_D),true) and not r._watch_event(_wheel(MOUSE_BUTTON_LEFT),true), "no movement or spell inputs consumed")
	var focus := Button.new()
	add_child(focus)
	focus.grab_focus()
	t.check(get_viewport().gui_get_focus_owner() == focus and not r._watch_event(_arrow(),true), "a focus owner wins")
	focus.release_focus()
	focus.queue_free()
	var lens := Camera3D.new()
	m.court.add_child(lens)
	lens.current = true
	r.refresh()
	t.check(lens.current and not r._watch_event(_arrow(),true), "the roster does not take over a separate overlay camera")
	m.cams[0].current = true
	for flag in ["ranked","cup"]:
		m.opts[flag] = true
		t.check(not r._watch_event(_arrow(),true), "leave " + flag + " controls alone")
		m.opts[flag] = false
	m._set_phase("over")
	t.check(r.watching == 0 and not r._watch_event(_arrow(),true), "results and replays retain the keys")
	await Kit.close(self,m)
