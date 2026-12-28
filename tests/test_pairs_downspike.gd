extends "res://tests/glacier_kit.gd"
const ID := "downspike"
const ORDER := "gravity+ice"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await glacier_bot(false)
	await glacier_checks(ID, ORDER)


func test_fixed_mark_real_landing_footwork_roof_and_suspension() -> void:
	await gravity_warning(ID, ORDER)


func test_top_first_contact_locks_one_arm_until_fire() -> void:
	var m := await duel()
	await lane(m, 6.05, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ, func(): return notes.has("shoulder")), "a live upward-facing surface"):
			await Kit.steps(self, 4)
			var left: VoxelPart = f.arm["L"].upper
			var right: VoxelPart = f.arm["R"].upper
			var joint: VoxelPart = notes.shoulder
			var spare := right if joint == left else left
			if t.check(hits.size() == 1 and hits[0].part == notes.top, "the first part under the point received the hit"):
				var h: HitEvent = hits[0].h
				t.check(h.kind == "stab" and h.velocity.normalized().dot(-UP) > 0.99 and not h.can_sever, "the stab came down, never through the front")
				t.check(h.momentum() <= cap and h.point.y > f.ground_level + 0.61 and f.alive, "one bounded upper-body wound")
			t.check(joint in [left, right] and joint.frozen_until > VoxelPart.clock() and spare.frozen_until <= VoxelPart.clock(), "exactly one shoulder")
			t.check(c.posts.is_empty() and c.used.size() == 1, "no pillar inside a victim and no double lock")
			pairs_of(m).touch("fire", "bolt", joint.global_position)
			t.check(notes.get("thawed") == joint and joint.frozen_until <= VoxelPart.clock() and c.locks.is_empty(), "heat opens the actual joint")
	await Kit.close(self, m)


func test_expiry_does_not_unfreeze_another_cast() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("shoulder")), "one held shoulder"):
			var joint: VoxelPart = notes.shoulder
			var later := VoxelPart.clock() + 2.0
			joint.frozen_until = later
			c.retire()
			t.check(c.locks.is_empty() and joint.frozen_until == later, "the next lease survives cleanup")
	await Kit.close(self, m)


func test_missing_the_enemy_makes_breakable_ice_in_the_wall_queue() -> void:
	var m := await duel()
	await lane(m, 8.3, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("planted")), "a physical miss"):
			var b: Breakable = notes.planted
			var spells := m.court.get_node("DuelSpells") as DuelSpells
			var cover: SpellFx = c.cover
			var p := b.global_position + UP * 0.87
			await Kit.steps(self, 4)
			t.check(b.kind == "ice" and b in Breakable.all and c.glacier_cover() and cover in spells._walls[c.ev.slot], "spike belongs to the real caster wall queue")
			t.check(not c.sees(p - Vector3.RIGHT, p + Vector3.RIGHT) and hits.is_empty() and c.locks.is_empty(), "cover, no bystander wound")
			t.check(b.struck(p, 32.0, Vector3.RIGHT) and b.broken, "a real heavy blow breaks the ice")
			await Kit.steps(self, 6)
			t.check(notes.has("broken") and (not is_instance_valid(cover) or cover.done), "no surviving wall slot")
	await Kit.close(self, m)


func test_a_fence_counts_as_one_wall_and_releases_its_shapes() -> void:
	var m := await duel()
	await lane(m, 8.3, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "wall", mid)
	if windy_paid(c, ID, "wall"):
		var spells := m.court.get_node("DuelSpells") as DuelSpells
		if t.check(await until(HZ, func(): return c.posts.size() >= 3), "one physical row"):
			var cover: SpellFx = c.cover
			var list: Array = spells._walls[c.ev.slot]
			t.check(list.count(cover) == 1 and list.size() <= Tuning.i("duel.max_walls"), "one entry for the whole fence")
			var blocks: Array = c.posts.map(func(q): return q.body)
			c.retire()
			t.check(c.posts.is_empty() and blocks.all(func(b): return not is_instance_valid(b) or b.collision_layer == 0), "the whole row retired")
	await Kit.close(self, m)
