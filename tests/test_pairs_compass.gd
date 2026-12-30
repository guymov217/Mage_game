extends "res://tests/conductor_kit.gd"
const ID := "compass"
const ORDER := "light+metal"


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
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _turn(case_: String) -> void:
	# The courtyard itself has iron grates within the nine metre search.
	var m := await duel({"arena":"lake"} if case_=="dust" else {})
	# The lake's four stone supports straddle z = +/-4.5.
	await lane(m,6.23,0.0 if case_=="dust" else 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([] if case_=="bare" else ["lorica","manica"])
	await Kit.steps(self,7)
	var ci: CasterInput = m.inputs[1]
	var camera := ci.cam
	var aim: float = camera.yaw if is_instance_valid(camera) else 0.0
	var pole := f.torso.global_position+f.torso.global_basis.x.slide(UP).normalized()*1.69
	pole.y = foot_of(f).y+0.09
	var piece := m.court.solid.spawn({"mat":"metal_ingot","school":"metal","size_m":0.23,
		"kind":"blunt","mass_kg":2.65 if case_!="dust" else 0.06,"pos":pole,"vel":Vector3.ZERO,
		"caster":f,"can_sever":false})
	piece.state = SolidPieces.REST
	piece.ground = true
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.cfg.impulse_cap
		if t.check(await until(HZ,func():return notes.has("pressure")),"the optic really reaches a body"):
			var id := f.get_instance_id()
			if case_=="dust":
				t.check(piece.mass_kg<Tuning.f("combo.compass.min_mass") and notes.has("no_pole"),"the real filings leave no usable iron pole")
			if case_ in ["bare","dust"]:
				await Kit.steps(self,5)
				t.check(not notes.has("rotated") and not f.has_meta(&"ord_compass"),"no free control from flesh or filings")
			elif t.check(await until(HZ/4,func():return notes.has("rotated")),"visible iron twists a fitted torso"):
				var q: Dictionary = c.pivots[id]
				t.check(q.pole==piece and q.kg>0.0 and q.spent>0.0,"the exact anchor and worn mass supply the torque")
				match case_:
					"shed":
						f.set_armor_pieces([])
					"new":
						f.set_armor_pieces([])
						f.set_armor_pieces(["lorica","manica"])
						t.check(c.worn(f)>0.0 and is_zero_approx(c.worn(f,q.plates)),"identical new armour is not the magnetised fitting")
					"spark":
						var part: VoxelPart = q.plates[0].part
						pairs_of(m).touch("lightning","bolt",part.global_position+UP*8.4)
						t.check(f.has_meta(&"ord_compass") and not notes.has("discharged"),"a distant flash leaves the torque intact")
						pairs_of(m).touch("lightning","bolt",part.global_position)
						t.check(notes.has("discharged") and not f.has_meta(&"ord_compass"),"the original plate released at real contact")
					"move":
						piece.pos = pole+Vector3.UP*15.0
					"shadow":
						c.shade(f.torso.global_position,0.61)
				if case_=="hold":
					await Kit.steps(self,ceili(Tuning.f("combo.compass.hold_s")*HZ)+2)
				else:
					await Kit.steps(self,3)
				t.check(not f.has_meta(&"ord_compass") and float(q.spent)<=cap+0.001,"the hold ends with a bounded angular impulse")
				if is_instance_valid(camera):
					t.check(is_equal_approx(aim,camera.yaw),"no camera turn")
			t.eq(hits.size(),1,"one light blow")
	await Kit.close(self,m)


func test_live_fitting_and_nearby_iron() -> void:
	await _turn("hold")


func test_no_clothing_as_iron() -> void:
	await _turn("bare")


func test_filings_do_not_supply_a_pole() -> void:
	await _turn("dust")


func test_shed_the_armour_after_the_hit() -> void:
	await _turn("shed")


func test_remove_the_original_anchor() -> void:
	await _turn("move")


func test_shadow_on_the_needle() -> void:
	await _turn("shadow")


func test_only_the_magnetised_fitting_can_keep_turning() -> void:
	await _turn("new")


func test_lightning_must_reach_a_live_magnetised_plate() -> void:
	await _turn("spark")
