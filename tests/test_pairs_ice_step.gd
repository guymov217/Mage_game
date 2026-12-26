extends "res://tests/pair_robe_kit.gd"
const BATCH := ["ice_step"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("ice_step")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.ice_step)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await until(2 * HZ, func(): return events.has("ward") or events.has("paid_off"))
		await Kit.steps(self, HZ / 2)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_paid_orb_becomes_solid_cover_against_a_real_descending_bolt() -> void:
	var m := await duel()
	await lane(m, 8.3)
	var floor_ := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK.ice_step, "bolt", floor_)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and c.ev.stroke != null, "a paid drifting orb"):
		var events: Dictionary = c.told
		t.check(c.globes.size() == 1 and c.decks.is_empty(), "the moving core is not yet a deck")
		if t.check(await until(2 * HZ, func(): return events.has("parked")), "the core flattened at its destination"):
			var step: Variant = c.decks[0]
			var point: Vector3 = step.top
			var seen := []
			var stone := SpellPhysics.bolt({"cast": 4261, "school": "earth", "from": point + UP * 1.92, "to": point,
				"size": 1, "caster": m.wizard(1).f, "charge": 1.0, "speed": 19.0, "J": 16.0, "draw": false})
			m.court.solid.contacted.connect(func(p: SolidPieces.Piece, h: Dictionary):
				if p == stone:
					seen.append(h))
			if t.check(await until(HZ, func(): return not seen.is_empty()), "the real swept shot made contact"):
				t.check(seen[0].collider == step.body and seen[0].normal.y > 0.8, "the lid blocked a shot from above")
			pairs_of(m).touch("fire", "burn", point)
			t.check(events.has("melted") and c.decks.is_empty() and step.closed, "fire removes the actual support")
	await Kit.close(self, m)


func test_raising_underfoot_carries_the_wizard_and_restores_grip_on_drop() -> void:
	var m := await lab_match(BOOK.ice_step)
	await lane(m, 5.0)
	var me := m.wizard(0).f
	var y := me.torso.global_position.y
	var grip := float(me.mods.get("accel", 1.0))
	var c := await cast_pair(m, BOOK.ice_step, "raise", foot_of(m.wizard(1).f) - Vector3.RIGHT * 1.32)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after and not c.decks.is_empty(), "a step under the caster"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.get("rider") == me and me.torso.global_position.y > y + 0.29), "his actual body rode the step"):
			t.check(float(me.mods.accel) < grip, "less braking on ice")
			var top: Vector3 = c.decks[0].top
			pairs_of(m).touch("gravity", "blunt", top)
			t.check(events.has("dropped") and is_equal_approx(float(me.mods.accel), grip), "grip restored as soon as the step falls")
			t.check(await until(HZ, func(): return events.has("shattered")), "the slab reached the ground")
			await Kit.steps(self, HZ)
			t.check(me.alive and me.torso.global_position.y < y + 0.33, "the caster lands and lives")
	await Kit.close(self, m)


func test_a_direct_edge_locks_only_one_joint_and_fire_releases_it() -> void:
	var m := await duel()
	await lane(m, 5.1)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.ice_step, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "a paid orb aimed at the wizard"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return events.has("froze")), "a real part was frozen"):
			var joint: VoxelPart = events.froze
			t.check(c.frost.joints.size() == 1 and joint.frozen_until > VoxelPart.clock(), "one timed lock")
			t.eq(events.has("brittle"), joint != f.torso, "the trunk never primes a fracture")
			pairs_of(m).touch("fire", "burn", joint.global_position)
			t.check(c.frost.joints.is_empty() and joint.frozen_until <= VoxelPart.clock(), "the real joint thawed")
	await Kit.close(self, m)


func test_burst_builds_three_independent_physical_treads() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var c := await cast_pair(m, BOOK.ice_step, "burst", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "one paid stair cast"):
		if t.check(await until(2 * HZ, func(): return is_instance_valid(c) and c.decks.size() == 3), "all treads parked"):
			await Kit.steps(self, 2)
			var order: Array = c.decks.duplicate()
			order.sort_custom(func(a, b): return a.top.y < b.top.y)
			for i in 3:
				var top: Vector3 = order[i].top
				var ray := PhysicsRayQueryParameters3D.create(top + UP * 0.34, top - UP * 0.07, VoxelPart.LAYER_WORLD)
				var hit := m.court.get_world_3d().direct_space_state.intersect_ray(ray)
				t.check(hit.get("collider") == order[i].body, "walkable tread " + str(i))
				if i > 0:
					t.check(top.y - float(order[i - 1].top.y) > 0.18, "a genuine rise")
	await Kit.close(self, m)


func test_a_rival_can_land_on_top_without_an_edge_lock() -> void:
	var m := await duel()
	await lane(m, 8.1)
	var f := m.wizard(1).f
	var target := foot_of(f).lerp(foot_of(m.wizard(0).f), 0.5)
	var c := await cast_pair(m, BOOK.ice_step, "bolt", target)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "a paid neutral step"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return events.has("parked")), "the ice became solid"):
			await Kit.steps(self, 2)
			var top: Vector3 = c.decks[0].top
			f.teleport(top + UP * 0.13, true)
			t.check(await until(HZ, func(): return events.get("rider") == f), "the opposing seat can stand on top")
			t.check(not events.has("edge") and not events.has("froze"), "a top landing avoids the lip")
			var grip := float(f.mods.accel)
			pairs_of(m).touch("fire", "burn", top)
			t.check(float(f.mods.accel) > grip and not f.has_meta(&"pair_ice"), "the rival gets his normal braking back")
	await Kit.close(self, m)
