extends "res://tests/dark_floor_kit.gd"
const ID := "iron_mite"
const ORDER := "metal+beasts"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_real_plate_is_holed_progressively_and_replacement_is_safe() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.46,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica"])
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("mite")),"a shell hatches on the original plate"):
			var q: Dictionary = c.changes[notes.mite.get_instance_id()]
			if t.check(not q.ad.is_empty(),"the insect attached to metal"):
				var before := int(q.ad.alive)
				t.check(await until(HZ,func():return int(notes.get("chewed",0))>=2),"the opening widens on successive bites")
				t.check(int(q.ad.alive)<=before-2 and not notes.has("nipped"),"real armour cells fall away before the flesh is touched")
				f.set_armor_pieces([])
				f.set_armor_pieces(["lorica","manica"])
				await Kit.steps(self,4)
				t.check(notes.has("released") and q.piece.state!=SolidPieces.LODGED,"a matching replacement is a different object")
	await Kit.close(self,m)


func test_insect_and_physical_slug_have_different_counters() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.01,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,4)
	var before := Knockback.body_mass(f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("mite")),"the wound holds a visible beetle"):
			var q: Dictionary = c.changes[notes.mite.get_instance_id()]
			var insect: CharacterBody3D = q.bug
			t.check(q.piece in m.court.solid.lodged_on(f) and q.piece.part==q.p and q.piece.owner_id==c.get_instance_id(),"the paid projectile owns the socket")
			t.check(is_equal_approx(Knockback.body_mass(f),before+Tuning.f("metal.lodge_mass")),"one real iron load")
			pairs_of(m).touch("psychic","bolt",insect.global_position)
			t.check(not insect.has_meta(&"raised_by") and q.piece.state==SolidPieces.LODGED and not notes.has("nipped"),"psychic stops the mouth and leaves the slug")
			pairs_of(m).touch("lightning","bolt",q.at)
			t.check(q.piece.state!=SolidPieces.LODGED and is_equal_approx(Knockback.body_mass(f),before),"lightning dislodges the metal")
	await Kit.close(self,m)


func test_real_bare_skin_takes_a_small_delayed_bite() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("nipped")),"a bare socket receives one delayed bite"):
			await Kit.steps(self,4)
			t.check(hits.size()>=2 and notes.nipped==notes.mite and not notes.has("chewed"),"the mouth works on the actual bitten part")
			await Kit.steps(self,HZ*2)
			t.check(notes.has("released") and hits.size()<=3,"no more than two nips per paid strike")
	await Kit.close(self,m)


func test_lightning_bends_a_live_slug_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.98,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one flying slug"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var notes: Dictionary = c.told
		pairs_of(m).touch("lightning","bolt",p.pos)
		t.check(is_equal_approx(p.mass_kg,0.8) and p.vel.angle_to(before)>0.89,"steel keeps its weight on the bent path")
		await Kit.steps(self,HZ)
		t.check(not notes.has("weight") and not notes.has("mite"),"no hatching on a miss")
	await Kit.close(self,m)


func test_the_paid_toad_cell_carries_a_real_summon() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var before: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("mite")),"a surviving cell holds the insect"):
			var q: Dictionary = c.changes[notes.mite.get_instance_id()]
			t.check(a.last_spell_id==c.trial_id and a.visual.cell_count()<before and q.cell.holds(),"the matching trial actually cut flesh")
			t.check(q.bug.has_meta(&"raised_by") and q.bug.global_position.distance_to(q.cell.at())<0.2,"the shell rides that cell")
			pairs_in(d).touch("lightning","bolt",q.at)
			t.check(notes.has("released"),"the counter clears the creature anchor")
	await shut(d)
