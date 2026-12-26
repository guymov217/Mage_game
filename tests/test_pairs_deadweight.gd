extends "res://tests/pair_robe_kit.gd"
const BATCH := ["deadweight"]


func test_deadweight_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.deadweight), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "levitation then earth")
	await forms_on_a_man(BATCH)


func test_deadweight_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("deadweight")


func test_deadweight_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "levitation" and c.spec.payload == "earth" and c.spec.form == form, "paid " + form)


func test_deadweight_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.deadweight)
	if _paid(c):
		var marks: Dictionary = c.told
		# Let the travelling body reach the guard before checking for a leak.
		await until(2 * HZ, func(): return marks.has("ward") or marks.has("paid_off"))
		await Kit.steps(self, HZ / 2)
		print("BLOCK deadweight ", marks.keys())
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_deadweight_world_cover_air_nudge_and_gravity() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var base := foot_of(f) - Vector3.RIGHT * 2.35
	var c := await cast_pair(m, BOOK.deadweight, "wall", base)
	if _paid(c, "wall"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return not c.slabs.is_empty()), "actual parked stones"):
			await Kit.steps(self, 5)
			var q: Dictionary = c.slabs[c.slabs.size() / 2]
			var stone: RigidBody3D = q.body
			var at := stone.global_position
			var query := PhysicsRayQueryParameters3D.create(at - Vector3.RIGHT * 0.87, at + Vector3.RIGHT * 0.87, VoxelPart.LAYER_WORLD)
			var hit := stone.get_world_3d().direct_space_state.intersect_ray(query)
			t.check(hit.get("collider") == stone and stone.gravity_scale == 0.0, "the floating cover is physical")
			pairs_of(m).touch("air", "blunt", at - Vector3.RIGHT * 0.22)
			await Kit.steps(self, 13)
			t.check(marks.has("nudged") and not q.heavy and stone.global_position.x > at.x + 0.085, "wind moves the real cover without dropping it")
			pairs_of(m).touch("gravity", "blunt", stone.global_position)
			t.check(q.heavy and stone.gravity_scale == 1.0, "weight restored on contact")
			t.check(await until(HZ, func(): return marks.has("thud")), "gravity returns the stone to the ground")
	await Kit.close(self, m)


func test_deadweight_touch_then_crush_share_a_budget() -> void:
	var m := await duel()
	await lane(m, 5.1)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.deadweight, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var spent: Dictionary = c._given
		var cap: float = c.budget
		t.check(await until(2 * HZ, func(): return marks.has("touch")), "a drifting stone actually reaches the rival")
		await Kit.steps(self, HZ)
		t.check(marks.get("dropped", "") == "body" and f.alive, "body contact breaks the shell")
		t.check(float(spent.get(f.get_instance_id(), 0.0)) <= cap + 0.01, "shared budget across touch and falling mass")
	await Kit.close(self, m)
