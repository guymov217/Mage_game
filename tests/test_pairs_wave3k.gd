extends "res://tests/pair_wave_kit.gd"
## Six orders around lightning. First releases have no retry.
const BATCH_K := ["fire_shock", "shock_fire", "ground_stake", "fulgurite", "charged", "tempest"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_K)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_K)


## Draw the real coat and step inside its reach. Inject one controlled
## incoming blow through the normal queue. Only the attacker's own landed
## events count. Ground Stake leaves a physical conductor instead.
func test_a_close_attacker_for_each_coat() -> void:
	var replies := {
		"fire_shock": [["fire", "lightning"], "link"],
		"shock_fire": [["lightning", "fire"], "exit"],
		"fulgurite": [["earth"], "slowed"],
		"charged": [["lightning"], "snap"],
		"tempest": [["air", "lightning"], "pressure"],
	}
	for id: String in BATCH_K:
		var m := await lab_match(BOOK[id])
		await lane(m, 5.0)
		var me := m.wizard(0).f
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[id], "imbue", f.torso.global_position, 0.16)
		if t.check(is_instance_valid(c) and c.coat > 0 and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, id + " paid coat"):
			var told: Dictionary = c.told
			f.teleport(foot_of(me) + Vector3.RIGHT * 1.14, true)
			await Kit.steps(self, 6)
			var origin := me.torso.global_position
			var dist := origin.distance_to(f.torso.global_position)
			var h := HitEvent.new()
			h.caster_id = 1
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3(-9, 0, 0)
			h.mass_kg = 1.0
			var hits := []
			m.court.hits.landed.connect(func(ev: HitEvent, who: Fighter, _p: VoxelPart, _result: Dictionary):
				if who == f:
					hits.append(ev.school))
			HitQueue.current.push(h, me, me.torso, 9.0, origin + Vector3(0.1, 0, 0), 77, Vector3(-1, 0, 0))
			await Kit.steps(self, HZ)
			t.check(dist < 1.45, id + " attacker in reach")
			if id == "ground_stake":
				t.check(told.has("planted") and is_instance_valid(c) and not c.electrodes().is_empty(), "coat leaves a working ground")
			else:
				t.eq(hits, replies[id][0], id + " schools in the order of impact")
				t.check(told.has(replies[id][1]), id + " its own response to the grab")
		await Kit.close(self,m)
