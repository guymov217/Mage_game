extends "res://tests/root_floor_kit.gd"
const ID := "dilation"
const ORDER := "gravity+time"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_warning_before_the_drop() -> void:
	await gravity_warning(ID,ORDER)


func _lens(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("lens") and not hits.is_empty()),"a real landing before the gradient"):
			var a: Vector3 = notes.lens
			var reach := Tuning.f("combo.dilation.radius")
			var core: float = c.clockwork.rate(a)
			t.check(core<1.0 and c.clockwork.speed(m.wizard(0).f)==1.0,"only eligible bodies")
			match task:
				"profile":
					var mid: float = c.clockwork.rate(a+Vector3.RIGHT*reach*0.5)
					var rim: float = c.clockwork.rate(a+Vector3.RIGHT*reach)
					t.check(core<mid and mid<rim and is_equal_approx(rim,1.0),"no hard slow at rim")
					t.check(not notes.has("collapsed"),"no terminal pull")
				"chaos":
					c.felt("chaos",a,0.27,1.0,c.ev.tip)
					t.check(notes.has("popped") and c.clockwork.rate(a)==1.0 and not f.has_meta(&"hour_grip"),"clock released")
				"fire":
					var at := f.torso.global_position
					t.check(c.ember_scale(f.torso,at)<1.0 and c.ember_scale(f.torso,at+UP*7.0)==1.0,"only local flames run slow")
				"retire":
					c.retire()
					t.check(not f.has_meta(&"hour_grip") and c.clockwork.zones.is_empty(),"no stale owner")
				_:
					var seat := 0 if task=="own" else 1
					var from := a+Vector3.BACK*0.84+Vector3.LEFT*0.78
					var p := m.court.solid.spawn({"caster":m.wizard(seat).f,"school":"earth","form":"bolt","mat":"stone_pebble","cast":8316,"pos":from,"vel":Vector3.RIGHT*9.0,"g":0.0,"size_m":0.054,"mass_kg":0.52})
					var before := p.vel.length()
					c._bend(p,1.0/HZ)
					t.check(p.vel.z<0.0 and is_equal_approx(before,p.vel.length()),"toward core with no added energy")
					t.check(c.clockwork.path_rate(a-Vector3.RIGHT*4.0,a+Vector3.RIGHT*4.0,true)<0.41,"fast sweep spends time at core")
			t.eq(hits.size(),1,"no extra wound from the graded field")
	await Kit.close(self,m)


func test_gradient_has_a_continuous_rim() -> void:
	await _lens("profile")


func test_own_ammo_curves() -> void:
	await _lens("own")


func test_enemy_ammo_curves() -> void:
	await _lens("enemy")


func test_flame_rate_belongs_to_the_occupied_area() -> void:
	await _lens("fire")


func test_chaos_dismisses_the_field() -> void:
	await _lens("chaos")


func test_clock_retires() -> void:
	await _lens("retire")
