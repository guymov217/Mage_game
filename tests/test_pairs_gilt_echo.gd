extends "res://tests/gilt_kit.gd"
const ID := "gilt_echo"
const ORDER := "blades+time"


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


func test_step_into_or_leave_a_delayed_razor_line() -> void:
	for offset: float in [0.0, -0.23, 1.62]:
		var crossed := offset != 1.62
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var hits := actual_hits(m, f, ORDER)
		var foot := foot_of(f)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			var id := f.get_instance_id()
			var spent: Dictionary = c._given
			var cap: float = c.budget
			var step := clampi(c.spec.size_class, 0, 2)
			if t.check(await until(HZ, func(): return marks.has("pressure")), "Razor contact"):
				t.check(not c.lines.is_empty(), "contact left a world line")
				f.teleport(foot + Vector3(-1.78, 0.0, offset), true)
				await Kit.steps(self, int(HZ * Tuning.f("combo.time.replay_s") * 0.62))
				t.check(not marks.has("replayed") and hits.size() == 1, "no early replay")
				t.check(await until(HZ, func(): return marks.has("replayed")), "one delayed sweep")
				await Kit.steps(self, HZ)
				t.check(float(spent.get(id, 0.0)) <= cap + 0.001, "one paid line")
				if crossed:
					t.check(hits.size() == 2 and hits[1].h.has_meta(&"gilt_replay"), "replay hit the crossing fighter")
					if offset == 0.0:
						t.check(marks.get("deeper") == id and not marks.has("crossing") and hits.size() == 2 and hits[0].part == hits[1].part and hits[1].h.get_meta(&"echo_step", -1) == mini(2, step + 1), "retrace deepens the same wound")
					else:
						t.check(marks.get("crossing") == id and not marks.has("deeper") and hits.size() == 2 and hits[1].h.get_meta(&"echo_step", -1) == mini(1, step), "a different patch of skin on the line")
					t.check(hits.size() == 2 and not hits[1].h.can_sever and hits[1].h.has_meta(&"bone_safe"), "replay cannot sever")
				else:
					t.check(hits.size() == 1 and not marks.has("crossing") and not marks.has("deeper"), "sidestepping the line is safe")
		await Kit.close(self, m)


func test_chaos_erases_the_line_after_the_first_paid_blow() -> void:
	var m := await duel()
	await lane(m, 5.5, 5.0)
	var f := m.wizard(1).f
	var hits := actual_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("pressure")), "first blow"):
			var q: Dictionary = c.lines[0]
			pairs_of(m).touch("chaos", "bolt", q.a.lerp(q.b, 0.43))
			t.check(marks.has("scrambled") and c.lines.is_empty(), "Chaos can hit the middle of a line")
			await Kit.steps(self, 2 * HZ)
			t.check(hits.size() == 1 and not marks.has("replayed"), "old strike stood, replay gone")
	await Kit.close(self, m)


func test_dodge_does_not_pull_a_replayed_cut_through_added_stone() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("pressure")), "landed"):
			var box := BoxShape3D.new()
			box.size = Vector3(0.32, 2.9, 2.8)
			Breakable.make(m.court, "ac_low_wall", "stone", foot - Vector3.RIGHT * 2.9, 0.0, box, UP * 1.45, [], {}, false)
			f.teleport(foot - Vector3.RIGHT * 1.18, true)
			await Kit.steps(self, 2 * HZ)
			t.check(marks.has("stopped") and not marks.has("crossing"), "new cover wins at replay time")
	await Kit.close(self, m)


func test_gold_teeth_grow_before_the_first_cut() -> void:
	var m := await duel()
	await lane(m, 6.2, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(f))
	if windy_paid(c, ID, "wall") and t.check(_story_receipt(c, ID, "wall") and not c.posts.is_empty(), "paid blade posts"):
		var events: Dictionary = c.told
		var wait := floori(float(HZ) * (float(c.cfg.arm_s) - float(c.age)) * 0.5)
		if t.check(wait > 2, "time to see the warning"):
			await Kit.steps(self, wait)
			var art := []
			c.paint(art)
			t.check(c.flat_gap(f, c.posts[c.posts.size() >> 1]) <= float(c.cfg.wall_half_m), "still inside the blades")
			t.check(not art.is_empty() and float(c.age) < float(c.cfg.arm_s) and c.struck.is_empty() and not events.has("pressure"), "the warning spends no cut")
			t.check(await until(HZ, func(): return events.get("pressure") == f.get_instance_id()) and c.age >= float(c.cfg.arm_s) and c.struck.has(f.get_instance_id()), "the exposed rival takes the first paid cut once the teeth rise")
	await Kit.close(self, m)
