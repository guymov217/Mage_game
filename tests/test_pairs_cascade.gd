extends "res://tests/mouth_kit.gd"
const ID := "cascade"
const ORDER := "space+water"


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



func test_only_the_core_pins_and_pays_one_downward_hit() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ, func(): return notes.has("pinned")), "real downpour"):
			t.check(notes.get("soaked") == f.get_instance_id() and not RuneTrap.claim_control(f, 0.1), "soaked, one control claim")
			var q: Dictionary = c.fields[0]
			t.check(q.gate.passes == 1 and is_equal_approx(float(q.end) - float(q.t), Tuning.f("combo.cascade.duration_s")), "one finite fall")
			var art := []
			c.paint(art)
			t.check(art.size() > 150 and c.beads.size() == 6, "live volume of falling water")
			t.check(await until(3 * HZ, func(): return notes.has("puddle")), "residual patch")
			t.check(hits.size() == 1 and hits[0].h.velocity.y < -1.0 and hits[0].h.momentum() <= cap, "one downward strike")
			if notes.has("puddle"):
				var patch: Dictionary = notes.puddle
				t.check(patch.r <= Tuning.f("combo.cascade.puddle_radius") and patch.r <= Tuning.value("lab.lift_water").floor_r_m, "small pool")
				pairs_of(m).touch("fire", "bolt", patch.at)
				t.check(not pairs_of(m).water_floor.pools.has(patch), "ordinary fire dries the patch")
	await Kit.close(self, m)


func test_crossing_bolts_become_steam_or_stop_and_the_water_can_freeze() -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("pour")), "standing column"):
			var q: Dictionary = c.fields[0]
			var at: Vector3 = q.at + UP * 1.29
			for school: String in ["earth", "fire"]:
				var p := stone_at(m, at, school)
				if t.check(p != null, "physical bolt"):
					t.check(await until(HZ / 2, func(): return notes.get("screened", -1) == p.id), "swept contact " + school)
					t.check(p.state == SolidPieces.GONE and p.outcome == "screen", "cannot travel through the curtain")
					t.check((notes.get("steam", -1) == p.id) == (school == "fire"), "only fire flashes")
			pairs_of(m).touch("ice", "bolt", at)
			t.check(notes.has("pillar") and c.beads.is_empty() and c.fields.is_empty(), "from moving water to solid cover")
			await Kit.steps(self, 3)
			if t.check(c.pillars.size() == 1, "one limited pillar"):
				t.check(not c.sees(at - Vector3.RIGHT, at + Vector3.RIGHT), "solid cover blocks a ray")
				pairs_of(m).touch("fire", "bolt", at)
				await Kit.steps(self, 3)
				var ray := PhysicsRayQueryParameters3D.create(at - Vector3.RIGHT, at + Vector3.RIGHT, VoxelPart.LAYER_WORLD)
				t.check(notes.has("thaw") and m.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "melting reopens the lane")
	await Kit.close(self, m)
