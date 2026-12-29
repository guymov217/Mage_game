extends "res://tests/dark_floor_kit.gd"
const ID := "gravepost"
const ORDER := "necromancy+arcane"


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


func test_paid_foot_resists_the_next_throw_then_space_opens_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.07,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("anchored")),"the paid point catches a real foot"):
			t.check(notes.get("bone_receipt")==f.get_instance_id() and f.has_meta(&"ord_gravepost"),"one confirmed wound and a live brace")
			t.check(not RuneTrap.claim_control(f,0.1),"the hand paid for control")
			var kn := m.court.knock
			var before := kn.record.size()
			Knockback.push_only(f,480.0,Vector3.BACK,f.torso.global_position,"telekinesis")
			if t.check(kn.record.size()>before,"even the anchored body rocks"):
				var row: Dictionary = kn.record.back()
				t.check(row.f==f and float(row.dv)>0.0 and row.tier==Knockback.ROCK and not kn.gripped(f),"a small real shove, no flight or telekinetic hold")
				t.check(float(row.dv)<=Tuning.f("combo.anchored.max_shove_m")/Tuning.f("combo.anchored.brake_s")+0.001,"capped recoil")
			pairs_of(m).touch("space","bolt",f.torso.global_position)
			t.check(not f.has_meta(&"ord_gravepost") and c.pinned.is_empty() and notes.has("released"),"space frees exactly this foot")
	await Kit.close(self,m)


func test_paid_guard_is_stationary_but_rocks_then_breaks() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.43
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var p := cold_arm(m,at+Vector3.BACK*0.92)
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("risen")),"a real remain buys a guard"):
			var g: Node3D = c.guards[0]
			t.check(p.has_meta(&"ossuary_spent") and g.has_meta(&"raised_by"),"one bone and one summon")
			await Kit.steps(self,HZ/2)
			var start := g.global_position
			pairs_of(m).touch("air","burst",start+UP+Vector3.LEFT*0.38)
			await Kit.steps(self,HZ/5)
			var travelled := start.distance_to(g.global_position)
			t.check(travelled>0.006 and travelled<=Tuning.f("combo.anchored.max_shove_m")+0.01,"the post moves, never beyond its anchor")
			pairs_of(m).touch("space","bolt",g.global_position+UP)
			t.check(notes.has("unbound") and not g.lead.fixed,"space breaks the brace, leaving real bone")
			var freed := g.global_position
			pairs_of(m).touch("air","burst",freed+UP+Vector3.LEFT*0.38)
			await Kit.steps(self,HZ/5)
			t.check(freed.distance_to(g.global_position)>travelled,"the same gust displaces the unbound frame farther")
			pairs_of(m).touch("life","bolt",g.global_position+UP)
			t.check(c.guards.is_empty() and not g.has_meta(&"raised_by") and notes.has("dust"),"life frees the summon slot")
	await Kit.close(self,m)


func test_retiring_one_paid_coat_forgets_only_its_own_lease() -> void:
	# Imbue belongs to the school lesson. The ordinary duel admits only six endings.
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	var pen: Caster = m.casters[0]
	t.check(pen.form_allowed("imbue") and pen.symbols==BOOK[ID],"the selected pair admits this coat")
	await lane(m,4.1,5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		t.check(c.ev==pen.last_event and c.ev.caster==pen.wizard and c.ev.get_meta(&"unique_pair",-1)==c.cast_id,"the paid caster owns this lease")
		t.check(me.has_meta(&"ord_gravepost") and c.coat>0.0,"the braced caster is the beneficiary")
		c.retire()
		t.check(not me.has_meta(&"ord_gravepost"),"the lease cannot outlive this coat")
	await Kit.close(self,m)


func test_summon_cap_does_not_spend_the_loose_arm() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	for i: int in Tuning.i("duel.max_summons"):
		var slot := Node.new()
		m.court.add_child(slot)
		slot.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.25
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var p := cold_arm(m,at+Vector3.BACK*0.95)
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("full")) and not p.has_meta(&"ossuary_spent"),"the post leaves its bone for a later spell")
	await Kit.close(self,m)
