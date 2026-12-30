extends "res://tests/dark_floor_kit.gd"
const ID := "vine_leash"
const ORDER := "metal+nature"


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
		t.eq(offer.call(),"burst","close rush")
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


func _post(m: DuelMatch,f: Fighter, offset := Vector3.BACK*1.94, span := 1.31) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(span,2.49,0.26)
	var b := Breakable.make(m.court,"ac_low_wall","wood",foot_of(f)+offset,0.0,shape,UP*1.24,[],{},false,0.62)
	b.has_chunk_model = false
	return b


func test_iron_does_real_work_toward_the_selected_support() -> void:
	var m := await lab_match(BOOK[ID])
	# Keep the real tethers outside the x=3 column row and leave room for the spring.
	await lane(m,10.40,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var post := _post(m,f,Vector3.FORWARD*1.42,2.58)
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("leashed")),"a lodged body reached the post"):
			var q: Dictionary = c.changes[notes.pin]
			t.check(q.piece.state==SolidPieces.LODGED and q.support.get("wall")==post,"a real slug is linked to our actual support at "+str(post.global_position)+" from "+str(q.at)+" to "+str(q.support.at))
			var start := f.torso.global_position.z
			t.check(await until(HZ,func():return f.torso.global_position.z<start-0.13) and notes.has("reeled"),"the wizard was pulled across the original firing line")
			t.check(c.tied.size()==1,"one available control attempt")
	await Kit.close(self,m)


func test_a_cut_or_fire_breaks_the_vine_but_not_the_slug() -> void:
	for school: String in ["blades","fire"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.91,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		_post(m,f)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("leashed")),"a live tether"):
				var q: Dictionary = c.changes[notes.pin]
				var point: Vector3 = q.at.lerp(q.support.at,0.51)
				pairs_of(m).touch(school,"cut" if school=="blades" else "burn",point)
				t.check(q.slack and notes.get("slack")==("cut" if school=="blades" else "burnt") and q.piece.state==SolidPieces.LODGED,"the vine is severed independently")
				await Kit.steps(self,HZ/3)
				t.check(not notes.has("held") and not notes.has("reeled"),"a severed tether never pulls later")
		await Kit.close(self,m)


func test_lightning_releases_the_weight_and_fixed_end_together() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.88,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	_post(m,f)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("leashed")),"a physically attached tether"):
			var q: Dictionary = c.changes[notes.pin]
			var mass := Knockback.body_mass(f)
			pairs_of(m).touch("lightning","bolt",q.at)
			t.check(q.piece.state!=SolidPieces.LODGED and c.changes.is_empty() and notes.has("knocked_free") and q.slack,"lightning dislodged one real pin")
			t.check(Knockback.body_mass(f)<mass,"the additional load has gone")
	await Kit.close(self,m)


func test_a_broken_support_releases_the_pull() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.40,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var b := _post(m,f,Vector3.FORWARD*1.42,2.58)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("leashed")),"a support is attached"):
			t.check(c.changes[notes.pin].support.get("wall")==b,"the tether seats on the breakable wall at "+str(b.global_position)+" from "+str(c.changes[notes.pin].at)+" to "+str(c.changes[notes.pin].support.at))
			b.away()
			t.check(await until(HZ/3,func():return notes.has("slack")) and not notes.has("held"),"a broken post cannot keep pulling")
	await Kit.close(self,m)


func test_the_original_pin_cannot_be_claimed_or_retired_during_a_catch() -> void:
	# Raise belongs to the lab book. The other seat still draws its own Bolt.
	var m := await lab_match(BOOK.catcher, {"pairs_both_seats":true})
	await lane(m,8.0,5.0)
	var me := m.wizard(0).f
	var rival := m.wizard(1).f
	var spot := foot_of(me).lerp(foot_of(rival),0.23)
	var sentry := await cast_pair(m,BOOK.catcher,"raise",spot)
	if t.check(is_instance_valid(sentry) and sentry.ev.spec.form=="raise" and sentry.ev.mana_after<sentry.ev.mana_before and not sentry.mitts.is_empty(),"real sentry protecting the lane"):
		var state: Dictionary = sentry.told
		var c := await rival_casts(m,BOOK[ID],"bolt")
		if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"the other seat launched a real slug"):
			var marks: Dictionary = c.told
			var p: SolidPieces.Piece = c.thrown[0]
			var first := p.id
			if t.check(await until(HZ,func():return p.has_meta(&"catcher_hold")),"the shoulder mitt took the slug"):
				if is_instance_valid(c):
					c.retire()
					t.check(c.thrown.is_empty(),"the old magnet gave up the captured slug")
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"),"retirement cannot destroy a captured object")
				t.check(await until(HZ,func():return state.get("sent_back",-1)==first),"the original slug flew back")
				t.check(p.caster==me and not marks.has("pin") and not marks.has("leashed"),"no ghost pin from the original caster")
	await Kit.close(self,m)
