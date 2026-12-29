extends "res://tests/root_floor_kit.gd"
const ID := "silent_clap"
const ORDER := "illusion+sound"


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


func test_voices_leave_the_carrier_and_only_one_hit_lands() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.01,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.pictures.size()==3 and c.thrown.size()==1,"four lanes, one solid carrier")
		if t.check(await until(HZ/3,func():return notes.has("decoy")),"voices on separated paths"):
			t.check(notes.peals>=3 and not notes.has("hum"),"three false calls, no true hum")
			if not c.thrown.is_empty():
				t.check(c.thrown.front().pos.distance_to(notes.decoy)>0.04,"the call misses the true position")
		await Kit.steps(self,HZ/2)
		t.check(hits.size()==1 and notes.has("staggered") and not notes.has("silenced"),"one actual non-Nova concussion")
	await Kit.close(self,m)


func test_the_true_nova_has_only_a_voice_lock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.19,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return notes.has("silenced")),"one real voice lock"):
			t.check(RuneTrap.has_status(f,"silenced") and not notes.has("staggered"),"silence without stacked stagger")
			c.gust(f.torso.global_position,0.48)
			t.check(not RuneTrap.has_status(f,"silenced"),"air clears this voice lock")
	await Kit.close(self,m)


func test_light_dismisses_only_the_loud_fakes() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.41,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.pictures.is_empty(),"pictures in flight"):
		var notes: Dictionary = c.told
		c.lit_segment(c.pictures[0].at,c.pictures[0].at,0.23,null)
		var count := int(notes.get("peals",0))
		t.check(c.pictures.is_empty() and c.thrown.size()==1,"the real lane survives")
		await Kit.steps(self,HZ)
		t.check(notes.has("pressure") and notes.has("staggered") and count==int(notes.get("peals",0)),"no retired image sounds")
	await Kit.close(self,m)


func test_air_scatter_leaves_a_plain_illusion_impact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.18,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"real carrier"):
		var notes: Dictionary = c.told
		c.gust(c.thrown[0].pos,0.26)
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.has("scattered") and not notes.has("staggered") and not notes.has("brittle"),"no sonic payload")
	await Kit.close(self,m)


func test_a_charged_screen_plays_off_its_center() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.25,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"wall",f.torso.global_position)
	if windy_paid(c,ID,"wall"):
		t.check(c.told.has("decoy") and not c.station_echo.is_empty() and not c.sites.is_empty(),"audible screens")
		if c.told.has("decoy"):
			t.check(c.told.decoy.distance_to(c._lamp())>0.46,"throw the cue onto another row")
		c.retire()
		t.check(c.pictures.is_empty() and c.station_echo.is_empty(),"no detached reports")
	await Kit.close(self,m)


func test_later_silence_ownership_survives_retirement() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.08,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/3,func():return notes.has("silenced")),"owned field"):
			var later := float(c.hush[id])+0.76
			RuneTrap._status[id]["silenced"] = later
			c.retire()
			t.check(RuneTrap._status[id].silenced==later,"only the original lock can be released")
			RuneTrap._status[id].erase("silenced")
	await Kit.close(self,m)
