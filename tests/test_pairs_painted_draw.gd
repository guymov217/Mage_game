extends "res://tests/mirror_draw_kit.gd"
const ID := "painted_draw"
const ORDER := "illusion+chaos"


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


func test_complete_deck_accuracy_and_the_four_distinct_pigments() -> void:
	audit_palette(ORDER)
	t.check("animation" in MirrorPool.pool(Pairs.table(),"bolt",false,false),"a physical illusion can still be cast without a prop")


func test_four_body_pictures_and_one_impact() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"arcane")})
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_mirror(c,ORDER)
		var child: Node = c.actor
		var notes: Dictionary = c.told
		t.check(child.pictures.size()==3 and c.thrown.size()==1 and notes.palette[0]=="arcane","one real carrier and three silent pictures")
		var out := []
		c._marks(out)
		t.check(out.size()>=72,"four painted crests")
		await Kit.steps(self,HZ)
		t.check(notes.has("audible_lane") and hits.size()==1 and notes.true_color=="arcane","one truthful sound and one real receipt")
	await Kit.close(self,m)


func test_time_fixes_the_rolled_payload_without_removing_the_body() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"arcane",true)})
	await lane(m,7.17,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"actual projectile"):
		var notes: Dictionary = c.told
		c.felt("time",c.thrown[0].pos,0.37,1.0,c.ev.tip)
		t.check(c.fixed and notes.time_fixed=="arcane" and not notes.has("rewound"),"fixed, not rewound")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1,"the real carrier still lands")
	await Kit.close(self,m)


func test_direct_light_strips_the_painted_lanes() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"arcane")})
	await lane(m,7.27,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"carrier"):
		var point: Vector3 = c.thrown[0].pos
		c.lit_segment(point,point,0.29,null)
		var out := []
		c._marks(out)
		t.check(c.masks_off and c.actor.opened and out.size()==18 and c.thrown.size()==1,"just the real crest remains")
	await Kit.close(self,m)


func test_rolling_a_second_illusion_has_no_stacked_multiplier() -> void:
	var m := await lab_match(BOOK[ID],{"seed":mirror_seed(ORDER,"illusion")})
	await lane(m,6.22,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_mirror(c,ORDER)
		t.check(c.card_id=="illusion" and c.actor.masks.size()<=3 and not c.actor.masks.is_empty(),"scripted caster appearances")
		t.check(is_equal_approx(c.boost,Tuning.f("chaos.power")) and c.thrown.size()==1,"one multiplier and one carrier")
	await Kit.close(self,m)


func test_ranked_room_uses_its_own_single_multiplier() -> void:
	# Ranked rooms exclude unique pairs. Only an eligible room may pay for this roll.
	var deal := mirror_seed(ORDER,"arcane")
	var ranked := await lab_match(BOOK[ID],{"seed":deal,"ranked":true})
	t.check(ranked.opts.get("ranked",false) and Pairs.Rooms.of_match(ranked.court)==null and not is_instance_valid(pairs_of(ranked)),"ranked matches never install unique pairs")
	await Kit.close(self,ranked)
	var cap := Tuning.f("chaos.power_ranked")
	var gain := Tuning.f("chaos.power")
	t.check(is_equal_approx(cap,1.25) and cap<gain,"ranked rolls where allowed have a distinct lower ceiling")
	var m := await lab_match(BOOK[ID],{"seed":deal})
	await lane(m,6.22,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_mirror(c,ORDER)
		t.check(not m.opts.get("ranked",false) and c.settled=="illusion+arcane" and is_equal_approx(c.boost,gain),"one ordinary room multiplier for the paid card")
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.get("true_color")=="arcane","the native card struck the real opponent once")
	await Kit.close(self,m)
