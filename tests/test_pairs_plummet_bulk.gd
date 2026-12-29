extends "res://tests/time_scale_kit.gd"
const ID := "plummet_bulk"
const ORDER := "gravity+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gravity_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_tell_cover_sidestep_levitation_and_real_floor() -> void:
	await gravity_warning(ID,ORDER)


func test_weighed_landing_or_a_bounded_bounce() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.0,5.0)
		var f := m.wizard(1).f
		var mass := Knockback.body_mass(f)
		var aim := f.torso.global_position
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("ballast")),"the marked fall reached a body"):
				t.eq(float(notes.ballast)>1.0,not back,"size direction survives the marker")
				t.eq(Knockback.body_mass(f)>mass,not back,"actual affected mass")
				t.check(f.has_meta(&"ord_drop_mass"),"the landing solver has a live owner")
				if back:
					t.check(await until(HZ/2,func():return notes.has("bounce")),"grounded small body kicked off the ground")
					t.check(not f.has_meta(&"ord_heavy_drop"),"no jump restriction on a pebble")
				else:
					t.check(f.has_meta(&"ord_heavy_drop") and not m.wizard(1).jump(),"a heavy target cannot start a jump")
					var knock := m.court.knock
					var drop := 4.65
					var plain_j := Social.landing_blow(drop)
					knock._land(f,drop,-UP*drop)
					t.check(notes.has("landing_factor") and float(knock.hits[-1].J)>plain_j and float(knock.hits[-1].J)<=plain_j*1.4,"limited boost in the ordinary landing resolver")
				pairs_of(m).touch("size","bolt",f.torso.global_position)
				t.check(notes.has("restored") and not f.has_meta(&"ord_drop_mass") and not f.has_meta(&"ord_heavy_drop"),"clean reversal")
		await Kit.close(self,m)
