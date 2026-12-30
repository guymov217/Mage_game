extends "res://tests/clutter_kit.gd"
const ID := "lamp_guard"
const ORDER := "animation+light"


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
	await _moving(ID,ORDER)



const Lamp := preload("res://scripts/duel/pairs/lamp_guard.gd")


func _pass(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"}) if case_=="full" else await duel()
	await lane(m,7.39,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	# The nearer bench stays on the opposite flank, clear of the sight line.
	var fixture := _bench(m,foot_of(me)+Vector3.FORWARD*1.72)
	fixture.set_meta(&"ord_lantern",true)
	await Kit.steps(self,4)
	var uid := fixture.get_instance_id()
	if case_=="empty":
		await _no_chairs(m,me.torso.global_position)
	elif case_=="full":
		for i: int in Tuning.i("duel.max_summons"):
			var busy := Node.new()
			busy.set_meta(&"raised_by",me.get_instance_id())
			m.court.add_child(busy)
	else:
		var stock := Lamp.stock(m.court,me.torso.global_position)
		t.check(stock.get("body")==fixture,"the actual lit fixture wins over nearer benches")
	var hits := gravity_hits(m,f,ORDER)
	var form := "raise" if case_=="full" else "bolt"
	var aim := foot_of(f)-Vector3(1.6,0,0.8) if form=="raise" else f.torso.global_position
	var c := await cast_pair(m,BOOK[ID],form,aim,0.23,1)
	if windy_paid(c,ID,form):
		var notes: Dictionary = c.told
		if case_ in ["full","empty"]:
			await Kit.steps(self,HZ)
			t.check(notes.has("no_prop") and hits.is_empty() and not notes.has("lantern"),"no substitute flash")
			if case_=="full":
				t.check(is_instance_valid(fixture) and _slots(m,0)==Tuning.i("duel.max_summons"),"a full roster keeps all seats and the fixture")
		elif t.check(notes.get("fixture")==uid,"a real light source was consumed"):
			match case_:
				"shade":
					if t.check(not c.wake.is_empty(),"physical windup"):
						c.shade(c.wake.from+UP*0.03,0.52)
						await Kit.steps(self,HZ)
						t.check(notes.has("dimmed") and not notes.has("revealed") and not notes.has("dazzled") and hits.size()==1,"the object hits without a flash")
				"seize":
					if t.check(not c.wake.is_empty(),"a physical lantern is winding up"):
						c.felt("necromancy",c.wake.from+UP*0.03,0.44,1.0,c.ev.tip)
						await Kit.steps(self,HZ)
						t.check(notes.has("seized") and hits.is_empty() and not notes.has("dazzled"),"a seized light has no phantom impact")
				_:
					if t.check(await until(HZ,func():return notes.has("revealed")),"the live beam reaches the rival first"):
						t.check(hits.is_empty(),"warning precedes injury")
						if case_=="turn":
							# React to the warning with the actual second camera before impact.
							aim_at(m,f.torso.global_position+Vector3.RIGHT*7.21,1)
							t.check(sin(m.wizard(1).face_yaw)>0.8,"looking away from the oncoming lantern")
					await Kit.steps(self,HZ)
					t.check(hits.size()==1 and notes.has("shone"),"one impact and one local light")
					t.eq(notes.has("dazzled"),case_!="turn","look away to keep sight")
	await Kit.close(self,m)


func test_warning_precedes_the_facing_flash() -> void:
	await _pass("front")


func test_turning_away_saves_vision() -> void:
	await _pass("turn")


func test_shadow_keeps_the_physical_charge() -> void:
	await _pass("shade")


func test_seize_prevents_both_effects() -> void:
	await _pass("seize")


func test_empty_room_has_no_fake_lantern() -> void:
	await _pass("empty")


func test_no_spare_slot_for_a_sustained_lighthouse() -> void:
	await _pass("full")


func test_a_held_lamp_cannot_hide_or_replace_a_visible_free_bench() -> void:
	var m := await duel()
	await lane(m,7.39,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	await _no_chairs(m,me.torso.global_position)
	var fixture := _bench(m,foot_of(me)+Vector3.FORWARD*1.18)
	fixture.set_meta(&"ord_lantern",true)
	fixture.set_meta(&"ord_tk_held",f.get_instance_id())
	var spare := _bench(m,foot_of(me)+Vector3.BACK*1.87)
	var uid := spare.get_instance_id()
	await Kit.steps(self,4)
	t.check(Lamp.stock(m.court,me.torso.global_position).get("body")==spare,"ignore another hand's lamp and use available stock")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(notes.get("lantern")==uid and not notes.has("fixture"),"only the weak borrowed light is available")
		t.check(await until(HZ*2,func():return not hits.is_empty()),"the fallback drives a real impact")
		t.check(is_instance_valid(fixture) and not fixture.broken and fixture.get_meta(&"ord_tk_held")==f.get_instance_id(),"the lamp never changed hands")
	await Kit.close(self,m)
