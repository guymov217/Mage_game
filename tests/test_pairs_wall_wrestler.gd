extends "res://tests/hurl_hand_kit.gd"
const Stuff := preload("res://tests/room_stuff.gd")
const BATCH := ["wall_wrestler"]


func test_every_form_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("wall_wrestler")


func test_ordinary_enemy_drawings_reach_the_player() -> void:
	await from_the_other_seat(BATCH)


func test_ward_stops_the_summoning_bolt() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.wall_wrestler)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "an actual paid drawing"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("rose"), "Ward catches the shot before it raises anything")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _anchor(yard: Courtyard, at: Vector3) -> SolidPieces.Piece:
	var p := yard.solid.spawn({"mat": "bone_chunk", "school": "necromancy", "cls": "bone", "form": "bolt",
		"size_m": 0.19, "mass_kg": 0.45, "pos": at + UP * 0.11, "vel": Vector3.ZERO, "clash": false})
	p.state = SolidPieces.REST
	p.ground = true
	return p


func _pillar(m: DuelMatch, at: Vector3) -> StaticBody3D:
	var pillar := StaticBody3D.new()
	pillar.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.47, 2.79, 2.65)
	shape.shape = box
	pillar.add_child(shape)
	m.court.add_child(pillar)
	pillar.global_position = at + UP * 1.395
	return pillar


func test_one_real_pillar_crash_breaks_the_pair_and_leaves_a_bone() -> void:
	var m := await duel()
	# Clear lane away from the built-in pillar at the fountain. The spell
	# picks the closest actual cover, including architecture.
	await lane(m, 5.2, 6.4)
	var f := m.wizard(1).f
	var wall_ := _pillar(m, foot_of(f) + Vector3.RIGHT * 3.6)
	await Kit.steps(self, 4)
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "necromancy+telekinesis":
			blows.append(h))
	var c := await cast_pair(m, BOOK.wall_wrestler, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid spear"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return events.has("crash")), "the hand takes both bodies into real stone"):
			t.check(events.has("thrown") and events.has("bone") and events.bone.cls == "bone", "crash creates recoverable bone")
			print("WALL TRACE ",events.crash," at ",events.crash_point," limb ",events.crash_part.part_name," goal ",events.thrown," pillar ",wall_.global_position)
			t.check(absf(events.crash.x - wall_.global_position.x) < 0.31, "contact is on the pillar")
			t.check(c.controls == 1 and c.catch_.is_empty() and c.left_for(f) >= 0.0, "one control, one budget")
			await Kit.steps(self, 12)
			t.check(blows.size() == 2 and blows[0].school == "necromancy" and blows[1].school == "telekinesis", "one real hook plus one wall impact")
			if blows.size() == 2:
				t.check(blows[1].point.is_equal_approx(events.crash_point) and blows[1].part == events.crash_part.part_name,"crash wound uses the solver's body point and limb")
			t.check(blows.all(func(h): return not h.can_sever and h.caster_id == m.wizard(0).f.slot), "both parts retain ownership")
	await Kit.close(self, m)


func test_arcane_or_life_releases_a_live_hug_before_launch() -> void:
	for school: String in ["arcane", "life"]:
		var m := await duel()
		await lane(m, 6.2)
		var f := m.wizard(1).f
		_pillar(m, foot_of(f) + Vector3.RIGHT * 3.6)
		var c := await cast_pair(m, BOOK.wall_wrestler, "bolt", f.torso.global_position)
		if t.check(is_instance_valid(c), "paid shot"):
			var events: Dictionary = c.told
			if t.check(await until(HZ, func(): return events.has("hug")), "readable catch"):
				pairs_of(m).touch(school, "blunt", f.torso.global_position)
				await Kit.steps(self, HZ)
				t.check(events.has("dusted" if school == "life" else "broken_grip"), school + " breaks the hold")
				t.check(not events.has("thrown") and not events.has("crash") and not events.has("bone"), "no delayed damage or bone")
		await Kit.close(self, m)


func test_a_real_walker_and_open_ground_do_not_invent_a_wall() -> void:
	# Raise needs the school lab. The courtyard lane ends beside a column.
	# Keep the same gap on the open paving between the market bells.
	var m := await lab_match(BOOK.wall_wrestler, {"arena": "bell_market"})
	var f := m.wizard(1).f
	# The spawn warp settles the feet outward. Start a step back so the
	# rival arrives at the centre, clear of the near market screen.
	var mark := Vector3.LEFT * 0.69
	m.wizard(0).f.teleport(mark + Vector3.LEFT * 6.9, true)
	f.teleport(mark, true)
	await Kit.steps(self, 40)
	aim_at(m, f.torso.global_position)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	await Kit.steps(self, 4)
	var at := foot_of(f) - Vector3.RIGHT * 3.03
	var stock := _anchor(m.court, at)
	# (no arena has seven metres free all round: here the hand looks only as far as the paving is open)
	var reach := Tuning._table["combo.bone_throw.reach_m"] as Dictionary
	var far: float = reach.value
	reach.value = 3.4
	var c := await cast_pair(m, BOOK.wall_wrestler, "raise", at)
	if t.check(is_instance_valid(c) and c.spec.form == "raise" and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid Raise drawing"):
		var events: Dictionary = c.told
		if t.check(await until(3 * HZ, func(): return events.has("hug")), "the walker actually reaches the rival"):
			t.check(events.has("gathered") and stock.state == SolidPieces.GONE, "one real cold bone spent")
			var wall: Dictionary = c._wall_for(f)
			if not wall.is_empty():
				print("WRESTLER lane ", m.court.name, " at ", f.torso.global_position, " blocked by ", wall.collider.get_path(), " at ", wall.at)
			if t.check(wall.is_empty(), "the lane is clear of vertical cover"):
				await Kit.steps(self, HZ)
				t.check(events.has("open_ground") and not events.has("crash") and not events.has("bone"), "a short shove without a wall")
	reach.value = far
	await Kit.close(self, m)


func _wrestler_pass(mode: String) -> void:
	var m := await lab_match(BOOK.wall_wrestler, {"arena":"bell_market", "foe":"still"})
	var f := m.wizard(1).f
	var spot := Vector3.LEFT * 0.69
	m.wizard(0).f.teleport(spot + Vector3.LEFT * 6.9, true)
	f.teleport(spot, true)
	await Kit.steps(self, 40)
	aim_at(m, f.torso.global_position)
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	await Kit.steps(self, 4)
	var at := foot_of(f) - Vector3.RIGHT * 3.03
	var bone := _anchor(m.court, at)
	var c := await cast_pair(m, BOOK.wall_wrestler, "raise", at)
	if t.check(_story_receipt(c, "wall_wrestler", "raise"), "paid walker") \
			and t.check(await until(HZ, func(): return is_instance_valid(c) and c.frames.size() == 1), "one walking wrestler"):
		t.check(bone.state == SolidPieces.GONE and c.frames[0].mode == "walk", "spent real stock")
		await _watch_hand(m, c, c.frames[0], mode, "hug")
	await Kit.close(self, m)


func test_walked_grip_follows_a_physical_hand() -> void:
	await _wrestler_pass("strike")


func test_walked_grip_can_be_sidestepped_inside_reach() -> void:
	await _wrestler_pass("dodge")


func test_walked_grip_stops_at_late_cover() -> void:
	await _wrestler_pass("cover")


## The promise is the room: he leaves the ribs fast enough to cross it.
func test_he_crosses_the_room_and_breaks_against_the_wall() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	Stuff.wall(m, foot_of(f) + Vector3.RIGHT * 4.6, 5.0)
	await Kit.steps(self, 4)
	var from := f.torso.global_position
	var c := await cast_pair(m, BOOK.wall_wrestler, "bolt", from)
	if t.check(is_instance_valid(c), "paid spear"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return events.has("thrown")), "the hand throws him"):
			var speed := 0.0
			for i in 2 * HZ:
				await get_tree().physics_frame
				speed = maxf(speed, Knockback.com_velocity(f).length())
				if events.has("crash") or events.has("miss"):
					break
			var gone := (f.torso.global_position - from).slide(UP).length()
			print("   WRESTLER: %.2f m at %.1f m/s, notes %s" % [gone, speed, events.keys()])
			t.check(speed > 6.0 and speed < 9.0, "fast (%.1f m/s)" % speed)
			t.check(events.has("crash") and gone > 3.0, "across the room into the wall (%.2f m)" % gone)
	await Kit.close(self, m)


## A cabinet of the social courts is gone the very step it breaks: the wound he got in it still counts as this spell's.
func test_he_goes_through_the_cabinet() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	var study: Breakable = preload("res://scripts/ordan/maps/party_furniture.gd").build(m.court, "study", foot_of(f) + Vector3.RIGHT * 3.0, -PI * 0.5, true)
	Stuff.wall(m, foot_of(f) + Vector3.RIGHT * 4.9, 5.0)
	await Kit.steps(self, 12)
	var c := await cast_pair(m, BOOK.wall_wrestler, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c), "paid spear"):
		var events: Dictionary = c.told
		if t.check(await until(3 * HZ, func(): return events.has("crash") or events.has("miss")), "he meets something"):
			t.check(events.has("crash") and (not is_instance_valid(study) or study.broken), "the cabinet breaks, and he with it: %s at %s, struck %s" % [events.keys(), f.torso.global_position,
				Knockback.current.hits.filter(func(h): return h.has("furniture")).map(func(h): return [h.speed, h.J, h.broken])])
	await Kit.close(self, m)


func test_a_dash_breaks_the_ribs_before_the_throw() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	Stuff.wall(m, foot_of(f) + Vector3.RIGHT * 4.6, 5.0)
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK.wall_wrestler, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c), "paid spear"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return events.has("hug")), "the ribs shut"):
			await Kit.steps(self, 14)
			t.check(DuelDodge.of_fighter(f).dodge(Vector3.BACK), "he dashes")
			await Kit.steps(self, HZ)
			t.check(events.has("slipped") and not events.has("thrown") and f.state == "stand", "out of them, on his feet")
	await Kit.close(self, m)
