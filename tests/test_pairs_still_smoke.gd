extends "res://tests/smoke_kit.gd"
const ID := "still_smoke"
const ORDER := "time+shadow"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await smoke_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_live_intercept() -> void:
	await moving_lens(ID,ORDER)


func test_time_keeps_smoke_in_a_real_gust_until_chaos_breaks_the_bubble() -> void:
	var m := await duel()
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pressure")),"a real bubble reached the rival"):
			var q: Dictionary = c.pockets[0]
			var at: Vector3 = q.a
			var a := at+Vector3.LEFT
			var b := at+Vector3.RIGHT
			t.check(c.obscures(a,b) and c.clockwork.rate(at)<1.0 and not f.has_meta(&"pair_blind"),"slow and actual occlusion, no second blind")
			pairs_of(m).touch("air","bolt",at)
			t.check(notes.has("held_wind") and (q.a as Vector3).distance_to(at)<0.32 and c.obscures(a,b),"a gust barely displaces the trapped cloud")
			pairs_of(m).touch("chaos","bolt",at)
			t.check(c.clockwork.rate(at)==1.0 and notes.has("drift") and c.obscures(a,b),"the clock is gone but smoke remains")
			pairs_of(m).touch("air","bolt",at)
			t.check(notes.has("scattered") and not c.obscures(a,b),"wind scatters the loose puff immediately")
			await Kit.steps(self,8)
			t.check(hits.size()==1,"no recurring blows or controls")
	await Kit.close(self,m)


func test_a_light_opens_sight_without_stopping_the_clock() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pressure")),"a timed smoke bank"):
			var at: Vector3 = c.pockets[0].a
			pairs_of(m).touch("light","bolt",at)
			t.check(notes.has("lit") and not c.obscures(at+Vector3.RIGHT,at+Vector3.LEFT) and c.clockwork.rate(at)<1.0,"the lane is revealed and its local clock is still active")
	await Kit.close(self,m)
