extends "res://tests/drop_draw_kit.gd"
const ID := "flip_drop"
const ORDER := "gravity+levitation"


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
	await terrain_offer(ORDER,"rune")


func test_warn_then_step_or_roof() -> void:
	await gravity_warning(ID,ORDER)


func _press(mode: String) -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var w := m.wizard(1)
	var f := w.f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	if mode=="ally":
		for actor: Fighter in [m.wizard(0).f,f]:
			actor.set_meta(&"duel_side",0)
			actor.set_meta(&"duel_players",4)
	elif mode=="crouch":
		w._stance["crouch"] = true
		await Kit.steps(self,HZ/3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one darkening shoulder mark"):
		var q: Dictionary = c.marks.front()
		var notes: Dictionary = c.told
		var cap := minf(Tuning.f("combo.max_push"),float(c.home.room.limits().dv_mps))
		if mode=="pin":
			c.felt("gravity",q.at+UP*0.52,0.71,1.0,c.ev.tip)
		elif mode=="crouch":
			t.check(c.low(f),"a real crouch shortens the lever")
		var art := []
		c.paint(art)
		t.check(art.size()>90 and hits.is_empty(),"clear tell before contact")
		if mode=="ally":
			await Kit.steps(self,HZ*2)
			t.check(hits.is_empty() and not notes.has("pressed") and not notes.has("lever"),"no friendly control")
		elif t.check(await until(HZ*2,func():return notes.has("pressed")),"paid contact resolves against a real body"):
			t.check(hits.size()==1 and hits[0].h.get_meta(&"bone_safe",false),"one bone-safe downward impact")
			await Kit.steps(self,HZ/3)
			if mode=="roll":
				t.check(notes.has("flip") and float(notes.get("lever",0.0))>0.0 and float(notes.lever)<=cap+0.001,"the legs receive a real bounded couple")
				t.check(float(notes.get("turn_rad",0.0))>0.025 and hits.size()==1,"body rotates without another scripted wound")
			else:
				t.check(notes.has("low" if mode=="crouch" else "feet_down") and not notes.has("flip") and not notes.has("lever"),"downward contact without the lift")
	await Kit.close(self,m)


func test_real_shin_lever_and_one_paid_strike() -> void:
	await _press("roll")


func test_low_pose_turns_the_flip_into_a_short_press() -> void:
	await _press("crouch")


func test_gravity_pins_the_legs_but_not_the_shoulders() -> void:
	await _press("pin")


func test_a_friend_can_walk_through_the_mark() -> void:
	await _press("ally")


func test_chaos_first_actually_sends_carousel_from_above() -> void:
	await drop_match("falling_lot","chaos+gravity","levitation","land")
	await drop_match("falling_lot","chaos+gravity","levitation","step")


func test_gravity_first_can_roll_the_native_leg_press() -> void:
	await drop_match("last_colour","gravity+chaos","levitation","land")


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
