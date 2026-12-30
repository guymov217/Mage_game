extends "res://tests/dark_floor_kit.gd"
const ID := "silvering"
const ORDER := "alchemy+light"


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
	await _live_clasp(ID,true)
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
		t.eq(offer.call(),"rune","ground crossing")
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


func test_the_same_real_silver_piece_remains_reflective_until_sound_breaks_it() -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("piece")),"the paid bead transmuted its actual contact"):
			var q: Dictionary = c.skin.plates.front()
			t.check(hits.size()==1 and hits[0].part==q.anchor and hits[0].h.kind=="blunt","one piece, one small blunt wound")
			await Kit.steps(self,HZ+5)
			var ray: Dictionary = c.find_path(c,q.at+q.n,q.at-q.n)
			t.check(not q.cold and not ray.is_empty() and ray.bank,"Silvering has no tarnish deadline")
			t.check(c.find_path(c,q.at+q.n,q.at-q.n,true).is_empty(),"a mirror never consumes a flash")
			c.felt("sound",q.at+q.n*0.24,0.48,1.0,q.at)
			t.check(notes.has("chipped") and c.skin.plates.is_empty(),"real sound breaks the facet")
	await Kit.close(self,m)


func test_shadow_before_contact_prevents_glare_but_leaves_the_brittle_coating() -> void:
	var m := await duel()
	await lane(m,7.14,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		c.felt("shadow",f.torso.global_position,1.72,1.0,f.torso.global_position)
		t.check(await until(HZ*2,func():return notes.has("piece")),"one paid contact")
		t.check(notes.has("dim") and not notes.has("flash") and not pairs_of(m).blinded(f),"no glare behind the shade")
		if t.check(not c.skin.plates.is_empty(),"still silver"):
			var q: Dictionary = c.skin.plates.front()
			c.unmake(q.at+q.n*0.15,0.32)
			t.check(c.skin.plates.is_empty() and notes.has("undone"),"a reversed bead strips the mirror")
	await Kit.close(self,m)


func test_facing_the_direct_flash_has_a_real_cost_and_leaves_aim_alone() -> void:
	var m := await duel()
	await lane(m,6.34,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var pitch: float = m.inputs[1].cam.pitch
		t.check(await until(HZ*2,func():return notes.has("gleam")),"contact flash")
		t.check(notes.get("flash")==f and pairs_of(m).blinded(f) and not pairs_of(m).blinded(m.wizard(0).f),"only the rival facing the bead")
		t.check(is_equal_approx(m.inputs[1].cam.pitch,pitch),"the flash never moved the camera")
		await Kit.steps(self,HZ)
		t.check(not pairs_of(m).blinded(f),"the mirror stays after the eye clears")
	await Kit.close(self,m)


func test_a_real_incoming_ray_uses_the_optical_lookup_and_the_sender_stays_in_danger() -> void:
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,6.7,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(not c.skin.plates.is_empty(),"physical mirror shield"):
		var q: Dictionary = c.skin.plates[0]
		# As in the Tamer rival test, the lab opens extra forms on seat zero only.
		m.casters[1].forms_allowed = Pairs.forms_of(BOOK.glance).duplicate()
		var ray := await rival_casts(m,BOOK.glance,"raise")
		if windy_paid(ray,"glance","raise") and t.check(ray.source==f and is_instance_valid(c) and c.coat>0.0,"an opposing optical caster and a live shield"):
			var pt: Vector3 = q.at
			var a := f.torso.global_position
			var n := pt.direction_to(a)
			q.ln = q.anchor.global_basis.inverse()*n
			var b := pt-n*0.09
			var hits := gravity_hits(m,f,"light+alchemy")
			var lens: Dictionary = preload("res://scripts/duel/pairs/lens_sink.gd").nearest(ray,a,b)
			if t.check(not lens.is_empty() and lens.cast==c,"finite segment reaches the shield"):
				c.consume_path(ray,lens)
				t.check(c.coat<=0.0 and c.skin.plates.is_empty(),"one reflection spends the shield")
				t.check(await until(HZ/2,func():return not hits.is_empty()),"real hit on the sender")
				t.check(hits.size()==1 and hits[0].h.caster_id==f.slot,"bounded return attributed to the incoming ray")
	await Kit.close(self,m)


func test_silvering_without_a_dark_array_can_probe_and_then_spend_one_real_moon() -> void:
	# The lab binds one pair at a time. Four symbols leave only the first active.
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,7.2,5.0)
	var f := m.wizard(1).f
	var ray := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(ray,ID,"imbue"):
		var picker := m.court.get_node("SchoolPicker")
		picker.set("_choices",BOOK.blind_moon.duplicate())
		picker.call("_apply")
		t.check(m.casters[0].symbols==BOOK.blind_moon and "bolt" in m.casters[0].forms_allowed,"the moon pair is open on the same desk")
		var moon := await cast_pair(m,BOOK.blind_moon,"bolt",f.torso.global_position)
		if windy_paid(moon,"blind_moon","bolt"):
			var notes: Dictionary = moon.told
			if t.check(await until(HZ*2,func():return notes.has("parked")) and is_instance_valid(ray) and not moon.gates.is_empty(),"both paid optics coexist"):
				var q: Dictionary = moon.gates.front()
				var at: Vector3 = q.at
				var axis: Vector3 = ray.ev.tip.direction_to(at)
				var from: Vector3 = at-axis*2.42
				var probe := preload("res://scripts/duel/pairs/burning_ray.gd")._shadow(ray,from,at,false)
				t.check(probe.at.is_finite() and not notes.has("swallowed"),"testing the segment spends no blocker")
				ray.skin.bank(ray,ray,from,-axis,axis,1.0)
				t.check(notes.get("swallowed")==q.id and ray.told.get("bank",Vector3.INF).distance_to(probe.at)<0.02,"only the selected moon consumes the banked light")
	await Kit.close(self,m)
