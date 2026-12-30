extends "res://tests/scrap_draw_kit.gd"
const ID := "pilgrim_iron"
const ORDER := "chaos+metal"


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
	await moving_scrap(ID,ORDER,"alchemy")



func test_generated_bodies_and_tell_rate() -> void:
	scrap_audit(ORDER)


func _flight(case_: String) -> void:
	var m := await duel({"wands":[0,2 if case_=="wand" else 0]})
	await lane(m,8.93,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var bare := case_ in ["fixture","wand","scrap"]
	f.set_armor_pieces([] if bare else ["lorica","manica","greaves"])
	if bare:
		t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"the target wears only a robe")
	var scrap: SolidPieces.Piece
	if case_=="scrap":
		var axis := (f.torso.global_position-me.torso.global_position).slide(UP).normalized()
		var site := foot_of(me)+axis*4.73+axis.cross(UP)*0.63+UP*0.074
		scrap = m.court.solid.spawn({"mat":"metal_needle","school":"metal","size_m":0.14,"pos":site,"vel":Vector3.ZERO})
		scrap.state = SolidPieces.REST
	var gate: Breakable
	if case_=="fixture":
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.38,1.92,0.46)
		var d := (f.torso.global_position-me.torso.global_position).slide(UP).normalized()
		var a := foot_of(me)+d*4.73+d.cross(UP)*0.74
		gate = Breakable.make(m.court,"ac_column","iron",a,0.0,shape,UP*0.96,[],{},false,2.0)
	await Kit.steps(self,4)
	scrap_seed(m,ORDER,"alchemy","bolt",case_=="tell")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		scrap_paid(c,ORDER)
		var notes: Dictionary = c.told
		if t.check(not c._slugs().is_empty(),"one physical body"):
			var p: SolidPieces.Piece = c._slugs().front()
			t.check(p.caster==me and p.cast==c.cast_id and p.school=="chaos","the outer order owns the sweep")
			if case_=="transfer":
				var velocity := p.vel
				p.state = SolidPieces.WAIT_WARD
				c._bend(p,1.0/HZ)
				c.spark(p.pos,0.29)
				t.check(not c.grounded and p.vel==velocity and not notes.has("straight"),"a pending Ward does not spend this bend")
				p.state = SolidPieces.FLY
				p.set_meta(&"catcher_hold",m.wizard(1))
				c.spark(p.pos,0.29)
				c.felt("time",p.pos,0.29,1.0,c.ev.tip)
				t.check(c._slugs().is_empty() and p.in_flight() and p.vel==velocity and not notes.has("rewound"),"a passive old owner after the grip changes")
				c.retire()
				t.check(p.in_flight(),"the old actor never deletes a captured flight")
				p.remove_meta(&"catcher_hold")
			elif case_=="time":
				c.felt("time",p.pos+UP*0.041,0.32,1.0,c.ev.tip)
				await Kit.steps(self,HZ)
				t.check(notes.has("rewound") and not p.in_flight() and hits.is_empty(),"time removes the actual flight")
			elif case_=="spark":
				var velocity := p.vel
				c.spark(p.pos+UP*0.043,0.3)
				t.check(c.grounded and p.vel.is_equal_approx(velocity) and p.in_flight(),"lightning stops attraction without deflecting this Chaos body")
				await Kit.steps(self,HZ)
				t.check(not notes.has("curved"),"no later reacquisition")
			elif case_=="tell":
				t.check(c.hint!="alchemy" and notes.rolled=="alchemy+metal" and c.actor.spec.subject=="alchemy","wrong preview, unchanged paid hand")
			elif t.check(await until(HZ,func():return notes.has("curved")),"a real magnetic turn"):
				var expected := gate.get_instance_id() if case_=="fixture" else f.get_instance_id()
				if case_=="scrap":
					expected = scrap.id
					t.check(notes.get("scrap_turn")==scrap.id and not notes.get("attracted_body",true) and scrap.state==SolidPieces.REST,"fallen metal banked the original shot without pulling a wooden wand")
				elif case_=="wand":
					var wand := m.wizard(1).held_wand()
					t.check(notes.get("attracted_body",false) and is_instance_valid(wand) and wand.holder==f,"the exposed grip is still held")
				t.eq(notes.curved,expected,"nearest permitted attractor")
				if t.check(is_instance_valid(c) and c.trails.has(p.id),"the real shot owns its angle"):
					var q: Dictionary = c.trails[p.id]
					var limit: float = c.cfg.max_rad
					t.check(q.radians>0.0 and q.radians<=limit and q.turn_loss<0.0001,"a bounded nonzero change of heading at constant speed")
					await Kit.steps(self,HZ)
					t.check(q.radians<=limit+0.0001,"no fresh allowance on another frame")
	await Kit.close(self,m)


func test_time_removes_the_original_flight() -> void:
	await _flight("time")


func test_scramble_stops_the_curve_without_a_deflection() -> void:
	await _flight("spark")


func test_a_nearby_gate_steals_the_bend() -> void:
	await _flight("fixture")
	await _flight("scrap")


func test_live_armour_spends_one_angular_allowance() -> void:
	await _flight("plate")
	await _flight("wand")


func test_an_imperfect_trace_does_not_change_the_paid_body() -> void:
	await _flight("tell")


func test_no_bend_ground_or_time_cancel_under_a_claimed_flight() -> void:
	await _flight("transfer")
