extends "res://tests/bronze_kit.gd"
const ID := "bronze_face"
const ORDER := "fire+alchemy"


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
	await bronze_bot(true)
	await friendly_flue(ID, ORDER)


func test_one_plate_or_water_hardening_and_weight_cleanup() -> void:
	await bronze_plate(ID, false, "")
	await bronze_plate(ID, false, "water")
	await bronze_plate(ID, false, "shed")


func test_a_real_wall_stream_runs_down_and_sets_once_or_quenches_early() -> void:
	for cold: bool in [false,true]:
		var m := await duel()
		await lane(m, 7.1, 5.0)
		var face := Vector3(0.0, 1.62, 5.0)
		flue_cover(m.court, Vector3(0.0,1.28,5.0), Vector3(0.23,2.56,2.84))
		var c := await cast_pair(m, BOOK[ID], "bolt", face)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("stream")), "hit the actual face"):
				var s: Dictionary = c.fronts[0]
				await Kit.steps(self, roundi(HZ * 0.32))
				var art := []
				c.paint(art)
				t.check(s.at.y < s.start.y - 0.061 and s.at.y > 0.33 and art.size() > 28, "a visible running lip above the floor")
				if cold:
					pairs_of(m).touch("water", "bolt", s.at)
					t.check(notes.has("quenched") and c.fronts.is_empty(), "instant quench at real stream height")
				if t.check(await until(HZ, func(): return notes.has("cover")), "bronze sets where there is room"):
					var b: Breakable = notes.cover
					await Kit.steps(self, 3)
					t.check(c.resting.size() == 1 and c.fronts.is_empty() and b.kind == "bronze" and b.whole_shape != null, "solid bronze instead of a permanent heat zone")
					var ray := PhysicsRayQueryParameters3D.create(b.global_position + Vector3(-1.72,0.68,0.0), b.global_position + UP * 0.68, VoxelPart.LAYER_WORLD)
					t.check(m.court.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == b, "the new lump intercepts an actual ray")
					pairs_of(m).touch("alchemy", "bolt", b.global_position + UP * 0.47)
					t.check(notes.has("unmade") and c.resting.is_empty() and b.collision_layer == 0, "alchemy releases the actual cover")
		await Kit.close(self, m)


func test_water_veers_the_travelling_fireball_only_once() -> void:
	var m := await duel()
	await lane(m, 8.41, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one ball"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var v := p.vel
		pairs_of(m).touch("water", "bolt", p.pos)
		var turned := p.vel
		pairs_of(m).touch("water", "bolt", p.pos)
		t.check(notes.get("deflected") == p.id and turned.angle_to(v) > 0.7 and turned.is_equal_approx(p.vel), "same physical ball veered once")
		await Kit.steps(self, HZ)
		t.check(not notes.has("pressure"), "no ghost impact at the former aim point")
	await Kit.close(self, m)


func test_the_lump_refuses_an_occupied_footprint() -> void:
	var m := await duel()
	await lane(m, 7.12, 5.0)
	var f := m.wizard(1).f
	flue_cover(m.court, Vector3(0.0,1.26,5.0), Vector3(0.23,2.52,2.86))
	var c := await cast_pair(m, BOOK[ID], "bolt", Vector3(0.0,1.66,5.0))
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("stream")), "real stream"):
			f.teleport(Vector3(-0.73, 0.0, 5.0), true)
			await Kit.steps(self, 4)
			pairs_of(m).touch("water", "bolt", c.fronts[0].at)
			t.check(notes.has("quenched") and not notes.has("cover") and c.resting.is_empty(), "no block inside the returning wizard")
	await Kit.close(self, m)
