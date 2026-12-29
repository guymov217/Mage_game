extends "res://tests/edge_lottery_kit.gd"
const ID := "whistling_draw"
const ORDER := "chaos+blades"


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
	await blade_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"a real Bolt is waiting"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"actual motion at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			var serial: int = c.cast_id
			var cap: float = c.budget
			t.check(c.card_id=="earth" and c.ticket.tickets.size()==1,"real Flint draw")
			t.check(await until(HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			var seen := {}
			var spent := 0.0
			for receipt: Dictionary in hits:
				var h: HitEvent = receipt.h
				var limb: VoxelPart = receipt.part
				var mark := "crater" if h.kind=="blunt" else "skim"
				t.check(h.kind in ["blunt","cut"] and not seen.has(mark) and h.caster_id==0
						and int(h.get_meta(&"blade_draw",-1))==serial and h.get_meta(&"native_edge","")=="earth+blades"
						and is_instance_valid(limb) and limb.fighter==f and limb==notes.get(mark)
						and h.point.is_finite() and h.momentum()>0.0, "separate contacts on the struck moving limb")
				seen[mark] = true
				spent += h.momentum()
			t.check(notes.get("pressure")==f.get_instance_id() and seen.has("crater")
					and seen.has("skim")==notes.has("skim") and spent>0.0 and spent<=cap+0.001,
					"one nodule and its actual low chip share the paid bolt: "+str([seen,spent,cap,notes.keys()]))
	await Kit.close(self,m)


func test_seed_stability_weight_and_all_outcomes() -> void:
	audit_blade(ORDER)


func test_heavier_rolls_have_lower_pitch() -> void:
	var whistle := preload("res://scripts/duel/pairs/whistling_draw.gd")
	var light := whistle.pitch_for(8.0)
	var medium := whistle.pitch_for(30.0)
	var heavy := whistle.pitch_for(57.0)
	t.check(light>medium and medium>heavy and heavy>0.0,"a lighter body sounds higher")
	t.check("animation" not in BladePool.pool(Pairs.table(),"bolt",true,false),"no free prop")
	t.check("chaos" not in Tuning.arr("combo.chaos.blades_pool"),"never roll recursively")


func test_stone_blunts_the_contact_instead_of_bending_the_body() -> void:
	await blade_counter(ID,ORDER,"blades","edge_dulled")


func test_windup_warns_before_the_first_real_cut() -> void:
	var m := await lab_match(BOOK[ID],{"seed":blade_seed(ORDER,"blades")})
	await lane(m,7.84,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_blade(c,ORDER)
		var budget: float = c.budget
		var notes: Dictionary = c.told
		t.check(notes.has("roll_pitch") and notes.voices.size()==1 and hits.is_empty(),"warning before contact")
		t.check(is_equal_approx(c.boost,maxf(Tuning.f("chaos.power"),Tuning.f("combo.double_power"))),"larger gain only")
		if t.check(await until(HZ*2,func():return notes.has("recut")),"real orbit returns to the limb"):
			await Kit.steps(self,HZ)
			var used := 0.0
			for hit: Dictionary in hits:
				t.check(hit.part==notes.orbit and not hit.h.can_sever and hit.h.has_meta(&"bone_safe"),"only shallow returns on the original limb")
				used += hit.h.momentum()
			t.check(hits.size()>=2 and used<=budget+0.001,"one shared budget")
	await Kit.close(self,m)


func test_a_chord_without_extra_deliveries() -> void:
	var m := await lab_match(BOOK[ID],{"seed":blade_seed(ORDER,"blades",false,"burst")})
	await lane(m,3.7,5.0)
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var v: Array = c.told.voices
		t.check(v.size()==3 and v[0]<v[1] and v[1]<v[2] and c.plays.size()==1,"three warnings for one native fan")
	await Kit.close(self,m)


func test_time_erases_the_paid_cut() -> void:
	var m := await lab_match(BOOK[ID],{"seed":blade_seed(ORDER,"blades")})
	await lane(m,8.18,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"moving cluster"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("time","bolt",p.pos)
		await Kit.steps(self,HZ*2)
		t.check(marks.has("rewound") and not p.in_flight() and hits.is_empty(),"no cut after the rewind")
	await Kit.close(self,m)
