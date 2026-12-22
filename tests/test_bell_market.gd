extends "res://tests/duel_a_kit.gd"
## Real room construction, shape casts and replica reconstruction, no socket.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Frames := preload("res://scripts/duel/duel_frames.gd")
const Server := preload("res://scripts/duel/league/league_server.gd")
const Draft := preload("res://scripts/duel/draft_view.gd")
const Hall := preload("res://scripts/duel/league/queue_view.gd")
const Arenas := DuelMatch.Arenas
const MAP := "bell_market"


class Mailbox extends RefCounted:
	var last: Dictionary

	func send_to(_peer: int, _channel: String, packet: Dictionary, _reliable := true) -> void:
		last = packet.duplicate(true)


func _room(count: int, guest := false) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "arena":MAP, "party":true, "teams":count == 6, "players":count,
		"open_arena":count == 8, "replica":guest, "dedicated":not guest, "local_slot":1})
	m._fight()
	return m


func test_market_rotation_is_social_and_never_a_ranked_candidate() -> void:
	t.eq(Arenas.from_args(["--duel-map", MAP]), MAP, "the launcher names a real map")
	t.check(MAP in Arenas.GROUP and MAP in Arenas.SOCIAL and MAP not in Arenas.CASUAL, "dedicated social pool")
	for pairs: bool in [false, true]:
		for trial: bool in [false, true]:
			t.check(MAP not in Arenas.ranked_pool(pairs, trial), "no rated selection")
	t.check(not Arenas.valid(MAP, true), "no cup selection")
	var mail := Mailbox.new()
	var server := Server.new()
	server.net = mail
	server._next[2] = Arenas.SOCIAL.find(MAP)
	for peer in [2, 3]:
		server.profiles[peer] = {"handle":str(peer), "look":null}
		server.line.add(peer, false, {"games":0, "rating":1200}, false, true)
	server._pair()
	t.check(server.party and mail.last.op == "draft" and mail.last.arena == MAP, "party rotation advertised to both seats")
	server.net = null
	server.free()
	var bad := Kit.start(self, {"mode":"net", "dedicated":true, "ranked":true, "evaluate_maps":true, "arena":MAP})
	t.eq(bad.opts.arena, "courtyard", "forced evaluation cannot bypass the map pool")
	await Kit.close(self, bad)


func test_hall_shows_market_only_on_the_correct_door() -> void:
	var hall := Hall.open(self) as Hall
	var previous := Loc.code()
	for locale: Array in Loc.LANGS:
		Loc.apply(locale[0])
		hall.show_lobby({"arenas":Arenas.CASUAL, "ranked_arenas":Arenas.RANKED, "party_arenas":Arenas.SOCIAL})
		var text := Draft.arena_title(MAP)
		var party := hall.page.get_node("PartyArenas") as Label
		t.check(not text.is_empty() and text in party.text and text not in hall.page.get_node("CasualArenas").text, "rotation " + locale[0])
		t.check(not Draft.arena_hint(MAP).is_empty(), "a local tip " + locale[0])
		var font := party.get_theme_font("font")
		for row in party.text.split("\n"):
			t.check(font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, party.get_theme_font_size("font_size")).x <= party.size.x,
				"market fits " + locale[0])
		await get_tree().process_frame
	Loc.apply(previous)
	hall.show_queue(false, 1, -1, true)
	t.check(Draft.arena_title(MAP) in hall.page.get_node("Arenas").text, "queue keeps the rotation")
	hall.show_friends(2, 8, MAP, false, 1, true)
	t.eq(hall.page.get_node("ArenaHint").text, Draft.arena_hint(MAP), "friends learn the counter")
	hall.queue_free()
	await get_tree().process_frame


func test_all_open_pads_and_team_spokes_are_clear() -> void:
	for count: int in [6, 8]:
		var m := _room(count)
		await Kit.steps(self, 4)
		var c := m.court
		var r: Variant = c.relics
		t.check(c.spawns.size() == count and c.screens.size() == count and c.low_walls.size() == count, "one sector per seat")
		t.check(r.props.size() == count * 3 and r.signs.size() == count, "interactive streets")
		t.check(m.opts.teams == (count == 6) and m.opts.open_arena == (count == 8), "room rules")
		for p: Dictionary in r.props:
			if p.kind != "seed":
				t.check(r.contact(p.body, "fire", 0), "arm every launch and blast")
		for i in count:
			var pad: Vector3 = c.spawns[i].position
			t.check(c.safe_return(pad), "spawn outside every armed effect")
			if count == 8:
				for j in i:
					t.check(pad.distance_to(c.spawns[j].position) >= Tuning.f("open.return_m"), "return separation")
			else:
				t.check((pad + c.spawns[(i + 3) % 6].position).length() < 0.01, "opposite player has the same approach")
			var check := PhysicsRayQueryParameters3D.create(pad + Vector3.UP, Vector3.UP, VoxelPart.LAYER_WORLD)
			t.check(c.get_world_3d().direct_space_state.intersect_ray(check).is_empty(), "opening shot")
		var frame := Pose.new().capture(m, count - 1)
		frame.seq = 1
		t.check(not Frames.split(frame).is_empty(), "full room fits the network frame")
		await Kit.close(self, m)


func _bolt(m: DuelMatch, school: String, at: Vector3) -> void:
	var ev := CastEvent.new()
	ev.tip = at + Vector3.UP * 3.0
	ev.aim_dir = Vector3.DOWN
	ev.lock_point = at
	ev.caster = m.wizard(0)
	ev.slot = 0
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	ctx.aim_dir = ev.aim_dir
	var rec := Recognizer.new()
	var glyph: String = Grammar.school(school).symbol
	for salt in 60:
		var path := stroke(glyph, "bolt", 0.25, 0.12, hash(school + "bolt") % 100000 + salt, {"screen":Vector2(1600, 900)})
		var spec := Grammar.compose(rec.recognize(path, {"symbols":Caster.mvp_symbols()}), ctx)
		if spec != null and spec.subject == school and spec.form == "bolt" and not spec.backfire and spec.quality == RecognitionResult.Quality.CLEAN:
			ev.spec = spec
			break
	if t.check(ev.spec != null, "recognized " + school):
		t.check(m.court.get_node("DuelSpells").execute(ev) != null, "real release")
		await Kit.steps(self, 58)


func test_bolt_rings_and_water_silences_before_launch() -> void:
	var m := _room(2)
	await Kit.steps(self, 6)
	var r: Variant = m.court.relics
	var bell: Dictionary = r.props[0]
	t.eq(bell.kind, "bell", "two-seat variant has the same fixture")
	await _bolt(m, "fire", bell.foot + Vector3.UP)
	t.check(bell.state == r.ACTIVE and not r.safe(bell.foot), "live warning excludes unsafe returns")
	var deadline: float = bell.due
	t.check(not r.contact(bell.body, "fire", 0) and bell.due == deadline, "a beam cannot postpone the bell")
	await _bolt(m, "water", bell.foot + Vector3.UP)
	t.check(bell.state == r.READY and bell.due == 0.0 and bell.owner == -1, "water cancels the scheduled pulse")
	m.clock = deadline
	await Kit.steps(self, 3)
	t.check(bell.state == r.READY and not r.contact(bell.body, "ice", 1), "no stale strike or cold trigger")
	await Kit.close(self, m)


func test_bell_lifts_one_exposed_enemy_and_spares_friends() -> void:
	var m := _room(6)
	await Kit.steps(self, 8)
	var r: Variant = m.court.relics
	var bell: Dictionary = r.props[0]
	var p: Vector3 = bell.foot
	var n := p.normalized()
	var side := n.cross(Vector3.UP)
	var victim := m.wizard(3).f
	m.wizard(1).f.teleport(p + side * 2.0, true)
	victim.teleport(p - n * 2.0, true)
	m.wizard(4).f.teleport(p + n * 3.0, true)
	var block := p + n * 1.58
	# FloorLayer has a one metre depth. Place it across the 1.05 m
	# source-to-chest ray so this is solid cover, not a floating shelf.
	var screen := FloorLayer.build(m.court, Rect2(block.x - 0.42, block.z - 0.42, 0.84, 0.84), 1.55, false)
	await Kit.steps(self, 5)
	var origin := Vector3(p.x, 1.05, p.z)
	var rear := m.wizard(4).f.torso.global_position
	t.check(rear.distance_to(origin) < bell.radius, "covered enemy would otherwise be in range")
	var ray := PhysicsRayQueryParameters3D.create(origin, rear, VoxelPart.LAYER_WORLD, [bell.body.get_rid()])
	t.eq(m.court.get_world_3d().direct_space_state.intersect_ray(ray).get("collider"),screen,"cover crosses the launch ray")
	t.check(r.contact(bell.body, "air", 0), "prime a chime")
	m.clock = float(bell.due) + 0.01
	await Kit.steps(self, 4)
	var hits := m.round_log.filter(func(e): return e.what == "hazard" and e.kind == "bell")
	t.check(hits.size() == 1 and hits[0].victims == [3], "ally and second opponent behind cover stay put")
	t.check(victim.alive and victim.torso.linear_velocity.y > 0.25, "physical upward impulse")
	t.check(bell.state == r.SPENT and bell.body.collision_layer == 0 and not r.contact(bell.body, "earth", 1), "only one impulse")
	await Kit.close(self, m)


func test_late_replica_recovers_countdown_cover_and_rearm() -> void:
	var m := _room(8)
	await Kit.steps(self, 6)
	var r: Variant = m.court.relics
	var layout := Arenas.layout(m.court)
	var pose := Pose.new()
	t.check(r.contact(r.props[0].body, "earth", 1) and r.contact(r.props[1].body, "water", 2), "activate two different fixtures")
	await Kit.steps(self, 84)
	var active := pose.capture(m)
	m.clock = float(r.props[0].due) + 0.05
	await Kit.steps(self, 3)
	var spent := pose.capture(m)
	m.clock = float(r.props[0].due) + 0.05
	await Kit.steps(self, 3)
	var ready := pose.capture(m)
	t.eq(Arenas.layout(m.court), layout, "state changes leave the layout fingerprint intact")
	await Kit.close(self, m)
	m = _room(8, true)
	pose.freeze(m, 1)
	await Kit.steps(self, 5)
	r = m.court.relics
	var bell: Dictionary = r.props[0]
	t.eq(Arenas.layout(m.court), layout, "same sectors and fixture IDs")
	t.check(not r.contact(bell.body, "earth", 1), "guest activation refused")
	var bad := active.duplicate(true)
	bad.relics[0] = r.GROWN
	t.check(not pose.apply(m, bad) and bell.state == r.READY, "impossible state rejected")
	t.check(pose.apply(m, active) and pose.apply(m, active) and bell.state == r.ACTIVE and bell.owner == 1, "idempotent active frame")
	t.check(r.props[1].state == r.GROWN and r.props[1].shape.shape.size.y > 2.0, "live hedge blocks spells on both ends")
	t.check(pose.apply(m, spent) and bell.state == r.SPENT and bell.body.collision_layer == 0, "vacated lane")
	t.check(pose.apply(m, ready) and bell.state == r.READY and bell.body.collision_layer != 0, "open match renews empty fixture")
	await Kit.close(self, m)
