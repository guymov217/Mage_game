extends "res://tests/glass_rule_kit.gd"
const ID := "charcoal_dust"
const ORDER := "alchemy+shadow"
const DustLight := preload("res://scripts/duel/pairs/dark_plot.gd")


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
	await moving_lens(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_lens(ID,ORDER)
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
		t.eq(offer.call(),"burst","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("whole",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)


func test_real_dust_is_both_a_blind_and_one_spendable_fuel_charge() -> void:
	for counter: String in ["light","air","exit"]:
		var m := await duel()
		await lane(m,5.9,5.0)
		var f := m.wizard(1).f
		var id := f.get_instance_id()
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ,func():return marks.has("whole") and marks.has("dim")),"one paid bead and a powder blind"):
				var pt: Vector3 = marks.dust
				t.check(DustLight._screened(c,pt,pt+UP*0.31),"powder also masks the fixture")
				t.check(c.veils.has(id) and pairs_of(m).blinded(f) and not marks.has("print"),"stationary cloud at contact")
				if counter=="exit":
					var foot := f.torso.global_position+Vector3.FORWARD*3.8
					foot.y = 0.0
					f.teleport(foot,true)
					await Kit.steps(self,5)
				else:
					pairs_of(m).touch(counter,"bolt",pt)
				t.eq(DustLight._screened(c,pt,pt+UP*0.31),counter=="exit","only walking away leaves a dark cloud")
				t.check(not pairs_of(m).blinded(f),"clear sight by "+counter)
				pairs_of(m).touch("lightning","bolt",pt)
				pairs_of(m).touch("fire","bolt",pt)
				await Kit.steps(self,6)
				t.check(c.clouds.is_empty() and c.blasted.size()<=1,"all fuel spent or dispersed")
				if counter=="light":
					t.check(marks.has("lit") and c.blasted.has(id) and hits.size()==2,"Light clears sight but does not sweep the fuel away")
					t.check(float(c._given[id])<=float(c.budget),"combined impulse stays below one Bolt")
				else:
					t.check(hits.size()==1 and not c.blasted.has(id),"a retreat or a gust avoids all secondary damage")
					t.check(marks.has("ignited")== (counter=="exit"),"only the abandoned cloud can still burn")
		await Kit.close(self,m)


func test_reverse_alchemy_turns_the_airborne_bead_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.2,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"actual bead in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).alchemy_contact(p.pos)
		t.check(p.g>0.0 and c.told.has("deflected") and p.vel.angle_to(v)>0.1,"reverse Alchemy turns the lob")
		v = p.vel
		pairs_of(m).alchemy_contact(p.pos)
		t.check(p.vel.is_equal_approx(v),"no second turn")
	await Kit.close(self,m)


func test_a_replacement_greave_never_inherits_a_dust_stamp() -> void:
	await charcoal_greave(ID, true)
