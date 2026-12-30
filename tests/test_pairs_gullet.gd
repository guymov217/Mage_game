extends "res://tests/root_floor_kit.gd"
const Native := preload("res://scripts/duel/school_bolt.gd")
const ID := "gullet"
const ORDER := "beasts+space"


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
	var m := await duel()
	await lane(m,5.68,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"a charged Bolt in an ordinary duel"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"real motion before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(2*HZ,func():return not hits.is_empty()),"a physical bite caught the moving rival")
			t.check(notes.has("pressure") and notes.has("bite"),"actual contact and mass")
	await Kit.close(self,m)


func test_native_gate_owns_one_paid_lab_bolt() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.69,5.0)
	var lab: Native = m.court.get_node("PartyMagic").lab
	var pairs: Node = pairs_of(m)
	var before: int = pairs.serial
	var serial := lab.serial
	var f := m.wizard(1).f
	var cast := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	var ev: CastEvent = m.casters[0].last_event
	if t.check(ev!=null and Native.GateBeast.matches(ev) and Native.Wire.paid(m,ev),"paid clean first-seat Lab Bolt"):
		t.eq(ev.spec.subject+"+"+ev.spec.payload,ORDER,"the actual paid order arrived")
		t.check(cast==null and not ev.has_meta(&"unique_pair") and pairs.serial==before,"no parallel pair actor")
		var mana: float = m.casters[0].pool.mana
		var beast := lab.beast
		if t.check(beast!=null and ev.get_meta(&"beast_ticket",-1)==serial+1,"the native gate owns this event"):
			t.eq(beast.gullet,ID=="gullet","real box or flanker")
			t.check(not pairs.launch(ev) and lab.launch(ev),"a replay is acknowledged only by the owner")
			t.check(lab.beast==beast and lab.serial==serial+1 and pairs.serial==before,"one serial after replay")
			t.eq(m.casters[0].pool.mana,mana,"no second fee")
			var state: Dictionary = beast.last
			if t.check(await until(2*HZ,func():return state.via!=""),"original animal reached the rival"):
				t.eq(state.via,"bite" if ID=="gullet" else "flank","native bite route")
				t.eq(state.attempts,1,"one impact in a clear lane")
	await Kit.close(self,m)


func _box_trial(case_: String) -> void:
	var m := await duel()
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return notes.has("exit") and not c.throat.is_empty()),"the live box and rear exit agree"):
			var at: Vector3 = c.throat.at
			var exit: Vector3 = c.ticket.exit
			t.check(c in m.court.solid.blade_walls and c.pets.size()==1,"one hittable summon with one intercept")
			if case_=="return":
				var d: Vector3 = c.throat.dir
				var p := SpellPhysics.bolt({"cast":7507,"school":"water","from":at+d*2.05,"to":at,"size":0,"J":c.budget*0.52,"speed":11.2,"caster":f})
				if t.check(p!=null,"real opposing projectile"):
					var speed := p.vel.length()
					if t.check(await until(HZ/2,func():return notes.has("gulp")),"actual sweep crosses the opening"):
						t.check(notes.gulp==p.get_instance_id() and p.has_meta(&"space_crossed") and p.pos.distance_to(exit)<1.1,"same piece near the rear opening")
						t.check(absf(p.vel.length()-speed)<0.4 and not notes.has("bite"),"no acceleration and no free bite")
			elif case_=="mind":
				c.felt("psychic",c.pets[0].global_position+Vector3.UP*0.27,0.59,1.0,c.ev.tip)
				await Kit.steps(self,HZ)
				t.check(notes.has("scared") and hits.is_empty() and not notes.has("mouth"),"a frightened foldling cannot spend a bite")
			else:
				if case_=="seal":
					c.arcane(exit,0.49)
				if t.check(await until(2*HZ,func():return notes.has("bite") and not hits.is_empty()),"original teeth land once"):
					if case_=="seal":
						await Kit.steps(self,HZ/2)
						t.check(notes.has("sealed") and hits.size()==1 and not notes.has("passed"),"a sealed mouth keeps its teeth only")
					elif t.check(await until(HZ,func():return notes.has("mouth")),"receipt precedes the drop"):
						if case_=="leave":
							f.teleport(foot_of(f)+Vector3.LEFT*1.93,true)
							await Kit.steps(self,HZ)
							t.check(hits.size()==1 and not notes.has("passed"),"stepping clear prevents the second impact")
						else:
							t.check(await until(2*HZ,func():return notes.has("landed") and hits.size()==2),"one real landing after the bite")
							t.check(not f.has_meta(&"floor_door_cast"),"no residual passage")
	await Kit.close(self,m)


func test_redirect_the_same_incoming_water_bolt() -> void:
	await _box_trial("return")


func test_empty_mouth_lands_then_drops_the_bitten_enemy() -> void:
	await _box_trial("bite")


func test_sealing_the_return_keeps_the_first_bite_only() -> void:
	await _box_trial("seal")


func test_psychic_drives_the_summon_off() -> void:
	await _box_trial("mind")


func test_leave_the_mark_after_the_bite() -> void:
	await _box_trial("leave")


func test_the_same_incoming_bolt_cannot_return_through_a_late_wall() -> void:
	var m := await duel()
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return notes.has("exit") and not c.throat.is_empty()),"a real rear opening was announced"):
			var exit: Vector3 = c.ticket.exit
			var box := BoxShape3D.new()
			box.size = Vector3(0.53,1.21,1.32)
			var late := Breakable.make(m.court,"ac_column","stone",exit,0.0,box,Vector3.ZERO,[],{},false,1.0)
			await Kit.steps(self,3)
			var at: Vector3 = c.throat.at
			var d: Vector3 = c.throat.dir
			t.check(not c._free(exit,0.26) and is_instance_valid(late),"the warned aperture itself is occupied")
			var p := SpellPhysics.bolt({"cast":7508,"school":"water","from":at+d*2.05,"to":at,"size":0,"J":c.budget*0.52,"speed":11.2,"caster":f})
			if t.check(p!=null,"a real opposing shot"):
				await Kit.steps(self,HZ/3)
				t.check(not notes.has("gulp") and not p.has_meta(&"space_crossed") and p.pos.distance_to(exit)>2.0,"no teleport through masonry or to a different exit")
	await Kit.close(self,m)
