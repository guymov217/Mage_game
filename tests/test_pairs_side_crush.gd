extends "res://tests/mouth_kit.gd"
const ID := "side_crush"
const ORDER := "space+earth"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await mouth_ward(ID, ORDER)
	await mouth_warning(ID, ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await mouth_bot(ORDER)
	await friendly_flue(ID, ORDER)



func test_real_wall_is_the_difference_between_sliding_and_crushing() -> void:
	for wall_: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "side exit"):
			var q: Dictionary = c.marks[0]
			var d: Vector3 = q.dir
			var notes: Dictionary = c.told
			var cap: float = c.budget
			var before := f.torso.global_position
			if wall_:
				var wall := flue_cover(m.court, before + d * 0.91, Vector3(1.68, 2.04, 0.19))
				wall.global_basis = Basis.looking_at(d, UP)
			if t.check(await until(HZ, func(): return notes.has("pressure")), "flank strike"):
				await Kit.steps(self, HZ / 6)
				t.eq(hits.size(), 2 if wall_ else 1, "only physical resistance adds a second blow")
				if hits.size() == (2 if wall_ else 1):
					var h: HitEvent = hits[0].h
					t.check(h.velocity.normalized().dot(d) > 0.93, "the blow comes from the side mouth")
					if wall_:
						var other: HitEvent = hits[1].h
						t.check(notes.has("crush") and not notes.has("thrown") and other.has_meta(&"crush_wall"), "with an opposing wall")
						t.check(h.momentum() + other.momentum() <= cap + 0.001 and h.velocity.dot(other.velocity) < 0.0, "opposite faces within one budget")
					else:
						t.check(notes.has("thrown") and not notes.has("crush") and (f.torso.global_position - before).dot(d) > 0.086, "lateral travel in the open")
					t.check(notes.has("slab") and notes.slab.is_in_group(&"ammo") and notes.slab.collision_layer == Breakable.LAYER_RUBBLE, "a reusable slab is left behind")
		await Kit.close(self, m)


func test_gust_deflects_the_stone_during_its_travel() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("ejected")), "a physical flight window"):
			var q: Dictionary = c.fields[0]
			pairs_of(m).touch("air", "bolt", c._centre(q) + UP * 0.12)
			t.check(notes.has("deflected"), "the moving slab can be turned")
			await Kit.steps(self, HZ)
			t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("slab"), "no phantom impact or second slab")
	await Kit.close(self, m)


func test_two_live_exits_make_a_clap() -> void:
	var m := await duel()
	await lane(m, 1.5, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "burst", f.torso.global_position)
	if windy_paid(c, ID, "burst") and t.check(c.marks.size() == 2, "opposed side gates"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		await Kit.steps(self, HZ)
		t.check(notes.has("clap") and hits.size() == 2 and hits[0].h.momentum() + hits[1].h.momentum() <= cap + 0.001, "a single paid clap in open space")
	await Kit.close(self, m)



func test_counter_pressure_keeps_the_same_paid_cast_and_waits_for_the_first_landing() -> void:
	for mode: String in ["wall", "removed", "friendly"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "one real flank"):
			var q: Dictionary = c.marks[0]
			var d: Vector3 = q.dir
			var wall := flue_cover(m.court, f.torso.global_position + d * 0.91, Vector3(1.68, 2.04, 0.19))
			wall.global_basis = Basis.looking_at(d, UP)
			var cap: float = c.budget
			var ticket: CastEvent = c.ev
			var notes: Dictionary = c.told
			var frames := []
			var first_seen := []
			m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _result: Dictionary) -> void:
				if who != f or h.get_meta(&"pair", "") != ORDER:
					return
				frames.append(Engine.get_physics_frames())
				if frames.size() != 1:
					return
				first_seen.append(c._counter.has(h) and c.ev == ticket and not notes.has("crush"))
				if mode == "removed":
					wall.collision_layer = 0
					wall.queue_free()
				elif mode == "friendly":
					for body: Fighter in [me, f]:
						body.set_meta(&"duel_side", 0)
						body.set_meta(&"duel_players", 4))
			await Kit.steps(self, HZ)
			t.check(first_seen == [true], mode + " exact pending hit and no early counter")
			if mode == "wall":
				if t.check(hits.size() == 2 and frames.size() == 2, "wall resisted the same paid cast"):
					var h0: HitEvent = hits[0].h
					var h1: HitEvent = hits[1].h
					t.check(frames[1] > frames[0] and h1.get_meta(&"crush_origin", -1) == h0.get_instance_id(), "opposite impulse only after actual landing")
					t.check(notes.has("crush") and h1.velocity.dot(h0.velocity) < 0.0 and h0.momentum() + h1.momentum() <= cap + 0.001, "one allowance, opposite directions")
			else:
				t.check(hits.size() == 1 and not notes.has("crush") and not notes.has("tumbled"), mode + " cancels both counter and tumble")
		await Kit.close(self, m)


func test_column_lane_refuses_a_paid_side_exit_without_a_phantom_hit() -> void:
	var m := await duel()
	await lane(m, 5.0, 2.6)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(notes.has("blocked_exit") and not notes.has("ejected"), "no clear flank aperture beside the column")
		t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("slab"), "no contact or ammunition through the obstruction")
	await Kit.close(self, m)
