extends "res://tests/root_floor_kit.gd"
const ID := "iron_press"
const ORDER := "gravity+metal"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_warn_then_step_or_roof() -> void:
	await gravity_warning(ID,ORDER)



func _pole(case_: String) -> void:
	var core := 0 if case_ in ["wood","weight","stride"] else 2
	var m := await duel({"wands":[0,core]})
	await lane(m,6.23,5.0)
	var wizard := m.wizard(1)
	var f := wizard.f
	f.set_armor_pieces(["lorica","manica","greaves"] if case_ in ["weight","both"] else [])
	await Kit.steps(self,5)
	var w := wizard.held_wand()
	var layer := w.collision_layer
	var mask := w.collision_mask
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="stride" and t.check(not c.marks.is_empty() and is_zero_approx(f.armor_weight()),"ordinary wooden wand and a real warning"):
			var mark: Dictionary = c.marks.front()
			if t.check(await until(HZ*2,func():return float(mark.due)-float(c.age)<=4.1/HZ),"still time for a crossing stride"):
				for limb: VoxelPart in f.parts:
					if is_instance_valid(limb) and not limb.missing and not limb.severed and not limb.freeze:
						limb.apply_central_impulse(Vector3.BACK*limb.mass*2.41)
				await Kit.steps(self,2)
				t.check(f.on_ground and f.torso.linear_velocity.z>0.7 and hits.is_empty(),"actual grounded stride before impact")
		if t.check(await until(HZ*2,func():return notes.has("landed")),"impact after warning"):
			if core==0:
				await Kit.steps(self,3)
				t.check(w.holder==f and not w.freeze and not notes.has("iron_wand"),"a wooden wand remains usable")
				if case_=="weight":
					if t.check(notes.has("press") and c.presses.has(f.get_instance_id()),"armoured stance sinks"):
						f.set_armor_pieces([])
						await Kit.steps(self,3)
						t.check(c.presses.is_empty(),"stripping iron ends the drag immediately")
				else:
					if case_=="stride":
						t.check(notes.get("stride_brake")==f.get_instance_id() and c.used.has(f.get_instance_id()),"the landed blow consumed exactly one stride brake")
						t.check(not RuneTrap.claim_control(f,0.1),"the brake respects the same control immunity")
					t.check(c.presses.is_empty() and not notes.has("press"),"cloth and timber give the disc no purchase")
			elif t.check(notes.get("iron_wand")==w.get_instance_id() and w.holder==null and w.freeze,"real wand in transit"):
				t.check(not notes.has("press") and not RuneTrap.claim_control(f,0.1),"disarm consumes the single control budget")
				var s: Dictionary = c.presses[f.get_instance_id()]
				if case_=="break":
					c.felt("lightning",s.field.at+UP*0.08,0.54,1.0,c.ev.tip)
					t.check(notes.has("discharged") and c.presses.is_empty(),"a real discharge returns it early")
				elif case_=="step":
					f.teleport(foot_of(f)+Vector3.RIGHT*2.45,true)
					await Kit.steps(self,3)
					t.check(c.presses.is_empty(),"step off before natural recall")
				else:
					await Kit.steps(self,roundi(HZ*0.23))
					t.check(w.global_position.distance_to(s.at)<0.16 and w.freeze,"the original wand sticks at the feet")
					await Kit.steps(self,HZ)
				t.check(wizard.held_wand()==w and w.holder==f and not w.freeze and w.collision_layer==layer and w.collision_mask==mask,"original object and collision state restored")
			await Kit.steps(self,3)
			t.eq(hits.size(),1,"one downward blow and no duplicate damage")
	await Kit.close(self,m)


func test_real_iron_pin_sticks_to_its_floor() -> void:
	await _pole("iron")


func test_wood_and_cloth_remain_free() -> void:
	await _pole("wood")
	await _pole("stride")


func test_live_armour_drags_only_until_removed() -> void:
	await _pole("weight")


func test_two_iron_sources_use_one_control() -> void:
	await _pole("both")


func test_step_off_returns_the_held_weapon() -> void:
	await _pole("step")


func test_lightning_discharges_the_floor() -> void:
	await _pole("break")


func test_the_magnet_waits_for_a_free_flight_before_bending() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"wall",foot_of(f),0.23,1)
	if windy_paid(c,ID,"wall"):
		if t.check(await until(HZ*2,func():return not c.fields.is_empty()),"the paid wall left physical magnets"):
			var field: Dictionary = c.fields.front()
			var v := Vector3.LEFT*9.2
			var p := m.court.solid.spawn({"mat":"metal_needle","school":"metal","pos":field.at+UP*0.84,"size_m":0.08,"vel":v,"caster":f})
			p.state = SolidPieces.WAIT_WARD
			c.refresh(field,1.0/HZ,false)
			t.check(p.vel==v and not c.deflected.has(p.id),"the pending Ward keeps its trajectory")
			p.state = SolidPieces.FLY
			p.set_meta(&"catcher_hold",m.wizard(0))
			c.refresh(field,1.0/HZ,false)
			t.check(p.vel==v and not c.deflected.has(p.id),"a captured shot spends no bend allowance")
			p.remove_meta(&"catcher_hold")
			c.refresh(field,1.0/HZ,false)
			t.check(p.vel.y<v.y and c.deflected.has(p.id),"that exact same free enemy shot now turns downward")
	await Kit.close(self,m)
