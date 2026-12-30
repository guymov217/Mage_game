extends "res://tests/root_floor_kit.gd"
const ID := "double_beat"
const ORDER := "sound+gravity"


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
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)



func _wave_test(case_: String) -> void:
	var m := await duel()
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var before := f.torso.gravity_scale
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("deep")),"the planted viewer receives the heavy beat"):
			t.check(hits.size()==1 and c.knee(f)>0.0 and f.torso.gravity_scale>before,"the real body compresses once")
			match case_:
				"air":
					c.gust(f.torso.global_position,0.56)
					t.check(notes.has("freed") and not notes.has("light"),"a gust breaks the second beat")
				"lift":
					c.felt("levitation",f.torso.global_position,0.52,1.0,c.ev.tip)
					t.check(notes.has("freed") and c.knee(f)==0.0,"counter-lift releases the knee")
				"foreign":
					f.torso.gravity_scale = before*0.73
					c.retire()
					t.check(is_equal_approx(f.torso.gravity_scale,before*0.73),"another owner's scale survives")
					f.torso.gravity_scale = before
				"sample":
					f.ripple_braced = true
					var sample := {"f":f}
					c.initial(sample)
					f.ripple_braced = false
					t.check(sample.low and c.knee(f)>0.0,"a low crossing is sampled once and never changes a prior receipt")
					c.retire()
				"retire":
					c.retire()
				_:
					if t.check(await until(HZ,func():return notes.has("light")),"one rebound in open air"):
						t.check(hits.size()==1 and f.torso.gravity_scale<before and notes.light>0.0,"lightness without a second hit")
					await Kit.steps(self,HZ)
			t.check(is_equal_approx(f.torso.gravity_scale,before) and not f.has_meta(&"ord_double_beat"),"gravity and pose ownership restored")
	await Kit.close(self,m)


func test_a_real_compression_and_lift() -> void:
	await _wave_test("open")


func test_air_breaks_before_the_lift() -> void:
	await _wave_test("air")


func test_levitation_unloads_the_wearer() -> void:
	await _wave_test("lift")


func test_the_stance_is_sampled_at_contact() -> void:
	await _wave_test("sample")


func test_keep_a_newer_scale() -> void:
	await _wave_test("foreign")


func test_early_retire_restores_gravity() -> void:
	await _wave_test("retire")


func test_a_low_stance_before_real_wave_contact_cushions_the_rebound() -> void:
	var m := await duel()
	await lane(m,6.42,5.0)
	var w := m.wizard(1)
	var f := w.f
	var hits := gravity_hits(m,f,ORDER)
	var before := f.torso.gravity_scale
	var old := w._stance.duplicate(true)
	w._stance["crouch"] = true
	await Kit.steps(self,6)
	t.check(f.ripple_braced,"controller crouch reached the physical stance")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("cushioned")),"a low stance before arrival"):
			t.check(hits.size()==1 and c.knee(f)==0.0 and is_equal_approx(f.torso.gravity_scale,before),"no forced knee and no heavy beat")
			w._stance = old
			var cap := float(c.cfg.hop_mps)*float(c.cfg.cushion_k)
			t.check(await until(HZ,func():return notes.has("light")) and is_equal_approx(float(notes.get("light",0)),cap),"one small rebound even when standing up afterward")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and is_equal_approx(f.torso.gravity_scale,before),"no second contact or borrowed gravity")
	w._stance = old
	await Kit.close(self,m)
