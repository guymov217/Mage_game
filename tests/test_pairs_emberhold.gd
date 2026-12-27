extends "res://tests/ember_bones_kit.gd"
const BATCH := ["emberhold"]


func test_emberhold_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.emberhold), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "necromancy+fire")
	await forms_on_a_man(BATCH)


func test_emberhold_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("emberhold")


func test_emberhold_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await ward_bones("emberhold")


func test_emberhold_bot_choice() -> void:
	await bone_decision("necromancy+fire", true)


func test_emberhold_spear_catches_the_hem_once() -> void:
	var m := await duel()
	await lane(m, 5.1, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.emberhold, "bolt", f.torso.global_position)
	if bone_paid(c, "emberhold", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("hem")), "spear secures the robe"):
			t.check(c.grip.f == f and c.grasped == 1 and not c.body_hold and marks.has("ember"), "one burning hem, no full hug")
			pairs_of(m).touch("life", "bolt", c.grip.anchor)
			t.check(not is_instance_valid(c.grip), "life dissolves the bone")
	await Kit.close(self, m)


func test_emberhold_water_does_not_cancel_the_hug() -> void:
	var m := await lab_match(BOOK.emberhold)
	await lane(m, 6.1, 5.0)
	var c := await bone_raised(m, "emberhold")
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		pairs_of(m).touch("water", "bolt", c.walker.global_position + UP * 0.33)
		if t.check(await until(4 * HZ, func(): return marks.has("hug")), "the cold body can still grab"):
			t.check(marks.has("march") and marks.has("doused") and not marks.has("ember"), "no fire was transferred")
			t.check(c.grasped == Tuning.i("combo.summon_control_hits") and c.grip.span <= float(c.cfg.grip_s), "bounded control")
		await Kit.steps(self, 2 * HZ)
		t.check(not marks.has("heap") and (not is_instance_valid(c) or not is_instance_valid(c.grip)), "cold bones leave no hot zone or continuing hold")
	await Kit.close(self, m)


func _blunt(m: DuelMatch, body: Node, height: float) -> SolidPieces.Piece:
	var side: Vector3 = body.way.cross(UP)
	var at: Vector3 = body.global_position + UP * float(body.full.y) * height
	var p := SpellPhysics.bolt({"cast":735, "school":"earth", "from":at + side * 1.65, "to":at,
		"size":"medium", "charge":1.0, "caster":m.wizard(1).f, "draw":false, "speed":20.0, "J":8.0})
	if p != null:
		p.kind = "blunt"
	return p


func test_emberhold_arm_break_and_passable_heap() -> void:
	var m := await lab_match(BOOK.emberhold)
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	var c := await bone_raised(m, "emberhold")
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		if t.check(await until(4 * HZ, func(): return marks.has("hug")), "the arms closed"):
			var before := float(c.walker.hp)
			t.check(marks.has("ember") and c.grasped == 1, "the hug transferred fire exactly once at contact")
			t.check(_blunt(m, c.walker, 0.89) != null, "real blunt skull strike")
			await Kit.steps(self, HZ / 7)
			if t.check(is_instance_valid(c.walker) and c.walker.closed and c.walker.hp < before - 1.0 and not marks.has("arms"), "a skull hit costs health and leaves the arms closed"):
				t.check(_blunt(m, c.walker, 0.58) != null, "real blunt arm strike")
				if t.check(await until(HZ / 3, func(): return marks.has("arms")), "the arm strike frees the rival"):
					t.check(not is_instance_valid(c.walker) and not is_instance_valid(c.grip) and marks.has("heap"), "passable heap instead of a solid captor")
					var spot: Vector3 = c.heap.at
					t.check(c.hazard(spot).is_finite(), "the lane is hot")
					f.teleport(spot + Vector3.BACK * 2.56, true)
					await Kit.steps(self, HZ / 6)
					f.teleport(spot + Vector3.RIGHT * 0.18, true)
					await Kit.steps(self, HZ + 10)
					t.check(c.heap.seen.has(f.get_instance_id()) and marks.has("crossed") and c.grasped == 1, "a crossing burns without buying another grab")
					pairs_of(m).touch("water", "burst", spot)
					t.check(c.heap.is_empty() and not c.hazard(spot).is_finite(), "water reopens the lane")
	await Kit.close(self, m)


func test_emberhold_life_removes_live_summon_without_heap() -> void:
	var m := await lab_match(BOOK.emberhold)
	await lane(m, 6.1, 5.0)
	var c := await bone_raised(m, "emberhold")
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		if t.check(await until(4 * HZ, func(): return marks.has("hug")), "hold before cure"):
			pairs_of(m).touch("life", "bolt", c.walker.global_position + UP * 0.87)
			t.check(marks.has("dust") and not is_instance_valid(c.grip) and not is_instance_valid(c.walker) and c.heap.is_empty(), "Life removes both the hold and its source")
	await Kit.close(self, m)
