extends "res://tests/dark_floor_kit.gd"
const ID := "feral_shock"
const ORDER := "beasts+lightning"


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
		t.check(await until(HZ*2,func():return notes.has('bite') and notes.bite.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	await aperture_bot(ORDER)


func test_dry_crawl_keeps_the_same_body_and_one_bite() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.78,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("crawl")),"dry floor means a visible run"):
			var pet: CharacterBody3D = c.pets[0]
			t.eq(pet.get_meta(&"raised_by",-1),m.wizard(0).f.get_instance_id(),"one real owned runner")
			t.check(hits.is_empty() and not notes.has("flash"),"no instant hit from the wand")
			if t.check(await until(HZ*2,func():return notes.has("bite")),"reaches the enemy"):
				await Kit.steps(self,HZ/2)
				t.check(hits.size()==1 and hits[0].part==notes.bite and hits[0].h.kind=="burn" and hits[0].h.charge_e>0.0,"one discharge on actual flesh")
	await Kit.close(self,m)


func test_puddle_then_wet_feet_make_two_distinct_links() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.44,5.0)
	var f := m.wizard(1).f
	# Wait for both stances to settle. Keep the second landing in
	# front of the feet so the segment to the pool cannot hit a shin.
	await Kit.steps(self,HZ)
	var here := foot_of(m.wizard(0).f)
	var there := foot_of(f)
	var first: Dictionary = pairs_of(m).water_floor.lay(here.lerp(there,0.53),0.8,8.0)
	var last: Dictionary = pairs_of(m).water_floor.lay(there.move_toward(here,0.68),1.15,8.0)
	t.check(not first.is_empty() and not last.is_empty() and pairs_of(m).soaked(there),"real wet landing and feet")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(c.pets.size()==1 and first.has("at") and last.has("at"),"runner and two physical landings"):
			var runner: CharacterBody3D = c.pets[0]
			var to_pool := runner.global_position.distance_to(first.at)
			var between := (first.at as Vector3).distance_to(last.at)
			var reach := Tuning.f("combo.sparkbeast.jump_m")
			print("FERAL_PATH from=",runner.global_position," pools=",first.at," ",last.at," feet=",foot_of(f)," gaps=",to_pool," ",between)
			t.check(to_pool<reach and between<reach and between>float(first.r)+float(last.r),"two separate pools inside actual hop reach")
			t.check(pairs_of(m).soaked(foot_of(f)),"the feet are still wet at release")
		var bit := await until(HZ,func():return notes.has("bite"))
		print("FERAL_LINKS ",notes.keys()," count=",notes.get("links",0)," via=",notes.get("flash",""))
		if t.check(bit,"wet circuit bites before a dry walk"):
			t.check(notes.bite.fighter==f and notes.get("pressure")==f.get_instance_id(),"wet bite on the intended wizard")
			t.check(notes.get("links",0)>=2 and notes.flash in ["pool","wet"] and not notes.has("crawl"),"separate, visible conductor hops")
	await Kit.close(self,m)


func test_earth_grounds_a_live_summon_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.73,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("crawl")),"walking target"):
			var pet: Node3D = c.pets[0]
			pairs_of(m).touch("earth","blunt",pet.global_position+Vector3.UP*0.251)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("grounded") and not is_instance_valid(pet) and hits.is_empty(),"no discharge through ground")
	await Kit.close(self,m)


func test_iron_studs_are_real_conductors_and_expire() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.26,5.0)
	var f := m.wizard(1).f
	var at := foot_of(m.wizard(0).f).lerp(foot_of(f),0.56)
	var c := await cast_pair(m,BOOK[ID],"wall",at)
	if windy_paid(c,ID,"wall"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("studs",0)>=2),"visible iron contacts"):
			var rivet: Breakable = c.studs.blocks[0].b
			t.check(rivet in Breakable.all and rivet.kind=="iron","room metal registry sees the physical stud")
			t.check(await until(HZ*2,func():return notes.get("flash","")=="metal"),"the cast jumps over real metal")
			await Kit.steps(self,HZ*4)
			t.check(not is_instance_valid(rivet) or rivet.broken or not rivet.is_inside_tree(),"no permanent floor conductor")
	await Kit.close(self,m)
