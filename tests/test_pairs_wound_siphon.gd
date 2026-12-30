extends "res://tests/root_floor_kit.gd"
const ID := "wound_siphon"
const ORDER := "space+blood"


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


func _pour(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.43,5.0)
	var f := m.wizard(1).f
	var p := f.torso
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",p.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(notes.has("exit") and hits.is_empty() and c.sent==0.0,"announced, no blood collected yet"):
			var gate: Vector3 = notes.exit
			if case_=="cancel":
				c.arcane(gate,0.43)
				await Kit.steps(self,HZ)
				t.check(notes.has("sealed") and hits.is_empty() and not notes.has("poured"),"Arcane closes the mouth before contact")
			else:
				if case_!="nick":
					p.bleed = 1.13
					f.head.bleed = 0.37
				var before := f.blood
				if t.check(await until(2*HZ,func():return notes.has("poured")),"real blood reached the caster-side floor"):
					var out: Vector3 = c.outlet
					var actual: float = c.sent
					t.check(actual>0.0 and actual<=before-f.blood+0.0001,"delivered volume cannot exceed measured loss")
					t.check(c.wet_at(out) and out.distance_to(gate)>1.28 and hits.size()==1,"one impact and a distinct real outlet")
					t.check(hits[0].h.get_meta(&"exit_point")==gate and hits[0].part==p,"pressure comes out of the ring at the worst visible wound")
					if case_=="nick":
						t.check(notes.has("nick"),"healthy skin must be cut first")
					else:
						t.check(notes.drain==p.get_instance_id() and p.has_meta(&"blood_finger") and not f.head.has_meta(&"blood_finger"),"only the stronger wound is tapped")
					if case_=="life":
						c.felt("life",p.global_position,0.46,1.0,gate)
						t.check(notes.has("sealed_wound") and not p.has_meta(&"blood_finger"),"life wins the limb")
						await Kit.steps(self,14)
						t.check(is_equal_approx(actual,c.sent),"closed wound stops paying")
					elif case_=="replace":
						t.check(preload("res://scripts/duel/pairs/life_suture.gd").close(p),"the tapped wound was treated")
						p.open_wound(Vector3.ZERO,UP,true,1.35)
						var remaining := f.blood
						await Kit.steps(self,10)
						t.check(p.artery>0.0 and f.blood<remaining,"the new injury still bleeds")
						t.check(not p.has_meta(&"blood_finger") and c.links.is_empty() and is_equal_approx(c.sent,actual),"a new cut never funds the old gate")
					elif case_=="freeze":
						c.cold(out,0.42)
						t.check(notes.has("frozen") and not c.wet_at(out) and not c.ice.cells.is_empty(),"real wet tiles become ice")
					elif case_=="charge":
						c.conduct(out,0.41,0)
						t.check(notes.has("conducted") and not c.pool.arc.is_empty(),"a real wet network conducts")
					elif case_=="escape":
						f.teleport(foot_of(f)+Vector3.RIGHT*2.32,true)
						await Kit.steps(self,15)
						t.check(not p.has_meta(&"blood_finger") and is_equal_approx(actual,c.sent),"leave the outlet's reach to break the drain")
					c.retire()
					t.check(not p.has_meta(&"blood_finger") and not c.wet_at(out),"cut and floor claims released")
	await Kit.close(self,m)


func test_life_closes_the_tapped_wound() -> void:
	await _pour("life")


func test_arcane_preempts_the_cut() -> void:
	await _pour("cancel")


func test_uninjured_target_requires_real_tissue_loss() -> void:
	await _pour("nick")


func test_conduct_through_the_measured_spill() -> void:
	await _pour("charge")


func test_freeze_the_poured_cells() -> void:
	await _pour("freeze")


func test_break_the_tether_by_leaving() -> void:
	await _pour("escape")


func test_a_new_cut_on_the_same_limb_cannot_keep_funding_a_siphon() -> void:
	await _pour("replace")
