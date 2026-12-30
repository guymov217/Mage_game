extends "res://tests/root_floor_kit.gd"
const ID := "clear_mind"
const ORDER := "psychic+arcane"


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


func _ally_case(case_: String) -> void:
	var m := await duel()
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="light":
			if t.check(not c.thrown.is_empty(),"an actual lens"):
				var p: SolidPieces.Piece = c.thrown.front()
				c.felt("light",p.pos,0.44,1.0,c.ev.tip)
				await Kit.steps(self,HZ)
				t.check(notes.has("deflected") and not f.has_meta(&"ord_clear_mind"),"deflected before contact")
		elif t.check(await until(HZ,func():return notes.has("crown")),"the facing ally receives the crown"):
			t.check(hits.is_empty() and f.has_meta(&"ord_clear_mind") and not m.wizard(0).f.has_meta(&"ord_clear_mind"),"no blow and no shared immunity")
			if case_=="end":
				await Kit.steps(self,ceili(Tuning.f("combo.clear_mind.s")*HZ)+3)
			elif case_=="space":
				c.felt("space",f.head.global_position,0.77,1.0,c.ev.tip)
			elif case_=="team":
				f.set_meta(&"duel_side",1)
				await Kit.steps(self,2)
			t.check(not f.has_meta(&"ord_clear_mind"),"a timed, removable, allied effect")
	await Kit.close(self,m)


func test_a_living_ally_gets_a_short_crown() -> void:
	await _ally_case("end")


func test_space_unbinds_the_crown() -> void:
	await _ally_case("space")


func test_light_deflects_the_lens() -> void:
	await _ally_case("light")


func test_teammate_change_cannot_leave_protection() -> void:
	await _ally_case("team")


func _counter(mental: bool) -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,5.85,5.0)
	var f := m.wizard(0).f
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"imbue") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid hook from this hand") and t.check(f.has_meta(&"ord_clear_mind"),"the coat shields its owner"):
		var order := "psychic+sound" if mental else "arcane+psychic"
		var id := "ringing_gaze" if mental else "thought_jolt"
		var hits := gravity_hits(m,f,order)
		var incoming := await rival_casts(m,BOOK[id])
		if windy_paid(incoming,id,"bolt") and t.check(incoming.source==m.wizard(1).f,"a real second-seat cast"):
			var notes: Dictionary = incoming.told
			await Kit.steps(self,HZ/2)
			t.check(f.has_meta(&"ord_clear_mind"),"mind crown is still active during the contest")
			if mental:
				t.check(hits.is_empty() and not notes.has("pressure"),"a psychic ripple cannot reach the protected brow")
			else:
				t.check(hits.size()==1 and notes.has("pressure") and not f.has_meta(&"ord_tic"),"a physical attack still hits without the aim shift")
		if is_instance_valid(c):
			c.retire()
		t.check(not f.has_meta(&"ord_clear_mind"),"teardown releases the owner")
	await Kit.close(self,m)


func test_a_real_opposing_ripple_is_answered() -> void:
	await _counter(true)


func test_force_still_lands() -> void:
	await _counter(false)


func test_facing_ally_beam_renews_only_its_own_crown() -> void:
	var m := await duel()
	await lane(m,5.42,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	for body: Fighter in [f,me]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var id := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam") and t.check(await until(HZ/3,func():return c.crowns.has(id)),"the paid Beam sees a facing friend"):
		var first := float(c.crowns[id].end)
		for i in 12:
			aim_at(m,f.torso.global_position)
			await Kit.steps(self,1)
		t.check(hits.is_empty() and c.crowns.has(id) and c.crowns[id].end>first and f.get_meta(&"ord_clear_mind",null)==c,"the same uninterrupted Beam renews a crown without damage")
		m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.steps(self,4)
		if t.check(c.crowns.has(id),"brief protection after release"):
			var finish := float(c.crowns[id].end)
			await Kit.steps(self,8)
			t.check(c.crowns.has(id) and is_equal_approx(c.crowns[id].end,finish),"no renewal after release")
			c.felt("space",f.head.global_position,0.77,1.0,c.ev.tip)
			t.check(not f.has_meta(&"ord_clear_mind"),"ordinary unbinding remains available")
	await Kit.close(self,m)
