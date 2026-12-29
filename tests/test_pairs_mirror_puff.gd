extends "res://tests/aperture_kit.gd"
const ID := "mirror_puff"
const ORDER := "sound+shadow"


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


func test_distant_voices_reverse_but_never_go_quiet() -> void:
	var m := await duel()
	await lane(m,5.8,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("mirror") and not hits.is_empty()),"carrier arrives before any reflection"):
			var lens := preload("res://scripts/duel/pairs/acoustic_lens.gd")
			var center: Vector3=notes.mirror
			var listener := center+UP*0.21
			for side: Vector3 in [Vector3.LEFT, Vector3.FORWARD]:
				var outside := listener+side*5.0
				var incoming := lens.mix(m.court,outside,listener,listener)
				t.check(not incoming.muted and incoming.mirrored and incoming.at.is_equal_approx(listener-side*5.0),"outside voice swaps direction")
				var heard := lens.mix(m.court,listener,outside,outside)
				t.check(not heard.muted and heard.mirrored and (heard.at-center).dot(side)<-1.3,"inside step comes from the opposite rim")
			t.check(not lens.mix(m.court,center,listener,listener).mirrored,"shared acoustics in one room")
			var ear := Camera3D.new()
			m.court.add_child(ear)
			ear.global_position=listener
			ear.make_current()
			var voice := AudioStreamPlayer3D.new()
			m.court.add_child(voice)
			var origin := listener+Vector3.LEFT*4.0
			for i in 2:
				lens.route(voice,origin,-7.0,"world.step")
				t.check(voice.global_position.is_equal_approx(listener+Vector3.RIGHT*4) and is_equal_approx(voice.volume_db,-7.0),"real 3D emitter remains reflected without oscillation")
			t.check(not m.court.can_read_trace(m.wizard(0),m.wizard(1)),"the real authored trace disappears in smoke")
			t.check(await until(HZ/4,func():return notes.has("dim")),"one bounded control inside the puff")
			pairs_of(m).touch("light","bolt",center)
			lens.route(voice,origin,-7.0,"world.step")
			t.check(voice.global_position.is_equal_approx(origin),"the physical position returns without a replay")
			ear.clear_current()
			ear.queue_free()
			voice.queue_free()
			t.check(notes.has("dispersed") and m.court.can_read_trace(m.wizard(0),m.wizard(1)),"light restores the line")
			t.check(not lens.mix(m.court,center,center+UP*4,center+UP*4).mirrored and not pairs_of(m).blinded(f),"hearing and vision return together")
			t.eq(hits.size(),1,"no second wound for a reflection")
	await Kit.close(self,m)


func test_air_interrupts_a_live_pressure_front() -> void:
	var m := await duel()
	await lane(m,8.3,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.wave.is_empty(),"pressure still travelling"):
		var notes: Dictionary=c.told
		pairs_of(m).touch("air","bolt",c.wave.b)
		await Kit.steps(self,HZ)
		t.check(notes.has("broken") and not notes.has("mirror") and hits.is_empty(),"no late hit and no orphaned chamber")
	await Kit.close(self,m)
