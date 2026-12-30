extends "res://tests/root_floor_kit.gd"
const ID := "blood_bubble"
const ORDER := "levitation+blood"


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


func _bag(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.47,5.0)
	var foe := m.wizard(1).f
	var wearer := m.wizard(0).f
	var f := wearer if case_=="drink" else foe
	f.set_armor_pieces([])
	var low: VoxelPart = f.by_name.shinL
	if case_!="clean":
		low.bleed = 1.21
	var before := f.blood
	var form := "imbue" if case_=="drink" else "bolt"
	var c := await cast_pair(m,BOOK[ID],form,foe.torso.global_position,0.23,1)
	if windy_paid(c,ID,form):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("stored")),"one visible bubble receives a measured loss"):
			var q: Dictionary = c.bubbles.values().front()
			var p: VoxelPart = q.p
			var old := float(q.volume)
			var size_ := float(c._radius(q))
			await Kit.steps(self,8)
			t.check(float(q.volume)>old and float(q.volume)<=before-f.blood+0.001,"nothing stored twice or created without loss")
			t.check(float(c._radius(q))>size_ and q.cup.drain_open(),"stored volume swells the held object")
			var at: Vector3 = c._centre(q)
			if case_=="life":
				c.felt("life",at,0.25,1.0,c.ev.tip)
				t.check(notes.has("healed") and p.bleed==0.0 and not notes.has("overflow"),"close the wound before it spills")
			elif case_=="gravity":
				c.felt("gravity",at,0.25,1.0,c.ev.tip)
				t.check(notes.has("dropped_bag") and not c.spills.is_empty(),"gravity releases the stored fluid")
			elif case_=="piece":
				var ball := stone_at(m,at)
				t.check(ball!=null and await until(HZ,func():return notes.has("struck")),"a swept physical stone bursts the object")
				t.check(ball!=null and not ball.ward_hit,"the same projectile is not blocked")
			elif case_=="drink" or case_=="hand":
				var ci: CasterInput = m.inputs[0 if case_=="drink" else 1]
				ci.press(1-ci.wand_hand())
				var total := f.blood
				t.check(await until(HZ,func():return notes.has("hand")),"the existing free hand releases it")
				ci.unpress(1-ci.wand_hand())
				if case_=="drink":
					t.check(notes.has("drank") and f.blood>total and f.blood<=before,"can only drink back the wearer's own loss")
				else:
					t.check(not notes.has("drank") and not c.spills.is_empty(),"the victim chooses when to splash")
			else:
				c.retire()
			t.check(not p.has_meta(&"ord_blood_bubble") and not q.cup.drain_open() and q.cup.deposit(1.0)==0.0,"no stale claim after release")
	await Kit.close(self,m)


func test_a_new_cut_has_a_bounded_collection() -> void:
	await _bag("clean")


func test_gravity_releases_one_claim() -> void:
	await _bag("gravity")


func test_care_shrinks_without_spill() -> void:
	await _bag("life")


func test_stone_pops_but_is_not_deflected() -> void:
	await _bag("piece")


func test_wearer_can_drink_only_a_real_loss() -> void:
	await _bag("drink")


func test_victim_chooses_when_to_pop() -> void:
	await _bag("hand")


func test_only_a_live_paid_cup_can_receive_its_own_wound_loss() -> void:
	var m := await duel()
	await lane(m,5.47,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var p: VoxelPart = f.by_name.shinL
	p.bleed = 1.21
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("stored")),"a real loss was settled for the paid cast"):
			var q: Dictionary = c.bubbles.values().front()
			var before := float(q.volume)
			var ledger: Node = c.ledger
			var id := f.get_instance_id()
			t.check(q.cup is RefCounted and notes.get("drawn_from")==f and q.f==f and q.cup.drain_open(),"registered cup and owner agree")
			c.retire()
			var previous: Dictionary = ledger.flows.get(id,{})
			var claims := previous.size()
			ledger.claim(q.cup,f,0.17)
			t.check((ledger.flows.get(id,{}) as Dictionary).size()==claims and not (ledger.flows.get(id,{}) as Dictionary).has(q.cup),"stale cup cannot claim a later wound")
			t.check(q.cup.deposit(0.17)==0.0 and is_equal_approx(float(q.volume),before) and not q.p.has_meta(&"ord_blood_bubble"),"no late transfer after release")
	await Kit.close(self,m)
