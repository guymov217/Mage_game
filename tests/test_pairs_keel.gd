extends "res://tests/root_floor_kit.gd"
const ID := "keel"
const ORDER := "metal+levitation"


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


func _lodge(case_: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.84,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,5)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pivot")),"a real wound earns the pivot"):
			var q: Dictionary = c.changes.values().front()
			var piece: SolidPieces.Piece = q.piece
			var kg: float = q.p.mass
			t.check(piece in m.court.solid.lodged_on(f) and piece.part==q.p and q.weight>0.0,"physical steel is attached to the struck part")
			t.check(notes.pivot==q.p.part_name and hits.size()==1,"one entry buys the lift")
			if case_=="gravity":
				c.felt("gravity",q.at,0.4,1.0,c.ev.tip)
				t.check(not q.pivot and notes.has("weighed") and piece.state==SolidPieces.LODGED,"gravity restores weight without losing the slug")
				c.retire()
			elif case_=="lightning":
				c.spark(q.at,0.46)
				t.check(notes.has("knocked_free") and piece.state!=SolidPieces.LODGED,"lightning removes the actual iron")
			elif case_=="retire":
				c.retire()
				c.retire()
			else:
				await Kit.steps(self,HZ*3)
				t.check(notes.has("released") and piece.state!=SolidPieces.LODGED,"one finite swing and fall")
				t.check(hits.size()==(2 if notes.has("landed_steel") else 1),"no fall wound without steel meeting the ground")
				if hits.size()>1:
					t.check(hits[1].part==q.p,"only the bearing limb takes landing damage")
			t.check(is_equal_approx(kg-q.p.mass,q.weight),"load refunded exactly once")
	await Kit.close(self,m)


func test_lodging_pivots_the_wounded_part() -> void:
	await _lodge("fall")


func test_gravity_releases_the_lift_but_not_the_iron() -> void:
	await _lodge("gravity")


func test_lightning_removes_its_keel() -> void:
	await _lodge("lightning")


func test_no_double_refund_on_retirement() -> void:
	await _lodge("retire")


func test_deflecting_the_flying_slug_prevents_the_pivot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.17,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"real flying iron"):
		var p: SolidPieces.Piece = c.thrown.front()
		var notes: Dictionary = c.told
		var axis := p.vel.normalized()
		c.spark(p.pos,0.28)
		t.check(notes.has("bent") and axis.dot(p.vel.normalized())<0.77,"deflection before contact")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("keel"),"no weight or control from a miss")
	await Kit.close(self,m)


func test_the_booted_coat_only_returns_on_the_aggressor() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_an_existing_hold_keeps_the_lodged_weight_but_prevents_a_second_pivot() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.84,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,5)
	var hits := gravity_hits(m,f,ORDER)
	t.check(RuneTrap.claim_control(f,3.18),"another movement effect owns this body")
	var old: float = RuneTrap._cc_until[f.get_instance_id()]
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("keel") and not c.changes.is_empty()),"the steel still reached the target"):
			var q: Dictionary = c.changes.values().front()
			var kg: float = q.p.mass
			await Kit.steps(self,6)
			t.check(hits.size()==1 and q.weight>0.0 and q.piece in m.court.solid.lodged_on(f),"a single physical wound with a real lodged mass")
			t.check(not q.pivot and not notes.has("pivot") and old==RuneTrap._cc_until[f.get_instance_id()],"no second control or refresh")
			c.retire()
			t.check(is_equal_approx(kg-q.p.mass,q.weight) and q.piece.state!=SolidPieces.LODGED,"releasing a non-pivoting lodgement still removes its weight")
	await Kit.close(self,m)
