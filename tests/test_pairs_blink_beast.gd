extends "res://tests/root_floor_kit.gd"
const Native := preload("res://scripts/duel/school_bolt.gd")
const ID := "blink_beast"
const ORDER := "space+beasts"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	var m := await duel()
	await lane(m,5.0,5.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var strikes: Dictionary = c.struck
		if t.check(await until(HZ/2,func():return notes.has("exit")),"there is a real warning behind the defender"):
			var dir: Vector3 = notes.exit-m.wizard(0).f.torso.global_position
			var yaw := atan2(dir.x,dir.z)
			m.cams[0].yaw = yaw
			m.wizard(0).face_yaw = yaw
			await Kit.steps(self,HZ)
			t.check(notes.has("ward") and strikes.is_empty() and not notes.has("paid_off") and not notes.has("pressure"),"Ward turned to the exit stops the hunter")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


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


func _blink_trial(case_: String) -> void:
	var m := await duel()
	await lane(m,5.63,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("exit")),"a side exit is announced"):
			var exit: Vector3 = notes.exit
			var pet: Node = c.pets[0]
			t.check(not notes.has("blink") and hits.is_empty() and c.gates.size()==1,"one warning and one summon before the tackle")
			match case_:
				"arcane":
					c.arcane(exit,0.47)
				"mind":
					c.felt("psychic",exit,0.51,1.0,c.ev.tip)
				"cover":
					var box := BoxShape3D.new()
					box.size = Vector3(1.1,1.85,1.1)
					Breakable.make(m.court,"ac_column","stone",exit,0.0,box,Vector3.ZERO,[],{},false,1.0)
			if case_ in ["arcane","mind","cover"]:
				await Kit.steps(self,HZ)
				t.check(notes.has({"arcane":"sealed","mind":"scared","cover":"denied"}[case_]) and hits.is_empty() and not notes.has("blink"),"counter at the chime prevents contact")
			elif t.check(await until(HZ,func():return hits.size()==1 and notes.has("angle")),"a first real bite"):
				t.check(notes.angle==exit and notes.blink==1,"the first bite uses its announced angle")
				if t.check(await until(HZ,func():return int(notes.announced)==2),"the second warning is independent"):
					var next: Vector3 = notes.exit
					t.check(exit.distance_to(next)>1.0 and c.pets.size()==1 and pet==c.pets[0],"same live hunter on a different side")
					if case_=="seal":
						c.arcane(next,0.37)
					await Kit.steps(self,HZ)
					if case_=="seal":
						t.check(notes.has("sealed") and hits.size()==1 and notes.blink==1,"closing the second warning keeps the first wound")
					else:
						t.check(hits.size()==2 and notes.blink==2 and notes.angle==next,"two distinct paid bites and no third")
	await Kit.close(self,m)


func test_same_beast_bites_from_two_warned_sides() -> void:
	await _blink_trial("both")


func test_arcane_after_the_first_bite() -> void:
	await _blink_trial("seal")


func test_arcane_before_the_first_bite() -> void:
	await _blink_trial("arcane")


func test_psychic_drives_it_out_of_the_ring() -> void:
	await _blink_trial("mind")


func test_obstruct_the_announced_exit() -> void:
	await _blink_trial("cover")
