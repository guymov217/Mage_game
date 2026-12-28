extends "res://tests/weather_kit.gd"
const ID := "downburst"


func test_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "gravity then air")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await story_contact(ID)
	await story_contact(ID, true)
	await story_contact(ID, false, "shed", true)


func test_rival_and_friend() -> void:
	await from_the_other_seat([ID])
	await quarry_friends(ID)


func test_bot_alternatives_and_prior_control() -> void:
	await weather_bot(false)
	await guarded_caster(ID, "gravity+air")


func test_the_visible_shadow_precedes_every_landing() -> void:
	for escape: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var f := m.wizard(1).f
		var hits := quarry_hits(m, f, "gravity+air")
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "one real marker"):
			var marks: Dictionary = c.told
			var point: Dictionary = c.gates[0]
			var cap: float = c.budget
			var art := []
			c.paint(art)
			t.check(art.size() > 42 and is_equal_approx(float(point.due) - float(point.born), Tuning.f("combo.gravity_drop_delay_s")), "weight and real gravity tell")
			await Kit.steps(self, HZ / 4)
			t.check(not point.open and c.claims.is_empty() and hits.is_empty(), "no early pressure or control")
			if escape:
				f.teleport(point.at + Vector3.FORWARD * 3.73, true)
			if t.check(await until(HZ, func(): return marks.has("cleared")), "the shadow opens into a downdraft"):
				await Kit.steps(self, 8)
				if escape:
					t.check(hits.is_empty() and not marks.has("pressed"), "a fast sidestep clears the landing")
				else:
					t.check(hits.size() == 1 and marks.has("paid_off") and marks.has("pressed"), "one real overhead hit")
					check_quarry_cap(hits, cap)
		await Kit.close(self, m)


func test_a_front_ward_does_not_cover_the_sky() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var me := m.wizard(0).f
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	t.check(DuelWard.held(m.wizard(0)), "the front Ward was up before the falling strike")
	var c := await rival_casts(m, BOOK[ID])
	if winter_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ * 2, func(): return marks.has("front")) and marks.get("paid_off") == me and not marks.has("ward"), "the front shield leaves the ceiling open")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_late_roof_is_valid_cover() -> void:
	var m := await duel()
	await lane(m, 5.3, 5.0)
	var f := m.wizard(1).f
	var hits := quarry_hits(m, f, "gravity+air")
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "an open sky at release"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ / 4)
		weather_obstacle(m.court, c.gates[0].at + UP * 2.56, Vector3(3.7, 0.15, 3.7))
		await Kit.steps(self, HZ)
		t.check(notes.has("shelter") and not notes.has("cleared") and hits.is_empty(), "new roof stopped the actual clap")
	await Kit.close(self, m)


func test_a_lift_saves_the_foot_but_the_air_still_clears() -> void:
	var m := await duel()
	await lane(m, 5.9, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "a marked landing"):
		var notes: Dictionary = c.told
		var matter := m.court.matter
		matter.surface._cloud(matter, 9911, c.gates[0].at)
		var near_cloud: Dictionary = matter.clouds[-1]
		matter.surface._cloud(matter, 9912, m.wizard(0).tip())
		var far_cloud: Dictionary = matter.clouds[-1]
		await Kit.steps(self, HZ / 4)
		t.check(near_cloud.density > 0.0 and far_cloud.density > 0.0, "two actual steam clouds before the clap")
		pairs_of(m).touch("levitation", "bolt", f.torso.global_position)
		if t.check(await until(HZ, func(): return notes.has("cleared")), "reached the marked floor"):
			t.check(notes.has("front") and notes.get("lifted") == f and not notes.has("pressed"), "a pressure hit without a second control")
			t.check(near_cloud.density <= 0.0 and far_cloud.density > 0.0, "only the intersecting steam disappeared")
	await Kit.close(self, m)


func test_wall_sweeps_two_real_flights_and_releases_the_lane() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "wall", mid)
	if winter_paid(c, ID, "wall"):
		var walls: Array = m.court.solid.blade_walls
		var events: Dictionary = c.told
		t.check(not walls.has(c), "the warning has no collision")
		if t.check(await until(HZ, func(): return walls.has(c)), "inside a real projectile curtain"):
			var owner := m.wizard(1).f
			var end := m.wizard(0).f.torso.global_position
			var shot := stone_at(m, end)
			var speed := shot.vel.length()
			t.check(c.crossing(shot.pos, end - shot.pos, "beam").is_empty(), "a beam passes")
			if t.check(await until(HZ / 2, func(): return events.get("swatted") == shot.id), "the incoming bolt was swept"):
				t.check(shot.caster == owner and shot.cast == 991 and shot.hits == 0, "same caster, no replacement shot or free hit")
				t.check(shot.vel.normalized().dot(-UP) > 0.99 and absf(shot.vel.length() - speed) < 0.15, "speed retained and heading changed")
				t.check(c.cross_piece(shot, -UP * 0.21).is_empty(), "same shot turns only once")
			var cap: Vector3 = c.gates[0].at + UP * float(c.cfg.height_m)
			var high := SpellPhysics.bolt({"cast":9917, "school":"water", "caster":owner, "from":cap + UP * 0.83,
				"to":cap + Vector3.RIGHT * 0.52, "size":0, "charge":1.0, "speed":14.0, "J":4.0})
			if t.check(await until(HZ / 3, func(): return events.get("swatted") == high.id), "steep entry swept through the ceiling"):
				t.check(high.pos.y <= cap.y + 0.001 and high.vel.normalized().dot(-UP) > 0.99, "swat happens below the top")
			c.retire()
			t.check(not walls.has(c), "no invisible wall after retirement")
	await Kit.close(self, m)


func test_allied_foot_inside_a_live_drop() -> void:
	var m := await duel()
	await lane(m, 5.3, 5.0)
	var ally := m.wizard(1).f
	winter_friend(m.wizard(0).f)
	winter_friend(ally)
	var hits := quarry_hits(m, ally, "gravity+air")
	var c := await cast_pair(m, BOOK[ID], "bolt", ally.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(notes.has("cleared") and hits.is_empty() and not notes.has("pressed"), "clearing vapour does not hurt a teammate")
	await Kit.close(self, m)


func test_a_falling_stone_cannot_choose_a_nearby_creature_after_the_warning() -> void:
	for id: String in ["downburst", "deluge", "meteor"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var f := d.wizard.f
		var c := await coat_in_room(d, a, BOOK[id])
		if t.check(_story_receipt(c, id, "imbue") and c.coat > 0.0 and c.lasting, id + " armed in a creature room"):
			var notes: Dictionary = c.told
			var struck: Dictionary = c.struck
			var affected := []
			c.body_affected.connect(func(body: Fighter): affected.append(body.get_instance_id()))
			f.teleport(a.pos().slide(UP) + a.brain.gaze_axis().slide(UP).normalized() * 1.28, true)
			await Kit.steps(self, 3)
			t.check(c.brushes(a, d.player(), float(c.cfg.coat_m)) != null, id + " innocent bystander in reach")
			f.untouchable = false
			t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), id + " anonymous impact")
			d.yard.hits.drain()
			t.check(c.coat <= 0.0 and notes.has("shed"), id + " the mantle answered")
			await Kit.steps(self, ceili(HZ * Tuning.f("combo.gravity_drop_delay_s")) + 14)
			t.check(struck.is_empty() and affected.is_empty() and not notes.has("marker") and not notes.has("paid_off"), id + " no delayed retaliation against a bystander")
		await shut(d)
