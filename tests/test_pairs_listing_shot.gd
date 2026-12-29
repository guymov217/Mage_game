extends "res://tests/dark_floor_kit.gd"
const ID := "listing_shot"
const ORDER := "metal+illusion"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_four_caps_hold_one_physical_slug_and_one_load() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still","wands":[0,0]})
	await lane(m,6.91,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	# Keep the wand out of the shot and let the exposed torso settle.
	aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
	await Kit.steps(self,60)
	var before := Knockback.body_mass(f)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pin")),"one actual embedded pin"):
			var q: Dictionary = c.changes[notes.pin]
			var unique := [q.p]
			for mark: Dictionary in q.false_pins:
				if mark.p not in unique:
					unique.append(mark.p)
			t.eq(unique.size(),4,"a different part for each false cap")
			t.check(q.piece in m.court.solid.lodged_on(f) and q.piece.part==q.p and q.piece.cast==c.cast_id,"a real steel socket")
			t.check(is_equal_approx(Knockback.body_mass(f),before+Tuning.f("metal.lodge_mass")) and hits.size()==1,"one load and one wound")
			t.check(await until(HZ/2,func():return notes.has("list")),"the real side takes an asymmetric pull")
			pairs_of(m).touch("lightning","bolt",q.at)
			t.check(q.piece.state!=SolidPieces.LODGED and q.false_pins.is_empty() and is_equal_approx(before,Knockback.body_mass(f)),"one discharge clears the whole bluff")
	await Kit.close(self,m)


func test_light_reveals_an_empty_socket_without_shedding_the_weight() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still","wands":[0,0]})
	await lane(m,6.91,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	# Keep the wand out of the shot and let the exposed torso settle.
	aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
	await Kit.steps(self,60)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("fakes",0)==3),"three false sockets"):
			var q: Dictionary = c.changes[notes.pin]
			var mark: Dictionary = q.false_pins[1]
			var mass := Knockback.body_mass(f)
			pairs_of(m).touch("light","bolt",mark.p.to_global(mark.at))
			t.check(q.shown and q.false_pins.is_empty() and q.piece.state==SolidPieces.LODGED,"light removes only the illusion")
			t.check(is_equal_approx(mass,Knockback.body_mass(f)),"only iron affects weight")
	await Kit.close(self,m)


func test_the_bent_slug_drops_before_a_second_target() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.91,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one real projectile"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var before := p.vel
		pairs_of(m).touch("lightning","bolt",p.pos)
		t.check(before.angle_to(p.vel)>0.9 and is_equal_approx(p.mass_kg,0.8),"a real mass turned off the target")
		await Kit.steps(self,HZ)
		t.check(not notes.has("pressure") and not notes.has("fakes"),"no empty contact can plant a bluff")
	await Kit.close(self,m)


func test_a_living_cell_carries_the_weight_and_the_bluff() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pin")),"a surviving cell accepted a pin"):
			var q: Dictionary = c.changes[notes.pin]
			t.check(a.last_spell_id==c.trial_id and q.cell.holds() and q.cell.part==q.p,"the creature owns the receipt")
			pairs_in(d).touch("lightning","bolt",q.at)
			t.check(notes.has("released") and q.cell.gone and q.false_pins.is_empty(),"no loose phantom cell")
	await shut(d)


func test_a_shock_across_a_wall_does_not_strip_a_loaded_field() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.82,5.0)
	var me := m.wizard(0).f
	var d := Vector3.FORWARD
	flue_cover(m.court,me.torso.global_position+d*0.76-UP*0.37,Vector3(1.52,2.11,0.18))
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(await until(HZ,func():return not c.fields.is_empty()),"a paid floor field"):
		var q: Dictionary = c.fields[0]
		var at: Vector3 = q.at+UP*0.19
		t.check(not c.sees(at,at+d*1.51),"interposed stone")
		pairs_of(m).touch("lightning","bolt",at+d*1.51)
		t.check(q in c.fields,"the shock did not cross the wall")
		pairs_of(m).touch("lightning","bolt",at)
		t.check(c.fields.is_empty(),"uncovered lightning clears the metal")
	await Kit.close(self,m)
