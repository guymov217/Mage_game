extends "res://tests/root_floor_kit.gd"
const ID := "plate_pass"
const ORDER := "space+metal"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _strap_case(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([] if case_=="bare" else ["lorica"])
	await Kit.steps(self,6)
	var before := int(f.armor_cells(["torso"]).on)
	var hand: Variant = f.weapons.get("R")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(notes.has("exit") and hits.is_empty(),"the first chime warns before the blow"):
			var exit: Vector3 = notes.exit
			var outlet: Vector3 = c.outlet
			if case_=="arcane":
				c.arcane(exit,0.46)
				await Kit.steps(self,HZ)
				t.check(notes.has("sealed") and hits.is_empty() and not notes.has("taut") and int(f.armor_cells(["torso"]).on)==before,"a closed gate cannot grab plate")
			elif case_=="bare":
				await Kit.steps(self,HZ)
				t.check(notes.has("bare") and hits.size()==1 and not notes.has("stripped"),"an unarmoured enemy still takes the one physical strike")
			elif t.check(before>0 and await until(HZ,func():return notes.has("taut") and not hits.is_empty()),"one real plate under tension"):
				var gear: Dictionary = c.straps[0].gear
				t.check(gear.p==f.torso and gear.ad.has("forge_owner") and not notes.has("stripped"),"a reserved cuirass is still attached")
				t.check(hits.size()==1 and hits[0].h.get_meta(&"exit_point")==exit and hits[0].h.school=="metal","one hit from the mouth")
				match case_:
					"spark":
						c.spark(exit,0.44)
					"outlet":
						pairs_of(m).touch("arcane","blunt",outlet)
					"replace":
						f.set_armor_pieces([])
						f.set_armor_pieces(["lorica"])
					"step":
						f.teleport(foot_of(f)+Vector3.RIGHT*2.87,true)
					"close":
						c.retire()
				if case_!="pass":
					await Kit.steps(self,HZ)
					t.check(not notes.has("stripped") and int(f.armor_cells(["torso"]).on)>0 and not gear.ad.has("forge_owner"),"the original plate stays wearable after a counter")
					t.check(notes.has({"spark":"scrambled","step":"shed","close":"released","outlet":"unbound","replace":"shed"}[case_]),"the claimed strap was released by the real counter")
				elif t.check(await until(HZ,func():return notes.has("stripped")),"the strap snapped"):
					var item: Node3D = instance_from_id(int(notes.stripped)) as Node3D
					if t.check(is_instance_valid(item) and item is RigidBody3D and item.wearer==f and item.socket==f.torso,"the actual surviving cells are now rigid matter"):
						t.check(item.indices.size()>0 and item.indices.size()<=before and int(f.armor_cells(["torso"]).on)==0 and not gear.ad.has("forge_owner"),"the same chest cells cannot exist in two places")
						if t.check(await until(HZ,func():return notes.has("crossed")),"the rigid plate reached the mouth"):
							t.check(notes.crossed==notes.stripped and item.global_position.distance_to(outlet)<0.58 and not item.take(f),"the same detached plate came out with broken straps")
			t.check(f.weapons.get("R")==hand,"the wand never goes through")
	await Kit.close(self,m)


func test_actual_iron_flies_through_and_stays_off() -> void:
	await _strap_case("pass")


func test_bare_flesh_takes_the_first_blow_only() -> void:
	await _strap_case("bare")


func test_close_the_gate_before_the_chime_ends() -> void:
	await _strap_case("arcane")


func test_lightning_interrupts_a_live_pull() -> void:
	await _strap_case("spark")


func test_move_out_before_the_strap_gives() -> void:
	await _strap_case("step")


func test_aborted_pull_releases_the_armour_claim() -> void:
	await _strap_case("close")


func test_arcane_at_the_casters_mouth_releases_the_live_armour() -> void:
	await _strap_case("outlet")


func test_the_replacement_breastplate_cannot_inherit_a_pulled_strap() -> void:
	await _strap_case("replace")
