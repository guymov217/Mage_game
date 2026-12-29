extends "res://tests/dark_floor_kit.gd"
const ID := "retriever"
const ORDER := "beasts+telekinesis"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("receipt") and notes.get("pressure",-1)==id),"the moving target paid for its real bite")
		t.check(not notes.has("stripped"),"no invented wand on a creature")
	await shut(d)


func test_actual_weapon_is_carried_then_psychic_drops_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.98,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var ci: CasterInput = m.inputs[1]
	var hand := ci.wand_hand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("stripped")),"the bite wins a delayed grip contest"):
			if not t.check(is_instance_valid(c) and not c.pets.is_empty() and c.cargo.has("start") and c.cargo.b==w,"the stripped wand remains in the real mouth "+str(notes.keys())):
				await Kit.close(self,m)
				return
			var body: CharacterBody3D = c.pets[0]
			var origin: Vector3 = c.cargo.start
			t.check(w==notes.stripped and w.freeze and w.holder==null and w.has_meta(&"ord_scavenged"),"one physical item in the mouth")
			t.check(ci.wand_hand()==1-hand and ci.holds_wand(1-hand),"the original owner still has an action")
			await Kit.steps(self,HZ/6)
			t.check(w.global_position.distance_to(origin)<=Tuning.f("combo.disarm_max_m")+0.01,"the carry is bounded")
			if t.check(is_instance_valid(body),"the beast is still within reach"):
				pairs_of(m).touch("psychic","bolt",body.global_position+UP*0.38)
				t.check(not w.freeze and not w.has_meta(&"ord_scavenged") and notes.has("dropped") and c.pets.is_empty(),"psychic frees the physical wand and the animal's slot")
				t.check(w.holder!=m.wizard(0).f,"the caster never equips another wand")
	await Kit.close(self,m)


func test_arcane_breaks_only_the_reel() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"real dog near the wand"):
		var body: CharacterBody3D = c.pets[0]
		var notes: Dictionary = c.told
		pairs_of(m).touch("arcane","bolt",body.global_position+UP*0.27)
		t.check(notes.has("unreeled") and body.has_meta(&"raised_by"),"the hand broke without killing the hound")
		t.check(await until(HZ*2,func():return notes.has("pressure")),"the independent bite still lands")
		await Kit.steps(self,HZ/2)
		t.check(w.holder==f and not notes.has("stripped"),"a bite alone cannot transfer a weapon")
	await Kit.close(self,m)


func test_a_two_handed_grip_keeps_the_wand() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("tug")),"the wrist was bitten first"):
			var previous := f.two_handed
			f.two_handed = true
			t.check(await until(HZ,func():return notes.has("glove") or notes.has("stripped")),"the contest resolves")
			f.two_handed = previous
			t.check(w.holder==f and notes.has("glove") and not notes.has("stripped"),"a two-handed grip wins the contest")
	await Kit.close(self,m)


func test_raise_brings_the_casters_own_wand_home() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.6,5.0)
	var owner_ := m.wizard(0)
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(m.wizard(1).f))
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		var w := owner_.f.release(owner_.wand_side())
		if t.check(is_instance_valid(w),"a real wand falls"):
			w.global_position = foot_of(owner_.f)+Vector3.BACK*2.16+UP*0.37
			w.linear_velocity = Vector3.ZERO
			w.angular_velocity = Vector3.ZERO
			if t.check(await until(HZ*3,func():return notes.has("home")),"the carrier returns to the original caster"):
				t.check(w.holder==owner_.f and w==owner_.held_wand() and not w.has_meta(&"ord_scavenged"),"the original physical wand is equipped again")
	await Kit.close(self,m)


func test_a_displaced_retriever_must_not_change_another_owners_weapon() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.81,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("stripped")),"a real physical wand was acquired"):
			if not t.check(is_instance_valid(c) and c.cargo.has("items") and c.cargo.items.size()==1 and c.cargo.items[0].b==w,"the captured wand still has a single physical carrier "+str(notes.keys())):
				await Kit.close(self,m)
				return
			var carry: Dictionary = c.cargo
			var item: Dictionary = carry.items[0]
			var token := f.get_instance_id()
			w.set_meta(&"ord_scavenged",token)
			var pass_v := Vector3.BACK*2.48
			w.linear_velocity = pass_v
			c._carry(1.0/HZ)
			t.check(c.cargo.is_empty() and w.get_meta(&"ord_scavenged")==token and w.linear_velocity.is_equal_approx(pass_v),"the former carrier cannot stop or claim another holder's throw")
			# Restore the fixture through the same stock API, then let
			# the original disarm timer return the one real wand.
			w.set_meta(&"ord_scavenged",c.get_instance_id())
			carry.items.append(item)
			preload("res://scripts/duel/pairs/rib_stock.gd").release(c,carry,item)
			t.check(await until(3*HZ,func():return w.holder==f),"the original owner can recover after the new loan ends")
	await Kit.close(self,m)
