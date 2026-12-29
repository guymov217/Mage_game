extends "res://tests/aperture_kit.gd"
const ID := "pitchglass"
const ORDER := "size+sound"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func _pane(m: DuelMatch, a: Vector3, side: float) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size=Vector3(0.13,side,side*0.42)
	return Breakable.make(m.court,"ac_low_wall","glass",a,0.0,shape,Vector3.ZERO,[],{},false)


func test_matching_pitch_alone_removes_a_brittle_target() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,8.43,5.0)
		var f := m.wizard(1).f
		var at := f.torso.global_position-Vector3.RIGHT*0.51
		var big := _pane(m,at+Vector3.BACK*1.29,1.84)
		var small := _pane(m,at-Vector3.BACK*1.29,0.64)
		await Kit.steps(self,2)
		var c := await small_cast(m,ID,f.torso.global_position) if back else await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary=c.told
			if t.check(await until(HZ,func():return notes.has("brittle")),"actual breakage beside the contact"):
				await Kit.steps(self,2)
				t.check(notes.has("pressure") and notes.has("staggered"),"a body pays for that concussion")
				t.check(is_instance_valid(big)==back and is_instance_valid(small)!=back,"reverse the lens to break the other pane")
		await Kit.close(self,m)


func test_silence_and_air_return_drawing_without_consuming_the_ward() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.5,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("hush")),"silence reaches the rival"):
			t.check(RuneTrap.takes(f).has("draw") and not RuneTrap.takes(f).has("turn"),"only drawing is lost")
			pairs_of(m).touch("air","bolt",f.torso.global_position)
			t.check(notes.has("resumed") and not RuneTrap.takes(f).has("draw"),"air frees the voice")
	await Kit.close(self,m)


func test_small_ice_note_and_large_note_do_not_overlap() -> void:
	var band := Tuning.f("combo.resonance_size.band")
	t.check(0.66+band<1.83-band and band>0.19,"contact and wall responses are separate")
