extends "res://tests/dark_floor_kit.gd"
const ID := "stone_box"
const ORDER := "beasts+earth"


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
		t.check(await until(HZ*2,func():return notes.has('ram') and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	await aperture_bot(ORDER)


func test_a_ram_exchanges_its_summon_for_breakable_cover() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"one summoned ram"):
		var notes: Dictionary = c.told
		var actor: Node3D = c.pets[0]
		if t.check(await until(HZ*2,func():return notes.has("cover") and not hits.is_empty()),"real paid ram followed by cover"):
			var block: Breakable = notes.cover
			t.check(hits[0].h.kind=="blunt" and is_equal_approx(hits[0].h.mass_kg,Tuning.f("combo.payload_share")),"stone mass and a blunt contact")
			t.check(c.pets.is_empty() and (not is_instance_valid(actor) or not actor.has_meta(&"raised_by")) and c.glacier_cover(),"wall replaces summon")
			var point: Vector3 = notes.placed+UP*0.32
			t.check(block.kind=="stone" and not c.sees(point-Vector3.RIGHT,point+Vector3.RIGHT),"low cover actually blocks a shot")
			block.away()
			await Kit.steps(self,4)
			t.check(not is_instance_valid(c) or not c.glacier_cover(),"broken cover releases its wall")
	await Kit.close(self,m)


func test_motion_waits_for_landing_before_turning() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.48,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("roll")),"first committed roll"):
			var actor: Node3D = c.pets[0]
			var end: Vector3 = actor.route.b
			var direction: Vector3 = actor.face
			f.teleport(foot_of(f)+Vector3.FORWARD*2.16,true)
			await Kit.steps(self,2)
			t.check(actor.route.b==end and actor.face==direction,"same landing point while airborne")
			t.check(await until(HZ/2,func():return is_instance_valid(actor) and actor.steps>=2 and actor.face.dot(direction)<0.983),"a real correction on the next turn")
	await Kit.close(self,m)


func test_air_changes_one_landing_and_psychic_turns_it_to_inert_cover() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.61,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("roll")),"the box is moving"):
			var actor: Node3D = c.pets[0]
			var end: Vector3 = actor.route.b
			pairs_of(m).touch("air","bolt",actor.global_position+UP*0.29)
			t.check(notes.has("blown") and actor.route.b.distance_to(end)>0.67,"real side gust")
			if t.check(await until(HZ,func():return is_instance_valid(actor) and actor.steps>=3),"clear of its owner"):
				pairs_of(m).touch("psychic","bolt",actor.global_position+UP*0.27)
				t.check(notes.has("scared") and actor.turned,"turn back")
				t.check(await until(HZ,func():return notes.has("placed")) and not notes.has("ram"),"folds harmlessly")
	await Kit.close(self,m)


func test_four_boxes_use_two_summons_then_a_single_wall_ticket() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.17,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var peak := 0
		for i: int in HZ:
			if is_instance_valid(c):
				peak = maxi(peak,c.pets.size())
			await Kit.steps(self,1)
		if t.check(is_instance_valid(c) and c.glacier_cover(),"surviving low ring"):
			t.check(c.launched==4 and peak==2 and peak<=Tuning.i("duel.max_summons"),"queued four with a two-slot peak")
			t.check(c.cover.blocks.size()>=2 and c.pets.is_empty(),"shared wall with separate physical pieces")
			c.cover.slot.finish_now()
			await Kit.steps(self,3)
			t.check(not is_instance_valid(c) or c.cover.blocks.is_empty(),"wall eviction clears every piece")
	await Kit.close(self,m)
