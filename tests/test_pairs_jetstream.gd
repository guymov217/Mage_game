extends "res://tests/wind_lane_kit.gd"
const ID := "jetstream"
const ORDER := "arcane+air"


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


func test_jet_clears_one_tube_through_steam_and_throws_once() -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(not c.fronts.is_empty(), "column alive"):
		var axis: Vector3 = c.fronts[0].dir
		var a: Vector3 = c.fronts[0].from
		var side := axis.cross(UP).normalized()
		var r := Tuning.f("combo.jetstream.radius_m")
		var q: Dictionary = c.fronts[0].duplicate()
		q.tail = 0.0
		q.head = 8.0
		for gap: float in [1.2, 6.8]:
			var mid := a + axis * gap
			t.check(c.contains(q, mid + side * (r - 0.02)) and not c.contains(q, mid + side * (r + 0.02)), "fixed width at %s" % gap)
		var steam := preload("res://scripts/duel/pairs/steam.gd").new(c)
		c.add_child(steam)
		var here := a + axis * 3.55
		var aside := here + side * 1.79
		steam.puff(here, Vector3.ZERO, 0.32, 1.2)
		steam.puff(aside, Vector3.ZERO, 0.32, 1.2)
		var marks: Dictionary = c.told
		var claims: Dictionary = c.claims
		var record: Dictionary = c.record
		if t.check(await until(HZ / 2, func(): return marks.has("corridor")), "moving jet meets live steam"):
			t.check(absf((steam.parcels[0].at - here).dot(side)) > r, "centre parcel clears the lane")
			t.check(absf((steam.parcels[1].at - aside).dot(side)) < 0.2, "side parcel drifts freely")
		t.check(await until(2 * HZ, func(): return marks.has("fall")), "column reaches a controlled fall")
		t.check(claims.size() == 1 and claims.get(id, false) and not RuneTrap.claim_control(f, 0.12), "the knockdown spends the common control")
		t.check(record.has(id) and float(record[id].peak) <= Tuning.f("combo.max_push") and not f.has_meta(&"air_stride"), "finite push inside the speed ceiling")
	await Kit.close(self, m)


func test_earth_anchors_while_space_swallows() -> void:
	for school: String in ["earth", "space"]:
		var m := await duel()
		await lane(m, 7.8, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(not c.fronts.is_empty(), "jet in flight"):
			var q: Dictionary = c.fronts[0]
			var marks: Dictionary = c.told
			pairs_of(m).touch(school, "bolt", f.torso.global_position if school == "earth" else q.from + q.dir * q.head)
			await Kit.steps(self, HZ)
			if school == "earth":
				t.check(marks.has("anchored") and marks.has("pressure") and not marks.has("stride"), "earth keeps its feet and takes the hit")
			else:
				t.check(marks.has("swallowed") and not marks.has("pressure"), "space erases the jet")
		await Kit.close(self, m)


func test_pillar_blocks_bolt_and_braces_one_beam_pin() -> void:
	for form: String in ["bolt", "beam"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var box := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = Vector3(0.32, 3.6, 4.0)
		box.shape = solid
		wall.add_child(box)
		m.court.add_child(wall)
		wall.global_position = f.torso.global_position + Vector3.RIGHT * (-1.22 if form == "bolt" else 1.33)
		await Kit.steps(self, 5)
		var c := await cast_pair(m, BOOK[ID], form, f.torso.global_position)
		if windy_paid(c, ID, form):
			var marks: Dictionary = c.told
			var claims: Dictionary = c.claims
			var applied := []
			c.home.said.connect(func(_cast, event: String):
				if event in ["pin", "fall"]:
					applied.append(event))
			await Kit.steps(self, HZ + HZ / 2)
			if form == "bolt":
				t.check(not marks.has("pressure") and claims.is_empty(), "pillar stops the leading edge")
			else:
				t.check(marks.has("barrier") and applied == ["pin"] and claims.size() == 1, "held beam pins once at actual stone")
		if form == "beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.close(self, m)


func test_grabber_is_released_before_the_answer() -> void:
	var m := await lab_match(BOOK[ID], {"foe": "still"})
	await lane(m, 1.39, 5.0)
	var me := m.wizard(0).f
	var holder := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "imbue", holder.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue"):
		var social := Social.new(m)
		var marks: Dictionary = c.told
		holder.teleport(foot_of(me) + Vector3.RIGHT * 1.04, true)
		await Kit.steps(self, 9)
		_wind_gap(c, me, holder, true, "jetstream grab")
		var joint := social.hand_joint(holder, "L", me.torso)
		holder.holding = {"side": "L", "target": {"f": me}, "part": me.torso, "joint": joint, "t": 0.0, "extra": null, "limb": null}
		me.grabbed_by = holder
		await Kit.steps(self, 6)
		t.check(holder.holding == null and me.grabbed_by == null and not is_instance_valid(joint), "holder let go of the wearer")
		t.check(marks.get("pried") == holder.get_instance_id() and marks.get("stride") == holder.get_instance_id(), "pressure on the holder")
		social.let_go(holder)
	await Kit.close(self, m)
