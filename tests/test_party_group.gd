extends "res://tests/duel_a_kit.gd"
## Private lake free-for-all. Real DuelMatch controls and RoundRules.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pulse := preload("res://scripts/duel/party_rules.gd")
const GROUP := {"arena": "lake", "mode": "net", "party": true, "players": 4,
	"dedicated": true, "probe": true, "seed": 31, "round_s": 45.0, "final_test_at_s": 30.0}


func _bow(m: DuelMatch, slot: int) -> void:
	var input: CasterInput = m.inputs[slot]
	input.press(input.wand_hand())
	input.unpress(input.wand_hand())


func _start(m: DuelMatch) -> void:
	for s in m.opts.players:
		_bow(m, s)
	t.check(await Kit.wait_phase(self, m, "fight", 30), "all active seats bowed")


func _three() -> Dictionary:
	var opts := GROUP.duplicate()
	opts.players = 3
	return opts


func test_three_seat_triangle_equal_lanes_and_no_replica_physics() -> void:
	var opts := _three()
	var looks := []
	for s in 3:
		looks.append(LookData.clean({"robe": LookData.options("robe")[s]}))
	opts.room_looks = looks
	var m := Kit.start(self, opts)
	if not t.check(m.opts.players == 3 and m.court.wizards.size() == 3, "three real fighters"):
		await Kit.close(self, m)
		return
	await Kit.steps(self, 24)
	var stamp := DuelMatch.Arenas.layout(m.court)
	for s in 3:
		var point: Vector3 = m.court.spawns[s].position
		var other: Vector3 = m.court.spawns[(s + 1) % 3].position
		t.check(is_equal_approx(point.distance_to(other), Tuning.f("lake.spawn_3_m") * sqrt(3.0)), "same side length")
		t.check(m.wizard(s).slot == s and m.wizard(s).look == looks[s], "own identity and slot")
		var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.8, Vector3.UP * 0.8, VoxelPart.LAYER_WORLD)
		t.check(m.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "unblocked sightline to center")
		var yaw := m.wizard(s).face_yaw
		t.check(Vector3(sin(yaw), 0.0, cos(yaw)).dot(-point.normalized()) > 0.99, "faces the field")
	await Kit.close(self, m)
	opts.erase("dedicated")
	opts.replica = true
	opts.local_slot = 2
	var guest := Kit.start(self, opts)
	t.check(guest.opts.players == 3 and guest.casters.size() == 3 and DuelMatch.Arenas.layout(guest.court) == stamp, "third guest builds identical room")
	t.check(guest.replay == null and guest.court.get_node_or_null("PartyRules") == null, "guest applies no second impulses or two-seat replay")
	await Kit.close(self, guest)


func test_four_real_players_bow_together_survive_and_win_two_rounds() -> void:
	var m := Kit.start(self, GROUP)
	if not t.check(m.opts.players == 4 and m.court.wizards.size() == 4, "one fighter per seat"):
		await Kit.close(self, m)
		return
	t.check(m.court.ward.wizards.size() == 4 and m.court.rules.wizards.size() == 4 and m.replay == null, "ward and round watch all")
	var origins := []
	for s in 4:
		var ci: CasterInput = m.inputs[s]
		t.check(m.casters[s].wizard == m.wizard(s) and not ci.human and ci.frame_clock, "authoritative input per seat")
		t.check(DuelWard.of(m.wizard(s)) != null and m.cams[s] != null, "camera and defense per seat")
		var p: Vector3 = m.court.spawns[s].position
		t.check(is_equal_approx(p.length(), Tuning.f("lake.spawn_4_m")) and p.x * p.z == 0.0 and p not in origins, "separate cardinal start")
		for other in 4:
			t.check(bool(m.cams[s].cull_mask & MagisterCam.caster_layer(other)) == (s == other), "private caster marks")
		origins.append(p)
		if s < 3:
			_bow(m, s)
	await Kit.steps(self, 45)
	t.check(m.phase == "bow" and m.bowed == [true, true, true, false], "waiting for the fourth player")
	_bow(m, 3)
	t.check(await Kit.wait_phase(self, m, "fight", 30), "fourth player opens the fight")
	m.clock = Tuning.f("party.first_s") - 0.1
	await Kit.steps(self, 108)
	for s in 4:
		var p := m.wizard(s).f.torso.global_position
		var distance := Vector2(p.x, p.z).length()
		t.check(distance < origins[s].length() - 0.8 and distance > origins[s].length() - 4.0, "all four move inward (%d: %.2f m from center)" % [s, distance])
	var leaving: CasterInput = m.inputs[2]
	leaving.press(leaving.wand_hand())
	t.check(leaving.drawing, "third player started drawing")
	m.court.rules._out(m.wizard(2), "left")
	leaving.unpress(leaving.wand_hand())
	t.check(not leaving.drawing and not leaving.can_begin(leaving.wand_hand()) and DuelWard.of(m.wizard(2)).sealed, "leaving cancels the stroke and seals the ward")
	await Kit.steps(self, 4)
	t.check(m.phase == "fight" and m.is_out(2) and not m.is_out(3), "remaining three continue")
	var center := (m.wizard(0).f.torso.global_position + m.wizard(1).f.torso.global_position + m.wizard(3).f.torso.global_position) / 3.0
	t.check(Pulse.center(m).is_equal_approx(center), "departed players cannot bias the field")
	m.wizard(0).f.die("decap")
	await Kit.steps(self, 4)
	t.check(m.phase == "fight" and m.is_out(0) and m.inputs[0].holds.has("round_over"), "second elimination does not finish four-player room")
	Kit.both_hands_off(m.wizard(1).f)
	t.check(await Kit.wait_phase(self, m, "over", 20), "only one survivor")
	t.check(m.score == [0, 0, 0, 1] and m.last.cause == "hands" and m.last.loser_slot == 1, "last elimination and correct winner")
	t.check(await Kit.wait_round(self, m, 2), "all bodies restored for next round")
	for s in 4:
		t.check(not m.is_out(s) and m.wizard(s).f.alive and m.inputs[s].state() == "bow", "new live seat")
	await _start(m)
	for s in 3:
		m.wizard(s).f.die("heart")
	t.check(await Kit.wait_phase(self, m, "match_over", 180), "first to two wins")
	t.check(m.winner == 3 and m.score == [0, 0, 0, 2] and m.last.voxels_lost.size() == 4, "fourth player wins without a third round")
	await Kit.close(self, m)


func test_time_excludes_departures_and_ties_or_simultaneous_losses_draw() -> void:
	var m := Kit.start(self, _three())
	if not t.check(m.opts.players == 3, "three players"):
		await Kit.close(self, m)
		return
	m.court.rules._out(m.wizard(0), "left")
	_bow(m, 1)
	_bow(m, 2)
	t.check(await Kit.wait_phase(self, m, "fight", 30), "disconnection cannot hold the bow")
	Kit.cut(m.wizard(1).f)
	var result := m.court.rules.time_up()
	t.check(result.winner == 2 and result.cause == "time" and result.voxels_lost[1] > result.voxels_lost[2], "untouched departing player excluded")
	t.check(await Kit.wait_round(self, m, 2), "next round")
	await _start(m)
	Kit.cut(m.wizard(1).f)
	result = m.court.rules.time_up()
	t.check(result.winner == -1 and result.cause == "draw" and m.score == [0, 0, 1], "two tied for first")
	t.check(await Kit.wait_round(self, m, 3), "final round")
	await _start(m)
	for s in 3:
		m.wizard(s).f.die("decap")
	t.check(await Kit.wait_phase(self, m, "match_over", 180), "three-round cap")
	t.check(m.last.winner_slot == -1 and m.winner == 2 and m.score == [0, 0, 1], "simultaneous outs draw that round, earlier score still wins")
	t.eq(DuelMatch.match_result([1, 1, 1], 3, 2, 3), -1, "three equal leaders")
	t.eq(DuelMatch.match_result([1, 0, 1, 0], 3, 2, 3), -1, "two equal leaders among four")
	await Kit.close(self, m)


func _charge(m: DuelMatch, seat: int, form: String) -> void:
	var commands := preload("res://scripts/duel/duel_commands.gd")
	var client := commands.new()
	var server := commands.new()
	var path := stroke("M", form, 0.25, 0.15, -1, {"screen": Vector2(1280, 720)})
	t.check(client.stroke(path), "begin " + form)
	for k in 100:
		if not client.stroke_running():
			break
		t.check(server.apply(m, client.sample(m.round_i), seat), "authoritative pen from seat " + str(seat))
		await Kit.steps(self, 4)


func test_third_seat_strikes_fourth_and_departure_ends_an_active_channel() -> void:
	var m := Kit.start(self, GROUP)
	await _start(m)
	await Kit.steps(self, 48)
	var journal := []
	m.court.get_node("CastRecord").resolved.connect(func(data: Dictionary): journal.append(data))
	await _charge(m, 2, "bolt")
	var caster: Caster = m.casters[2]
	var foe := m.wizard(3).f
	t.check(caster.fire({"point": foe.torso.global_position}), "third player aims across the ice")
	await Kit.steps(self, 112)
	t.check(m.last_contacts.has(3) and m.last_contacts[3].school == "fire", "fourth seat receives a fire hit")
	t.check(not m.last_contacts.has(0) and not m.last_contacts.has(1), "other seats unaffected")
	t.check(journal.any(func(e): return e.slot == 2 and e.surface == "body"), "authoritative contact belongs to third caster")
	await _charge(m, 2, "beam")
	m.inputs[2].press(R)
	t.check(caster.beam_held(), "third player channels a beam")
	m.court.rules._out(m.wizard(2), "left")
	t.check(not caster.beam_held() and not m.inputs[2].fire_held, "leaving stops an active beam immediately")
	await Kit.close(self, m)


func test_extra_seats_are_private_group_only() -> void:
	for change in [{"party": false}, {"ranked": true}, {"mode": "bot"}, {"dedicated": false}, {"arena": "courtyard"}, {"players": 5}]:
		var opts := GROUP.duplicate()
		opts.merge(change, true)
		var m := Kit.start(self, opts)
		t.check(m.opts.players == 2 and m.bowed.size() == 2 and m.court.wizards.size() == 2, "normal pair " + str(change))
		await Kit.close(self, m)


func test_whirlwind_and_timed_dash() -> void:
	var opts := GROUP.duplicate()
	opts.seed = 6
	var m := Kit.start(self, opts)
	await _start(m)
	await Kit.steps(self, 55)
	m.clock = Tuning.f("party.first_s") + Tuning.f("party.interval_s") - 0.075
	t.eq(Pulse.current(m).id, "whirl", "server event")
	var a := m.wizard(0).f.torso.global_position
	var center := Pulse.center(m)
	var tangent := Vector3(a.z - center.z, 0, center.x - a.x).normalized()
	t.check(DuelDodge.of(m.wizard(1)).dodge(Vector3.RIGHT), "B moves through the pulse")
	await Kit.steps(self, 80)
	var shift := (m.wizard(0).f.torso.global_position - a).dot(tangent)
	print("   whirl travel ", shift)
	t.check(shift > 0.75 and shift < 3.0, "visible tangential stagger")
	var dodged := m.round_log.filter(func(e): return e.what == "pulse_dodged")
	t.check(dodged.size() == 1 and dodged[0].slot == 1, "only B escapes this pulse")
	t.eq(m.court.rules.voxels_lost(m.wizard(0)), 0, "wind itself does not deal damage")
	await Kit.close(self, m)


func test_party_leap_follows_facing_then_rush_helps_only_survivors() -> void:
	var opts := GROUP.duplicate()
	opts.seed = 2
	var m := Kit.start(self, opts)
	await _start(m)
	await Kit.steps(self, 48)
	var a := m.wizard(0).f.torso.global_position
	m.clock = Tuning.f("party.first_s") + Tuning.f("party.interval_s") - 0.05
	t.eq(Pulse.current(m).id, "leap", "second event follows seed")
	var forward := Pulse.facing(m, 0)
	var apex := 0.0
	for i in 146:
		await get_tree().physics_frame
		apex = maxf(apex, m.wizard(0).f.torso.global_position.y - a.y)
	var travel := (m.wizard(0).f.torso.global_position - a).dot(forward)
	print("   leap height ", apex, " forward ", travel)
	t.check(apex > 0.4 and travel > 0.8 and not m.wizard(0).airborne(), "forward takeoff and landing")
	m.court.rules._out(m.wizard(3), "left")
	for slot in 4:
		var pool: ManaPool = m.casters[slot].pool
		pool.mana = 20.0
		pool.last_cast_time = pool.time
		var dash := DuelDodge.of(m.wizard(slot))
		dash.charges = 0
		dash.refill = [0.0, 0.0]
	m.clock = Tuning.f("party.first_s") + 3 * Tuning.f("party.interval_s") - 0.05
	t.eq(Pulse.current(m).id, "rush", "rush is the next special")
	await Kit.steps(self, 14)
	for slot in 4:
		var dash := DuelDodge.of(m.wizard(slot))
		t.eq(m.casters[slot].pool.mana == Tuning.f("mana.max"), slot != 3, "live mana")
		t.eq(dash.charges == Tuning.i("defense.dodge_charges") and dash.refill.is_empty(), slot != 3, "live dash charges")
	m.casters[0].pool.mana -= 17.0
	await Kit.steps(self, 10)
	t.check(m.casters[0].pool.mana < Tuning.f("mana.max"), "afterglow cannot pay again")
	await Kit.close(self, m)


func test_spark_carrier_is_safe_and_push_scales_with_distance() -> void:
	var opts := GROUP.duplicate()
	opts.seed = 8
	var m := Kit.start(self, opts)
	await _start(m)
	await Kit.steps(self, 52)
	m.clock = 15.94
	var event := Pulse.current(m)
	t.check(event.id == "spark" and event.get("holder") == 0, "A carries the spark")
	var source := m.wizard(0).f.torso.global_position
	var far := m.wizard(1).f.torso.global_position
	var near := m.wizard(2).f.torso.global_position
	var axis := (near - source).normalized()
	t.check(Pulse.spark_strength(source, source) > Pulse.spark_strength(source, near) and Pulse.spark_strength(source, near) > 0.0 and Pulse.spark_strength(source, far) == 0.0, "strength falls to zero outside the ring")
	t.check(DuelDodge.of(m.wizard(3)).dodge((source - m.wizard(3).f.torso.global_position).normalized()), "D dashes inside the radius")
	await Kit.steps(self, 74)
	var push := (m.wizard(2).f.torso.global_position - near).dot(axis)
	print("   spark outward travel ", push)
	t.check(push > 0.30, "C travels away from A")
	t.check(source.distance_to(m.wizard(0).f.torso.global_position) < 0.3 and far.distance_to(m.wizard(1).f.torso.global_position) < 0.3, "carrier and distant rival stay put")
	t.check(m.round_log.any(func(e): return e.what == "pulse_dodged" and e.slot == 3), "D timed the dash")
	t.eq(m.round_log.filter(func(e): return e.what == "party" and e.id == "spark").size(), 1, "one detonation")
	await Kit.close(self, m)


func test_quake_rewards_jumps_and_spares_shielded_and_eliminated_wizards() -> void:
	var opts := GROUP.duplicate()
	opts.open_arena = true
	opts.seed = 7
	var m := Kit.start(self, opts)
	await _start(m)
	await Kit.steps(self, 52)
	m.clock = 15.94
	t.eq(Pulse.current(m).id, "quake", "ground wave announced")
	m.leave_open(3)
	m.protected_until[2] = m.clock + Tuning.f("open.protection_s")
	m.wizard(2).f.untouchable = true
	var stand := m.wizard(0).f.torso.global_position
	var jump := m.wizard(1).f.torso.global_position
	var shield := m.wizard(2).f.torso.global_position
	var away := -Pulse.facing(m, 0)
	t.check(m.wizard(1).jump(), "B takes off")
	var peak := 0.0
	for i in 92:
		await get_tree().physics_frame
		peak = maxf(peak, m.wizard(0).f.torso.global_position.y - stand.y)
	var move := (m.wizard(0).f.torso.global_position - stand).dot(away)
	var jumped := m.round_log.filter(func(e): return e.what == "pulse_jumped")
	print("   quake height ", peak, " backwards ", move)
	t.check(peak > 0.35 and move > 0.45, "A is thrown up and back")
	t.check(jumped.size() == 1 and jumped[0].slot == 1 and absf((m.wizard(1).f.torso.global_position - jump).dot(away)) < 0.3, "B clears the quake")
	t.check(m.wizard(2).f.torso.global_position.distance_to(shield) < 0.3 and m.is_out(3), "C is immune and D remains out")
	t.eq(m.court.rules.voxels_lost(m.wizard(0)), 0, "the pulse itself does no damage")
	await Kit.close(self, m)


func test_spark_guest_sees_transfer_after_departure_and_no_duplicate_push() -> void:
	var opts := GROUP.duplicate()
	opts.erase("dedicated")
	opts.merge({"local_slot": 2, "replica": true, "open_arena": true, "seed": 8}, true)
	var m := Kit.start(self, opts)
	preload("res://scripts/duel/duel_pose.gd").new().freeze(m, 2)
	var view: Variant = preload("res://scripts/duel/party_view.gd").attach(m)
	m._set_phase("fight")
	m.clock = 14.5
	await Kit.steps(self, 4)
	t.check(view._holder == 0 and view._hint.text == Loc.t("Avoid %s or dash") % "A", "guest sees carrier by letter")
	m.court.rules.out[m.wizard(0).get_instance_id()] = "left"
	m.protected_until[1] = 16.5
	m.clock = 15.2
	await Kit.steps(self, 4)
	t.check(view._holder == 2 and view._hint.text == Loc.t("You glow! Chase a rival") and view._glints.count > 0, "spark skips protected B and reaches local C")
	m.clock = 16.1
	await Kit.steps(self, 3)
	t.check(view._fired == 2 and not m.court.has_node("PartyRules"), "one local flash and no local impulses")
	m.clock = 31.5
	await Kit.steps(self, 3)
	t.check(view._id == "quake" and view._hint.text == Loc.t("Jump or dash"), "late poses still show the right cue")
	await Kit.close(self, m)


func test_offline_party_every_other_wizard_is_a_target() -> void:
	for arena in ["lake", "library"]:
		var m := Kit.start(self, {"mode": "bot", "training": true, "foe": "bot", "party": true,
			"players": 4, "arena": arena, "bot_tier": 2, "seed": 7})
		t.check(m.opts.training and m.opts.party and not m.opts.teams and m.training_bots.size() == 3, "A versus three")
		t.check(m.court.has_node("PartyRules") and m.court.get_node("DuelSpells").team_cast == null, "solo rules only")
		for i in 4:
			for j in 4:
				t.check(not m.same_team(i, j) and SpellHits.damage_scale(i, m.wizard(j).f) == 1.0, "no partners")
		_bow(m, 0)
		t.check(await Kit.wait_phase(self, m, "fight", 240), "all three bots bow")
		var cast := {}
		for bot in m.training_bots:
			bot.caster.cast.connect(func(ev: CastEvent):
				if ev.stroke != null and ev.stroke.size() > 2:
					cast[ev.slot] = true)
		for i in 9 * Engine.physics_ticks_per_second:
			await get_tree().physics_frame
			if cast.size() == 3:
				break
		t.eq(cast.size(), 3, "three opponents cast in " + arena)
		await Kit.close(self, m)
