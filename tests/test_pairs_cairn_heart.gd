extends "res://tests/return_kit.gd"
const ID := "cairn_heart"


func test_stone_heart_in_each_form() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "earth then necromancy")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await story_contact(ID)
	await story_contact(ID, true)
	await story_contact(ID, false, "shed", true)


func test_rival_ward_and_friend() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await quarry_friends(ID)


func test_bot_reads_the_lane() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction gap")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "actual delayed snapshot"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"airborne": false, "vel": Vector3.ZERO, "ward":false, "drawing":false, "down":false}, true)
			var pair := "earth+necromancy"
			t.eq(_choice(m, me, foe, pair), "bolt", "grounded and far")
			foe.airborne = true
			t.eq(_choice(m, me, foe, pair), "", "do not prepare a breach overhead")
			foe.airborne = false
			foe.pos = me.pos + axis * 5.1
			t.eq(_choice(m, me, foe, pair), "", "no opening")
			foe.drawing = false
			foe.vel = axis * 4.2
			t.eq(_choice(m, me, foe, pair), "wall", "crossing foot")
			foe.pos = me.pos + axis * 2.32
			t.eq(_choice(m, me, foe, pair), "nova", "close beats near")
			foe.ward = true
			t.eq(_choice(m, me, foe, pair), "", "a Ward removes every close tactic")
	await Kit.close(self, m)


func _stock(m: DuelMatch, at: Vector3, hot := false) -> SolidPieces.Piece:
	var b := m.court.solid.spawn({"cls":"bone", "school":"necromancy", "mat":"bone_chunk",
		"heat":1.0 if hot else 0.0, "size_m":0.18, "mass_kg":0.6, "pos":at + UP * 0.12, "vel":Vector3.ZERO})
	b.state = SolidPieces.REST
	b.rest_t = -10.0
	return b


func test_the_thrown_rock_itself_rises_and_life_strips_only_its_arms() -> void:
	for n in 3:
		var m := await duel()
		await lane(m, 6.7, 5.0)
		var f := m.wizard(1).f
		var at := foot_of(f)
		var stock := []
		for j in n:
			stock.append(_stock(m, at + Vector3.FORWARD * (0.36 + j * 0.44)))
		var far := _stock(m, at + Vector3.FORWARD * 3.6)
		var hot := _stock(m, at - Vector3.FORWARD * 0.64, true)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "physical rock"):
			var p: SolidPieces.Piece = c.thrown[0]
			var marks: Dictionary = c.told
			t.check(p == c.heart and p.in_flight() and is_equal_approx(p.mass_kg, float(Grammar.element("earth").mass)), "full mass, one heart")
			if t.check(await until(HZ * 2, func(): return marks.has("risen")), "the rock has a body"):
				t.check(marks.has("hammer") and c.keeper.get_meta(&"cairn_heart") == p and not p.in_flight(), "this very projectile sprouts legs")
				t.check(c.keeper.global_position.distance_to(marks.heart) <= 1.3 and c.keeper.get_meta(&"raised_by") == m.wizard(0).f.get_instance_id(), "owner and landing point")
				t.check(is_equal_approx(c.keeper.hp, float(Tuning.value("lab.ossuary").cover_J) * Tuning.f("combo.payload_share")), "payload share of the reverse guardian")
				t.check(c.bones.size() == n and is_equal_approx(c.strength(), n * Tuning.f("combo.bone_stone.grip_per_bone")), "arms match material")
				for bone: SolidPieces.Piece in stock:
					t.check(bone.state == SolidPieces.GONE, "a spent source cannot be reused")
				t.check(far.state != SolidPieces.GONE and hot.state != SolidPieces.GONE, "distant or burning matter stays out")
				await Kit.steps(self, HZ / 2)
				var centre: Vector3 = c.keeper.frame.global_position
				pairs_of(m).touch("life", "bolt", centre)
				t.check(marks.has("disarmed") and c.bones.is_empty() and c.claws.is_empty() and is_instance_valid(c.keeper), "Life leaves a stone lump")
				t.check(not c.sees(centre - Vector3.RIGHT, centre + Vector3.RIGHT), "stone is still cover")
		await Kit.close(self, m)


func test_catch_the_real_crosser_not_the_empty_lane() -> void:
	for dodge: bool in [true, false]:
		var m := await duel()
		await lane(m, 8.1, 5.0)
		var f := m.wizard(1).f
		var at := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
		_stock(m, at + Vector3.FORWARD * 0.33)
		_stock(m, at - Vector3.FORWARD * 0.66)
		var c := await cast_pair(m, BOOK[ID], "wall", at)
		if winter_paid(c, ID, "wall"):
			var marks: Dictionary = c.told
			if t.check(await until(2 * HZ, func(): return marks.has("risen")), "rampart summoned"):
				await Kit.steps(self, HZ / 2)
				t.check(c.bones.size() == 2 and not c.keeper.walks and not marks.has("windup"), "two raised fists wait")
				preload("res://tests/stone_contact_kit.gd").place(f, c.keeper.global_position + Vector3.RIGHT * 0.92)
				if t.check(await until(HZ, func(): return marks.has("windup")), "the swing is announced"):
					if dodge:
						preload("res://tests/stone_contact_kit.gd").place(f, at + Vector3.RIGHT * 3.4)
					await Kit.steps(self, HZ / 2)
					if dodge:
						t.check(marks.has("miss") and not marks.has("punched") and c.claws.is_empty(), "leave during the windup")
					else:
						t.check(marks.get("punched") == f and marks.get("gripped") == f and c.claws.size() == 1, "physical contact earns one grip, events %s, airborne %s" % [marks.keys(), f.in_air()])
						pairs_of(m).touch("life", "bolt", c.keeper.frame.global_position)
						t.check(c.claws.is_empty() and c.bones.is_empty(), "Life frees the ankle before the clock")
		await Kit.close(self, m)


# How far does the current pose reach back from the chest towards a
# face? Include held items so their tips cannot start inside the wall.
func _cairn_reach(f: Fighter, outward: Vector3) -> float:
	var extent := 0.0
	var center := f.torso.global_position
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		var half := part.half_ext
		var width := (part.global_basis.transposed() * outward).abs().dot(half)
		extent = maxf(extent, (center - part.global_position).dot(outward) + width)
	for weapon: Weapon in f.weapons.values():
		if not is_instance_valid(weapon):
			continue
		var box := weapon.local_box()
		for i in 8:
			extent = maxf(extent, (center - weapon.to_global(box.get_endpoint(i))).dot(outward))
	return extent


func _cairn_open_face(g: Variant, f: Fighter, reach: float) -> Dictionary:
	var space := f.torso.get_world_3d().direct_space_state
	var forward: Vector3 = -g.frame.global_basis.z
	var side: Vector3 = g.frame.global_basis.x
	var probe := PhysicsShapeQueryParameters3D.new()
	var room_box := BoxShape3D.new()
	room_box.size = Vector3(1.18, 2.07, 1.37)
	probe.shape = room_box
	probe.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	var rejected := []
	# lane() faces the challenger back along the lane. Try the rear
	# face first, where his hands and wand point out into open ground.
	for axis: Vector3 in [-forward, side, -side, forward]:
		var depth: float = g.box.size.z * 0.5 if absf(axis.dot(forward)) > 0.9 else g.box.size.x * 0.5
		var extent := _cairn_reach(f, axis)
		var clearance := maxf(0.34, extent + 0.045)
		if clearance >= reach - 0.015:
			rejected.append(["pose", axis, extent])
			continue
		var foot: Vector3 = g._floor(g.global_position + axis * (depth + clearance))
		if not foot.is_finite() or absf(foot.y - g.global_position.y) > 0.07:
			rejected.append(["floor", axis])
			continue
		# The footprint starts just outside the actual face and above
		# the floor. No collision layers are disabled or excluded.
		probe.transform = Transform3D(Basis.looking_at(axis, UP), foot + UP * 1.10 + axis * (0.71 - clearance))
		var touches := space.intersect_shape(probe, 1)
		if not touches.is_empty():
			rejected.append(["solid", axis, touches[0].collider.name])
			continue
		return {"at":foot, "axis":axis}
	print("CAIRN no open face ", rejected)
	return {}


func test_cleared_bones_leave_a_shoving_lump() -> void:
	var m := await duel()
	await lane(m, 8.2, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "burst", f.torso.global_position)
	if winter_paid(c, ID, "burst"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("risen")), "squat cover"):
			t.check(c.bones.is_empty() and not c.keeper.walks, "bare stone")
			# The summon cue is at birth. Approach the standing face after
			# the separate heave so it cannot supply a shove of its own.
			var g: Variant = c.keeper
			var slot := m.wizard(0).f.slot
			var touch := []
			m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, part: VoxelPart, result: Dictionary):
				if who == f and h.caster_id == slot and h.get_meta(&"pair", "") == "earth+necromancy":
					touch.append({"h":h, "part":part, "res":result}))
			if t.check(await until(HZ, func(): return is_instance_valid(g) and g.standing == 1.0), "the keeper has reached full height"):
				t.check(not marks.has("windup") and not c.struck.has(f.get_instance_id()) and touch.is_empty(), "no hit or warning against a distant rival")
				var entry := _cairn_open_face(g, f, float(c.cfg.bump_m))
				if not t.check(not entry.is_empty(), "a supported open face with no body or weapon overlap"):
					c.retire()
					await Kit.close(self, m)
					return
				var outward: Vector3 = entry.axis
				f.teleport(entry.at, true)
				var initial: float = g.gap(f.torso.global_position)
				var sight: bool = g._clear(g.frame.global_position, f.torso.global_position)
				t.check(initial > 0.0 and initial <= float(c.cfg.bump_m) and sight, "outside cover and in visible shoulder reach")
				var warned := await until(HZ / 2, func(): return marks.has("windup"))
				t.check(warned and g.target == f and not marks.has("bumped") and touch.is_empty(), "the actual crossing earns a warning before contact")
				var landed := await until(HZ + HZ / 2, func(): return marks.has("bumped") and not touch.is_empty())
				if not landed:
					print("CAIRN shoulder gap ", initial, " now ", g.gap(f.torso.global_position), " visible ", sight, " notes ", marks.keys(), " contacts ", touch.size())
				if t.check(landed and marks.get("bumped") == f and touch.size() == 1, "a shoulder shove"):
					var h: HitEvent = touch[0].h
					t.check(c.last_target == touch[0].part and c.last_target.fighter == f and marks.get("paid_off") == f, "the paid stone struck the announced rival's actual body")
					t.check(h.kind == "blunt" and h.mass_kg > 0.0 and h.velocity.dot(outward) > 0.0 and not touch[0].res.get("blocked", false), "one outward physical impulse")
			t.check(not marks.has("punched") and not marks.has("gripped") and c.claws.is_empty(), "no phantom arms")
			c.retire()
			await Kit.steps(self, 4)
			t.check(m.court.get_children().all(func(child): return child.get_meta(&"raised_by", -1) != m.wizard(0).f.get_instance_id()), "retirement releases its summon")
	await Kit.close(self, m)


func test_air_turns_the_original_heart() -> void:
	var m := await duel()
	await lane(m, 7.3, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "wind reaches a free heart"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("air", "burst", p.pos)
		t.check(marks.has("deflected") and p.in_flight() and p.vel.angle_to(before) > 0.6, "change the real route")
		await Kit.steps(self, HZ / 2)
		t.check(not marks.has("hammer"), "original target escaped")
	await Kit.close(self, m)


func _cairn_sweep(mode: String) -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
	var stock := _stock(m, at + Vector3.FORWARD * 0.33)
	var c := await cast_pair(m, BOOK[ID], "wall", at)
	var full_height := func(): return is_instance_valid(c) and is_instance_valid(c.keeper) and c.keeper.standing == 1.0
	if winter_paid(c, ID, "wall") and t.check(await until(2 * HZ, full_height), "full height"):
		var g: Variant = c.keeper
		t.check(stock.state == SolidPieces.GONE and c.bones.size() == 1 and not c.told.has("windup"),
			"one spent bone gives one arm and no initial hit")
		# Approach only after the stone heave. Work on the back face too.
		var sign_dir := -1.0 if mode == "strike" else 1.0
		f.teleport(g.global_position + Vector3.RIGHT * 1.22 * sign_dir, true)
		await preload("res://tests/stone_contact_kit.gd").check_hand(self, m, c, g, "punched", mode, HZ)
		if mode != "strike":
			t.check(c.claws.is_empty() and not c.told.has("gripped"), "the missed hand cannot bind an ankle")
	await Kit.close(self, m)


func test_one_bone_hits_a_real_limb_on_the_reverse_face() -> void:
	await _cairn_sweep("strike")


func test_a_parallel_step_along_the_wall_can_dodge_the_hand() -> void:
	await _cairn_sweep("dodge")


func test_new_cover_blocks_the_claw_and_grip() -> void:
	await _cairn_sweep("cover")


func test_life_strips_the_bone_during_the_windup() -> void:
	await _cairn_sweep("life")
