extends "res://tests/ice_lottery_kit.gd"
const ID := "prism_core"
const ORDER := "ice+chaos"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


# The default ice+light card supplies a mirror wall and a beacon.
# Their authored response is a real blind and shove, with no injury.
func _form(id: String, form: String) -> void:
	if id!=ID or form not in ["wall","raise"]:
		await super(id,form)
		return
	var m := await lab_match(BOOK[ID],{"seed":frost_seed(ORDER,"light")})
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var home := pairs_of(m)
	var w := _watch_sweep(home,m.casters[0],f,ID,form)
	var spot := foot_of(f)-Vector3.RIGHT*1.1
	var c := await cast_pair(m,BOOK[ID],form,spot,0.23)
	if _paid_sweep(w,m.casters[0],c,ID+" "+form) and windy_paid(c,ID,form):
		paid_frost(c,ORDER)
		var notes: Dictionary = c.told
		var mirrors: Node = c.actor
		t.check(c.settled=="ice+light" and not mirrors.walls.is_empty() and not home.blinded(f),"real unlit mirror before the pulse")
		if t.check(await until(3*HZ,func():return w.affected and home.blinded(f)),"the paid mirror reaches the enemy"):
			var span := float(notes.get("blinded",{}).get("secs",0.0))
			t.check(notes.has("flash") and notes.get("paid_off")==f and notes.get("pressure")==f.get_instance_id()
				and span>0.0 and mirrors.masks.any(func(q):return q.f==f and q.until>mirrors.age and is_equal_approx(q.span,span))
				and f.alive and not home.blinded(me),"only this wizard wears the live blind")
			var fastest := 0.0
			for i in 20:
				fastest = maxf(fastest,f.torso.linear_velocity.length())
				await Kit.steps(self,1)
			t.check(fastest>0.7 and not w.landed and w.struck.is_empty() and _voxels(f)==w.before and _open_cells(f)==w.opened,
				"the flash shoves without inventing a puncture")
			print("PRISM_LIGHT ",form," target=",w.target," span=",span," mps=",fastest," cells=",w.before-_voxels(f))
	await Kit.close(self,m)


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
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_only_named_installed_ice_orders() -> void:
	verify_frost_pool(ORDER)


func test_the_core_corrects_a_false_hint_in_flight() -> void:
	var m := await lab_match(BOOK[ID],{"seed":frost_seed(ORDER,"alchemy",true)})
	await lane(m,8.15,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_frost(c,ORDER)
		var notes: Dictionary = c.told
		var spot: Vector3 = c.ev.lock_point
		t.check(not c.fixed and c.hint!="alchemy" and c.settled=="ice+alchemy","a false initial hue")
		if t.check(await until(HZ*2,func():return notes.has("exposed") and not hits.is_empty()),"clear signal then real contact"):
			t.check(notes.exposed=="alchemy" and notes.core_at.distance_to(spot)<=Tuning.f("combo.chaos.core_clear_m")+0.01,"the short range signal is reliable")
			# Sight Glass pays after the material queue accepts this exact limb.
			t.check(await until(HZ/2,func():return notes.get("contact")==hits[0].part and notes.get("paid_off")==f),
				"the named shard's accepted surface")
			t.check(hits[0].part.fighter==f and hits[0].h.momentum()>0.0 and notes.get("pressure")==f.get_instance_id(),"the named actor strikes the intended wizard")
	await Kit.close(self,m)


func test_time_exposes_without_destroying_the_shard() -> void:
	var m := await lab_match(BOOK[ID],{"seed":frost_seed(ORDER,"alchemy",true)})
	await lane(m,7.81,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"native ice in flight"):
		var q: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",q.pos)
		t.check(notes.get("time_fixed")=="alchemy" and q.in_flight() and q.school=="ice","early true colour and surviving body")
		t.check(await until(HZ*2,func():return not hits.is_empty()),"Time reveals and the shard still bites")
	await Kit.close(self,m)


func test_fire_melts_the_exposed_needle() -> void:
	await thaw_in_flight(ORDER,ID,"alchemy","melted")
