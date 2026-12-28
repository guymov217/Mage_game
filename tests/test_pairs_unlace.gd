extends "res://tests/force_edge_kit.gd"
const ID := "unlace"
const ORDER := "arcane+blades"


func test_every_ending_in_the_yard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_every_ending_on_a_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_rival_and_ward() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)


func test_sleeve_sender_and_bystander() -> void:
	await edge_guard(ID)
	await edge_beast(ID, false)
	await edge_beast(ID, true)


func test_bot_opportunities() -> void:
	await force_edge_bot(ORDER)


func test_cut_fastening_drops_real_plate_and_only_its_owner_can_reclaim_it() -> void:
	var m := await duel()
	var f := await equipped_edge(m, ["lorica", "greaves"])
	var me := m.wizard(0).f
	var chest := int(f.armor_cells(["torso"]).on)
	var legs := int(f.armor_cells(["shinR", "shinL"]).on)
	t.check(chest > 0 and legs > 0, "torso and shins are armoured")
	var reports := edge_report(m, f, ORDER)
	var c := await cross_wall(m, f, ID)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("dropped")), "a real fastening gave way"):
			var plate: Node3D
			for node: Node in get_tree().get_nodes_in_group(&"unlaced_plates"):
				if node.wearer == f and node.socket == f.torso:
					plate = node as Node3D
					break
			t.check(int(f.armor_cells(["torso"]).on) == 0 and int(f.armor_cells(["shinR", "shinL"]).on) == legs, "only the crossed plate falls")
			t.check(marks.has("seam") and not reports.is_empty() and reports[0].h.has_meta(&"bone_safe") and not reports[0].h.can_sever, "one shallow cut")
			if t.check(is_instance_valid(plate) and plate is RigidBody3D, "physical armour in the arena"):
				var saved: int = plate.indices.size()
				t.check(saved > 0 and saved <= chest and not plate.take(f), "cannot snap straight back or gain cells")
				f.teleport(Vector3(4.4, 0.0, 7.0), true)
				await Kit.steps(self, HZ + HZ / 2)
				if t.check(is_instance_valid(plate), "dropped gear outlives its blow"):
					t.check(plate.departed and not plate.take(me) and not plate.take(f), "no theft and no pickup from far away")
					var at := plate.global_position
					f.teleport(Vector3(at.x, 0.0, at.z), true)
					t.check(await until(2 * HZ, func(): return int(f.armor_cells(["torso"]).on) > 0), "walk back over the loose plate")
					await Kit.steps(self, 5)
					t.check(int(f.armor_cells(["torso"]).on) == saved and not is_instance_valid(plate), "only the surviving cells return, just once")
	await Kit.close(self, m)


func _boot_cells(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in RuneTrap.shins_of(f):
		var s := ClothLayer.surface(p)
		if s != null:
			for i in s.lay.n:
				if ClothLayout.cls(s.lay.cl[i]) == ClothLayout.BOOT and not s.opened(i):
					n += 1
	return n


func test_boot_line_uses_both_ankles_without_a_second_flesh_hit() -> void:
	var m := await duel()
	var f := await equipped_edge(m, ["greaves", "lorica"])
	var at := foot_of(f)
	var boots := _boot_cells(f)
	var chest := int(f.armor_cells(["torso"]).on)
	var reports := edge_report(m, f, ORDER)
	t.check(boots > 0 and chest > 0, "boots and cuirass present")
	f.teleport(at + Vector3.FORWARD * 4.6, true)
	var c := await cast_pair(m, BOOK[ID], "rune", at)
	if boil_paid(c, ID, "rune"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(reports.is_empty(), "the trip line waits")
		f.teleport(at, true)
		t.check(await until(HZ, func(): return marks.has("seam")), "the foot crossed the line")
		t.check(marks.has("boot") and _boot_cells(f) < boots, "actual boot cells came away")
		t.check(reports.size() == 1 and not reports[0].h.can_sever and not reports[0].p.fractured, "one leg takes one safe hit")
		t.check(int(f.armor_cells(["torso"]).on) == chest, "no remote cuirass release")
	await Kit.close(self, m)


func test_beam_does_not_strip_the_same_part_twice_and_stays_shallow() -> void:
	var m := await duel()
	await lane(m, 5.6, 5.0)
	var f := m.wizard(1).f
	var before := _open_cells(f)
	var hits := edge_report(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if boil_paid(c, ID, "beam"):
		var lines := []
		var trace: Dictionary = c.traced
		var marks: Dictionary = c.told
		if marks.has("seam"):
			lines.append(marks.seam.part)
		c.home.said.connect(func(cast: Node, event: String):
			if event == "seam":
				lines.append(cast.told.seam.part))
		await Kit.steps(self, HZ + HZ / 2)
		var seen := {}
		for part: String in lines:
			t.check(not seen.has(part), "no duplicate fastening on " + part)
			seen[part] = true
		for e: Dictionary in hits:
			var h: HitEvent = e.h
			var limit := float(Tuning.arr("blades.cut_depth_cm")[0])
			t.check(h.has_meta(&"unlace") and h.has_meta(&"bone_safe") and not h.can_sever and e.res.severed.is_empty(), "a shallow lip only")
			t.check(float(h.get_meta(&"depth_k")) * 30.0 * f.S <= limit + 0.001, "no sizing up")
		t.check(not lines.is_empty() and hits.size() >= 2 and trace.size() == 1 and _open_cells(f) > before, "held edge opens the robe")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_counters_in_flight() -> void:
	await flying_counter(ID, ORDER, "space", "swallowed")
	await flying_counter(ID, ORDER, "ice", "sheathed")
	await flying_counter(ID, ORDER, "earth", "sheathed")


func test_face_line_releases_the_worn_hat_as_a_body() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var w := m.wizard(1)
	var f := w.f
	var hat := w.hat
	if t.check(is_instance_valid(hat) and not hat.flown and is_instance_valid(hat.mi), "wearing a real hat"):
		var place := f.head.global_position + UP * f.head.half_ext.y * 0.18
		var c := await cast_pair(m, BOOK[ID], "bolt", place)
		if boil_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			t.check(await until(HZ, func(): return marks.has("hat")), "fastening crossed at the brim")
			t.check(hat.flown and is_instance_valid(hat.body_) and marks.has("seam"), "hat becomes a real loose body")
	await Kit.close(self, m)


func test_reaching_gauntlet_falls_without_stripping_the_other_arm() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 1.49, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	f.set_armor_pieces(["manica", "lorica"])
	var chest := int(f.armor_cells(["torso"]).on)
	var upper := int(f.armor_cells(["upperArmR"]).on)
	t.check(int(f.armor_cells(["forearmR"]).on) > 0 and upper > 0, "wrist and shoulder plates")
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if boil_paid(c, ID, "imbue"):
		var marks: Dictionary = c.told
		var grip := Social.new(m)
		var joint := grip.hand_joint(f, "R", me.torso)
		f.holding = {"side": "R", "target": {"f": me}, "part": me.torso, "joint": joint, "t": 0.0, "extra": null, "limb": null}
		me.grabbed_by = f
		await Kit.steps(self, 6)
		t.check(marks.get("caught") == "forearmR" and marks.get("dropped") == "forearmR", "the actual gripping wrist")
		t.check(int(f.armor_cells(["forearmR"]).on) == 0 and int(f.armor_cells(["upperArmR"]).on) == upper and int(f.armor_cells(["torso"]).on) == chest, "only that gauntlet")
		grip.let_go(f)
	await Kit.close(self, m)
