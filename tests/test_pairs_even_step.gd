extends "res://tests/wind_lane_kit.gd"
const Stuff := preload("res://tests/room_stuff.gd")
const ID := "even_step"
const ORDER := "air+arcane"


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
	await windy_bot(ORDER)


func test_step_is_measured_at_the_body_on_both_floors() -> void:
	var dist := []
	var step_m := 0.0
	for slippery: bool in [false, true]:
		var m := await duel()
		await lane(m, 7.2 if slippery else 5.2, 5.0)
		var f := m.wizard(1).f
		var id := f.get_instance_id()
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(not c.fronts.is_empty(), "moving front"):
			var q: Dictionary = c.fronts[0].duplicate()
			q.head = 5.0
			q.tail = 0.0
			var axis: Vector3 = q.dir
			var p: Vector3 = q.from + axis * 4.0
			var side := axis.cross(UP).normalized()
			var rim := 4.0 * tan(float(q.half))
			t.check(c.contains(q, p + side * (rim - 0.02)) and not c.contains(q, p + side * (rim + 0.02)), "sharp cone boundary")
			var sheet := preload("res://scripts/duel/pairs/ice_floor.gd").new(c, 12.0)
			if slippery:
				sheet.pour(foot_of(f), 3.8)
				sheet.ride(0.35)
				t.check(sheet.riders.has(id), "ice grip actually applied")
				for part: VoxelPart in f.parts:
					if is_instance_valid(part) and not part.freeze:
						part.mass *= 1.25
			var record: Dictionary = c.record
			step_m = c.stride_m()          # (2.7 m at power 1, by the root of the power)
			if t.check(await until(2 * HZ, func(): return record.has(id)), "motion completed"):
				var v: Dictionary = record[id]
				var moved := (f.torso.global_position - (v.start as Vector3)).dot(v.axis)
				dist.append(moved)
				t.check(v.reason == "arrived" and absf(moved - step_m) <= 0.13, "body reaches the ruled line, got %s (%s)" % [moved, v.reason])
				t.check(float(v.peak) <= Tuning.f("combo.true_push.max_mps") and not f.has_meta(&"air_stride"), "speed ceiling and ownership release")
			sheet.let_go()
		await Kit.close(self, m)
	t.check(dist.size() == 2 and absf(dist[0] - dist[1]) < 0.13, "same displacement despite mass and ice")


func test_grip_receives_hit_without_movement() -> void:
	var m := await duel()
	await lane(m, 6.7, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var g: Node = c.hold(f, foot_of(f), 1.0)
		if t.check(is_instance_valid(g), "real pair grip"):
			var marks: Dictionary = c.told
			t.check(await until(HZ, func(): return marks.has("pressure")), "anchored body still struck")
			t.check(marks.has("anchored") and not marks.has("stride") and is_instance_valid(g) and not g.done, "gust cannot tear a grip")
	await Kit.close(self, m)


func test_earth_stops_and_space_unbinds() -> void:
	for school: String in ["earth", "space"]:
		var m := await duel()
		await lane(m, 7.8, 5.0)
		var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(not c.fronts.is_empty(), "launched gust"):
			var q: Dictionary = c.fronts[0]
			var marks: Dictionary = c.told
			pairs_of(m).touch(school, "bolt", q.from + q.dir * q.head)
			await Kit.steps(self, HZ)
			if school == "earth":
				t.check(marks.has("blocked") and not marks.has("pressure"), "earth stopped every part")
			else:
				t.check(marks.has("unbound") and marks.has("plain") and marks.has("pressure") and not marks.has("stride"), "space stripped just the rule")
		await Kit.close(self, m)


func test_sole_blocks_slip_until_the_coat_ends() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 4.8, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue"):
		var sheet := preload("res://scripts/duel/pairs/ice_floor.gd").new(c, 12.0)
		var accel := float(f.mods.get("accel", 1.0))
		sheet.pour(foot_of(f), 1.0)
		sheet.ride(0.1)
		t.check(not sheet.under(f).is_empty() and not sheet.riders.has(f.get_instance_id()) and f.has_meta(&"even_sole"), "real ice under gripped boots")
		pairs_of(m).touch("space", "bolt", f.torso.global_position)
		sheet.ride(0.01)
		t.check(not f.has_meta(&"even_sole") and sheet.riders.has(f.get_instance_id()) and float(f.mods.accel) < accel, "ordinary slip resumes")
		sheet.let_go()
		t.check(is_equal_approx(float(f.mods.get("accel", 1.0)), accel), "no permanent slow")
	await Kit.close(self, m)


func test_wall_rises_before_it_spends_a_step() -> void:
	var m := await duel()
	await lane(m, 6.3, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(f) - Vector3.RIGHT * 1.3)
	if windy_paid(c, ID, "wall") and t.check(_story_receipt(c, ID, "wall") and not c.posts.is_empty(), "paid posts"):
		var mark: Dictionary = c.told
		var at: Vector3 = c.posts[c.posts.size() >> 1]
		f.teleport(at + c.flat_aim() * 0.17, true)
		var wait := floori(float(HZ) * (float(c.cfg.arm_s) - float(c.age)) * 0.5)
		if t.check(wait > 2, "a visible arming interval remains"):
			await Kit.steps(self, wait)
			var symbols := []
			c.paint(symbols)
			t.check(not symbols.is_empty() and float(c.age) < float(c.cfg.arm_s) and c.struck.is_empty() and not mark.has("pressure"), "standing in the warning does not spend the push")
			t.check(await until(HZ, func(): return mark.has("crossed")) and mark.has("stride") and c.struck.has(f.get_instance_id()), "the same crosser takes the paid stride after the warning")
	await Kit.close(self, m)


## The row: he and the chairs beside him go back together, upright, and stop on the one line. Then it goes over, the chairs one
## after the other and he last.
func test_a_row_stops_on_one_line_and_goes_over_like_dominoes() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	var near_ := Stuff.thing(m, foot_of(f) + Vector3(-0.5, 0, 0.75))
	var far_ := Stuff.thing(m, foot_of(f) + Vector3(0.7, 0, -0.75))
	await Kit.steps(self, 4)
	var start := f.torso.global_position
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var axis: Vector3 = c.flat_aim()
		t.check(await until(HZ, func(): return marks.has("ruled")) and not marks.has("stride"), "the line is lit before anything moves")
		if t.check(await until(2 * HZ, func(): return marks.has("shut")), "the row has come to rest"):
			var him := (f.torso.global_position - start).dot(axis)
			var a := near_.global_position.dot(axis)
			var b := far_.global_position.dot(axis)
			print("   EVEN STEP: he went %.2f m, the chairs %.2f and %.2f along the way, state %s" % [him, a, b, f.state])
			t.check(him > 2.0 and him < 3.4, "he went back by the ruled way (%.2f m)" % him)
			t.check(is_instance_valid(near_) and not near_.broken and is_instance_valid(far_) and not far_.broken, "the chairs stand whole")
			t.check(absf(a - b) < 0.2 and absf(a - f.torso.global_position.dot(axis)) < 0.55, "all of them on the one line")
			t.check(f.state == "stand" and near_.global_basis.y.y > 0.95, "upright, all of them, when they stop")
			t.check(await until(HZ, func(): return marks.has("toppled")) and f.state == "stand", "the things go first")
			t.check(await until(2 * HZ, func(): return marks.has("fell")), "and he goes last")
			t.check(f.state == "down" and (not is_instance_valid(near_) or near_.broken or near_.global_basis.y.y < 0.9), "over he goes, and the chairs before him")
			await Kit.steps(self, HZ)
			t.check((not is_instance_valid(near_) or near_.broken) and (not is_instance_valid(far_) or far_.broken), "the chairs broke where they came down")
			t.check(f.alive and (f.torso.global_position - start).dot(axis) < him + 1.6, "he lies by the line, alive (%.2f m on)" % ((f.torso.global_position - start).dot(axis) - him))
			t.check(await until(4 * HZ, func(): return f.state == "stand"), "and gets up")
	await Kit.close(self, m)


## He sees it coming: who has left his place by then keeps his feet.
func test_who_steps_off_the_line_in_time_stays_up() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	Stuff.thing(m, foot_of(f) + Vector3(0.2, 0, 0.9))
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return marks.has("shut")), "the row has stopped"):
			f.teleport(foot_of(f) + Vector3.BACK * -1.2, true)
			await Kit.steps(self, HZ)
			t.check(marks.has("stepped_off") and not marks.has("fell") and f.state == "stand", "he stands beside it, %s" % f.state)
	await Kit.close(self, m)


## What stands before the line is what they crash into.
func test_a_wall_before_the_line_is_what_he_crashes_into() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	Stuff.wall(m, foot_of(f) + Vector3.RIGHT * 1.6)
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return marks.has("barrier") or marks.has("crash")), "the wall stops him before the line")
	await Kit.close(self, m)


## His Ward takes half of it: he may be set back against the wall behind him, but he keeps his feet.
func test_a_raised_ward_is_never_thrown_at_the_wall() -> void:
	for gap: float in [0.9, 1.2, 1.5]:
		var m := await duel()
		await lane(m, 5.2, 5.0)
		var f := m.wizard(0).f
		Stuff.wall(m, foot_of(f) - Vector3.RIGHT * gap)
		var ci := m.court.caster
		ci.press(1 - ci.wand_hand())
		await Kit.steps(self, 22)
		var from := f.torso.global_position
		var c := await rival_casts(m, BOOK[ID])
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			var felled := false
			for i in 2 * HZ:
				await get_tree().physics_frame
				felled = felled or f.state != "stand"
			print("   EVEN STEP on a Ward, wall at %.1f m: moved %.2f m, %s" % [gap, f.torso.global_position.distance_to(from), marks.keys()])
			t.check(marks.has("ward") and marks.has("barrier"), "the Ward met it and the wall stopped him")
			t.check(not felled and not marks.has("fell"), "and he stood all the time")
		ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


## Thrown at a wall he is down no longer than one who only goes over.
func test_crashing_costs_no_more_than_falling() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	Stuff.wall(m, foot_of(f) + Vector3.RIGHT * 1.6)
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var down := 0
		for i in 6 * HZ:
			await get_tree().physics_frame
			if f.state != "stand":
				down += 1
		print("   EVEN STEP against a wall: off his feet %.2f s, state %s" % [down / float(HZ), f.state])
		t.check(f.state == "stand" and down < HZ * 3.1, "off his feet %.2f s" % (down / float(HZ)))
	await Kit.close(self, m)
