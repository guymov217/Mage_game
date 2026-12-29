extends "res://tests/smoke_kit.gd"
const ID := "dark_well"
const ORDER := "shadow+gravity"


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


func test_one_tug_levitation_exits_and_lamp_lease_is_reversible() -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var lamp := OmniLight3D.new()
	m.court.add_child(lamp)
	lamp.global_position = f.torso.global_position+UP*0.38
	lamp.light_energy = 1.73
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("drawn") and notes.has("extinguished")),"a landed lens takes the lamp and the rival"):
			t.check(notes.drawn==id and c.tugs.has(id) and not lamp.visible,"real claim at an active well")
			pairs_of(m).touch("levitation","bolt",f.torso.global_position)
			t.check(notes.get("freed")==id and not c.tugs.has(id),"levitation releases a claimed body")
			await Kit.steps(self,HZ/5)
			t.check(not c.tugs.has(id) and hits.size()==1,"standing in the well cannot reapply the drag or hit")
			c.retire()
			t.check(lamp.visible and is_equal_approx(lamp.light_energy,1.73),"the light returns with its own original energy")
	await Kit.close(self,m)


func test_incoming_paid_light_ray_ends_inside_the_lens() -> void:
	var m := await duel()
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,me,"light+fire")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("well")),"live lens after wisp contact"):
			var ray := await rival_casts(m,BOOK["burning_glass"])
			if windy_paid(ray,"burning_glass","bolt"):
				await Kit.steps(self,6)
				t.check(notes.has("ray_eaten") and hits.is_empty(),"the paid ray terminates before the player")
	await Kit.close(self,m)


func test_visibility_queries_cannot_spend_a_burst_flash() -> void:
	var m := await duel()
	await lane(m,2.3,5.0)
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var at: Vector3 = c.mounts[0].at
		var other := m.wizard(1)
		var pass_: Dictionary = c.find_path(other,at+Vector3.RIGHT*2.85,at-Vector3.RIGHT*2.85,true)
		if t.check(not pass_.is_empty(),"flash cone crosses the lens"):
			t.check(not c.told.has("flash_eaten"),"probing does not spend the flash")
			c.consume_path(other,pass_)
			t.check(c.find_path(m.wizard(0),at+Vector3.RIGHT*2.85,at-Vector3.RIGHT*2.85,true).is_empty(),"one incoming flash cast only")
	await Kit.close(self,m)


func test_a_swallowed_thermal_cannot_heat_the_floor_under_the_lens() -> void:
	var m := await duel()
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("well")),"one living well"):
			var ray := await rival_casts(m,BOOK["thermal"])
			if windy_paid(ray,"thermal","bolt"):
				var report: Dictionary = ray.told
				var columns: Array = ray.cores
				await Kit.steps(self,6)
				t.check(notes.has("ray_eaten") and not report.has("mirage"),"the well consumes the paid ray")
				t.check(columns.is_empty() and not report.has("chimney") and not report.has("paid_off"),"no heat or lift beyond the absorption")
	await Kit.close(self,m)
