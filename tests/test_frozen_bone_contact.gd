extends "res://tests/ember_bones_kit.gd"
## Draw paid Raises. Only the stock, sidestep and intervening cover belong
## to this fixture. The game must choose the actual part and deliver a hit.


func _loose_arm(f: Fighter, at: Vector3, fixed: bool) -> VoxelPart:
	var p: VoxelPart = f.by_name.forearmL
	var keep := PackedInt32Array()
	for i in p.fx.size():
		if p.alive[i] and p.fy[i] <= 3:
			keep.append(i)
	f.sever(p, {"removed":[], "severed":[]}, keep, true)
	p.freeze = fixed
	p.global_position = at + UP * 0.24
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	return p


func _interpose(m: DuelMatch, at: Vector3) -> void:
	var wall := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.065, 2.6, 2.0)
	slab.shape = box
	wall.add_child(slab)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	wall.global_position = at + UP


func _record(m: DuelMatch, f: Fighter, order: String) -> Array:
	var landed := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, part: VoxelPart, _result: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == order and h.has_meta(&"bone_safe"):
			landed.append({"part":part, "at":h.point}))
	return landed


# Read the raw physics result while it is still live, before the crawler
# retires. Neither the event nor the queued damage may pick a different face.
func _watch(m: DuelMatch, c: Node, event: String) -> Dictionary:
	var touch := {}
	pairs_of(m).said.connect(func(cast: Node, mark: String) -> void:
		if mark != event or cast != c:
			return
		var probe: ShapeCast3D = cast.statues[0].probe if event == "weight" else cast.crawlers[0]._probe
		if probe.get_collision_count() == 0:
			return
		var body := probe.get_collider(0) as VoxelPart
		if is_instance_valid(body):
			touch.part = body.host_part(probe.get_collider_shape(0))
			touch.at = probe.get_collision_point(0))
	return touch


func _exact(landed: Array, touch: Dictionary) -> bool:
	return landed.size() == 1 and not touch.is_empty() and landed[0].part == touch.part \
			and (landed[0].at as Vector3).is_equal_approx(touch.at)


func _fall_case(move: String) -> void:
	var m := await lab_match(BOOK.frozen_dead, {"foe":"still"})
	await lane(m, 6.6, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.47
	_loose_arm(f, at, true)
	var c := await cast_pair(m, BOOK.frozen_dead, "raise", at)
	if bone_paid(c, "frozen_dead", "raise") and t.check(not c.statues.is_empty(), "ice body present"):
		var marks: Dictionary = c.told
		var landed := _record(m, f, "ice+necromancy")
		var touch := _watch(m, c, "weight")
		await Kit.steps(self, HZ / 2)
		var foot: Vector3 = c.statues[0].body.global_position
		f.teleport(foot + Vector3.RIGHT * 1.07, true)
		if t.check(await until(HZ, func(): return marks.has("tipping")), "fall has committed"):
			t.check(landed.is_empty() and not marks.has("weight"), "reach alone never pays")
			if move == "step":
				f.teleport(foot + Vector3.FORWARD * 1.07, true)
			elif move == "cover":
				_interpose(m, foot + Vector3.RIGHT * 0.5)
			await Kit.steps(self, HZ / 2)
			if move == "stay":
				t.check(landed.size() == 1 and marks.has("weight") and marks.has("pin"), "one real impact and one pin")
				t.check(_exact(landed, touch), "fall damages the precise limb and surface touched by the ice")
			else:
				t.check(landed.is_empty() and not marks.has("weight") and not marks.has("pin"), "no fall through empty air or masonry")
				t.check(marks.has("dodged" if move == "step" else "blocked"), "spent on the actual outcome")
	await Kit.close(self, m)


func _crawl_case(move: String) -> void:
	var m := await lab_match(BOOK.dead_cut, {"foe":"still"})
	await lane(m, 6.6, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(f) + Vector3.LEFT * 2.18
	var arm := _loose_arm(f, at, false)
	var c := await cast_pair(m, BOOK.dead_cut, "raise", at)
	if bone_paid(c, "dead_cut", "raise"):
		var marks: Dictionary = c.told
		var landed := _record(m, f, "blades+necromancy")
		var touch := _watch(m, c, "ankle")
		if t.check(await until(3 * HZ, func(): return marks.has("bite_aim")), "the paid hunter woke and lined up a bite"):
			t.check(marks.get("crawler") == arm and landed.is_empty() and not marks.has("ankle"), "a real crawling limb, not an instant bite")
			if move == "step":
				# Fighter.teleport moves every part in the old rig, even a
				# severed piece. Only the living defender sidesteps this bite.
				var here := arm.global_transform
				var v := arm.linear_velocity
				var spin := arm.angular_velocity
				f.teleport(foot_of(f) + Vector3.FORWARD * 1.3, true)
				arm.global_transform = here
				arm.linear_velocity = v
				arm.angular_velocity = spin
				arm.snap_drawing()
			elif move == "cover":
				_interpose(m, arm.global_position.lerp(marks.bite_aim, 0.52))
			await Kit.steps(self, HZ / 2)
			if move == "stay":
				t.check(landed.size() == 1 and landed[0].part == marks.get("ankle"), "one bite on the part the jaws reached")
				t.check(_exact(landed, touch), "bite damages the precise limb and surface touched by the jaw")
			else:
				t.check(landed.is_empty() and not marks.has("ankle"), "no bite through empty air or masonry")
				t.check(marks.has("bite_missed" if move == "step" else "bite_blocked"), "single spent lunge")
	await Kit.close(self, m)


func test_frozen_bone_hits_once() -> void:
	await _fall_case("stay")


func test_frozen_bone_misses_after_commit() -> void:
	await _fall_case("step")


func test_frozen_bone_stopped_by_new_cover() -> void:
	await _fall_case("cover")


func test_crawler_bites_once() -> void:
	await _crawl_case("stay")


func test_crawler_misses_after_commit() -> void:
	await _crawl_case("step")


func test_crawler_stopped_by_new_cover() -> void:
	await _crawl_case("cover")
