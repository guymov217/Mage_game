extends "res://tests/force_draw_kit.gd"
const ID := "sure_hand"
const ORDER := "arcane+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await force_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_actual_moving_target() -> void:
	var m := await duel({"seed":force_seed(ORDER,"metal")})
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_only_available_native_cards_and_a_readable_hint() -> void:
	force_audit(ORDER)


func test_time_and_space_must_reach_the_flight() -> void:
	await force_stop(ID,ORDER)


func test_bound_power_on_near_and_far_impacts() -> void:
	t.eq(Tuning.f("combo.arcane_chaos.range_falloff"),0.0,"distance is not a counter")
	var paid := []
	for gap: float in [3.81,10.55]:
		var m := await lab_match(BOOK[ID],{"seed":force_seed(ORDER,"metal")})
		await lane(m,gap,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
		if windy_paid(c,ID,"bolt") and t.check(c.settled=="arcane+metal" and c.plays.size()==1,"the same ordered contact"):
			force_paid(c,ORDER)
			var notes: Dictionary = c.told
			var flight := float(c.actor.spec.power)
			if t.check(await until(HZ*2,func():return not hits.is_empty()),"physical impact"):
				var h: HitEvent = hits[0].h
				paid.append(Vector2(flight,h.mass_kg*h.velocity.length()))
				t.check(notes.has("pressure") and h.mass_kg>0.0,"a real push on this target")
		await Kit.close(self,m)
	t.check(paid.size()==2 and paid[0].is_equal_approx(paid[1]),"same native power and queued impulse at both ranges")


func test_control_draw_is_billed_once_and_never_contains_space() -> void:
	var m := await lab_match(BOOK[ID],{"seed":force_seed(ORDER,"time")})
	await lane(m,6.11,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		force_paid(c,ORDER)
		t.check(c.settled=="arcane+time" and c.ticket.tickets.size()==1 and c.ticket.price==ForceCards.Price.tariff(c.settled),"one charge at the resolved expensive tier")
		t.check(ForceCards.pool(Pairs.table(),"bolt",false,true).find("space")==-1,"never swallow our own body")
	await Kit.close(self,m)


func test_hint_can_be_wrong_without_altering_the_contact() -> void:
	var m := await lab_match(BOOK[ID],{"seed":force_seed(ORDER,"metal","bolt",true)})
	await lane(m,6.53,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		force_paid(c,ORDER)
		t.check(c.hint!="metal" and c.settled=="arcane+metal" and float(c.ticket.price.base)==float(Grammar.school("chaos").base_cost),"the clue differs from the paid school")
		var nodes := []
		c._marks(nodes)
		t.check(nodes.size()>=16,"three readable loops on the pearl")
		t.check(await until(HZ,func():return not hits.is_empty()),"the drawn metal contact still arrives")
	await Kit.close(self,m)


func test_only_the_guard_needs_a_summon_slot_and_both_orders_need_wood() -> void:
	for first: bool in [true,false]:
		for form: String in ["bolt","burst","beam","wall","nova","rune","raise","imbue"]:
			for wood: bool in [false,true]:
				for room_left: bool in [false,true]:
					var options := ForceCards.pool(Pairs.table(),form,first,wood,room_left)
					var label := ForceCards.order("animation",first)+" "+form
					t.check(("animation" in options)==(wood and (first or room_left)),label+" correct animation eligibility")
					t.check(("beasts" in options)==room_left,label+" live summon cap")
					t.check("metal" in options and "chaos" not in options and "arcane" not in options,label+" unrelated card intact, no recursive or self-order")
					t.check(("space" in options)==first,label+" only the native spatial body can be drawn")


func test_mark_tracks_the_paid_native_child_through_a_single_draw() -> void:
	var m := await duel({"seed":force_seed(ORDER,"metal","bolt",false,1)})
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var mark := await cast_pair(m,BOOK["blood_sigil"],"bolt",f.torso.global_position)
	if windy_paid(mark,"blood_sigil","bolt"):
		var notes: Dictionary = mark.told
		if t.check(await until(HZ,func():return notes.has("marked")),"a paid mark landed"):
			var hits := gravity_hits(m,f,ORDER)
			var b := await cast_pair(m,BOOK[ID],"bolt",notes.stamped.global_position+Vector3.BACK*0.18,0.23,1)
			if windy_paid(b,ID,"bolt") and t.check(b.plays.size()==1 and b.thrown.size()==1,"one native missile"):
				var p: SolidPieces.Piece = b.thrown[0]
				t.check(b.settled=="arcane+metal" and b.actor.ev!=b.ev and b.actor.get_parent()==b,"one paid owner, one copied native event")
				t.check(notes.get("release",-1)==b.ev.get_instance_id() and notes.get("follow",-1)==p.id and p.cast==b.cast_id,"only the original release's missile was acquired")
				t.check(await until(HZ,func():return notes.get("curved",-1)==p.id),"the acquired missile turned")
				t.check(await until(HZ,func():return not hits.is_empty()),"the native impact retained its paid identity")
	await Kit.close(self,m)
