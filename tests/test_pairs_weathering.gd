extends "res://tests/hour_lane_kit.gd"
const Stuff := preload("res://tests/room_stuff.gd")
const ID := "weathering"
const ORDER := "air+time"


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
	await hour_bot(ORDER)


func test_years_cure_the_enemy_without_hiding_the_blow() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var left: VoxelPart = f.arm["L"].fore
		var right: VoxelPart = f.arm["R"].fore
		left.bleed = 0.43
		right.bleed = 1.45
		m.court.matter.add_part(left, "wet", 0.87)
		m.court.matter.add_part(left, "cold", 0.74)
		left.frozen_until = VoxelPart.clock() + 1.0
		t.check(await until(HZ, func(): return marks.has("pressure")), "front hits a real rival")
		t.check(marks.has("aged") and marks.has("clotted") and left.bleed <= 0.0 and right.bleed > 0.0, "a scratch closes and the large wound remains")
		var state: Dictionary = m.court.matter.read(left)
		t.check(state.wet <= 0.0 and state.cold <= 0.0 and left.frozen_until <= VoxelPart.clock(), "time wears off cold, ice and wet")
	await Kit.close(self, m)


func test_imbue_clots_a_new_scratch_but_never_an_artery() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 4.5, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue"):
		var left: VoxelPart = me.arm["L"].fore
		var right: VoxelPart = me.arm["R"].fore
		left.bleed = 0.45
		right.bleed = 0.37
		right.artery = 0.41
		await Kit.steps(self, 12)
		t.check(left.bleed == 0.0 and right.bleed > 0.0 and right.artery > 0.0 and c.coat > 0.0, "wet sleeve closes the small scratch only")
	await Kit.close(self, m)


func test_a_single_exposed_face_ages_and_still_stops_the_front() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.27, 2.7, 2.8)
	var b := Breakable.make(m.court, "ac_low_wall", "stone", foot_of(f) - Vector3.RIGHT * 1.81, 0.0, shape, UP * 1.35, [], {}, false)
	b.has_chunk_model = false
	await Kit.steps(self, 3)
	var hp := b.hp
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var cuts: Dictionary = c.faces
		await Kit.steps(self, HZ)
		t.check(not b.broken and hp > b.hp and cuts.get(b.get_instance_id(), []).size() == 1, "a face loses material at most once")
		t.check(marks.has("eroded") and not marks.has("pressure"), "the deeper stone remains cover")
	await Kit.close(self, m)


func test_earth_stops_air_chaos_only_scrambles_its_clock() -> void:
	for school: String in ["earth", "chaos"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(not c.fronts.is_empty(), "a travelling front"):
			var marks: Dictionary = c.told
			var q: Dictionary = c.fronts[0]
			pairs_of(m).touch(school, "bolt", q.from + q.dir * q.head)
			await Kit.steps(self, HZ)
			t.check(marks.has("scrambled" if school == "chaos" else "blocked"), "contact registered")
			t.check(not marks.has("aged") and marks.has("pressure") == (school == "chaos"), "chaos leaves physical pressure")
		await Kit.close(self, m)


## It stands there looking like cover until somebody leans on it.
func test_old_wood_stands_and_runs_down_at_a_touch() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var f := m.wizard(1).f
	var table := Stuff.thing(m, foot_of(f) + Vector3(-1.3, 0, 0), Vector3(0.6, 0.8, 1.4))
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", table.global_position + UP * 0.6)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ, func(): return marks.has("old")), "the gust ages the table")
		await Kit.steps(self, HZ)
		t.check(is_instance_valid(table) and not table.broken and table.collision_layer != 0, "it is still a solid that stands")
		m.inputs[1].move_axis = Vector2(0.0, 1.0)        # (he walks up to his cover and leans on it)
		var leaned := await until(HZ * 3, func():
			aim_at(m, m.wizard(0).f.torso.global_position, 1)
			return marks.has("gave_way"))
		m.inputs[1].move_axis = Vector2.ZERO
		if t.check(leaned, "his body against it is enough"):
			t.check(not is_instance_valid(table) or table.broken, "all of it runs down")
			t.check(marks.has("through") and f.state == "down" and f.alive, "and he goes head first after it (%s, guarded %s, %s)" % [f.state, Knockback.guarded(f), marks.keys()])
			var off := 0
			for i in HZ * 5:
				await get_tree().physics_frame
				if f.state == "stand":
					break
				off += 1
			print("   WEATHERING: off his feet %.2f s, blood %.0f" % [off / float(HZ), f.blood])
			t.check(off < HZ * 3.1 and f.alive, "up again after %.2f s" % (off / float(HZ)))
	await Kit.close(self, m)


func test_leaning_without_speed_brings_it_down_too() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var f := m.wizard(1).f
	var table := Stuff.thing(m, foot_of(f) + Vector3(-1.3, 0, 0), Vector3(0.6, 1.15, 1.4))
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", table.global_position + UP * 0.6)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		await until(HZ, func(): return marks.has("old"))
		await Kit.steps(self, HZ)
		# (no part of him ever counts as fast here: only his standing against it and wanting on is left)
		c.cfg = (c.cfg as Dictionary).duplicate()
		c.cfg.lean_mps = 99.0
		m.inputs[1].move_axis = Vector2(0.0, 1.0)
		var leaned := await until(HZ * 3, func():
			aim_at(m, m.wizard(0).f.torso.global_position, 1)
			return marks.has("gave_way"))
		t.check(leaned, "who stands against it and walks on leans it down (he wants %s, %s at %s, the table at %s)" % [f.last_move, f.state, f.torso.global_position,
			table.global_position if is_instance_valid(table) else null])
		m.inputs[1].move_axis = Vector2.ZERO
	await Kit.close(self, m)


func test_chaos_takes_the_years_back() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var f := m.wizard(1).f
	var table := Stuff.thing(m, foot_of(f) + Vector3(-1.3, 0, 0), Vector3(0.6, 0.8, 1.4))
	var hp := table.hp
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", table.global_position + UP * 0.6)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("old")) and table.hp <= 1.0, "old, and weak"):
			c.felt("chaos", table.global_position + UP * 0.5, 0.8, 1.0, c.ev.tip)
			t.check(is_equal_approx(table.hp, hp) and not table.has_meta(&"years"), "sound again")
	await Kit.close(self, m)
