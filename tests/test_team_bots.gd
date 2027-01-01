extends Node
## Team training uses the same virtual hands, recognizer and delayed
## perception as the solo opponent. Only the sightline fixture is mocked.
const Kit := preload("res://tests/duel_c_kit.gd")
var t


class Screens extends BotEyes:
	var hidden := []

	func visible(_cam: MagisterCam, p: Vector3, _rival: Fighter = null) -> bool:
		return p not in hidden


func _room(arena: String, seats := 4) -> DuelMatch:
	return DuelMatch.start(self, {"mode": "bot", "teams": true, "training": true, "foe": "bot",
		"arena": arena, "players": seats, "headless": true, "bot_tier": 2, "seed": 7})


func test_only_visible_opponents_and_their_own_input() -> void:
	var m := _room("lake")
	var eyes := Screens.new(0.0)
	eyes.reaction_s = 0.0
	var watcher: CasterInput = m.inputs[3]
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	eyes.hidden = [a, b]
	t.check(eyes.see(m.court, watcher, 0.0).foe.is_empty(), "a visible teammate is not a target")
	eyes.hidden = [a]
	t.eq(eyes.see(m.court, watcher, 0.1).foe.get("slot"), 1, "only B exposed")
	t.check(eyes.enemy_input == m.inputs[1], "read B's own trace")
	eyes.hidden = [b]
	t.eq(eyes.see(m.court, watcher, 0.2).foe.get("slot"), 0, "switched as B reached cover")
	t.check(eyes.enemy_input == m.inputs[0], "no stale read of B's pen")
	m.court.rules._out(m.wizard(0), "ko")
	t.check(eyes.see(m.court, watcher, 0.3).foe.is_empty(), "eliminations never expose a hidden survivor")
	eyes.hidden = []
	t.eq(eyes.see(m.court, watcher, 0.4).foe.get("slot"), 1, "B emerged")
	await Kit.close(self, m)


func test_partner_in_a_firing_lane_and_reaction_delay() -> void:
	var m := _room("lake")
	var eyes := Screens.new(0.0)
	var watcher: CasterInput = m.inputs[3]
	var origin := m.wizard(3).f.torso.global_position
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var partner := m.wizard(2).f.torso
	var old := partner.global_position
	# One snapshot only. No physics step runs with the torso moved.
	partner.global_position = origin.lerp(a, 0.5)
	t.check(eyes.see(m.court, watcher, 0.0).is_empty(), "no instant answer from the team controller")
	partner.global_position = old
	eyes.hidden = [b]
	var snapshot := eyes.see(m.court, watcher, eyes.reaction_s)
	t.eq(snapshot.foe.get("slot"), 1, "C shielding A made D choose B")
	t.check(snapshot.allies.size() == 1 and snapshot.allies[0].is_equal_approx(origin.lerp(a, 0.5)), "queued sighting owns the visible ally position")
	t.eq(eyes.see(m.court, watcher, 2.0 * eyes.reaction_s).foe.get("slot"), 0, "A is visible after C moves")
	await Kit.close(self, m)


func test_bots_open_lanes_and_draw_in_both_arenas() -> void:
	for arena in ["lake", "library"]:
		var m := _room(arena)
		var ci: CasterInput = m.inputs[0]
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
		t.check(await Kit.wait_phase(self, m, "fight", 240), "three teammates and opponents bowed")
		var artists := {}
		var casts := {}
		for bot in m.training_bots:
			bot.caster.cast.connect(func(ev: CastEvent) -> void:
				if ev.stroke != null and ev.stroke.size() > 2:
					casts[ev.slot] = true)
		for i in 8 * Engine.physics_ticks_per_second:
			await get_tree().physics_frame
			for bot in m.training_bots:
				if bot.input.drawing:
					artists[bot.wizard.slot] = true
			if casts.size() == 3:
				break
		print("   training ", arena, " drew=", artists.keys(), " cast=", casts.keys(), " clock=", m.clock)
		t.eq(artists.size(), 3, arena + " all three found a target")
		t.check(casts.has(1) and (casts.has(2) or casts.has(3)), arena + " both sides cast via recognizer")
		await Kit.close(self, m)


func test_trio_five_bots_draw_and_avoid_both_allies() -> void:
	for arena in ["lake", "library"]:
		var m := _room(arena, 6)
		t.check(m.training_bots.size() == 5 and m.opts.teams and not m.opts.party, "trio training")
		var eyes := Screens.new(0.0)
		eyes.reaction_s = 0.0
		var snap := eyes.see(m.court, m.inputs[5], 0.0)
		var origin := m.wizard(5).f.torso.global_position
		t.eq(snap.allies.size(), 2, "both teammates visible")
		for friend in [3, 4]:
			t.check(BotAim.blocked(origin, m.wizard(friend).f.torso.global_position, snap.allies, 0.1), "avoid either ally")
		var ci: CasterInput = m.inputs[0]
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
		t.check(await Kit.wait_phase(self, m, "fight", 240), "six bows")
		var casts := {}
		for bot in m.training_bots:
			bot.caster.cast.connect(func(ev: CastEvent) -> void:
				if ev.stroke != null and ev.stroke.size() > 2:
					casts[ev.slot] = true)
		for i in 10 * Engine.physics_ticks_per_second:
			await get_tree().physics_frame
			if casts.size() == 5:
				break
		print("   trios ", arena, " cast=", casts.keys(), " clock=", m.clock)
		t.eq(casts.size(), 5, arena + " all five fired through the recognizer")
		await Kit.close(self, m)
