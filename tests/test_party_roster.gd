extends Node
## The spectator follows the out bits sent in a pose, even if a fighter
## disconnected without dying and the guest got no local death signal.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
var t


func _guest(count: int, seat: int) -> DuelMatch:
	return Kit.start(self, {"mode": "net", "arena": "lake", "party": true, "players": count,
		"replica": true, "local_slot": seat, "round_s": 45.0, "final_test_at_s": 30.0})


func test_deathmatch_spectates_then_returns_to_a_protected_body() -> void:
	var m := Kit.start(self, {"mode": "net", "arena": "lake", "party": true, "players": 8,
		"open_arena": true, "replica": true, "local_slot": 7})
	Pose.new().freeze(m, 7)
	var hud := m.court.hud
	await Kit.steps(self, 3)
	t.check(Loc.t("Deathmatch") in hud.caption_text() and "H" in hud.caption_text(), "bow identifies the eighth wizard")
	m._set_phase("fight")
	m.clock = 10.0
	m.score[6] = 11
	m.court.rules._out(m.wizard(7), "ko")
	m.return_at[7] = 15.0
	await Kit.steps(self, 3)
	t.check(hud.roster._order[0] == 6 and hud.roster.watching == 0 and m.cams[0].current, "scores update while spectating")
	t.eq(hud.roster.life_notice(), Loc.t("Respawn in %d s") % 5, "countdown starts")
	t.check("life" in hud.visible_elements() and not hud.rects().life.intersects(hud.rects().dial), "countdown clears match clock")
	m.score[2] = 13
	m.court.rules._out(m.wizard(2), "left")
	await Kit.steps(self, 3)
	t.check(hud.roster._order[0] == 6 and hud.roster._order.back() == 2, "a disconnected leader is out of contention")
	m.clock = 14.2
	t.eq(hud.roster.life_notice(), Loc.t("Respawn in %d s") % 1, "round up last second")
	m.clock = 15.0
	m.respawn(7, m.court.spawns[7].position, 0.0)
	await Kit.steps(self, 3)
	t.check(hud.roster.watching == -1 and m.cams[7].current, "restore the local camera")
	t.check(hud.caster == m.casters[7] and hud.pool == m.casters[7].pool, "keep local resources")
	t.check(m.wizard(7).f.hit_taken.is_connected(hud._on_hit), "damage indicators follow the new body")
	t.eq(hud.roster.life_notice(), Loc.t("Protected for %d s") % Tuning.i("open.protection_s"), "shield countdown")
	m.protected_until[7] = 0.0
	t.eq(hud.roster.life_notice(), "", "shield disappears as soon as it ends")
	m.clock = m.round_s() - 0.5
	t.eq(hud.dial_numeral(), 1, "clock counts down to time, with no final test")
	await Kit.close(self, m)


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


func test_letters_disappear_in_steam_and_blizzards_without_a_solid_wall() -> void:
	var m := _guest(3, 2)
	Pose.new().freeze(m, 2)
	var cam := Camera3D.new()
	m.court.add_child(cam)
	var head := m.wizard(0).f.head.global_position
	cam.global_position = head + Vector3(0, 2, 3)
	cam.look_at(head)
	cam.current = true
	var at := head.lerp(cam.global_position, 0.5)
	var roster: Variant = m.court.hud.roster
	await Kit.steps(self, 4)
	t.check(roster.markers.has(0), "clear sight line")
	# First the local material path, then the separate network visuals.
	var matter := m.court.matter
	matter.surface._cloud(matter, 1, at)
	await Kit.steps(self, 4)
	t.check(not roster.markers.has(0), "local quenching steam conceals the badge")
	matter.surface._tick_steam(matter, 10.0)
	await Kit.steps(self, 4)
	t.check(roster.markers.has(0), "local cloud expires")
	var wire := preload("res://scripts/duel/duel_world.gd").new()
	wire.bind(m, false)
	var profiles: Dictionary = Tuning.value("combo.duel_profiles")
	for key: String in ["fire+water", "water+fire", "ice+air"]:
		var profile: Dictionary = profiles[key]
		var offset := Vector3.RIGHT * 2.0 if profile.shape == "corridor" else Vector3.ZERO
		var event := ["field", 1, key, profile.id, profile.shape, at - offset, at + offset, profile.radius, 0.0, profile.life_s]
		t.check(wire.apply([event]), "replica receives " + key)
		await Kit.steps(self, 4)
		t.check(not roster.markers.has(0), "concealed by " + key)
		t.check(wire.apply([["clear", 1]]), "authoritative removal")
		await Kit.steps(self, 4)
		t.check(roster.markers.has(0), "visible again after " + key)
	t.check(wire.apply([["steam", wire._fuel.keys()[0], at]]), "replica receives surface steam")
	await Kit.steps(self, 4)
	t.check(not roster.markers.has(0) and matter.clouds.is_empty(), "visual steam alone conceals the badge")
	await Kit.close(self, m)


func test_open_beast_warning_target_and_concealment() -> void:
	var m := Kit.start(self, {"mode": "net", "arena": "lake", "party": true, "players": 4,
		"open_arena": true, "dedicated": true, "probe": true})
	var view: Variant = preload("res://scripts/duel/beast_view.gd").attach(m)
	m._fight()
	await Kit.steps(self, 8)
	t.check(not view.visible and view._marks == null, "no premature notices or headless world geometry")
	m.clock = Tuning.f("open.creature_every_s") - 2.0
	await Kit.steps(self, 4)
	t.check(not view.cid.is_empty() and not view.targeting and ceili(view.due) == 2, "shared arrival countdown")
	t.check(not view.get_rect().intersects(m.court.hud.roster.life_rect()), "warning below the return notice")
	var announced: String = view.cid
	m.clock = Tuning.f("open.creature_every_s") + 0.01
	await Kit.steps(self, 4)
	if not t.check(m.open_rules.beasts.active.size() == 1, "arrival"):
		await Kit.close(self, m)
		return
	var a: Creature = m.open_rules.beasts.active[0]
	t.eq(a.cid, announced, "the advertised species arrives")
	var cam := Camera3D.new()
	m.court.add_child(cam)
	cam.global_position = a.pos() + Vector3(0, 3, 0.6)
	cam.look_at(a.pos())
	cam.current = true
	await Kit.steps(self, 4)
	t.check(view.markers.has(a.serial), "visible beast has a label")
	var matter := m.court.matter
	matter.surface._cloud(matter, 1, a.pos().lerp(cam.global_position, 0.5))
	await Kit.steps(self, 4)
	t.check(not view.markers.has(a.serial), "steam conceals the world label")
	# Simulate a tell on the local seat, including an attack from out of sight.
	a.memory.target_slot = 0
	a.memory.warn_until = m.clock + 0.5
	view._process(0.0)
	t.check(view.targeting and view.cid == a.cid and view.markers.is_empty(), "personal hint without tracking through cover")
	m.protected_until[0] = m.clock + 1.0
	view._process(0.0)
	t.check(not view.targeting, "no false danger on a protected return")
	m.protected_until[0] = 0.0
	a.memory.target_slot = 2
	view._process(0.0)
	t.check(not view.targeting, "no alert for the wrong wizard")
	# Only sample the deterministic vertices in the headless test.
	var shapes := {}
	for id: String in ["alchemy_toad", "living_bell", "glyph_moth"]:
		var cells := []
		preload("res://scripts/duel/beast_marks.gd")._windup(cells, id, Vector3.ZERO, 2.0, 0.5)
		t.check(not cells.is_empty(), "telegraph for " + id)
		shapes[hash(cells.map(func(c): return c[0]))] = true
	t.eq(shapes.size(), 3, "independent attack shapes without color")
	await Kit.close(self, m)


func test_two_seats_keep_their_original_dial() -> void:
	var m := _guest(2, 1)
	var hud := m.court.hud
	await Kit.steps(self, 3)
	t.check(hud.roster == null and "roster" not in hud.visible_elements() and hud.foe_label.visible, "no group HUD on a pair")
	hud._on_match_ended(-1, [1, 1])
	t.check("1 – 1" in hud.word.text, "ordinary drawn match retains both scores")
	await Kit.close(self, m)
