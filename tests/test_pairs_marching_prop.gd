extends "res://tests/av_stock_kit.gd"
const ID := "marching_prop"
const ORDER := "size+animation"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)
	await _bench_checks(ID,ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await travel_bot(ORDER)
	await friendly_lens(ID, ORDER)



func test_advancing_rival() -> void:
	await moving_lens(ID, ORDER)


func test_scale_speed_impact_and_control_budget_in_both_directions() -> void:
	var rows := []
	for reverse: bool in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,7.8,5.0)
		var f := m.wizard(1).f
		var at := f.torso.global_position
		var hits := gravity_hits(m,f,ORDER)
		var c := await small_cast(m,ID,at) if reverse else await cast_pair(m,BOOK[ID],"bolt",at)
		if windy_paid(c,ID,"bolt"):
			var seen: Dictionary = c.told
			t.check(seen.has("lifted") and seen.has("summon_slot") and is_instance_valid(c.convoy),"one prop and one real summon")
			if t.check(await until(2*HZ,func():return seen.has("pressure")),"real travelling impact"):
				rows.append([seen.arrival_scale,seen.arrival_pace])
				await Kit.steps(self,8)
				t.check(hits.size()==1 and not f.has_meta(&"measure_owner"),"load changed in flight without pinning or changing the victim")
		await Kit.close(self,m)
	if t.check(rows.size()==2,"ordinary and reversed arrival"):
		t.check(rows[0][0]>rows[1][0]*1.8 and rows[0][1]<rows[1][1],"the heavy end arrives slower")


func test_necromancy_stops_an_actual_charge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.4,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var seen: Dictionary = c.told
		if t.check(await until(HZ,func():return seen.has("charges")),"started"):
			var p: SolidPieces.Piece = c.thrown.front()
			c.felt("necromancy",p.pos,0.54,1.0,p.pos)
			t.check(c.retired and not p.in_flight() and not is_instance_valid(c.convoy),"seized, no stale companion")
			await Kit.steps(self,HZ)
			t.check(not seen.has("pressure"),"no delayed hit")
	await Kit.close(self,m)


func _bench_needed() -> bool:
	return true
