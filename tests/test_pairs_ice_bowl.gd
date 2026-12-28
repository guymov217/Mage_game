extends "res://tests/glacier_kit.gd"
const ID := "ice_bowl"
const ORDER := "ice+gravity"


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
	await glacier_bot(true)
	await glacier_checks(ID, ORDER)


func test_melting_the_real_airborne_shard() -> void:
	var m := await duel()
	await lane(m, 8.9, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "a real triangular shard"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(is_equal_approx(p.mass_kg, 0.4) and p.heat == -1.0 and p.g == 0.0 and not p.can_sever, "icy mass with a straight flight")
		pairs_of(m).touch("fire", "bolt", p.pos)
		await Kit.steps(self, HZ)
		t.check(marks.has("thawed_flight") and p.state == SolidPieces.GONE and not marks.has("bowl") and hits.is_empty(), "the melted shard left no hidden well")
	await Kit.close(self, m)


func test_a_real_near_miss_swings_the_body_across_and_back() -> void:
	var m := await duel()
	await lane(m, 6.23, 7.25)
	var f := m.wizard(1).f
	var before: float = f.mods.accel
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", foot_of(f) + Vector3.FORWARD * 1.17)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ, func(): return notes.has("slips")), "an actual boot on grown ice"):
			var s: Dictionary = c.swings[id]
			var marks := []
			var centre: Vector3 = s.well.mid
			var axis: Vector3 = s.axis
			var far_side := false
			var returned := false
			t.check(float(f.mods.accel) < before * 0.1 and c.ice.riders.has(id), "one slippery floor lease")
			for i in HZ * 2:
				await Kit.steps(self, 1)
				var along := (f.torso.global_position - centre).dot(axis)
				if i % 12 == 0:
					marks.append(snappedf(along, 0.01))
				if along < -0.085:
					far_side = true
				elif far_side and along > 0.085:
					returned = true
			t.check(far_side and returned and int(notes.get("crossed", 0)) >= 2, "the torso crossed twice: " + str(marks))
			t.check(hits.is_empty() and not notes.has("paid_off"), "a floor hit never stabs a bystander")
			t.check(c.swings.is_empty() and c.used.has(id) and is_equal_approx(float(f.mods.accel), before), "one grant, both soles released")
	await Kit.close(self, m)


func test_fire_preserves_only_the_ordinary_pull_and_lift_ends_it() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	var before: float = f.mods.accel
	var c := await cast_pair(m, BOOK[ID], "bolt", foot_of(f) + Vector3.FORWARD * 1.08)
	if windy_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ, func(): return events.has("slips")), "standing on a real sheet"):
			var q: Dictionary = c.swings[id].well
			pairs_of(m).touch("fire", "bolt", q.at)
			t.check(events.has("ordinary") and q.dry and c.ice.cells.is_empty() and c.swings.has(id), "melting keeps the well and removes the floor")
			await Kit.steps(self, 5)
			t.check(is_equal_approx(float(f.mods.accel), before) and c.ice.cells.is_empty(), "the growing rim cannot refill the melted centre")
			pairs_of(m).touch("levitation", "burst", f.torso.global_position)
			t.check(events.has("lifted") and c.swings.is_empty(), "a free body")
			await Kit.steps(self, HZ / 3)
			t.check(c.swings.is_empty() and c.used.has(id) and not c.fields.is_empty(), "the same well cannot get a second grant")
	await Kit.close(self, m)


func test_a_wall_has_real_ice_between_the_banks() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "wall", mid)
	if windy_paid(c, ID, "wall") and t.check(await until(HZ, func(): return not c.posts.is_empty()), "actual ice blocks"):
		var b: Breakable = c.posts[0].body
		var p := b.global_position + UP * 0.76
		t.check(b.kind == "ice" and c.glacier_cover() and not c.fields.is_empty() and not c.sees(p - Vector3.RIGHT, p + Vector3.RIGHT), "brittle cover in the well")
		c.retire()
		t.check(c.posts.is_empty() and c.swings.is_empty() and c.ice.riders.is_empty() and b.collision_layer == 0, "retirement removes collision and grip")
	await Kit.close(self, m)


func test_bowl_footprint_honours_a_real_grip_or_salt_coat() -> void:
	const Bowl := preload("res://scripts/duel/pairs/bowl_floor.gd")
	for other: String in ["even_step", "salt_crust"]:
		var m := await lab_match(BOOK[other], {"foe":"still"})
		await lane(m, 5.8, 5.0)
		var f := m.wizard(0).f
		var c := await cast_pair(m, BOOK[other], "imbue", m.wizard(1).f.torso.global_position, 0.16)
		if windy_paid(c, other, "imbue") and t.check(_story_receipt(c, other, "imbue"), "paid protective coat"):
			await Kit.steps(self, HZ / 4)
			var foot := foot_of(f)
			var sheet := Bowl.new(c, 12.0)
			sheet.life = 2.0
			sheet.pour(foot, 1.0)
			sheet.grow(0.1)
			t.check(sheet.under(f).is_empty(), other + " leaves no slippery footprint")
			if other == "even_step":
				t.check(sheet.has(foot) and f.has_meta(&"even_sole"), "grip leaves the ice itself intact")
				pairs_of(m).touch("space", "bolt", f.torso.global_position)
			else:
				t.check(c.salted(foot) and not sheet.has(foot), "dry crust blocks the pour")
				var lane_ice := foot + Vector3.RIGHT * 1.56
				sheet.pour(lane_ice, 0.93)
				sheet.grow(0.1)
				t.check(sheet.has(lane_ice), "clear ice ahead of the boots")
				f.teleport(lane_ice, true)
				if t.check(await until(HZ / 2, func(): return c.salted(lane_ice)), "a step leaves a real crust"):
					sheet.grow(0.1)
					t.check(not sheet.has(lane_ice), "new salt clears the older bowl ice")
				foot = foot_of(f)
				c.retire()
				sheet.pour(foot, 1.0)
				sheet.grow(0.1)
			t.check(not sheet.under(f).is_empty(), "a real slippery footprint returns after " + other)
			sheet.let_go()
		await Kit.close(self, m)


func test_a_column_catches_the_rider_before_the_midpoint() -> void:
	var m := await duel()
	await lane(m, 6.23, 5.0)
	var f := m.wizard(1).f
	var grip: float = f.mods.accel
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",foot_of(f)+Vector3.FORWARD*1.17)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ,func():return notes.has("slips")),"caught on ice beside the courtyard column"):
			var s: Dictionary = c.swings[id]
			var mid: Vector3 = s.well.mid
			var before := f.torso.global_position.distance_to(mid)
			await Kit.steps(self,HZ)
			var pos := f.torso.global_position
			t.check(notes.get("braced")==id and not notes.has("crossed") and pos.distance_to(mid)<before-0.06 and (pos-mid).dot(s.axis)>0.25,"the column stops a sliding body on the near side")
			t.check(not c.swings.has(id) and is_equal_approx(f.mods.accel,grip) and hits.is_empty(),"bracing releases both feet without a second hit")
	await Kit.close(self,m)
