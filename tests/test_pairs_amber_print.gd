extends "res://tests/root_floor_kit.gd"
const ID := "amber_print"
const ORDER := "time+light"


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


func _print_case(task: String) -> void:
	const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("revealed") and not hits.is_empty()),"the same real rival is visible"):
			t.check(Reveal.marked(f) and c.clockwork.speed(f)<1.0 and not f.has_meta(&"stale_viewer"),"reveal and slow, no extra blind or visual delay")
			var frame: Dictionary = c.faces[0]
			var old: Vector3 = frame.at
			t.check(frame.parts.size()>2 and frame.f==f.get_instance_id(),"actual rig silhouette")
			match task:
				"move":
					f.teleport(foot_of(f)+Vector3.BACK*1.25,true)
					await Kit.steps(self,5)
					t.check(frame.at==old and f.torso.global_position.distance_to(old)>0.7,"fixed exposure")
				"shadow":
					c.felt("shadow",old,0.34,1.0,c.ev.tip)
					t.check(not Reveal.marked(f) and c.faces.is_empty() and c.clockwork.rate(old)<1.0,"dim only the print")
				"chaos":
					c.felt("chaos",old,0.32,1.0,c.ev.tip)
					t.check(not Reveal.marked(f) and c.faces.is_empty() and c.clockwork.rate(old)==1.0,"both released")
				"retire":
					c.retire()
					t.check(c.faces.is_empty() and not Reveal.marked(f),"retired")
				"other":
					Reveal.mark(m.court,f)
					c.retire()
					t.check(Reveal.marked(f),"another live reveal still owns its mark")
					Reveal.clear(m.court,f)
			await Kit.steps(self,2*HZ)
			t.check(hits.size()==1 and not Reveal.marked(f),"no extra wounds or lingering reveal")
	await Kit.close(self,m)


func test_move_away_from_silhouette() -> void:
	await _print_case("move")


func test_shade_only_removes_photo() -> void:
	await _print_case("shadow")


func test_chaos_removes_both() -> void:
	await _print_case("chaos")


func test_share_reveal_ownership() -> void:
	await _print_case("other")


func test_retire_removes_photo() -> void:
	await _print_case("retire")


func test_photo_expires_with_clock() -> void:
	await _print_case("expiry")
