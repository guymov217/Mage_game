extends "res://tests/conductor_kit.gd"
const ID := "even_current"
const ORDER := "lightning+arcane"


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


func _branch(case_: String) -> void:
	var m := await conductors(ID)
	if m==null:
		return
	var first := m.wizard(2).f
	var other := m.wizard(3).f
	if case_=="apart":
		other.teleport(Vector3(2.94,0.0,-1.67),true)
		await Kit.steps(self,15)
	var one := gravity_hits(m,first,ORDER)
	var two := gravity_hits(m,other,ORDER)
	m.casters[0].cast.connect(func(_ev: CastEvent):
		Matter.current.wet_part(first.torso,1.0)
		if case_!="dry":
			Matter.current.wet_part(other.torso,1.0),CONNECT_ONE_SHOT)
	var c := await cast_pair(m,BOOK[ID],"bolt",first.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,12)
		if t.check(one.size()==1,"the front conductor received one real hit"):
			if case_=="both":
				if t.check(two.size()==1 and notes.has("linked"),"the second wet body received one jump"):
					var a: HitEvent = one[0].h
					var b: HitEvent = two[0].h
					t.check(is_equal_approx(a.charge_e,b.charge_e) and is_equal_approx(a.momentum(),b.momentum()),"physical strength stays equal across the fork")
					t.check(not a.get_meta(&"current_link",false) and b.get_meta(&"current_link",false),"only the second contact is a link")
			else:
				t.check(two.is_empty() and not notes.has("linked"),"a dry or distant body cannot complete the chain")
	await Kit.close(self,m)


func test_the_last_conductor_receives_the_same_current() -> void:
	await _branch("both")


func test_dry_neighbours_do_not_conduct() -> void:
	await _branch("dry")


func test_spreading_out_stops_the_chain() -> void:
	await _branch("apart")


func _screen(case_: String) -> void:
	# Raise belongs to the practice book. Keep the same opponent and lane.
	var m := await lab_match(BOOK[ID])
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var start: int = m.casters[0].events.size()
	# The surviving arc needs a swept path from the rod to the body.
	# Use the same open floor mark as the real Raise sweep.
	var target := f.torso.global_position
	if case_=="space":
		target.y = 0.0
		target -= Vector3(1.6,0,0.8)
	var c := await cast_pair(m,BOOK[ID],"raise",target)
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"raise") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid Raise from this hand") and t.check(not c.posts.is_empty(),"an armed rod"):
		var notes: Dictionary = c.told
		c.felt(case_,c.posts[0]+Vector3.UP,0.41,1.0,c.ev.tip)
		await Kit.steps(self,HZ)
		if case_=="earth":
			t.check(notes.has("grounded") and hits.is_empty(),"earth removes the entire rod")
		else:
			if t.check(notes.has("broken_share") and hits.size()==1 and notes.has("first") and notes.first<=Tuning.f("combo.payload_share"),"space strips amplification while the ordinary arc survives"):
				var h: HitEvent = hits[0].h
				t.check(h.school=="lightning" and h.momentum()>0.0 and not h.get_meta(&"current_link",false) and notes.get("entry")==hits[0].part,"the surviving primary arc crossed into the same live part")
	await Kit.close(self,m)


func test_space_strips_the_extra_power() -> void:
	await _screen("space")


func test_earth_grounds_the_post() -> void:
	await _screen("earth")


func test_a_bystander_is_not_a_second_grabber() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
