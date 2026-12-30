extends "res://tests/conductor_kit.gd"
const ID := "light_puppet"
const ORDER := "light+animation"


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



const PuppetKick := preload("res://scripts/duel/pairs/payoff.gd")


func _stage(case_: String) -> void:
	var m := await duel()
	await lane(m,6.18,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var a := me.torso.global_position.lerp(f.torso.global_position,0.48)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.61,0.77,0.66)
	var b := Breakable.make(m.court,"ac_low_wall","wood",a,0.0,shape,Vector3.ZERO,[],{},false,0.71)
	b.has_chunk_model = false
	var uid := b.get_instance_id()
	var seats := []
	if case_=="full":
		for i: int in Tuning.i("duel.max_summons"):
			var busy := Node.new()
			busy.set_meta(&"raised_by",me.get_instance_id())
			m.court.add_child(busy)
			seats.append(busy)
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",a,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var pushed := []
		c.body_affected.connect(func(target: Fighter): pushed.append(target))
		t.check(not notes.has("paid_off") and hits.is_empty(),"awakening does not also kick through the prop")
		if case_=="full":
			t.check(notes.has("full") and not notes.has("puppet") and is_instance_valid(b) and not b.broken,"a full roster keeps the fixture")
			for busy: Node in seats:
				t.check(is_instance_valid(busy) and not busy.is_queued_for_deletion(),"no evicted summon")
		elif t.check(notes.get("puppet")==uid and not c.puppets.is_empty(),"the actual hit prop took a seat"):
			var body: Node3D = c.puppets.front()
			var pos := body.global_position
			t.check(hits.is_empty() and body.get_meta(&"raised_by")==me.get_instance_id(),"the light did not also hit through the chair")
			match case_:
				"ward":
					var ci: CasterInput = m.inputs[1]
					ci.press(1-ci.wand_hand())
					t.check(await until(HZ*2,func():return notes.has("ward")),"the advancing bench actually meets the rival's Ward")
					await Kit.steps(self,3)
					ci.unpress(1-ci.wand_hand())
					t.check(hits.is_empty() and pushed.is_empty() and not notes.has("paid_off") and not notes.has("kicked"),"the Ward spent the charge before a kick")
				"shade":
					c.shade(pos+UP*0.39,1.1)
					await Kit.steps(self,HZ/3)
					t.check(body.global_position.distance_to(pos)<0.015 and notes.has("frozen_prop") and hits.is_empty(),"no motion or attacks in shadow")
					if t.check(await until(HZ,func():return notes.has("resumed")),"the light reaches the body again"):
						await Kit.steps(self,5)
						t.check(body.global_position.distance_to(pos)>0.04,"normal steps resume")
				"still":
					c.felt("necromancy",pos+UP*0.04,0.45,1.0,c.ev.tip)
					t.check(notes.has("stilled") and body.is_queued_for_deletion() and not body.has_meta(&"raised_by"),"release a real seat immediately")
				"retire":
					c.retire()
					t.check(c.puppets.is_empty() and body.is_queued_for_deletion() and not body.has_meta(&"raised_by"),"no orphaned actor")
				"break":
					t.check(body.get_meta(&"woken_id")==uid and notes.get("woke")==uid,"the summon carries the original identity")
					await Kit.steps(self,HZ/3)
					t.check(body.global_position.distance_to(pos)>0.04,"lit actor advances")
				_:
					if t.check(await until(HZ*2,func():return notes.get("kicked")==uid),"the animated matter reaches its opponent"):
						await Kit.steps(self,3)
						if t.check(hits.size()==1 and hits.front().h.mass_kg>0.1,"one mass-bearing impact"):
							var h: HitEvent = hits.front().h
							var part: VoxelPart = hits.front().part
							t.check(part.fighter==f and h.caster_id==me.slot and h.part==String(part.part_name) and h.momentum()>0.0,"the struck limb belongs to this rival")
							t.check(notes.get("paid_off")==f and pushed==[f],"one landed kick on this rival")
							var marks := []
							for child: Node in pairs_of(m).get_children():
								if child is PuppetKick and child.f==f:
									marks.append(child)
							t.check(marks.size()==1 and marks[0].origin_part==part and marks[0].impact_at().is_finite(),"residue follows that same limb")
	await Kit.close(self,m)


func test_no_waking_on_full_roster() -> void:
	await _stage("full")


func test_shadow_stops_and_light_resumes() -> void:
	await _stage("shade")


func test_necromancy_stills_without_stealing_a_seat() -> void:
	await _stage("still")


func test_retirement_returns_the_seat() -> void:
	await _stage("retire")


func test_real_prop_and_visible_stride() -> void:
	await _stage("break")


func test_one_real_body_impact() -> void:
	await _stage("kick")
	await _stage("ward")


func test_only_the_unobstructed_held_beam_steers_the_real_doll() -> void:
	var m := await duel()
	await lane(m,7.44,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var a := me.torso.global_position.lerp(f.torso.global_position,0.43)
	var box := BoxShape3D.new()
	box.size = Vector3(0.62,0.80,0.65)
	var wood := Breakable.make(m.court,"ac_low_wall","wood",a,0.0,box,Vector3.ZERO,[],{},false,0.61)
	wood.has_chunk_model = false
	var uid := wood.get_instance_id()
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"beam",a)
	if windy_paid(c,ID,"beam") and t.check(await until(HZ/3,func():return not c.puppets.is_empty()),"paid light awakens a physical prop"):
		var doll: Node3D = c.puppets.front()
		aim_at(m,doll.global_position+UP*0.39+Vector3.FORWARD*0.42)
		await Kit.steps(self,5)
		t.check(doll.get_meta(&"woken_id")==uid and doll.beam_goal.is_finite(),"the held light is steering that prop")
		var mid := m.wizard(0).tip().lerp(doll.global_position+UP*0.39,0.56)
		var shield := BoxShape3D.new()
		shield.size = Vector3(0.15,2.62,2.04)
		var block := Breakable.make(m.court,"ac_low_wall","stone",mid,0.0,shield,Vector3.ZERO,[],{},false,1.0)
		await Kit.steps(self,5)
		t.check(not block.broken and not doll.beam_goal.is_finite() and c.held>=0.0,"a second obstruction ends steering even while the lamp is warm")
		t.check(c.puppets.size()==1 and doll.get_meta(&"raised_by")==me.get_instance_id(),"no replacement or extra seat")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
