extends "res://tests/root_floor_kit.gd"
const ID := "second_seal"
const ORDER := "time+arcane"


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


func _seal(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("skin") and notes.has("pressure")),"paid barrier"):
			var a: Vector3 = notes.skin
			var q: Dictionary = c.pockets[0]
			t.check(c in m.court.solid.blade_walls and float(q.seal)<float(q.end),"temporary shell")
			if task in ["inside","outside"]:
				var start := a+Vector3.BACK*(1.12 if task=="inside" else 2.48)
				var travel := Vector3.BACK if task=="inside" else Vector3.FORWARD
				var p := m.court.solid.spawn({"caster":m.wizard(1 if task=="inside" else 0).f,"school":"earth","form":"bolt","mat":"stone_pebble","cast":7214,"pos":start,"vel":travel*11.0,"g":0.0,"size_m":0.052,"mass_kg":0.56})
				t.check(await until(HZ/2,func():return notes.has("caught")),"swept from "+task)
				t.check(p.contacts>0 and p.outcome=="shatter","ordinary curtain contact")
			elif task=="space":
				c.felt("space",a,0.32,1.0,c.ev.tip)
				await Kit.steps(self,2)
				t.check(notes.has("unbound") and c not in m.court.solid.blade_walls and c.clockwork.rate(a)<1.0,"remove the skin, leave the clock")
			elif task=="chaos":
				c.felt("chaos",a,0.32,1.0,c.ev.tip)
				t.check(notes.has("popped") and c.clockwork.rate(a)==1.0,"pocket popped")
			elif task=="retire":
				c.retire()
				t.check(c not in m.court.solid.blade_walls,"no stale interceptor")
			else:
				var x: float = c._cross(q,a+Vector3.LEFT*4.0,a+Vector3.RIGHT*4.0)
				t.check(x>0.1 and x<0.5,"entrance found with both endpoints outside")
				t.check(is_inf(c._cross(q,a,a+Vector3.RIGHT*0.39)),"same side of skin")
	await Kit.close(self,m)


func test_fire_in() -> void:
	await _seal("outside")


func test_fire_out() -> void:
	await _seal("inside")


func test_fast_path() -> void:
	await _seal("sweep")


func test_unbind_skin() -> void:
	await _seal("space")


func test_pop_both() -> void:
	await _seal("chaos")


func test_retire_skin() -> void:
	await _seal("retire")
