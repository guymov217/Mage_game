extends "res://tests/duel_a_kit.gd"
## Full team charges on a real lake. Only the expiry boundary advances
## the match clock and only the overlap fixture adds a second steam field.
const Kit := preload("res://tests/duel_c_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const Gust := preload("res://scripts/duel/team_gust.gd")
const Cue := preload("res://scripts/duel/team_gust_cue.gd")


func _room(world: World, players: int, replica := false) -> DuelMatch:
	var m := DuelMatch.start(self, {"arena":"lake", "mode":"net", "players":players, "party":true, "teams":true,
		"dedicated":not replica, "replica":replica, "headless":true, "probe":true, "seed":7, "local_slot":0})
	world.bind(m, not replica)
	if replica:
		m._set_phase("fight")
		return m
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 30), "live bows")
	await Kit.steps(self, 48)
	for slot in players:
		var x := -1.7 if slot % (players >> 1) == 0 else (1.7 if slot % (players >> 1) == 1 else 5.5)
		# Stay clear of the 4-seat wooden screen at z=-6.15 even at
		# full backward wand reach. The first impact must be on ice.
		var z := 4.25 if slot < (players >> 1) else -3.7
		m.wizard(slot).f.teleport(Vector3(x, 0.0, z), true)
	await Kit.steps(self, 24)
	return m


func _ink(symbol: String) -> Stroke:
	return stroke(symbol, "bolt", 0.23, 0.0, 12, {"speed":1.2, "screen":Vector2(1280, 720)})


func _load_air(m: DuelMatch) -> void:
	var pen := [Commands.new(), Commands.new()]
	var server := [Commands.new(), Commands.new()]
	for i in 2:
		t.check(pen[i].stroke(_ink("spiral")), "start two real Air glyphs")
	for k in 100:
		if not pen[0].stroke_running() and not pen[1].stroke_running():
			break
		for i in 2:
			t.check(server[i].apply(m, pen[i].sample(m.round_i), i), "the host accepted each stroke")
		await Kit.steps(self, 4)
	for i in 2:
		var cs: Caster = m.casters[i]
		t.check(cs.charge != null and cs.last_event.spec.subject == "air" and cs.last_event.mana_before > cs.last_event.mana_after,
			"one paid Air Bolt per wizard")


func _screen(m: DuelMatch) -> Mix:
	var first := m.score.size() >> 1
	for slot in [first, first + 1]:
		var cs: Caster = m.casters[slot]
		var at := Vector3.RIGHT * (0.44 if slot == first else 0.0)
		cs._on_released(_ink("M" if slot == first else "wave"), at)
		t.check(cs.fire({"point":at}), "two opposing casts form a real screen")
		if slot == first:
			await Kit.steps(self, 16)
	for k in 86:
		for mix in m.court.get_node("DuelSpells").get_children():
			if mix is Mix and mix.kind == "steam_cloud" and not mix.active.is_empty():
				return mix
		await Kit.steps(self, 1)
	t.check(false, "the combined impact made steam")
	return null


func _answer(m: DuelMatch, at: Vector3, how: String) -> void:
	if how == "cancel":
		m.casters[0].drop_charge("dropped")
	else:
		t.check(m.casters[0].fire({"point":at}), "first wind leaves the wand")
	await Kit.steps(self, 17)
	t.check(not m.round_log.any(func(e): return e.what == "team_gust"), "no free cut from an opener")
	if how == "late":
		m.clock += Tuning.f("teams.shared_s")
	var cs: Caster = m.casters[1]
	var before := cs.pool.mana
	t.check(cs.fire({"point":at}) and is_equal_approx(cs.pool.mana, before), "real second release, no refund")
	var shared: bool = cs.last_event.get_meta("shared_with", -1) == 0
	t.eq(shared, how not in ["cancel", "late"], "ordinary TeamCast timing and release gate")
	await Kit.steps(self, 78)


func test_both_paid_air_bolts_must_fly_through_the_same_live_steam_and_only_one_screen_clears() -> void:
	var world := World.new()
	var m := await _room(world, 4)
	await _load_air(m)
	var mix := await _screen(m)
	if mix == null:
		await Kit.close(self, m)
		return
	var focus := Cue.point(mix)
	var field := mix.active[0]
	t.check(focus.is_finite() and mix.obscures(focus - Vector3.BACK, focus + Vector3.BACK), "a real blind spot holds the signal")
	var first := world.drain()
	var id := -1
	for row: Array in first:
		if row[0] == "field" and row[3] == "steam_cloud":
			id = row[1]
	t.check(id > 0, "the field exists on the reliable stream")
	# Identical coordinates, distinct identity. One team pair cannot spend both.
	mix._add(field.at, field.to, field.shape, field.radius, field.life, 0.0, null)
	t.check(absf(field.at.z) < 1.5 and field.at.y < 0.3, "open ice, not the wooden screen behind the wand")
	# Aim at the actual ice under the cue, as an ordinary reticle can do.
	await _answer(m, Vector3(focus.x, 0.0, focus.z), "together")
	t.eq(m.round_log.filter(func(e): return e.what == "team_gust").size(), 1, "one paid wind cut")
	t.check(float(field["until"]) < float(field.born) + float(field.life)
		and mix.active.size() == 1 and not is_same(mix.active[0], field), "only the first screen was dispersed early")
	var end := world.drain()
	t.check(end.has(["clear", id]) and end.has(["shared", 1, "air", "air"])
		and m.court.get_node("DuelSpells").casts == 4, "same four casts and existing reliable clear")
	await Kit.close(self, m)
	var peer := await _room(world, 4, true)
	if t.check(world.apply(bytes_to_var(var_to_bytes(first))) and world._fields.has(id), "guest receives active screen"):
		var fog: Node = world._fields[id]
		t.check(Cue.point(fog).is_equal_approx(focus), "host and guest aim at the very same fixed point")
		var cam := Camera3D.new()
		peer.court.add_child(cam)
		cam.global_position = focus + Vector3.BACK * 5.0
		cam.look_at(focus)
		cam.current = true
		var cue: Variant = Cue.attach(peer)
		var fields: Array[Node] = [fog]
		cue.update_cue(peer, 0, cam, fields)
		t.check(cue.visible and cue.count == 34 and not cue.tip.is_empty(), "two readable feather vanes on the replica")
		t.check(world.apply(bytes_to_var(var_to_bytes(end))) and not world._fields.has(id)
			and not peer.court.has_node("DuelSpells/TeamGust"), "guest clears the exact field without local physics")
	await Kit.close(self, peer)


func test_cover_a_cancelled_or_an_expired_partner_never_part_the_screen_in_a_trio() -> void:
	for how: String in ["wall", "late", "cancel", "together"]:
		var world := World.new()
		var m := await _room(world, 6)
		for slot in 2:
			m.casters[slot]._on_released(_ink("spiral"), Vector3.ZERO)
		var mix := await _screen(m)
		if mix == null:
			await Kit.close(self, m)
			return
		var focus := Cue.point(mix)
		var field := mix.active[0]
		if how == "wall":
			var wall := StaticBody3D.new()
			wall.collision_layer = VoxelPart.LAYER_WORLD
			var node := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(7.0, 4.0, 0.35)
			node.shape = box
			wall.add_child(node)
			m.court.add_child(wall)
			wall.global_position = Vector3(0.0, 1.6, 2.5)
			await Kit.steps(self, 3)
		await _answer(m, focus, how)
		var spent := float(field["until"]) < float(field.born) + float(field.life)
		t.eq(spent, how == "together", "trio screen, " + how)
		t.eq(m.round_log.any(func(e): return e.what == "team_gust"), spent, "the receipt matches the real field")
		await Kit.close(self, m)


func test_air_cut_remains_private_team_play_including_offline_team_practice() -> void:
	var m := Kit.start(self, {"arena":"lake", "mode":"bot", "foe":"bot", "training":true, "teams":true, "players":4})
	t.check(Gust.enabled(m) and m.court.has_node("DuelSpells/TeamGust"), "available with offline allies")
	for key in ["ranked", "cup", "coop", "open_arena", "party", "school_lab"]:
		m.opts[key] = true
		t.check(not Gust.enabled(m), "exclude " + key)
		m.opts[key] = false
	await Kit.close(self, m)
	var solo := Kit.start(self, {"arena":"courtyard"})
	t.check(not Gust.enabled(solo) and not solo.court.has_node("DuelSpells/TeamGust"), "ordinary duel unchanged")
	await Kit.close(self, solo)
