extends "res://tests/gilt_kit.gd"
const ID := "blade_clock"
const ORDER := "time+blades"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gilt_bot(ORDER)


func test_the_hand_moves_while_a_body_is_slow_and_never_severs() -> void:
	var m := await duel()
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	var hits := actual_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var price: float = c.budget
		var totals: Dictionary = c._given
		var id := f.get_instance_id()
		if t.check(await until(HZ, func(): return marks.has("pressure")), "clock landing"):
			t.check(c.clockwork.speed(f) < 1.0, "body slowed")
			var q: Dictionary = c.pockets[0]
			await Kit.steps(self, 3)
			var p: Vector3 = q.knives[0].pos
			await Kit.steps(self, 8)
			t.check(p.is_finite() and p.distance_to(q.knives[0].pos) > 0.031, "independent moving edge")
			t.check(await until(2 * HZ, func(): return marks.has("crescent")), "one or more real intersections")
			await Kit.steps(self, 2 * HZ)
			var seen := {}
			for rec: Dictionary in hits:
				var h: HitEvent = rec.h
				if h.has_meta(&"time_tooth"):
					var i := int(h.get_meta(&"time_tooth"))
					t.check(not seen.has(i) and h.kind == "cut" and not h.can_sever and h.has_meta(&"bone_safe") and float(h.get_meta(&"depth_k")) <= 0.46, "medium or shallower once per edge")
					seen[i] = true
			t.check(not seen.is_empty() and float(totals[id]) <= price + 0.001, "blades and blow share one price")
			t.check(not f.has_meta(&"hour_grip"), "time restores momentum at the end")
	await Kit.close(self, m)


func test_ice_and_stone_stop_edges_chaos_stops_time() -> void:
	for school: String in ["ice", "earth", "chaos"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("pressure")), "landed"):
				var q: Dictionary = c.pockets[0]
				for part: Dictionary in q.knives:
					var target: Vector3 = part.pos if part.pos.is_finite() else q.a
					pairs_of(m).touch(school, "bolt", target)
				if school == "chaos":
					t.check(c.pockets.is_empty() and marks.has("popped") and c.clockwork.speed(f) == 1.0, "entire field gone")
				else:
					t.check(not c.pockets.is_empty() and c.clockwork.speed(f) < 1.0 and marks.has("blunted") and q.knives.all(func(x): return x.done), "clock remains with no edges")
				await Kit.steps(self, 2 * HZ)
				t.check(not marks.has("crescent"), "no phantom blade")
		await Kit.close(self, m)


func _ag_accepts(c: Node, tag: String, f: Fighter, expected: bool) -> void:
	match tag:
		"gilt_echo":
			t.check(c._enemy(f) == expected and c._enemy(f, true) == expected, "both cuts read current allegiance")
		"blade_clock":
			t.check(c._allowed(f) == expected, "the moving hand reads the owner")
		"cairn_heart":
			t.check(c.supports(f) == expected and c._can_swing(f) == expected, "both the ground pulse and keeper read the owner")
		"low_ram":
			t.check(c._valid(f) == expected, "only opponents can take the low pin")
		"furnace", "slag":
			t.check(c.ready_for(f) == expected, tag + " checks each fall, drag and burn")


func test_six_paid_guards_protect_own_and_team_creatures_but_admit_opponents() -> void:
	for tag: String in ["gilt_echo", "blade_clock", "cairn_heart", "low_ram", "furnace", "slag"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var c := await coat_in_room(d, a, BOOK[tag])
		if windy_paid(c, tag, "imbue") and t.check(c.source == d.wizard.f and c.source.slot == 0 and c.home.can_hit(a), tag + " sees a real live creature"):
			c.source.set_meta(&"duel_players", 4)
			c.source.set_meta(&"duel_side", 0)
			for owner: int in [-1, 0, 1, 2, 3, -1]:
				a.memory["summoner"] = owner
				_ag_accepts(c, tag, a, owner < 0 or owner >= 2)
			a.memory.erase("summoner")
			t.check(c.struck.is_empty(), tag + " target checks never deliver a free hit")
		await shut(d)


func test_paid_gilt_replay_rechecks_the_owner_after_the_live_cut() -> void:
	for owner: int in [0, 1]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var id := a.get_instance_id()
		var c := await cast_at(d, a, BOOK["gilt_echo"], "bolt")
		if windy_paid(c, "gilt_echo", "bolt"):
			var marks: Dictionary = c.told
			var spent: Dictionary = c._given
			if t.check(await until(HZ * 2, func(): return marks.get("pressure") == id), "first hostile cut recorded"):
				c.source.set_meta(&"duel_players", 4)
				c.source.set_meta(&"duel_side", 0)
				t.check(c.source.slot == 0 and c._enemy(a, true) and not c.lines.is_empty(), "the first cut left a replayable hostile lane")
				var cost := float(spent.get(id, 0.0))
				a.memory["summoner"] = owner
				t.check(c.home.can_hit(a) and not c._enemy(a, true), "the creature is still in the room but now belongs to our side")
				t.check(await until(HZ * 2, func(): return marks.has("replayed")), "the world line still replays")
				t.check(cost > 0.0 and is_equal_approx(float(spent.get(id, 0.0)), cost), "no further impulse was spent on the protected body")
				t.check(not marks.has("crossing") and not marks.has("deeper"), "no new or deeper friendly incision")
				if is_instance_valid(a):
					a.memory.erase("summoner")
		await shut(d)
