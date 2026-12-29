extends "res://tests/parade_kit.gd"
const ID := "warp_weft"
const ORDER := "space+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await mouth_ward(ID,ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await warp_bot()
	await friendly_lens(ID, ORDER)


func test_warning_escape_arcane_and_cover() -> void:
	await mouth_warning(ID,ORDER)

	# Keep the original column lane as a negative control for both hands.
	# The same paid Bolt can open in the clear lane but must never bypass a wall.
	for slot in 2:
		var m := await _pair_match(ID) if slot == 0 else await plain({"book": wide()})
		await lane(m, 5.0 if slot == 0 else 6.0, 2.6)
		var target := m.wizard(1 - slot).f
		var hits := gravity_hits(m, target, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", target.torso.global_position) if slot == 0 else await rival_casts(m, BOOK[ID])
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self, HZ)
			t.check(notes.has("blocked_exit") and not notes.has("opened"), "the original lane refuses the covered opening from seat %d" % slot)
			t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("paid_off") and not notes.has("scaled_lane"), "no strike or stolen movement through cover")
		await Kit.close(self, m)


func test_radial_stride_and_push_share_one_exit() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,5.8,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var hits := gravity_hits(m,f,ORDER)
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("scaled_lane")),"a marked, visible side entry stretched space"):
				await Kit.steps(self,3)
				var mouth: Vector3 = notes.opened
				var axis := (f.torso.global_position-mouth).slide(UP).normalized()
				var tangent := axis.cross(UP)
				t.check(hits.size()==1 and hits[0].h.velocity.normalized().dot(axis)>0.67,"the actual wound comes from the flanking exit")
				t.eq(c.stride(f,axis).length()<1.0,not back,"outward motion follows the drawn direction")
				t.eq(c.stride(f,-axis).length()>1.0,not back,"back toward the mouth")
				t.check(c.stride(f,tangent+UP).is_equal_approx(tangent+UP),"free side step and unchanged height")
				pairs_of(m).touch("size","bolt",mouth)
				t.eq(c.stride(f,axis).length()>1.0,not back,"opposed Size flips the stretch once")
				pairs_of(m).touch("arcane","bolt",mouth)
				t.check(not f.has_meta(&"ord_warp_weft") and notes.has("sealed"),"Arcane releases stride immediately")
		await Kit.close(self,m)


func test_actual_creature_keeps_cross_step_and_flight_speed_inside_a_stretch() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK[ID])
	if t.check(_story_receipt(c, ID, "bolt"), "the paid flanking exit is in the creature room"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("scaled_lane")), "the moving target owns a real stride lease"):
			t.check(marks.scaled_lane == a.get_instance_id() and a.get_meta(&"ord_warp_weft") == c, "the exit owns this creature")
			var mouth: Vector3 = marks.opened
			var axis := (a.pos() - mouth).slide(UP).normalized()
			var side := axis.cross(UP)
			var free := side * 0.78 + UP * 0.51
			for sign_: float in [-1.0, 1.0]:
				var intent := free + axis * 0.59 * sign_
				var warped := a._warp_stride(intent)
				t.check(warped.slide(axis).is_equal_approx(free), "the side step and flight height are independent of the radial step")
				t.eq(absf(warped.dot(axis)) > 0.59, sign_ < 0.0, "toward the exit accelerates and away brakes")
			pairs_in(d).touch("arcane", "bolt", mouth)
			t.check(not a.has_meta(&"ord_warp_weft") and a._warp_stride(free + axis).is_equal_approx(free + axis), "an Arcane seal restores the exact intent")
	await shut(d)
