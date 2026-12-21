extends Node
## The spectator follows the out bits sent in a pose, even if a fighter
## disconnected without dying and the guest got no local death signal.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
var t


func _guest(count: int, seat: int) -> DuelMatch:
	return Kit.start(self, {"mode": "net", "arena": "lake", "party": true, "players": count,
		"replica": true, "local_slot": seat, "round_s": 45.0, "final_test_at_s": 30.0})


func test_spectator_follows_late_frames_and_keeps_local_identity() -> void:
	var m := _guest(4, 3)
	var pose := Pose.new()
	pose.freeze(m, 3)
	var hud := m.court.hud
	await Kit.steps(self, 4)
	if not t.check(hud.roster != null and "roster" in hud.visible_elements(), "group has a roster"):
		await Kit.close(self, m)
		return
	t.check(Loc.t("Last wizard standing") in hud.caption_text() and not hud.foe_label.visible, "group bow caption")
	t.check(hud.rects().roster.position.x > hud.rects().dial.end.x and m.cams[3].current, "roster clear of dial and local camera active")
	m._set_phase("fight")
	var snap := pose.capture(m, 3)
	snap.score = [1, 0, 0, 1]
	snap.fighters[3].out = true
	pose.apply(m, snap)
	await Kit.steps(self, 3)
	t.check(hud.roster.watching == 0 and m.cams[0].current and m.wizard(3).f.alive, "first survivor after a late out flag")
	t.check(hud.slot == 3 and hud.caster == m.casters[3] and hud._end_k() == 0.0, "no switch of controls or spectator resource bars")
	snap.fighters[0].out = true
	pose.apply(m, snap)
	await Kit.steps(self, 3)
	t.check(hud.roster.watching == 1 and m.cams[1].current and not hud.roster.markers.has(1), "switch again without tagging the watched fighter")
	snap.fighters[3].out = false
	pose.apply(m, snap)
	await Kit.steps(self, 3)
	t.check(hud.roster.watching == -1 and m.cams[3].current, "a live local frame restores the local camera")
	hud._on_hit(m.wizard(3).f, {})
	t.check(hud.crescent_t < 0.0, "unattributed group damage does not invent a direction")
	hud._on_round_ended({"winner_slot": 2, "cause": "time"})
	t.check(Loc.t("Winner") in hud.caption_text() and "C" in hud.caption_text(), "group verdict identifies the winner")
	hud._on_match_ended(-1, m.score)
	t.eq(hud.word.text, Loc.t("Draw"), "no two-player score attached to a group draw")
	hud._on_match_ended(3, m.score)
	t.check(hud.word.text == Loc.t("Victory") and Loc.t("You") in hud.caption_text(), "local winner retains the seat")
	await Kit.close(self, m)


func test_letters_respect_cover_and_out_flags() -> void:
	var m := _guest(3, 2)
	var pose := Pose.new()
	pose.freeze(m, 2)
	var cam := Camera3D.new()
	m.court.add_child(cam)
	var head := m.wizard(0).f.head.global_position
	cam.global_position = head + Vector3(0, 2, 3)
	cam.look_at(head)
	cam.current = true
	var hud := m.court.hud
	await Kit.steps(self, 4)
	if not t.check(hud.roster != null, "three seats use the group HUD"):
		await Kit.close(self, m)
		return
	t.check(hud.roster.markers.has(0) and not hud.roster.markers.has(2), "letter over a visible opponent only")
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.5, 2.0, 0.25)
	collision.shape = shape
	wall.add_child(collision)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	wall.global_position = head.lerp(cam.global_position, 0.5)
	await Kit.steps(self, 4)
	t.check(not hud.roster.markers.has(0), "no identification through a solid wall")
	wall.queue_free()
	await Kit.steps(self, 4)
	t.check(hud.roster.markers.has(0), "letter returns after cover goes away")
	m.court.rules.out[m.wizard(0).get_instance_id()] = "left"
	await Kit.steps(self, 4)
	t.check(not hud.roster.markers.has(0), "a departed player loses the world tag")
	await Kit.close(self, m)


func test_two_seats_keep_their_original_dial() -> void:
	var m := _guest(2, 1)
	var hud := m.court.hud
	await Kit.steps(self, 3)
	t.check(hud.roster == null and "roster" not in hud.visible_elements() and hud.foe_label.visible, "no group HUD on a pair")
	hud._on_match_ended(-1, [1, 1])
	t.check("1 – 1" in hud.word.text, "ordinary drawn match retains both scores")
	await Kit.close(self, m)
