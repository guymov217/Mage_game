extends "res://tests/dark_floor_kit.gd"
const ID := "rewind"
const ORDER := "time+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("hour") and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	await aperture_bot(ORDER)


func test_paid_reversal_uses_the_fall_of_the_same_identified_part() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.21,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var foot := foot_of(f)+Vector3.BACK*1.09
		var limb := cold_arm(m,foot)
		# The test fixture gives this same frozen arm a distinct bent fall
		# during the paid shot. Real room sampling must see it.
		for j in 5:
			limb.global_position = foot+UP*(1.35-j*0.26)+Vector3.RIGHT*(0.24 if j==2 else 0.0)
			await Kit.steps(self,roundi(HZ*0.043))
		if t.check(await until(HZ,func():return notes.has("identified")),"the bubble found a real arm"):
			t.eq(notes.identified,limb.get_instance_id(),"the exact arm")
			t.check(notes.samples>=4 and not limb.has_meta(&"ossuary_spent"),"the real recorded fall is offered before payment")
			var path: Array = c.waiting.path
			var mid: Vector3 = path[0]
			t.check(mid.distance_to(limb.global_position)<0.04 and mid.y+0.54<path[-1].y,"the last point comes first")
			if t.check(await until(HZ,func():return notes.has("rebuilt")),"rise after the backward motion"):
				var guard: Node = c.guards[0]
				t.check(notes.rebuilt==limb.get_instance_id() and limb.has_meta(&"ossuary_spent") and guard.has_meta(&"raised_by"),"one body paid by that very arm")
				t.check(is_equal_approx(guard.hp,Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share")),"only the payload share")
				pairs_of(m).touch("life","bolt",guard.global_position+UP*0.05)
				t.check(notes.has("dust") and not guard.has_meta(&"raised_by") and c.guards.is_empty(),"Life ends the rise")
	await Kit.close(self,m)


func test_drag_burn_and_chaos_can_refuse_an_unfinished_rebuild() -> void:
	for how: String in ["drag","burn","chaos","life"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.84,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			var arm := cold_arm(m,foot_of(f)+Vector3.BACK*1.12)
			if t.check(await until(HZ,func():return notes.has("identified")),"the exact limb was selected"):
				match how:
					"drag":
						arm.global_position += Vector3.FORWARD*3.41
					"burn":
						t.check(not Fire.add_spot(arm,"fire",1.5,arm.global_position).is_empty(),"a real fire spot")
					_:
						pairs_of(m).touch(how,"bolt",c.waiting.echo)
				await Kit.steps(self,HZ)
				var outcome := "popped" if how=="chaos" else ("dust" if how=="life" else "stolen")
				t.check(notes.has(outcome) and not notes.has("rebuilt") and not arm.has_meta(&"ossuary_spent"),"did not spend an interrupted limb "+how)
		await Kit.close(self,m)


func test_no_free_frame_on_bare_ground_and_no_permanent_slow() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.88,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("hour") and notes.has("bare")),"a paid landing with no bones"):
			t.check(c.slow.rate(f.torso.global_position)<1.0 and c.guards.is_empty(),"local time only")
			await Kit.steps(self,HZ*2)
			t.check(not f.has_meta(&"hour_grip") and not notes.has("rebuilt") and not notes.has("risen"),"the last slow leaves with the bubble")
	await Kit.close(self,m)


func test_imbue_only_throws_the_cost_of_its_own_caster() -> void:
	for own: bool in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,1.57,5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
		if windy_paid(c,ID,"imbue"):
			var notes: Dictionary = c.told
			var donor := me if own else f
			var p: VoxelPart = donor.by_name.forearmL
			var keep := PackedInt32Array()
			for i: int in p.fx.size():
				if p.alive[i] and p.fy[i]<=3:
					keep.append(i)
			donor.sever(p,{"removed":[],"severed":[]},keep,true)
			p.freeze = true
			p.global_position = foot_of(me)+UP*0.23+Vector3.BACK*0.68
			var h := HitEvent.new()
			h.caster_id = f.slot
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3.LEFT*8.3
			h.mass_kg = 1.0
			HitQueue.current.push(h,me,me.torso,8.3,me.torso.global_position+Vector3.RIGHT*0.1,77,Vector3.LEFT)
			m.court.hits.drain()
			if t.check(await until(HZ,func():return notes.has("returned")),"the paid counter answered exactly the attacker"):
				if own:
					t.check(await until(HZ,func():return notes.has("flung")),"an actual severed arm was thrown")
					t.check(notes.get("flung")==p and p.has_meta(&"ossuary_spent") and not p.freeze and p.severed,"original remains leave the floor without rejoining")
				else:
					await Kit.steps(self,HZ)
					t.check(not notes.has("flung") and not p.has_meta(&"ossuary_spent") and not notes.has("risen"),"never borrow the rival's arm for this answer")
		await Kit.close(self,m)
