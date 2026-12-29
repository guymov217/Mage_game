extends "res://tests/shade_kit.gd"
const ID := "shade_step"
const ORDER := "shadow+space"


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
	await shade_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_live_intercept() -> void:
	await moving_lens(ID,ORDER)


func test_paid_step_reserves_one_floor_and_never_rerolls_a_closed_exit() -> void:
	for check: String in ["pass","arcane","lamp","obstacle"]:
		var m := await duel()
		await lane(m,6.11,5.0)
		for lamp: Light3D in preload("res://scripts/duel/pairs/snuffer_lamps.gd").fixtures(m.court):
			lamp.hide()
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("passage")),"a dark, supported preview opens"):
				var g: Dictionary = c.gates[0]
				var before: Vector3 = g.base
				var dest: Vector3 = g.to
				t.check(before.distance_to(dest)>1.6 and before.distance_to(dest)<=Tuning.f("combo.shade_step.range_m"),"nearby bounded opening")
				match check:
					"arcane":
						pairs_of(m).touch("arcane","bolt",dest)
					"lamp":
						var lit := OmniLight3D.new()
						lit.light_energy = 2.4
						lit.omni_range = 3.0
						m.court.add_child(lit)
						lit.global_position = dest+UP
					"obstacle":
						var pillar := StaticBody3D.new()
						var block := CollisionShape3D.new()
						var box := BoxShape3D.new()
						box.size = Vector3(0.66,1.4,0.66)
						block.shape = box
						pillar.add_child(block)
						pillar.collision_layer = VoxelPart.LAYER_WORLD
						m.court.add_child(pillar)
						pillar.global_position = dest+UP*0.83
				await Kit.steps(self,HZ/2)
				t.check(hits.size()==1 and g.to==dest,"one paid touch and no reroll")
				if check=="pass":
					t.check(g.passed and notes.get("passed")==f and (f.torso.global_position-dest).slide(UP).length()<0.95,"the attached rig arrived on the chosen floor")
				else:
					t.check(not g.passed and not notes.has("passed"),"closing the original destination cancels the trip")
				t.check(not f.torso.freeze and not f.has_meta(&"floor_door_cast"),"normal physics retained")
		await Kit.close(self,m)
