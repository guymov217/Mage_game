extends "res://tests/boil_kit.gd"
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const BATCH := ["blood_plume"]


func test_blood_plume_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.blood_plume), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], "fire+blood")
	await forms_on_a_man(BATCH)


func test_blood_plume_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("blood_plume")


func test_blood_plume_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("blood_plume")


func test_blood_plume_first_attempts() -> void:
	await noisy_bolts(BATCH)


func test_blood_plume_bot_conditions() -> void:
	await boil_choice("fire+blood")


func test_blood_plume_requires_an_old_wound_and_identifies_only_the_nearest() -> void:
	for open: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.4, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.blood_plume, "bolt", f.torso.global_position)
		if boil_paid(c, "blood_plume", "bolt"):
			var marks: Dictionary = c.told
			var remote: VoxelPart = f.by_name.shinL
			if open:
				f.torso.bleed = 2.84
				remote.bleed = 1.4
			if t.check(await until(HZ, func(): return marks.has("ignited")), "a dry actual body catches"):
				t.check(ClothLayer.on_fire(f), "real cloth or flesh ignition")
				t.eq(marks.has("boiled"), open, "a fresh impact does not supply a pre-existing cut")
				t.eq(Reveal.marked(f), open, "the reveal follows only a live boil")
				if open:
					t.check(marks.get("boiled") == f.torso and remote.bleed <= 1.4, "only the closest opening")
					t.check(is_equal_approx(float(marks.get("flow", 0.0)), Tuning.f("blades.wound_bleed_cap")), "the extra flow respects the wound cap")
					t.check(c.marks.size() == 1 and float(c._given[f.get_instance_id()]) <= c.budget, "one mark and one strike")
					pairs_of(m).touch("water", "bolt", marks.ignited.global_position)
					t.check(marks.has("doused") and Reveal.marked(f), "water douses the coat but leaves an open wound")
					var eye := BotEyes.new(0.16)
					var cam: MagisterCam = m.court.caster.cam
					var target := f.torso.global_position
					var cloud := {"centre":cam.global_position.lerp(target, 0.61), "radius":0.88, "density":1.0, "kind":"smoke", "t":0.0, "life":1.0}
					m.court.matter.clouds.append(cloud)
					t.check(m.court.matter.obscures(cam.global_position, target) and eye.visible(cam, target), "steam reveals the real wounded target through smoke")
					pairs_of(m).touch("life", "bolt", f.torso.global_position)
					t.check(not eye.visible(cam, target), "closing the wound hides the target in the same cloud")
					m.court.matter.clouds.erase(cloud)
					t.check(marks.has("sealed") and f.torso.bleed == 0.0 and not Reveal.marked(f), "closing the actual cut ends the clue")
				else:
					await Kit.steps(self, 38)
					t.check(not marks.has("boiled") and not Reveal.marked(f), "later injury still grants no free tracking")
		await Kit.close(self, m)


func test_blood_plume_water_turns_a_paid_bolt() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.blood_plume, "bolt", f.torso.global_position)
	if boil_paid(c, "blood_plume", "bolt") and t.check(not c.thrown.is_empty(), "a real ball"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var cover := StaticBody3D.new()
		cover.collision_layer = VoxelPart.LAYER_WORLD
		cover.collision_mask = 0
		var box := BoxShape3D.new()
		box.size = Vector3(6.0, 0.06, 4.0)
		var shape := CollisionShape3D.new()
		shape.shape = box
		cover.add_child(shape)
		m.court.add_child(cover)
		cover.global_position = p.pos + UP * 0.43
		await Kit.steps(self, 2)
		var angle := p.vel.normalized()
		var above := p.pos + UP * 0.82
		t.check(p.in_flight() and not c.sees(above, p.pos), "a thin slab lies between the jet and the ball")
		pairs_of(m).touch("water", "bolt", above)
		t.check(not marks.has("deflected") and p.vel.normalized().dot(angle) > 0.999, "a splash behind cover cannot turn a bolt")
		f.torso.bleed = 1.0
		pairs_of(m).touch("water", "bolt", p.pos)
		t.check(marks.has("deflected") and p.vel.normalized().dot(angle) < 0.92, "wet fire changes course")
		await Kit.steps(self, HZ)
		t.check(not marks.has("boiled") and not marks.has("paid_off") and not Reveal.marked(f), "no influence on the original target")
	await Kit.close(self, m)


func test_blood_plume_beam_never_multiplies_a_wound_each_frame() -> void:
	var m := await duel()
	await lane(m, 5.3, 5.0)
	var f := m.wizard(1).f
	f.torso.artery = 0.71
	var c := await cast_pair(m, BOOK.blood_plume, "beam", f.torso.global_position)
	if boil_paid(c, "blood_plume", "beam"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("boiled")), "initial boil"):
			var first := float(marks.flow)
			await Kit.steps(self, HZ / 2)
			t.check(c.marks.size() == 1 and is_equal_approx(first, float(marks.flow)), "a held beam keeps the same seal")
			t.check(RuneTrap.claim_control(f, 0.1), "the plume has no crowd control")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_blood_plume_coat_draws_its_price_and_scorches_the_striker() -> void:
	var m := await lab_match(BOOK.blood_plume, {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.blood_plume, "imbue", f.torso.global_position, 0.16)
	if boil_paid(c, "blood_plume", "imbue"):
		t.check(c.told.has("coat_price") and c.casting_arm().bleed > 0.0 and c.ev.open_cut > 0.0, "one real price on the casting arm")
		f.teleport(foot_of(me) + Vector3.RIGHT * 1.52, true)
		await Kit.steps(self, 9)
		f.torso.bleed = 1.0
		boil_blow(m)
		t.check(await until(23, func(): return c.told.has("shed") and c.told.has("boiled")), "the nearby assailant's old wound vents")
		t.check(Reveal.marked(f) and not Reveal.marked(me), "no plume on the wearer")
	await Kit.close(self, m)


func test_blood_plume_rune_opens_one_clean_ankle_only_after_the_step() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at - Vector3.BACK * 4.4, true)
	var c := await cast_pair(m, BOOK.blood_plume, "rune", at)
	if boil_paid(c, "blood_plume", "rune"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not marks.has("boiled") and not Reveal.marked(f), "no rising steam during the warning or outside")
		f.teleport(at, true)
		if t.check(await until(HZ, func(): return marks.has("ankle")), "the ankle was pricked"):
			var ankle: VoxelPart = marks.ankle
			t.check(ankle in RuneTrap.shins_of(f) and ankle.bleed > 0.0 and marks.get("boiled") == ankle, "a new cut in the actual stepping limb")
			t.check(c.marks.size() == 1 and c.trap.is_empty(), "a single step, a single plume")
	await Kit.close(self, m)


func test_hot_coat_reacts_to_the_actual_director_strike() -> void:
	await boil_director_contact("blood_plume")
