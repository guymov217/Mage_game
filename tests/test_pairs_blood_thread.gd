extends "res://tests/root_floor_kit.gd"
const ID := "blood_thread"
const ORDER := "metal+blood"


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


func _pin(case_: String) -> void:
	var m := await lab_match(BOOK[ID])
	# Negative controls require a clear radius around the struck pin.
	var isolated := case_ in ["mass","distance"]
	await lane(m,6.91,2.6 if isolated else 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("stitched")),"real lodge against bare skin"):
			var q: Dictionary = c.changes.values().front()
			var p: VoxelPart = q.p
			t.check(hits.size()==1 and hits.front().part==p and q.piece in m.court.solid.lodged_on(f),"thread on the physical struck limb")
			var rate := p.bleed
			t.check(rate>0.0 and p.get_meta(&"ord_blood_thread")==c,"one visible wound")
			if isolated:
				var base := float(c.thread_flow(p,rate))
				t.check(is_equal_approx(base,rate) and not q.line_end.is_finite(),"isolated wound before offering iron")
				if q.line_end.is_finite():
					print("THREAD unexpected iron ",case_," pin=",q.at," other=",q.line_end)
			var anchor := m.court.solid.spawn({"mat":"metal_ingot","school":"metal","size_m":0.23,"mass_kg":1.22,
				"kind":"blunt","caster":f,"pos":q.at+Vector3.RIGHT*0.86,"vel":Vector3.ZERO,"can_sever":false})
			anchor.state = SolidPieces.REST
			anchor.ground = true
			var near := float(c.thread_flow(p,rate))
			t.check(near>rate and near<=rate*Tuning.f("combo.blood_thread.bleed_mult"),"only a bounded percentage of this wound")
			if isolated:
				t.check(q.line_end.is_equal_approx(anchor.pos),"strand selects the supplied iron")
			match case_:
				"distance":
					anchor.pos += Vector3.RIGHT*1.2
					var far := float(c.thread_flow(p,rate))
					t.check(far>rate and far<near,"run out of the strongest pull")
					anchor.pos += Vector3.RIGHT*7.0
					t.check(is_equal_approx(c.thread_flow(p,rate),rate) and not q.line_end.is_finite(),"a prop beyond reach gives no line or extra drain")
				"mass":
					anchor.mass_kg = Tuning.f("combo.blood_thread.min_iron_kg")*0.4
					t.check(is_equal_approx(c.thread_flow(p,rate),rate),"dust is not a magnet")
					anchor.mass_kg = 2.41
					anchor.school = "earth"
					anchor.mat = "stone"
					t.check(is_equal_approx(c.thread_flow(p,rate),rate),"a heavy rock still is not iron")
				"clot":
					var total := p.bleed_step(0.0,0.016,0.6,0.31,0.09)
					t.check(is_equal_approx(total,near+p.artery) and is_equal_approx(p.bleed,rate),"one real tick leaves the base intact")
					c.spark(q.at,0.69)
					p.bleed_step(0.0,0.016,0.6,0.31,0.09)
					t.check(p.bleed<rate and not p.has_meta(&"ord_blood_thread"),"clot resumes on extraction")
				"life":
					c.felt("life",q.at,0.38,1.0,q.at)
					t.check(p.bleed==0.0 and p.artery==0.0 and not p.has_meta(&"ord_blood_thread") and q.piece not in m.court.solid.lodged_on(f),"a stitch closes only that wound")
				"other":
					p.set_meta(&"blood_finger",c)
					t.eq(c.thread_flow(p,rate),0.0,"no stacking with a finger")
					p.remove_meta(&"blood_finger")
					t.check(c.thread_flow(p,rate)>rate,"a fresh claim can resume while still open")
				"friend":
					for body: Fighter in [f,m.wizard(0).f]:
						body.set_meta(&"duel_side",0)
						body.set_meta(&"duel_players",4)
					t.eq(c.thread_flow(p,rate),0.0,"an ally cannot be drained")
					await Kit.steps(self,3)
					t.check(not p.has_meta(&"ord_blood_thread"),"foe became a friend and shed the pin")
	await Kit.close(self,m)


func test_line_fades_before_it_breaks() -> void:
	await _pin("distance")


func test_neither_iron_dust_nor_a_boulder() -> void:
	await _pin("mass")


func test_real_flow_and_lightning_extraction() -> void:
	await _pin("clot")


func test_local_care_pulls_out_the_needle() -> void:
	await _pin("life")


func test_other_clot_effect_cannot_stack() -> void:
	await _pin("other")


func test_ally_transfer_ends_the_thread() -> void:
	await _pin("friend")
