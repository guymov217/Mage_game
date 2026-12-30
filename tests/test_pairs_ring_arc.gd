extends "res://tests/root_floor_kit.gd"
const ID := "ring_arc"
const ORDER := "space+lightning"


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


func _wire_case(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	# The side ray crosses the marble column at (3, 3.5) in the shorter lane.
	await lane(m,6.31 if case_=="dry" else 9.40,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var wet: Node = pairs_of(m).water_floor
	var at := foot_of(f)+Vector3.FORWARD*2.32
	var puddle := {}
	if case_!="dry":
		puddle = wet.lay(at,0.67,8.1)
		t.check(not puddle.is_empty(),"a real conductive floor patch")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(notes.has("exit") and hits.is_empty(),"the chime precedes contact"):
			var exit: Vector3 = notes.exit
			if case_!="dry":
				t.check(notes.has("conductor") and exit.distance_to(at)<0.63,"the side exit follows the live pool")
			if case_=="earth":
				c.felt("earth",at,0.54,1.0,c.ev.tip)
			elif case_=="arcane":
				c.arcane(exit,0.5)
			elif case_=="take":
				t.check(not wet.take(at,0.57).is_empty(),"the exact patch leaves the floor")
			elif case_=="step":
				f.teleport(foot_of(f)+Vector3.LEFT*2.3,true)
			if case_ in ["earth","arcane","step"]:
				await Kit.steps(self,HZ)
				t.check(hits.is_empty() and not notes.has("pressure"),"the ring cannot charge a body after a real counter")
				if case_!="step":
					t.check(notes.has("sealed" if case_=="arcane" else "grounded"),"correct counter received")
			elif t.check(await until(HZ,func():return not hits.is_empty()),"one real swept charge"):
				var strike: HitEvent = hits[0].h
				t.check(strike.get_meta(&"exit_point")==exit and strike.charge_e>0.0 and not strike.get_meta(&"current_link"),"the first burn starts at the exit")
				if case_=="pool":
					t.check(notes.has("fed") and notes.has("limp") and strike.velocity.z>0.0,"a side conductor supplies the real jolt: %s, velocity %s, guarded %s"%[notes.keys(),strike.velocity,Knockback.guarded(f)])
				else:
					t.check(notes.has("dry") and not notes.has("limp") and not notes.has("linked"),"loss of feed keeps only one short spark")
				await Kit.steps(self,HZ/2)
				t.eq(hits.size(),1,"one body is not its own chain")
	await Kit.close(self,m)


func test_real_side_conductor() -> void:
	await _wire_case("pool")


func test_remove_the_source_after_warning() -> void:
	await _wire_case("take")


func test_dry_floor_singles() -> void:
	await _wire_case("dry")


func test_ground_at_the_conductor() -> void:
	await _wire_case("earth")


func test_arcane_closes_the_live_exit() -> void:
	await _wire_case("arcane")


func test_leave_the_fixed_discharge() -> void:
	await _wire_case("step")


func test_disabling_the_physical_conductor_before_the_chime_removes_the_stun() -> void:
	for switched_off: bool in [false,true]:
		var m := await lab_match(BOOK[ID],{"foe":"still"})
		await lane(m,9.40,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var box := BoxShape3D.new()
		box.size = Vector3(1.14,2.24,0.34)
		var metal := Breakable.make(m.court,"ac_column","iron",foot_of(f)+Vector3.FORWARD*2.93,0.0,box,UP*1.12,[],{},false,1.86)
		await Kit.steps(self,4)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(notes.has("conductor") and c.marks.size()==1 and c.marks[0].supply.key.get("prop")==metal,"the announced exit uses that exact iron face: %s, marks %d"%[notes.keys(),c.marks.size()]):
				if switched_off:
					metal.collision_layer = 0
				if t.check(await until(HZ,func():return not hits.is_empty()),"the one real arc still reached its target"):
					t.check(notes.has("dry")==switched_off and notes.has("fed")!=switched_off and notes.has("limp")!=switched_off,"the original iron must still exist physically at impact")
					t.check(hits.size()==1 and hits[0].h.school=="lightning","one paid electrical contact")
		await Kit.close(self,m)
