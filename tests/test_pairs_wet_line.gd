extends "res://tests/pair_wave_kit.gd"
## Blades then Water. Paid casts in a duel and against a creature.
const BATCH := ["wet_line"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func test_the_wet_cut_is_local_and_a_spark_runs_back_to_the_maker() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var line := await cast_pair(m, BOOK.wet_line, "bolt", f.torso.global_position)
	if t.check(line != null and line.lasting, "a single paid zone from the drawn wet blade"):
		var told: Dictionary = line.told
		if t.check(await until(HZ * 2, func(): return told.has("soaked")), "it makes a wet cut"):
			var p: VoxelPart = told.soaked
			t.check(p.has_meta(&"razor_wet_until"), "drying time belongs to the cut")
			var along := foot_of(me).lerp(foot_of(f), 0.70)
			var wet: Vector3 = line.trail.near(along, 0.6)
			if t.check(wet.is_finite() and line.wet_at(wet), "the cut is connected to his feet"):
				var arcs := []
				m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
					if who == me and h.school == "lightning":
						arcs.append(h.caster_id))
				pairs_of(m).touch("lightning", "burn", wet, 3.0, Vector3.INF, null, 1)
				t.check(await until(HZ, func(): return not arcs.is_empty()), "the foe can electrify the other end")
				if not arcs.is_empty():
					t.eq(arcs[0], 1, "the lightning caster gets the credit")
				t.check(told.has("back_arc"), "the blade's owner is not immune")
				pairs_of(m).touch("lightning", "burn", wet, 3.0, Vector3.INF, null, 1)
				await Kit.steps(self, 8)
				t.check(arcs.size() <= 1, "the lane has one reserved charge per target")
				t.check(line.left_for(me) >= -0.01 and line.left_for(f) >= -0.01, "both bodies stay in budget")
			pairs_of(m).touch("fire", "burn", p.global_position)
			t.check(not p.has_meta(&"razor_wet_until"), "heat lets this cut clot again")
	await Kit.close(self, m)


func test_fire_splits_the_lane_and_frost_cannot_cross_the_gap() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.wet_line, "bolt", f.torso.global_position)
	if t.check(c != null, "the wet blade is drawn"):
		var told: Dictionary = c.told
		if t.check(await until(HZ * 2, func(): return told.has("soaked")), "the lane reaches him"):
			var a: Vector3 = c.trail.near(foot_of(me).lerp(foot_of(f), 0.14), 0.65)
			var b: Vector3 = c.trail.near(foot_of(me).lerp(foot_of(f), 0.81), 0.65)
			if t.check(a.is_finite() and b.is_finite(), "both ends are wet"):
				pairs_of(m).touch("fire", "burn", a.lerp(b, 0.5))
				t.check(told.has("gap"), "part of the lane turns to steam")
				pairs_of(m).touch("lightning", "burn", b)
				t.check(not told.has("back_arc"), "no conduction over dry ground")
				pairs_of(m).touch("ice", "cut", b)
				t.check(c.ice != null and c.ice.has(b), "the connected far end becomes real floor ice")
				t.check(c.wet_at(a) and not c.wet_at(b), "the near end remains liquid")
				pairs_of(m).touch("fire", "burn", b)
				t.check(c.ice != null and not c.ice.has(b), "a fire melts it")
	await Kit.close(self, m)
