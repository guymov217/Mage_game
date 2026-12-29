extends "res://tests/glass_rule_kit.gd"
const ID := "dark_adapt"
const ORDER := "light+shadow"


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
		t.eq(offer.call(),"wall","moving lane")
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
		t.check(await until(HZ*2,func():return notes.get("adapted",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)


func test_paid_adaptation_is_clear_until_facing_a_later_light() -> void:
	var m := await duel()
	await lane(m,5.9,5.0)
	var w := m.wizard(1)
	var f := w.f
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("adapted")),"wide pupils"):
			var eye := f.head.global_position
			var axis := (me.torso.global_position-eye).slide(UP).normalized()
			w.face_yaw = atan2(-axis.x,-axis.z)
			t.check(not pairs_of(m).blinded(f) and m.court.can_read_trace(w,m.wizard(0)),"first needle leaves a clear view")
			pairs_of(m).touch("light","bolt",eye+axis*0.86)
			t.check(marks.has("lifted") and not pairs_of(m).blinded(f) and f.has_meta(&"ord_adapted"),"look away, the puff clears and the pupils linger")
			w.face_yaw = atan2(axis.x,axis.z)
			pairs_of(m).touch("fire","bolt",eye+axis*0.86)
			t.check(pairs_of(m).blinded(f) and marks.get("dazzled",-1)==f.get_instance_id() and not f.has_meta(&"ord_adapted"),"one faced fire spends the mark")
			t.check(is_equal_approx(float(marks.get("duration",0.0)),float(c.cfg.blind_s)*2.0),"one double interval")
			var stamp: float = f.get_meta(&"pair_blind",-1.0)
			await Kit.steps(self,6)
			pairs_of(m).touch("fire","bolt",f.head.global_position+axis*0.84)
			t.eq(f.get_meta(&"pair_blind",-1.0),stamp,"no extension on a second exposure")
	await Kit.close(self,m)


func test_imbued_eye_shield_releases_with_the_coat() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.1,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		t.check(f.has_meta(&"ord_iris_shield") and c.told.get("shield")==f.get_instance_id(),"self protection on the paid coat")
		c.retire()
		t.check(not f.has_meta(&"ord_iris_shield"),"no protection leaks past retirement")
	await Kit.close(self,m)


func test_own_imbue_blocks_the_other_seats_pupil_once() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still", "pairs_both_seats":true})
	await lane(m, 5.7, 5.0)
	var me := m.wizard(0).f
	var coat := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if not windy_paid(coat, ID, "imbue") or not t.check(me.has_meta(&"ord_iris_shield") and me.get_meta(&"ord_iris_shield") == coat, "my paid shield"):
		await Kit.close(self, m)
		return
	var notes: Dictionary = coat.told
	var hits := gravity_hits(m, me, ORDER)
	var rival: CasterInput = m.inputs[1]
	var strokes := rival.strokes_begun
	for protected_: bool in [true, false]:
		# A wand press during the previous Bolt's fire grace is consumed.
		var ready := func() -> bool: return rival.state()=="idle" and rival.can_begin(rival.wand_hand())
		if not t.check(await until(ceili(Tuning.f("casting.fire_grace_s")*HZ)+4,ready),"rival ready to draw a fresh needle"):
			break
		var w := _watch_sweep(pairs_of(m), m.casters[1], me, ID, "bolt")
		var other := await rival_casts(m, BOOK[ID])
		if not t.check(not w.is_empty(), "tracked needle") or not _paid_sweep(w, m.casters[1], other, ID) or not windy_paid(other, ID, "bolt"):
			break
		var trace: Dictionary = other.told
		await Kit.steps(self, 8)
		t.check(w.affected and w.landed and w.struck.has(w.target) and trace.get("pressure") == me.get_instance_id(), "both needles still hit the wearer")
		t.check(notes.has("shed") and not notes.has("returned") and not me.has_meta(&"ord_iris_shield"), "a long hit spends the coat without hitting back")
		t.check((trace.get("adapted") == me.get_instance_id()) != protected_ and me.has_meta(&"ord_adapted") != protected_, "only the second Bolt can prime the eye")
		t.check(not pairs_of(m).blinded(me), "the needle itself leaves a clear view")
	t.eq(rival.strokes_begun-strokes, 2, "two new rival gestures without a retry")
	t.eq(hits.size(), 2, "one real strike per rival gesture")
	await Kit.close(self, m)
