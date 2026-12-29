extends "res://tests/moss_kit.gd"
const ID := "dusk_moss"
const ORDER := "life+shadow"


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
	await moss_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_live_intercept() -> void:
	await moving_lens(ID,ORDER)


func test_a_real_hedge_brim_takes_time_and_fire_ends_its_own_blind() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("sown")),"one real contact plants a spore"):
			t.check(marks.sown==id and not marks.has("brim"),"a visible chance to burn it off first")
			if t.check(await until(HZ*2,func():return marks.has("brim")),"one control after growth"):
				t.check(hits.size()==1 and f.has_meta(&"pair_blind"),"one tissue strike, one growing hood")
				pairs_of(m).touch("fire","bolt",f.torso.global_position)
				t.check(marks.get("cleared")==id and not f.has_meta(&"pair_blind"),"fire clears the wearer's own shade immediately")
	await Kit.close(self,m)


func test_mobile_ally_coat_has_no_hostile_impulse_and_light_ends_it() -> void:
	var m := await duel()
	await lane(m,5.15,5.0)
	var f := m.wizard(1).f
	for ally: Fighter in [f,m.wizard(0).f]:
		ally.set_meta(&"duel_side",0)
		ally.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ,func():return marks.has("sown")),"ally interception"):
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not marks.has("pressure") and not marks.has("brim"),"a friendly seed never punches or blinds")
			var near_ := f.torso.global_position+Vector3.RIGHT
			t.check(not c.obscures(near_,f.torso.global_position),"nearby eyes can always read moss")
			pairs_of(m).touch("light","bolt",f.torso.global_position)
			t.eq(marks.get("cleared"),id,"light removes the coat")
	await Kit.close(self,m)


func test_a_portable_stone_lamp_really_counts_as_light_for_shadow_growth() -> void:
	const GroundLight := preload("res://scripts/duel/pairs/dark_plot.gd")
	var m := await duel()
	await lane(m,6.5,5.0)
	var c := await cast_pair(m,BOOK.sunstone,"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,"sunstone","bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("lit")),"a real portable lamp"):
			await Kit.steps(self,2)
			var lamp: Dictionary = c.lamps.front()
			var rows := GroundLight._sources(c)
			var torch := false
			for row: Array in rows:
				if row[0].distance_to(lamp.at)<0.15 and is_equal_approx(float(row[2]),Tuning.f("combo.lamp_stone.radius_m")):
					torch = true
					break
			t.check(torch and not GroundLight.unlit(c,lamp.at+Vector3.RIGHT*0.17),"the grounded stone is a live source, even with Light drawn second")
	await Kit.close(self,m)


func test_camo_can_hide_a_person_but_cannot_block_a_light_source() -> void:
	const FloorLux := preload("res://scripts/duel/pairs/dark_plot.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m,7.75,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var hoods: Dictionary = c.hoods
		var id := f.get_instance_id()
		if t.check(await until(HZ*2,func():return hoods.has(id) and hoods[id].grown),"a live moss coat has matured"):
			var viewer := m.wizard(1).f.torso.global_position
			var at := f.torso.global_position
			var personal: bool = c.obscures(viewer,at)
			t.eq(personal,FloorLux.unlit(c,at),"concealment follows current light")
			t.check(not FloorLux._screened(c,viewer,at),"no feedback of camera camouflage into room light")
			t.check(not c.obscures(at+Vector3.RIGHT*0.72,at),"a nearby sidestep can still see the person")
	await Kit.close(self,m)
