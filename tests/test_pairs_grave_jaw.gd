extends "res://tests/dark_floor_kit.gd"
const ID := "grave_jaw"
const ORDER := "nature+necromancy"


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
		t.check(await until(HZ*2,func():return notes.get("root_contact",-1)==who and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	await aperture_bot(ORDER)


func test_a_real_limb_pays_for_one_fixed_maw_and_a_real_grip() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.91,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var limb := cold_arm(m,foot_of(f)+Vector3.BACK*0.88)
		if t.check(await until(HZ,func():return notes.has("maw")),"a growing root found the arm"):
			var body: Node3D = c.guards[0]
			var a := body.global_position
			t.check(notes.fed==limb and limb.has_meta(&"ossuary_spent") and body.has_meta(&"raised_by") and not notes.has("walker"),"same remain and a summon slot")
			t.check(is_equal_approx(body.hp,Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share")),"payload health")
			if t.check(await until(HZ,func():return notes.has("snapped")),"a genuine ankle hold"):
				t.check(notes.snapped==f.get_instance_id() and body.global_position.distance_to(a)<0.13 and c.snares.size()==1,"stationary snap")
				var row: Dictionary = c.snares[0]
				pairs_of(m).touch("fire","bolt",a+UP*0.38)
				t.check(row.g.done and not body.has_meta(&"raised_by") and c.guards.is_empty() and not notes.has("poisoned"),"fire frees the ankle without pollen")
	await Kit.close(self,m)


func test_a_cut_can_puff_only_at_the_identified_cutter() -> void:
	for seat: int in [-1,0,1]:
		var m := await duel()
		await lane(m,7.38,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			cold_arm(m,foot_of(f)+Vector3.BACK*1.13)
			if t.check(await until(HZ,func():return notes.has("maw")),"an exposed rooted flower"):
				var body: Node3D = c.guards[0]
				await Kit.steps(self,roundi(HZ*0.13))
				var point := body.global_position+UP*0.29
				pairs_of(m).touch("blades","cut",point,22.0,point+Vector3.RIGHT*0.41,null,seat)
				t.check(notes.has("severed_flower") and c.guards.is_empty(),"the actual cut destroys its target")
				if seat==1:
					t.check(notes.get("cutter")==f.get_instance_id() and notes.get("poisoned")==f.get_instance_id(),"only the cutting rival took the puff")
					await Kit.steps(self,HZ)
					t.eq(notes.get("ticks",0),1,"one damage tick")
				else:
					t.check(not notes.has("cutter") and not notes.has("poisoned"),"no invented cutter or friendly poison")
		await Kit.close(self,m)


func test_bare_tip_raises_a_walker_and_life_undoes_the_summon() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("walker")),"one first-class fallback summon"):
			var body: Node3D = c.guards[0]
			t.check(body.has_meta(&"raised_by") and not notes.has("maw") and c.spent==1,"no second flower from a bare tip")
			pairs_of(m).touch("life","bolt",body.global_position+UP*0.076)
			t.check(notes.has("dust") and c.guards.is_empty() and not body.has_meta(&"raised_by"),"Life withers the walker")
			await Kit.steps(self,HZ)
			t.check(not notes.has("raked"),"no attack after dismissal")
	await Kit.close(self,m)


func test_fire_burns_the_root_short_before_it_reaches_the_rival() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.16,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.tendrils.size()==1,"paid green root in motion"):
		var notes: Dictionary = c.told
		var at: Vector3 = c.tendrils[0].at
		pairs_of(m).touch("fire","bolt",at)
		t.check(notes.has("root_burnt") and c.tendrils.is_empty(),"growing line was interrupted")
		await Kit.steps(self,HZ*2)
		t.check(hits.is_empty() and not notes.has("walker") and not notes.has("maw"),"no free tip after interruption")
	await Kit.close(self,m)
