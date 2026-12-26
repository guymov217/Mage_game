extends "res://tests/pair_robe_kit.gd"
const BATCH := ["raft"]


func test_raft_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.raft), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "earth then levitation")
	await forms_on_a_man(BATCH)


func test_raft_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("raft")


func test_raft_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "earth" and c.spec.payload == "levitation" and c.spec.form == form, "paid " + form)


func test_raft_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.raft)
	if _paid(c):
		var marks: Dictionary = c.told
		# Let the travelling body reach the guard before checking for a leak.
		await until(2 * HZ, func(): return marks.has("ward") or marks.has("paid_off"))
		await Kit.steps(self, HZ / 2)
		print("BLOCK raft ", marks.keys())
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_raft_lookout_moves_the_caster_and_gravity_lands_it() -> void:
	var m := await duel()
	await lane(m, 3.5)
	var me := m.wizard(0).f
	var start := me.torso.global_position.y
	var c := await cast_pair(m, BOOK.raft, "burst", m.wizard(1).f.torso.global_position)
	if _paid(c, "burst"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.get("peak", 0.0) > 1.0), "the marked layer rises"):
			t.check(marks.get("rider") == me and me.torso.global_position.y > start + 0.33, "the actual wizard rides on it")
			var q: Dictionary = c.slabs[0]
			var above: Vector3 = q.at + UP * 0.38
			var hit := me.torso.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above - UP, VoxelPart.LAYER_WORLD))
			t.check(hit.get("collider") == q.body, "real support under the rider")
			pairs_of(m).touch("gravity", "blunt", q.at)
			t.check(marks.has("dropped") and await until(HZ / 2, func(): return marks.has("settled")), "gravity returns the plate early")
			await Kit.steps(self, HZ)
			t.check(me.torso.global_position.y < start + 0.42 and me.alive, "the floor remains and he is on it")
	await Kit.close(self, m)


func test_raft_rock_crosswind() -> void:
	var m := await duel()
	await lane(m, 7.7)
	var c := await cast_pair(m, BOOK.raft, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "real travelling rock"):
		var rock: SolidPieces.Piece = c.thrown[0]
		var v := rock.vel
		pairs_of(m).touch("air", "blunt", rock.pos)
		t.check(rock.vel.angle_to(v) > 0.23 and c.told.has("deflected"), "wind actually changed the path")
	await Kit.close(self, m)
