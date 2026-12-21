extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")


func _start(arena: String, n: int, level: int, replica := false) -> DuelMatch:
	var m := Kit.start(self, {"mode": "net" if n > 1 else "coop", "arena": arena, "coop": true, "difficulty": level,
		"players": n, "dedicated": n > 1 and not replica, "replica": replica, "seed": 16})
	m._fight()
	await Kit.steps(self, 10)
	return m


func _arrive(m: DuelMatch) -> bool:
	for step in 160:
		if not m.coop_rules.beasts.active.is_empty():
			return true
		Fast.accelerate(m)
		await Kit.steps(self, 1)
	return false


func test_every_arena_survives_ten_waves_with_shared_boss_results() -> void:
	for i in DuelMatch.Arenas.CASUAL.size():
		var arena: String = DuelMatch.Arenas.CASUAL[i]
		var n: int = [1, 2, 3, 4, 1, 4][i]
		var m := await _start(arena, n, 1 + i % 3)
		var rules: Variant = m.coop_rules
		var seen := {}
		var bosses := {}
		var mage := false
		var pose := Pose.new()
		t.check(m.score.size() == n and m.court.wizards.size() == n and m.same_team(0, n - 1), "all seats on one side")
		t.check(m.bot == null and not m.opts.party and not m.opts.teams and not m.opts.open_arena, "no opposing duellist")
		m.clock = 180.0
		for step in 720:
			if m.decided:
				break
			Fast.accelerate(m)
			for enemy: Creature in rules.beasts.active:
				if enemy.boss:
					bosses[rules.wave] = enemy.cid
					enemy.memory.hp_ratio = 0.4
					rules.beasts._lock_attack(enemy, m.wizard(0).f.torso.global_position)
					t.eq(enemy.memory.phase, 2, "the second attack pattern unlocks below half health")
				mage = mage or enemy.cid == "mirror_double"
				seen[rules.wave] = true
			if not rules.beasts.active.is_empty() or not rules.beasts.upcoming().is_empty():
				var msg := pose.capture(m, 0)
				if not t.check(pose.valid_beasts(m, msg), "whole snapshot accepted on " + arena):
					break
			Fast.defeat(m)
			await Kit.steps(self, 1)
		print("   expedition ", arena, " seats=", n, " wave=", rules.wave, " sent=", rules._sent, " stage=", rules.stage)
		t.check(mage and seen.size() == 10, arena + " creatures and casters in all ten waves")
		t.eq(bosses, {5: "forgotten_lecturer", 10: "moth_mother"}, arena + " exactly two boss waves")
		t.check(rules.stage == "won" and m.decided and m.winner == 0 and m.score.count(10) == n, arena + " shared victory past normal round time")
		await Kit.close(self, m)


func test_a_survivor_brings_back_the_disarmed_but_not_disconnected_wizards() -> void:
	var m := await _start("lake", 3, 1)
	var rules: Variant = m.coop_rules
	t.check(await _arrive(m), "an active gate")
	Kit.both_hands_off(m.wizard(1).f)
	rules.depart(2)
	await Kit.steps(self, 3)
	t.check(m.is_out(1) and m.is_out(2) and not m.decided, "one survivor remains")
	m.clock += 12.0
	await Kit.steps(self, 3)
	t.check(m.life == [0, 0, 0] and m.is_out(1), "time alone never revives")
	for i in 80:
		if rules.cleared > 0:
			break
		Fast.accelerate(m)
		Fast.defeat(m)
		await Kit.steps(self, 1)
	t.check(rules.stage == "rest" and m.life == [0, 1, 0], "only the disarmed player returns")
	t.check(not m.is_out(1) and m.is_out(2) and m.protected_until[1] > m.clock, "fresh protected life")
	t.check(m.casters[1].pool.mana == Tuning.f("mana.max"), "replenished mana")
	await Kit.close(self, m)


func test_wipe_beats_a_simultaneous_clear_and_a_solo_loss_stays_final() -> void:
	for n in [1, 2]:
		var m := await _start("courtyard", n, 1)
		t.check(await _arrive(m), "active enemy")
		Fast.defeat(m)
		for slot in n:
			m.court.rules._out(m.wizard(slot), "ko")
		await Kit.steps(self, 3)
		t.check(m.decided and m.winner == -1 and m.coop_rules.stage == "lost", "team wipe")
		t.check(m.score.count(0) == n and m.life.count(0) == n, "no phantom clear or return")
		await Kit.close(self, m)


func test_three_difficulties_and_real_spell_contact() -> void:
	var limits := []
	var totals := []
	for level in [1, 2, 3]:
		var m := await _start("greenhouse", 2, level)
		var rules: Variant = m.coop_rules
		if t.check(await _arrive(m), "toad materializes"):
			var a: Creature = rules.beasts.active[0]
			var targets: Array = m.court.get_node("DuelSpells").foes_of(m.wizard(0))
			t.check(targets.has(a) and not targets.has(m.wizard(1).f), "automatic targeting ignores teammates")
			limits.append(a.memory.capacity)
			totals.append(rules._plan.size())
			var ev := HitEvent.new()
			ev.caster_id = 0
			ev.school = "earth"
			ev.kind = "blunt"
			ev.point = a.pos()
			ev.velocity = Vector3.FORWARD * 18.0
			ev.mass_kg = 1.0
			m.court.hits.push(ev, a, a.torso)
			m.court.hits.drain()
			await Kit.steps(self, 2)
			t.check(not is_instance_valid(a) or a.memory.hp_ratio < 1.0, "physical contact drains real health")
			var ally := m.wizard(1).f
			t.check(SpellHits.apply(ev, ally, ally.torso).is_empty(), "allied spell stopped")
		await Kit.close(self, m)
	t.check(limits.size() == 3 and limits[0] < limits[1] and limits[1] < limits[2], "resistance increases")
	t.check(totals.size() == 3 and totals[0] < totals[1] and totals[1] < totals[2], "more support enemies at each level")


func test_replica_recovers_between_gates_and_rejects_wrong_boss_or_score() -> void:
	var server := await _start("library", 2, 2)
	var pose := Pose.new()
	t.check(await _arrive(server), "first enemy")
	var snap := pose.capture(server)
	await Kit.close(self, server)
	var guest := await _start("library", 2, 2, true)
	pose.freeze(guest)
	for key in ["wave", "sent", "level", "cleared"]:
		var bad := snap.duplicate(true)
		bad.coop[key] = 99
		t.check(not pose.apply(guest, bad), key + " rejected")
	var forged := snap.duplicate(true)
	forged.beasts[0].cid = "moth_mother"
	t.check(not pose.apply(guest, forged), "early boss rejected")
	forged = snap.duplicate(true)
	forged.score[0] = 7
	t.check(not pose.apply(guest, forged) and guest.score == [0, 0], "no partial mutation")
	t.check(pose.apply(guest, snap), "restore mid-wave")
	var rules: Variant = guest.coop_rules
	t.check(rules.stage == "battle" and rules.beasts.active.size() == 1 and rules.beasts.active[0].torso.freeze, "frozen replica")
	rules.tick(120.0)
	t.eq(rules.cleared, 0, "client cannot simulate a clear")
	await Kit.close(self, guest)


func test_two_player_hud_spectates_the_survivor_then_restores_control() -> void:
	var m := Kit.start(self, {"mode": "net", "arena": "courtyard", "coop": true,
		"difficulty": 2, "players": 2, "replica": true, "local_slot": 1})
	Pose.new().freeze(m, 1)
	var hud := m.court.hud
	var view: Variant = preload("res://scripts/duel/coop_view.gd").attach(m)
	await Kit.steps(self, 3)
	t.check(is_instance_valid(hud.roster) and view.visible and view._wave == 1, "two-seat co-op uses ally roster and wave bar")
	m._set_phase("fight")
	m.coop_rules.stage = "battle"
	m.court.rules._out(m.wizard(1), "hands")
	await Kit.steps(self, 3)
	t.check(view._out and hud.roster.watching == 0 and m.cams[0].current, "spectate the survivor")
	m.coop_rules.stage = "rest"
	m.coop_rules.cleared = 1
	m.coop_rules.due = 5.0
	m.respawn(1, m.court.spawns[1].position, 0.0)
	await Kit.steps(self, 3)
	t.check(not view._out and hud.roster.watching == -1 and m.cams[1].current, "back to own camera")
	t.check(hud.caster == m.casters[1] and hud.pool == m.casters[1].pool and m.wizard(1).f.hit_taken.is_connected(hud._on_hit), "HUD rebound")
	await Kit.close(self, m)
