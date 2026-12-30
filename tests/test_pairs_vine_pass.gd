extends "res://tests/root_floor_kit.gd"
const ID := "vine_pass"
const ORDER := "life+space"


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


func _garden(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("garden") and not hits.is_empty()),"one seed impact grows two thresholds"):
			var a: Vector3 = notes.garden
			var b: Vector3 = notes.home
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and not notes.has("returning") and not notes.has("outward"),"the body already there can wait without moving")
			f.teleport(a+Vector3.LEFT*2.22,true)
			await Kit.steps(self,9)
			match case_:
				"flame":
					c.flame(a+Vector3.UP*0.19,0.24)
				"arcane":
					c.arcane(b+Vector3.UP*0.19,0.24)
				"close":
					c.retire()
				"guard":
					var lintel := BoxShape3D.new()
					lintel.size = Vector3(1.63,0.32,1.13)
					Breakable.make(m.court,"ac_column","stone",b,0.0,lintel,Vector3.UP*1.73,[],{},false,1.0)
					await Kit.steps(self,6)
			if case_=="out":
				me.teleport(b,true)
				if t.check(await until(HZ/2,func():return notes.has("outward")),"caster can follow a retreating enemy"):
					t.check((foot_of(me)-a).slide(Vector3.UP).length()<0.37,"the original contact is a usable destination")
			else:
				f.torso.bleed = 0.015
				f.teleport(a,true)
				await Kit.steps(self,8)
				if case_=="in":
					t.check(notes.has("returning") and notes.get("stitch")==f.torso.get_instance_id() and f.torso.bleed==0.0,"even an enemy can pass through and close a real cut")
					t.check((foot_of(f)-b).slide(Vector3.UP).length()<0.64,"whole fighter comes out at the near arch")
					f.teleport(a+Vector3.LEFT*2.24,true)
					await Kit.steps(self,6)
					f.teleport(a,true)
					await Kit.steps(self,6)
					t.check((foot_of(f)-b).slide(Vector3.UP).length()>2.5,"the same body cannot loop")
				else:
					t.check(not notes.has("returning") and not notes.has("stitch"),"a blocked passage never mends at distance")
					if case_!="close":
						t.check(notes.has({"flame":"scorched","arcane":"sealed","guard":"occupied"}[case_]),"the specific counter took effect")
			t.eq(hits.size(),1,"no arrival damage")
	await Kit.close(self,m)


func test_the_enemy_can_take_the_same_shortcut() -> void:
	await _garden("in")


func test_the_caster_can_go_the_other_way() -> void:
	await _garden("out")


func test_fire_burns_the_landing_arch() -> void:
	await _garden("flame")


func test_arcane_at_the_home_end() -> void:
	await _garden("arcane")


func test_an_occupied_exit_cannot_swallow_a_second_body() -> void:
	await _garden("guard")


func test_retirement_leaves_no_invisible_threshold() -> void:
	await _garden("close")


func test_a_dodge_ending_in_an_arch_requires_a_fresh_step() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("garden") and hits.size()==1),"an actual seed opened the shortcut"):
			var mouth: Vector3 = notes.garden
			var outside := mouth+Vector3.LEFT*2.31
			f.teleport(outside,true)
			await Kit.steps(self,HZ/2)
			var dash := DuelDodge.of_fighter(f)
			if t.check(dash!=null and c.passage.inside.get(f.get_instance_id())==0,"a grounded approach outside the arch"):
				# Isolate the interval in which the body cannot be targeted.
				dash.pass_until = dash.clock+0.11
				f.teleport(mouth,true)
				await Kit.steps(self,3)
				t.check(DuelDodge.passing(f),"the threshold was crossed while dodging")
				await Kit.steps(self,HZ/4)
				t.check(not DuelDodge.passing(f) and not notes.has("returning") and (foot_of(f)-mouth).slide(UP).length()<0.53,"ending invulnerability is not a step")
				f.teleport(outside,true)
				await Kit.steps(self,7)
				f.teleport(mouth,true)
				t.check(await until(HZ/3,func():return notes.has("returning")),"the next deliberate fresh entry can still travel")
				t.eq(hits.size(),1,"no extra strike during either crossing")
	await Kit.close(self,m)
